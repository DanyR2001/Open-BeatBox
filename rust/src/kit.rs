//! Starter drums, synthesised at launch: the project carries no recordings.

use std::f32::consts::TAU;

pub const RATE: u32 = 44_100;

pub struct Sound {
    pub name: String,
    pub samples: Vec<f32>,
}

/// The four kits, one for each group: name, and a sound per pad from the bottom left.
pub fn kits() -> Vec<(&'static str, Vec<Sound>)> {
    let r = Renderer { rate: RATE as f32 };
    let named = |name: &str, samples| Sound {
        name: name.to_owned(),
        samples,
    };
    let drums = vec![
        named("Kick", r.kick(180.0, 48.0, 0.12)),
        named("Snare", r.snare(185.0, 0.1, 11)),
        named("Hat", r.hat(0.022, 21)),
        named("Open hat", r.hat(0.12, 22)),
        named("Deep kick", r.kick(130.0, 40.0, 0.22)),
        named("Tight snare", r.snare(240.0, 0.055, 12)),
        named("Clap", r.clap()),
        named("Shaker", r.shaker()),
        named("Low tom", r.tom(85.0)),
        named("Mid tom", r.tom(125.0)),
        named("High tom", r.tom(175.0)),
        named("Rim", r.block(1750.0)),
        named("Cowbell", r.cowbell()),
        named("Block low", r.block(780.0)),
        named("Block high", r.block(1180.0)),
        named("Ride", r.hat(0.3, 23)),
    ];
    let bass = BASS_NOTES.map(|note| named(&format!("Bass {}", note_name(note)), r.bass(note)));
    let pluck = PLUCK_NOTES.map(|note| named(&format!("Pluck {}", note_name(note)), r.pluck(note)));
    let effects = vec![
        named(
            "Zap",
            r.render(0.4, 0.7, |t| body(t, 2400.0, 90.0, 0.05, 0.12)),
        ),
        named("Riser", r.riser()),
        named(
            "Sub drop",
            r.render(1.6, 0.9, |t| body(t, 70.0, 38.0, 0.1, 0.5)),
        ),
        named(
            "Tape stop",
            r.render(0.9, 0.5, |t| {
                saw(220.0 * t * (1.0 - t * 0.5)) * (1.0 - t / 0.9)
            }),
        ),
    ];
    vec![
        ("Drums", drums),
        ("Bass + pluck", bass.into_iter().chain(pluck).collect()),
        (
            "Chords",
            CHORDS
                .iter()
                .map(|(name, notes)| named(name, r.chord(notes)))
                .collect(),
        ),
        ("FX", effects),
    ]
}

/// C minor, so the bass, chord and pluck pads always agree.
const BASS_NOTES: [u8; 8] = [36, 38, 39, 41, 43, 44, 46, 48];
const PLUCK_NOTES: [u8; 8] = [60, 62, 63, 65, 67, 68, 70, 72];
const CHORDS: [(&str, [u8; 4]); 8] = [
    ("Cm7", [48, 55, 58, 63]),
    ("Fm7", [53, 56, 60, 63]),
    ("Gm7", [55, 58, 62, 65]),
    ("Ab maj7", [56, 60, 63, 67]),
    ("Bb", [58, 62, 65, 70]),
    ("Eb maj7", [51, 58, 62, 67]),
    ("Cm9", [48, 58, 62, 63]),
    ("Fm9", [53, 60, 63, 67]),
];

fn note_name(note: u8) -> String {
    const NAMES: [&str; 12] = [
        "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B",
    ];
    format!("{}{}", NAMES[usize::from(note % 12)], note / 12 - 1)
}

fn hertz(note: u8) -> f32 {
    440.0 * ((f32::from(note) - 69.0) / 12.0).exp2()
}

fn saw(phase: f32) -> f32 {
    2.0 * (phase - (phase + 0.5).floor())
}

struct Renderer {
    rate: f32,
}

impl Renderer {
    /// Render, bring the peak to `gain` and fade the last few milliseconds.
    fn render(&self, seconds: f32, gain: f32, generate: impl FnMut(f32) -> f32) -> Vec<f32> {
        let length = (seconds * self.rate) as usize;
        let mut sound: Vec<f32> = (0..length)
            .map(|i| i as f32 / self.rate)
            .map(generate)
            .collect();
        let peak = sound
            .iter()
            .fold(0.0f32, |max, value| max.max(value.abs()))
            .max(1e-6);
        let fade = 0.004 * self.rate;
        for (i, value) in sound.iter_mut().enumerate() {
            *value *= gain / peak * ((length - i) as f32 / fade).min(1.0);
        }
        sound
    }

    fn kick(&self, from: f32, to: f32, length: f32) -> Vec<f32> {
        self.render(length * 4.0, 0.9, |t| {
            (body(t, from, to, 0.03, length) * 1.8).tanh()
        })
    }

    fn snare(&self, tone: f32, length: f32, seed: i32) -> Vec<f32> {
        let mut hiss = Hiss::new(seed, 0.75);
        self.render(length * 5.0, 0.9, |t| {
            body(t, tone * 1.7, tone, 0.02, 0.07) * 0.8 + hiss.next() * decay(t, length) * 0.7
        })
    }

    fn clap(&self) -> Vec<f32> {
        let mut hiss = Hiss::new(77, 0.6);
        self.render(0.45, 0.9, |t| {
            let bursts: f32 = [0.0, 0.011, 0.023]
                .iter()
                .filter(|&&at| t >= at)
                .map(|at| decay(t - at, 0.005))
                .sum();
            let tail = if t > 0.03 { decay(t - 0.03, 0.08) } else { 0.0 };
            hiss.next() * (bursts * 0.7 + tail)
        })
    }

    fn hat(&self, length: f32, seed: i32) -> Vec<f32> {
        let mut hiss = Hiss::new(seed, 0.25);
        self.render(length * 6.0, 0.55, |t| {
            let metal: f32 = [3170.0, 4210.0, 5430.0, 6790.0, 8210.0]
                .iter()
                .map(|hz| (TAU * hz * t).sin().signum())
                .sum();
            (hiss.next() + metal * 0.05) * decay(t, length)
        })
    }

    fn tom(&self, hz: f32) -> Vec<f32> {
        self.render(0.7, 0.9, |t| body(t, hz * 1.6, hz, 0.05, 0.16))
    }

    fn block(&self, hz: f32) -> Vec<f32> {
        self.render(0.16, 0.7, |t| body(t, hz * 1.1, hz, 0.005, 0.025))
    }

    fn cowbell(&self) -> Vec<f32> {
        self.render(0.5, 0.5, |t| {
            ((TAU * 562.0 * t).sin().signum() + (TAU * 845.0 * t).sin().signum()) * decay(t, 0.09)
        })
    }

    fn bass(&self, note: u8) -> Vec<f32> {
        let hz = hertz(note);
        self.render(1.1, 0.9, |t| {
            let bright = decay(t, 0.12);
            let harmonics: f32 = (1..=6)
                .map(|n| (n as f32, if n == 1 { 1.0 } else { bright }))
                .map(|(n, level)| (TAU * hz * n * t).sin() / n * level)
                .sum();
            (harmonics * 1.4).tanh() * decay(t, 0.45)
        })
    }

    fn pluck(&self, note: u8) -> Vec<f32> {
        let hz = hertz(note);
        self.render(0.9, 0.65, |t| {
            (saw(hz * t) * decay(t, 0.05) + (TAU * hz * t).sin()) * decay(t, 0.22)
        })
    }

    fn chord(&self, notes: &[u8]) -> Vec<f32> {
        self.render(1.8, 0.7, |t| {
            let sum: f32 = notes
                .iter()
                .map(|&note| {
                    let turn = TAU * hertz(note) * t;
                    let tine = (turn + (turn * 2.0).sin() * 1.2 * decay(t, 0.3)).sin();
                    tine + (turn * 1.003).sin() * 0.4
                })
                .sum();
            sum * (t / 0.004).min(1.0) * decay(t, 0.6)
        })
    }

    fn riser(&self) -> Vec<f32> {
        let mut hiss = Hiss::new(31, 0.7);
        self.render(1.6, 0.5, |t| hiss.next() * (t / 1.6).powi(2))
    }

    fn shaker(&self) -> Vec<f32> {
        let mut hiss = Hiss::new(5, 0.3);
        self.render(0.16, 0.45, |t| {
            hiss.next() * (TAU / 2.0 * (t / 0.16)).sin().powi(2)
        })
    }
}

fn decay(t: f32, length: f32) -> f32 {
    (-t / length).exp()
}

/// A drum body whose pitch falls from `from` to `to`.
fn body(t: f32, from: f32, to: f32, fall: f32, length: f32) -> f32 {
    (TAU * (to * t + (from - to) * fall * (1.0 - decay(t, fall)))).sin() * decay(t, length)
}

/// Repeatable noise without its low end, so the kit sounds the same at every launch.
struct Hiss {
    state: i32,
    amount: f32,
    input: f32,
    output: f32,
}

impl Hiss {
    fn new(seed: i32, amount: f32) -> Self {
        Self {
            state: seed,
            amount,
            input: 0.0,
            output: 0.0,
        }
    }

    fn next(&mut self) -> f32 {
        self.state = self
            .state
            .wrapping_mul(1_664_525)
            .wrapping_add(1_013_904_223);
        let input = self.state as f32 / 2_147_483_648.0;
        self.output = self.amount * (self.output + input - self.input);
        self.input = input;
        self.output
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_sound_can_be_heard() {
        let kits = kits();
        assert_eq!(
            kits.iter()
                .map(|(_, sounds)| sounds.len())
                .collect::<Vec<_>>(),
            [16, 16, 8, 4]
        );
        for sound in kits.iter().flat_map(|(_, sounds)| sounds) {
            let peak = sound.samples.iter().fold(0.0f32, |max, v| max.max(v.abs()));
            assert!(
                peak.is_finite() && peak > 0.3 && peak <= 1.0,
                "{} {peak}",
                sound.name
            );
        }
    }
}
