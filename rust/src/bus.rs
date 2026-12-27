//! Input, effects, volume, pan: the path of each group and of the master output.

use crate::dsp::{Biquad, Compressor, FLAT, Frame, Glide, Line, Reverb, Shape, log_scale, speed};
use std::f32::consts::{FRAC_PI_2, TAU};

pub const EFFECT_SLOTS: usize = 2;

/// The order is the one of `EffectType` in `lib/domain/effects.dart`.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum Effect {
    #[default]
    None,
    Filter,
    Reverb,
    Delay,
    Overdrive,
    Bitcrusher,
    Lofi,
    Isolator,
    Compressor,
}

impl Effect {
    pub fn from_index(index: usize) -> Self {
        use Effect::*;
        const ALL: [Effect; 9] = [
            None, Filter, Reverb, Delay, Overdrive, Bitcrusher, Lofi, Isolator, Compressor,
        ];
        ALL.get(index).copied().unwrap_or_default()
    }
}

/// Every effect is driven by a single amount from 0 to 1, so one knob is enough.
#[derive(Clone, Copy, Default)]
pub struct Slot {
    pub effect: Effect,
    pub amount: f32,
}

#[derive(Clone, Copy)]
pub struct BusMix {
    pub volume: f32,
    /// From -1, left, to 1.
    pub pan: f32,
    pub slots: [Slot; EFFECT_SLOTS],
}

impl Default for BusMix {
    fn default() -> Self {
        Self {
            volume: 0.8,
            pan: 0.0,
            slots: Default::default(),
        }
    }
}

/// A place in the path whose effect can be swapped while sound is running.
/// It owns what every effect needs, because the audio thread cannot ask for memory.
struct Socket {
    effect: Effect,
    amount: Glide,
    filters: [Biquad; 2],
    line: Line,
    delay: Glide,
    reverb: Reverb,
    compressor: Compressor,
    turn: f32,
    rate: f32,
}

/// Filters are tuned again once every so many frames while their knob moves.
const TUNE_EVERY: usize = 16;

impl Socket {
    fn new(rate: f32) -> Self {
        Self {
            effect: Effect::None,
            amount: Glide::new(0.0),
            filters: Default::default(),
            line: Line::new(2.0, rate),
            delay: Glide::new(0.0),
            reverb: Reverb::new(rate),
            compressor: Compressor::new(0.004, 0.12, rate),
            turn: 0.0,
            rate,
        }
    }

    fn set(&mut self, slot: Slot, bpm: f32) {
        self.amount.target = slot.amount;
        // A dotted eighth follows the tempo.
        self.delay.target = (45.0 / bpm).min(2.0) * self.rate;
        if slot.effect == self.effect {
            return;
        }
        self.effect = slot.effect;
        self.amount.value = slot.amount;
        self.delay.value = self.delay.target;
        self.filters.iter_mut().for_each(Biquad::clear);
        match self.effect {
            Effect::Delay | Effect::Lofi => self.line.clear(),
            Effect::Reverb => self.reverb.clear(),
            Effect::Compressor => self.compressor.clear(),
            _ => {}
        }
    }

    fn tune(&mut self) {
        let amount = self.amount.value;
        let depth = (amount - 0.5).abs() * 2.0;
        let [first, second] = &mut self.filters;
        match self.effect {
            Effect::Filter => {
                let low = if amount < 0.5 {
                    log_scale(20_000.0, 90.0, depth)
                } else {
                    20_000.0
                };
                let high = if amount > 0.5 {
                    log_scale(20.0, 9_000.0, depth)
                } else {
                    20.0
                };
                first.tune(Shape::Lowpass { q: 1.1 }, low, self.rate);
                second.tune(Shape::Highpass { q: 1.1 }, high, self.rate);
            }
            Effect::Lofi => {
                first.tune(
                    Shape::Highpass { q: FLAT },
                    log_scale(20.0, 320.0, amount),
                    self.rate,
                );
                let top = log_scale(18_000.0, 1_800.0, amount);
                second.tune(Shape::Lowpass { q: FLAT }, top, self.rate);
            }
            Effect::Isolator => {
                let low = if amount > 0.5 { depth * -40.0 } else { 0.0 };
                let high = if amount < 0.5 { depth * -40.0 } else { 0.0 };
                first.tune(Shape::LowShelf { gain: low }, 250.0, self.rate);
                second.tune(Shape::HighShelf { gain: high }, 2_500.0, self.rate);
            }
            _ => {}
        }
    }

    fn process(&mut self, frames: &mut [Frame]) {
        if self.effect == Effect::None {
            return;
        }
        let smooth = speed(0.02, self.rate);
        for (index, frame) in frames.iter_mut().enumerate() {
            let amount = self.amount.next(smooth);
            if index % TUNE_EVERY == 0 {
                self.tune();
            }
            *frame = self.next(*frame, amount, smooth);
        }
    }

    fn next(&mut self, input: Frame, amount: f32, smooth: f32) -> Frame {
        match self.effect {
            Effect::None => input,
            Effect::Filter | Effect::Isolator => {
                let first = self.filters[0].next(input);
                self.filters[1].next(first)
            }
            Effect::Reverb => add(input, self.reverb.next(input), amount * 1.4),
            Effect::Delay => {
                let echo = self.line.read_between(self.delay.next(smooth));
                self.line.write(add(input, echo, 0.15 + amount * 0.6));
                add(input, echo, amount * 0.8)
            }
            Effect::Overdrive => {
                input.map(|x| (x * (1.0 + amount * 24.0)).tanh() * (1.1 - amount * 0.6))
            }
            Effect::Bitcrusher => {
                let levels = log_scale(256.0, 2.0, amount).round();
                input.map(|x| (x.clamp(-1.0, 1.0) * levels).round() / levels)
            }
            Effect::Lofi => {
                let first = self.filters[0].next(input);
                let dull = self.filters[1].next(first);
                self.line.write(dull.map(|x| (x * 1.6).tanh()));
                // Tape that does not turn evenly.
                self.turn = (self.turn + 0.9 / self.rate).fract();
                let wobble = 0.012 + (self.turn * TAU).sin() * amount * 0.004;
                self.line.read_between(wobble * self.rate)
            }
            Effect::Compressor => {
                let (threshold, ratio) = (-45.0 * amount, 1.0 + 11.0 * amount);
                let makeup = 10f32.powf(-threshold * (1.0 - 1.0 / ratio) * 0.6 / 20.0);
                let held = self.compressor.next(input, threshold, ratio);
                held.map(|x| x * makeup * (1.0 + amount * 0.3))
            }
        }
    }
}

pub fn add(a: Frame, b: Frame, level: f32) -> Frame {
    [a[0] + b[0] * level, a[1] + b[1] * level]
}

pub struct Bus {
    sockets: [Socket; EFFECT_SLOTS],
    volume: Glide,
    pan: Glide,
    smooth: f32,
}

impl Bus {
    pub fn new(rate: f32) -> Self {
        Self {
            sockets: [Socket::new(rate), Socket::new(rate)],
            volume: Glide::new(0.0),
            pan: Glide::new(0.0),
            smooth: speed(0.01, rate),
        }
    }

    pub fn set(&mut self, mix: &BusMix, bpm: f32) {
        // Squaring makes the control feel even to the ear.
        self.volume.target = mix.volume * mix.volume;
        self.pan.target = mix.pan;
        for (socket, slot) in self.sockets.iter_mut().zip(mix.slots) {
            socket.set(slot, bpm);
        }
    }

    pub fn process(&mut self, frames: &mut [Frame]) {
        for socket in &mut self.sockets {
            socket.process(frames);
        }
        for frame in frames {
            let volume = self.volume.next(self.smooth);
            let pan = self.pan.next(self.smooth);
            let [left, right] = frame.map(|x| x * volume);
            *frame = if pan <= 0.0 {
                let (sin, cos) = ((pan + 1.0) * FRAC_PI_2).sin_cos();
                [left + right * cos, right * sin]
            } else {
                let (sin, cos) = (pan * FRAC_PI_2).sin_cos();
                [left * cos, right + left * sin]
            };
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn loudness(effect: usize, amount: f32) -> f32 {
        let mut bus = Bus::new(48_000.0);
        let slot = Slot {
            effect: Effect::from_index(effect),
            amount,
        };
        let mix = BusMix {
            volume: 1.0,
            pan: 0.0,
            slots: [slot, Slot::default()],
        };
        bus.set(&mix, 120.0);
        let mut sum = 0.0;
        for block in 0..400 {
            let mut frames: [Frame; 128] = std::array::from_fn(|i| {
                let t = (block * 128 + i) as f32 / 48_000.0;
                [(TAU * 440.0 * t).sin() * 0.5; 2]
            });
            bus.process(&mut frames);
            assert!(
                frames
                    .iter()
                    .flatten()
                    .all(|x| x.is_finite() && x.abs() < 8.0)
            );
            sum += frames.iter().map(|f| f[0] * f[0]).sum::<f32>();
        }
        (sum / (400.0 * 128.0)).sqrt()
    }

    #[test]
    fn no_effect_blows_up_or_goes_silent_at_rest() {
        for effect in 0..9 {
            let rest = if effect == 1 || effect == 7 { 0.5 } else { 0.0 };
            for amount in [0.0, 0.5, 1.0] {
                loudness(effect, amount);
            }
            assert!(loudness(effect, rest) > 0.2, "effect {effect}");
        }
    }

    #[test]
    fn the_filter_closes_both_ways() {
        assert!(loudness(1, 0.0) < 0.05);
        assert!(loudness(1, 1.0) < 0.05);
    }
}
