//! Effects on everything, held like pads. When nothing is held the sound goes through untouched.

use crate::bus::add;
use crate::dsp::{Biquad, Frame, Glide, Line, Shape, log_scale, speed};

/// Length of the slices that repeat, in quarter notes.
const REPEATS: [f32; 3] = [1.0, 0.5, 0.25];
const RESONANCE: f32 = 1.585;

/// The bits of `held` follow the order of `PunchEffect` in `lib/domain/punch.dart`.
const LOWPASS: usize = 0;
const HIGHPASS: usize = 1;
const REPEAT: usize = 2;
const GATE: usize = 5;
const ECHO: usize = 6;
const CRUSH: usize = 7;
const COUNT: usize = 8;

#[derive(Clone, Copy)]
pub struct Punches {
    pub held: u32,
    pub amount: f32,
    pub bpm: f32,
    /// Audio time of any beat.
    pub beat: f64,
}

impl Default for Punches {
    fn default() -> Self {
        Self {
            held: 0,
            amount: 0.7,
            bpm: 92.0,
            beat: 0.0,
        }
    }
}

/// Always holds the last slice that was heard. While it is held nothing new goes in, and the
/// slice goes round: it is a part of a beat, so it stays in time by itself.
struct Repeat {
    line: Line,
    frames: usize,
}

pub struct PunchRack {
    now: Punches,
    amount: Glide,
    /// How much of each effect is heard.
    wet: [Glide; COUNT],
    filters: [Biquad; 2],
    repeats: [Repeat; 3],
    echo: Line,
    send: Glide,
    rate: f32,
}

impl PunchRack {
    pub fn new(rate: f32) -> Self {
        Self {
            now: Punches::default(),
            amount: Glide::new(0.7),
            wet: [Glide::new(0.0); COUNT],
            filters: Default::default(),
            repeats: [0; 3].map(|frames| Repeat {
                line: Line::new(1.6, rate),
                frames,
            }),
            echo: Line::new(2.0, rate),
            send: Glide::new(0.0),
            rate,
        }
    }

    pub fn set(&mut self, next: Punches) {
        self.now = next;
        self.amount.target = next.amount;
        for (index, wet) in self.wet.iter_mut().enumerate() {
            wet.target = (next.held >> index & 1) as f32;
        }
        self.send.target = if self.holds(ECHO) { next.amount } else { 0.0 };
        self.set_tempo(next.bpm);
    }

    /// The slices that may repeat depend on the tempo even before they are held.
    pub fn set_tempo(&mut self, bpm: f32) {
        self.now.bpm = bpm;
        for (index, (repeat, beats)) in self.repeats.iter_mut().zip(REPEATS).enumerate() {
            if self.now.held >> (REPEAT + index) & 1 == 0 {
                repeat.frames = (60.0 / bpm * beats * self.rate).round() as usize;
            }
        }
    }

    fn holds(&self, effect: usize) -> bool {
        self.now.held >> effect & 1 == 1
    }

    /// `time` is when the first frame is heard.
    pub fn process(&mut self, frames: &mut [Frame], time: f64) {
        let fade = speed(0.004, self.rate);
        let smooth = speed(0.02, self.rate);
        for (index, frame) in frames.iter_mut().enumerate() {
            let amount = self.amount.next(smooth);
            if index % 16 == 0 {
                let low = log_scale(9_000.0, 120.0, amount);
                let high = log_scale(100.0, 5_000.0, amount);
                self.filters[0].tune(Shape::Lowpass { q: RESONANCE }, low, self.rate);
                self.filters[1].tune(Shape::Highpass { q: RESONANCE }, high, self.rate);
            }
            let mut sound = *frame;
            for (effect, filter) in [LOWPASS, HIGHPASS].into_iter().zip(&mut self.filters) {
                sound = mix(sound, filter.next(sound), self.wet[effect].next(fade));
            }
            for (index, repeat) in self.repeats.iter_mut().enumerate() {
                let slice = repeat.line.read(repeat.frames);
                let held = self.now.held >> (REPEAT + index) & 1 == 1;
                // Pulled down, each time round is quieter.
                let again = slice.map(|x| x * (0.4 + amount).min(1.0));
                repeat.line.write(if held { again } else { sound });
                sound = mix(sound, slice, self.wet[REPEAT + index].next(fade));
            }
            let chopped = sound.map(|x| x * self.gate(time + index as f64 / f64::from(self.rate)));
            sound = mix(sound, chopped, self.wet[GATE].next(fade));

            let echo = self.echo.read((45.0 / self.now.bpm * self.rate) as usize);
            let send = self.send.next(fade);
            self.echo
                .write(add(sound.map(|x| x * send), echo, 0.3 + amount * 0.5));
            // It keeps ringing after its pad is let go.
            sound = add(sound, echo, 1.0);

            let levels = log_scale(64.0, 4.0, amount).round();
            let crushed = sound.map(|x| (x * levels).round() / levels);
            *frame = mix(sound, crushed, self.wet[CRUSH].next(fade));
        }
    }

    /// Opens and closes on every sixteenth.
    fn gate(&self, time: f64) -> f32 {
        const EDGE: f32 = 0.002;
        let length = f64::from(15.0 / self.now.bpm);
        let into = (time - self.now.beat).rem_euclid(length) as f32;
        let open = (into / EDGE)
            .min((length as f32 / 2.0 - into) / EDGE)
            .clamp(0.0, 1.0);
        1.0 + (self.amount.value / 0.7).min(1.0) * (open - 1.0)
    }
}

fn mix(dry: Frame, wet: Frame, part: f32) -> Frame {
    if part < 1e-5 {
        return dry;
    }
    [
        dry[0] + (wet[0] - dry[0]) * part,
        dry[1] + (wet[1] - dry[1]) * part,
    ]
}

#[cfg(test)]
mod tests {
    use super::*;

    const RATE: f32 = 48_000.0;

    fn ramp(from: usize) -> [Frame; 128] {
        std::array::from_fn(|i| [((from + i) % 1000) as f32 / 1000.0; 2])
    }

    #[test]
    fn untouched_when_nothing_is_held() {
        let mut rack = PunchRack::new(RATE);
        for block in 0..50 {
            let mut frames = ramp(block * 128);
            rack.process(&mut frames, 0.0);
            assert_eq!(frames, ramp(block * 128));
        }
    }

    #[test]
    fn a_slice_goes_round_in_time() {
        let mut rack = PunchRack::new(RATE);
        rack.set(Punches {
            bpm: 120.0,
            ..Punches::default()
        });
        for block in 0..200 {
            rack.process(&mut ramp(block * 128), 0.0);
        }
        rack.set(Punches {
            held: 1 << (REPEAT + 2),
            amount: 0.7,
            bpm: 120.0,
            beat: 0.0,
        });
        let mut heard = Vec::new();
        for _ in 0..200 {
            let mut silence = [[0.0; 2]; 128];
            rack.process(&mut silence, 0.0);
            heard.extend(silence.map(|frame| frame[0]));
        }
        // A sixteenth at 120 bpm is 6000 frames.
        let same = (6_000..12_000).all(|i| (heard[i] - heard[i + 6_000]).abs() < 0.01);
        assert!(same && heard[9_000..9_900].iter().any(|x| *x > 0.5));
    }
}
