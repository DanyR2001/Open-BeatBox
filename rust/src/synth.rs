//! Plays samples through the groups and the master output.
//! Runs on the audio thread: it never allocates, locks or waits.

use crate::bus::{Bus, BusMix, add};
use crate::dsp::{Biquad, Compressor, FLAT, Frame, Shape, log_scale};
use crate::punch::{PunchRack, Punches};
use std::f32::consts::TAU;
use std::sync::Arc;
use std::time::Instant;

pub const GROUPS: usize = 4;
const VOICES: usize = 64;
const CLICKS: usize = 16;
const BLOCK: usize = 128;
/// Shortest fade that does not click.
const CUT_FADE: f32 = 0.006;
const MIN_ATTACK: f32 = 0.001;
/// The filter and the pitch of a voice move once every so many frames.
const BEND_EVERY: usize = 16;

pub struct Sample {
    /// Mono sounds have the same value on both sides.
    pub frames: Vec<Frame>,
    pub rate: u32,
}

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum FilterKind {
    #[default]
    Off,
    Lowpass,
    Highpass,
}

/// A filter that moves by itself every time the pad is hit.
#[derive(Clone, Copy, Default)]
pub struct PadFilter {
    pub kind: FilterKind,
    /// From 0, the lowest, to 1.
    pub cutoff: f32,
    pub resonance: f32,
    /// How far the envelope moves the cutoff, from -1 to 1.
    pub amount: f32,
    pub attack: f32,
    pub decay: f32,
    pub sustain: f32,
}

impl PadFilter {
    fn shape(&self) -> Option<Shape> {
        let q = FLAT + self.resonance * self.resonance * 9.0;
        match self.kind {
            FilterKind::Off => None,
            FilterKind::Lowpass => Some(Shape::Lowpass { q }),
            FilterKind::Highpass => Some(Shape::Highpass { q }),
        }
    }

    fn hertz(&self, time: f32) -> f32 {
        let envelope = stages(time, self.attack, 0.0, self.decay, self.sustain, 0.0);
        let place = (self.cutoff + self.amount * envelope).clamp(0.0, 1.0);
        log_scale(30.0, 18_000.0, place)
    }
}

/// The pitch starts this many semitones away and comes back in `time` seconds.
#[derive(Clone, Copy, Default)]
pub struct PitchBend {
    pub semitones: f32,
    pub time: f32,
}

/// Height at `time` of an envelope that rises, holds, and falls to `sustain`.
/// `curve` goes from 0, straight lines, to 1, where most of the movement comes first.
fn stages(time: f32, attack: f32, hold: f32, decay: f32, sustain: f32, curve: f32) -> f32 {
    let bend = 1.0 + curve * 4.0;
    if time < attack {
        return 1.0 - (1.0 - time / attack).powf(bend);
    }
    let falling = time - attack - hold;
    if falling < 0.0 {
        1.0
    } else if falling < decay {
        sustain + (1.0 - sustain) * (1.0 - falling / decay).powf(bend)
    } else {
        sustain
    }
}

/// One sound to play. `key` is the group times 16 plus the pad.
#[derive(Clone)]
pub struct Play {
    pub key: u8,
    pub sample: Arc<Sample>,
    /// 0 is none. Pads that share a choke group cut each other off.
    pub choke: u8,
    pub looped: bool,
    /// Trim points as fractions of the sample.
    pub start: f32,
    pub end: f32,
    pub semitones: f32,
    pub attack: f32,
    pub hold: f32,
    pub decay: f32,
    pub sustain: f32,
    pub release: f32,
    /// See [`stages`].
    pub curve: f32,
    pub filter: PadFilter,
    pub bend: PitchBend,
    pub level: f32,
    /// Audio time, in seconds. In the past it means now.
    pub when: f64,
}

#[derive(Clone, Copy, Default)]
pub struct Mix {
    pub groups: [BusMix; GROUPS],
    pub master: BusMix,
    pub bpm: f32,
}

pub enum Command {
    /// With the moment the pad was hit, to measure the delay.
    Play(Play, Option<Instant>),
    Release {
        key: u8,
        when: f64,
    },
    StopAll,
    Preview {
        sample: Arc<Sample>,
        start: f32,
        end: f32,
    },
    StopPreview,
    Click {
        when: f64,
        accent: bool,
    },
    StopClicks,
    Mix(Mix),
    Punches(Punches),
}

struct Voice {
    play: Play,
    /// First frame, on the clock of the synth.
    first: i64,
    /// Where it is in the sample.
    position: f64,
    step: f64,
    /// The step when nothing bends the pitch.
    steady_step: f64,
    filter: Biquad,
    region: (f64, f64),
    /// From this frame on it fades out, in about this many seconds.
    fade: Option<(i64, f32)>,
}

struct Click {
    first: i64,
    hertz: f32,
}

pub struct Synth {
    rate: f32,
    /// Audio time of frame 0.
    origin: f64,
    /// Next frame to make.
    frame: i64,
    voices: Vec<Option<Voice>>,
    preview: Option<Voice>,
    clicks: Vec<Click>,
    groups: [Bus; GROUPS],
    master: Bus,
    punches: PunchRack,
    limiter: Compressor,
}

impl Synth {
    /// `origin` is the audio time to start from, so that it goes on when the speakers change.
    pub fn new(rate: u32, origin: f64) -> Self {
        let rate = rate as f32;
        Self {
            rate,
            origin,
            frame: 0,
            voices: (0..VOICES).map(|_| None).collect(),
            preview: None,
            clicks: Vec::with_capacity(CLICKS),
            groups: std::array::from_fn(|_| Bus::new(rate)),
            master: Bus::new(rate),
            punches: PunchRack::new(rate),
            limiter: Compressor::new(0.0005, 0.1, rate),
        }
    }

    /// Audio time of the next frame.
    pub fn now(&self) -> f64 {
        self.origin + self.frame as f64 / f64::from(self.rate)
    }

    /// Pads that sound and were not let go, one bit for each key.
    pub fn playing(&self) -> u64 {
        self.voices
            .iter()
            .flatten()
            .filter(|voice| voice.fade.is_none())
            .fold(0, |bits, voice| bits | 1 << voice.play.key)
    }

    fn frame_at(&self, when: f64) -> i64 {
        (((when - self.origin) * f64::from(self.rate)).round() as i64).max(self.frame)
    }

    pub fn handle(&mut self, command: Command) {
        match command {
            Command::Play(play, _) => self.play(play),
            Command::Release { key, when } => {
                let at = self.frame_at(when);
                for voice in self.voices.iter_mut().flatten() {
                    if voice.play.key == key && voice.first <= at {
                        voice.fade_out(at, voice.play.release);
                    }
                }
            }
            Command::StopAll => {
                let at = self.frame;
                for voice in self.voices.iter_mut().flatten().chain(&mut self.preview) {
                    voice.fade_out(at, CUT_FADE);
                }
            }
            Command::Preview { sample, start, end } => {
                let play = Play {
                    key: 0,
                    sample,
                    choke: 0,
                    looped: false,
                    start,
                    end,
                    semitones: 0.0,
                    attack: 0.0,
                    hold: 0.0,
                    decay: 0.0,
                    sustain: 1.0,
                    release: CUT_FADE,
                    curve: 0.0,
                    filter: PadFilter::default(),
                    bend: PitchBend::default(),
                    level: 1.0,
                    when: 0.0,
                };
                self.preview = Some(Voice::new(play, self.frame, self.rate));
            }
            Command::StopPreview => {
                let at = self.frame;
                self.preview
                    .iter_mut()
                    .for_each(|voice| voice.fade_out(at, CUT_FADE));
            }
            Command::Click { when, accent } => {
                if self.clicks.len() < CLICKS {
                    let hertz = if accent { 1_600.0 } else { 1_100.0 };
                    self.clicks.push(Click {
                        first: self.frame_at(when),
                        hertz,
                    });
                }
            }
            Command::StopClicks => self.clicks.clear(),
            Command::Mix(mix) => {
                for (bus, settings) in self.groups.iter_mut().zip(&mix.groups) {
                    bus.set(settings, mix.bpm);
                }
                self.master.set(&mix.master, mix.bpm);
                self.punches.set_tempo(mix.bpm);
            }
            Command::Punches(punches) => self.punches.set(punches),
        }
    }

    /// A new hit silences the same pad and every pad in its choke group.
    fn play(&mut self, play: Play) {
        let first = self.frame_at(play.when);
        for voice in self.voices.iter_mut().flatten() {
            let related =
                voice.play.key == play.key || (play.choke > 0 && voice.play.choke == play.choke);
            if related && voice.first <= first {
                voice.fade_out(first, CUT_FADE);
            }
        }
        // When every voice is busy, the one that started first gives way.
        let slot = (0..VOICES)
            .min_by_key(|&index| self.voices[index].as_ref().map_or(i64::MIN, |v| v.first));
        if let Some(slot) = slot {
            self.voices[slot] = Some(Voice::new(play, first, self.rate));
        }
    }

    pub fn render(&mut self, out: &mut [Frame]) {
        for block in out.chunks_mut(BLOCK) {
            self.render_block(block);
        }
    }

    fn render_block(&mut self, out: &mut [Frame]) {
        let size = out.len();
        let mut groups = [[[0.0; 2]; BLOCK]; GROUPS];
        for slot in &mut self.voices {
            let Some(voice) = slot else { continue };
            let group = &mut groups[usize::from(voice.play.key / 16) % GROUPS];
            if !voice.render(&mut group[..size], self.frame, self.rate) {
                *slot = None;
            }
        }
        out.fill([0.0; 2]);
        for (bus, group) in self.groups.iter_mut().zip(&mut groups) {
            bus.process(&mut group[..size]);
            for (sum, frame) in out.iter_mut().zip(group) {
                *sum = add(*sum, *frame, 1.0);
            }
        }
        if let Some(voice) = &mut self.preview
            && !voice.render(out, self.frame, self.rate)
        {
            self.preview = None;
        }
        self.master.process(out);
        self.punches.process(out, self.now());
        for frame in out.iter_mut() {
            // A safety net, so stacking loud pads never clips.
            *frame = self
                .limiter
                .next(*frame, -2.0, 20.0)
                .map(|x| x.clamp(-1.0, 1.0));
        }
        // Straight to the speakers: the metronome is not part of the music.
        for click in &self.clicks {
            for (index, frame) in out.iter_mut().enumerate() {
                let time = (self.frame + index as i64 - click.first) as f32 / self.rate;
                if time >= 0.0 {
                    let level = 0.25 * (-time * 110.0).exp();
                    let tone = (TAU * click.hertz * time).sin() * level;
                    *frame = frame.map(|x| (x + tone).clamp(-1.0, 1.0));
                }
            }
        }
        self.frame += size as i64;
        let gone = self.frame - (self.rate * 0.06) as i64;
        self.clicks.retain(|click| click.first > gone);
    }
}

impl Voice {
    fn new(play: Play, first: i64, rate: f32) -> Self {
        let length = play.sample.frames.len() as f64;
        let start = f64::from(play.start) * length;
        let end = (f64::from(play.end) * length).max(start + 0.005 * f64::from(play.sample.rate));
        let pitch = f64::from(play.semitones / 12.0).exp2();
        let step = pitch * f64::from(play.sample.rate) / f64::from(rate);
        Self {
            step,
            steady_step: step,
            filter: Biquad::default(),
            position: start,
            region: (start, end),
            first,
            fade: None,
            play,
        }
    }

    fn fade_out(&mut self, at: i64, seconds: f32) {
        // A cut that comes sooner wins over a long release.
        let done = |(from, length): (i64, f32)| from as f64 + f64::from(length) * 48_000.0;
        if self.fade.is_none_or(|old| done((at, seconds)) < done(old)) {
            self.fade = Some((at, seconds));
        }
    }

    /// Adds itself to `out`, which starts at `frame`. False when it has nothing left to say.
    fn render(&mut self, out: &mut [Frame], frame: i64, rate: f32) -> bool {
        for (index, sum) in out.iter_mut().enumerate() {
            let at = frame + index as i64;
            if at < self.first {
                continue;
            }
            let age = (at - self.first) as usize;
            if age.is_multiple_of(BEND_EVERY) {
                self.bend(age as f32 / rate, rate);
            }
            if self.position >= self.region.1 {
                if !self.play.looped {
                    return false;
                }
                self.position -= self.region.1 - self.region.0;
            }
            let mut level = self.play.level * self.envelope((at - self.first) as f32 / rate, rate);
            if let Some((from, seconds)) = self.fade
                && at >= from
            {
                let since = (at - from) as f32 / rate;
                if since > seconds + 0.01 {
                    return false;
                }
                level *= (-since * 4.0 / seconds.max(0.004)).exp();
            }
            let mut sound = self.read();
            if self.play.filter.kind != FilterKind::Off {
                sound = self.filter.next(sound);
            }
            *sum = add(*sum, sound, level);
            self.position += self.step;
        }
        true
    }

    /// Moves the pitch and the filter to where they are `time` seconds after the hit.
    fn bend(&mut self, time: f32, rate: f32) {
        let PitchBend {
            semitones,
            time: length,
        } = self.play.bend;
        self.step = if time < length {
            // Fast at first, as in the kick of a drum machine.
            let left = (1.0 - time / length).powi(3);
            self.steady_step * f64::from(semitones * left / 12.0).exp2()
        } else {
            self.steady_step
        };
        if let Some(shape) = self.play.filter.shape() {
            self.filter.tune(shape, self.play.filter.hertz(time), rate);
        }
    }

    fn envelope(&self, time: f32, rate: f32) -> f32 {
        let play = &self.play;
        let level = stages(
            time,
            play.attack.max(MIN_ATTACK),
            play.hold,
            play.decay,
            play.sustain,
            play.curve,
        );
        if play.looped {
            return level;
        }
        // Whatever stage it has reached, the sound ends without a click.
        let left = ((self.region.1 - self.position) / self.step) as f32 / rate;
        level * (left / CUT_FADE).min(1.0)
    }

    /// The sound between two frames of the sample, on a curve through the four around it.
    fn read(&self) -> Frame {
        let frames = &self.play.sample.frames;
        let at = self.position as usize;
        let part = self.position.fract() as f32;
        let get = |index: usize| frames.get(index).copied().unwrap_or_default();
        let (a, b, c, d) = (get(at.max(1) - 1), get(at), get(at + 1), get(at + 2));
        [0, 1].map(|side| {
            let (a, b, c, d) = (a[side], b[side], c[side], d[side]);
            let slope = (c - a) * 0.5;
            let bend = a - 2.5 * b + 2.0 * c - 0.5 * d;
            let twist = (d - a) * 0.5 + (b - c) * 1.5;
            ((twist * part + bend) * part + slope) * part + b
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const RATE: u32 = 48_000;

    fn steady(seconds: f32) -> Arc<Sample> {
        Arc::new(Sample {
            frames: vec![[0.5; 2]; (seconds * RATE as f32) as usize],
            rate: RATE,
        })
    }

    fn play(key: u8, sample: Arc<Sample>, when: f64) -> Play {
        Play {
            key,
            sample,
            choke: 0,
            looped: false,
            start: 0.0,
            end: 1.0,
            semitones: 0.0,
            attack: 0.0,
            hold: 0.0,
            decay: 0.0,
            sustain: 1.0,
            release: 0.03,
            curve: 0.0,
            filter: PadFilter::default(),
            bend: PitchBend::default(),
            level: 1.0,
            when,
        }
    }

    fn synth() -> Synth {
        let mut synth = Synth::new(RATE, 0.0);
        let bus = BusMix {
            volume: 1.0,
            ..BusMix::default()
        };
        synth.handle(Command::Mix(Mix {
            groups: [bus; GROUPS],
            master: bus,
            bpm: 120.0,
        }));
        // Let the volumes settle.
        run(&mut synth, 0.2);
        synth
    }

    fn run(synth: &mut Synth, seconds: f32) -> Vec<f32> {
        let mut out = vec![[0.0; 2]; (seconds * RATE as f32) as usize];
        synth.render(&mut out);
        out.into_iter().map(|frame| frame[0]).collect()
    }

    #[test]
    fn a_note_starts_on_its_own_frame() {
        let mut synth = synth();
        let when = synth.now() + 0.01;
        synth.handle(Command::Play(play(0, steady(0.1), when), None));
        let heard = run(&mut synth, 0.2);
        assert_eq!(heard.iter().position(|x| x.abs() > 1e-6), Some(481));
        assert!((heard[2_000] - 0.5).abs() < 0.01);
        assert!(heard[5_400..].iter().all(|x| *x == 0.0));
        assert_eq!(synth.playing(), 0);
    }

    #[test]
    fn pitch_changes_the_length() {
        let mut synth = synth();
        let mut high = play(0, steady(0.1), 0.0);
        high.semitones = 12.0;
        synth.handle(Command::Play(high, None));
        assert!(run(&mut synth, 0.1)[2_450..].iter().all(|x| *x == 0.0));
    }

    #[test]
    fn an_envelope_goes_through_its_stages() {
        let level = |time, curve| stages(time, 0.1, 0.2, 0.4, 0.5, curve);
        assert_eq!(level(0.05, 0.0), 0.5);
        assert_eq!(level(0.2, 0.0), 1.0);
        assert!((level(0.5, 0.0) - 0.75).abs() < 1e-4);
        assert!(level(0.5, 1.0) < 0.6);
        assert_eq!(level(2.0, 1.0), 0.5);
    }

    #[test]
    fn a_pitch_bend_from_above_ends_sooner() {
        let mut synth = synth();
        let mut kick = play(0, steady(0.1), 0.0);
        kick.bend = PitchBend {
            semitones: 24.0,
            time: 0.1,
        };
        synth.handle(Command::Play(kick, None));
        let heard = run(&mut synth, 0.1);
        assert!(heard[1_000] > 0.4);
        assert!(heard[4_000..].iter().all(|x| *x == 0.0));
    }

    #[test]
    fn a_pad_filter_opens_with_its_envelope() {
        let mut synth = synth();
        let mut muted = play(0, steady(1.0), 0.0);
        // A steady level has no highs: a highpass removes it, once it has closed.
        muted.filter = PadFilter {
            kind: FilterKind::Highpass,
            cutoff: 0.6,
            resonance: 0.0,
            amount: -0.6,
            attack: 0.0,
            decay: 0.3,
            sustain: 0.0,
        };
        synth.handle(Command::Play(muted, None));
        let heard = run(&mut synth, 0.5);
        assert!(heard[60] > 0.3);
        assert!(heard[20_000].abs() < 0.01);
    }

    #[test]
    fn choke_groups_cut_each_other() {
        let mut synth = synth();
        for key in [1, 2] {
            let hat = Play {
                choke: 1,
                ..play(key, steady(1.0), 0.0)
            };
            synth.handle(Command::Play(hat, None));
        }
        synth.handle(Command::Play(play(3, steady(1.0), 0.0), None));
        run(&mut synth, 0.05);
        assert_eq!(synth.playing(), 0b1100);
    }

    #[test]
    fn a_loop_goes_on_until_it_is_let_go() {
        let mut synth = synth();
        let looped = Play {
            looped: true,
            ..play(5, steady(0.02), 0.0)
        };
        synth.handle(Command::Play(looped, None));
        assert!(run(&mut synth, 0.5)[23_000] > 0.4);
        let when = synth.now();
        synth.handle(Command::Release { key: 5, when });
        assert_eq!(run(&mut synth, 0.2)[9_000], 0.0);
    }

    #[test]
    fn everything_at_once_does_not_clip() {
        let mut synth = synth();
        for key in 0..64 {
            synth.handle(Command::Play(play(key, steady(0.5), 0.0), None));
        }
        assert!(run(&mut synth, 0.4).iter().all(|x| x.abs() <= 1.0));
    }
}
