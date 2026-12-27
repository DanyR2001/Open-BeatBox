//! Small building blocks for effects. Nothing here allocates once it is made.

use std::f32::consts::{PI, SQRT_2};

pub type Frame = [f32; 2];

pub fn log_scale(from: f32, to: f32, position: f32) -> f32 {
    from * (to / from).powf(position)
}

/// A value that moves to its target without clicks.
#[derive(Clone, Copy)]
pub struct Glide {
    pub value: f32,
    pub target: f32,
}

impl Glide {
    pub fn new(value: f32) -> Self {
        Self {
            value,
            target: value,
        }
    }

    /// `speed` is from [`speed`].
    pub fn next(&mut self, speed: f32) -> f32 {
        self.value += (self.target - self.value) * speed;
        self.value
    }
}

/// How far a [`Glide`] goes in one frame to cover two thirds of the way in `seconds`.
pub fn speed(seconds: f32, rate: f32) -> f32 {
    1.0 - (-1.0 / (seconds * rate)).exp()
}

#[derive(Clone, Copy)]
pub enum Shape {
    Lowpass { q: f32 },
    Highpass { q: f32 },
    LowShelf { gain: f32 },
    HighShelf { gain: f32 },
}

/// Butterworth.
pub const FLAT: f32 = 1.0 / SQRT_2;

/// A second order filter, from the Audio EQ Cookbook.
#[derive(Clone, Copy, Default)]
pub struct Biquad {
    b: [f32; 3],
    a: [f32; 2],
    state: [Frame; 2],
}

impl Biquad {
    pub fn tune(&mut self, shape: Shape, hertz: f32, rate: f32) {
        let w = 2.0 * PI * (hertz / rate).min(0.49);
        let (sin, cos) = w.sin_cos();
        let (b, a) = match shape {
            Shape::Lowpass { q } => {
                let alpha = sin / (2.0 * q);
                let side = (1.0 - cos) / 2.0;
                (
                    [side, 1.0 - cos, side],
                    [1.0 + alpha, -2.0 * cos, 1.0 - alpha],
                )
            }
            Shape::Highpass { q } => {
                let alpha = sin / (2.0 * q);
                let side = (1.0 + cos) / 2.0;
                (
                    [side, -1.0 - cos, side],
                    [1.0 + alpha, -2.0 * cos, 1.0 - alpha],
                )
            }
            Shape::LowShelf { gain } | Shape::HighShelf { gain } => {
                let level = 10f32.powf(gain / 40.0);
                // The two shelves mirror each other.
                let c = if matches!(shape, Shape::LowShelf { .. }) {
                    cos
                } else {
                    -cos
                };
                let sign = if matches!(shape, Shape::LowShelf { .. }) {
                    1.0
                } else {
                    -1.0
                };
                let bend = sin * SQRT_2 * level.sqrt();
                let (up, down) = (level + 1.0, level - 1.0);
                (
                    [
                        level * (up - down * c + bend),
                        sign * 2.0 * level * (down - up * c),
                        level * (up - down * c - bend),
                    ],
                    [
                        up + down * c + bend,
                        sign * -2.0 * (down + up * c),
                        up + down * c - bend,
                    ],
                )
            }
        };
        self.b = b.map(|value| value / a[0]);
        self.a = [a[1] / a[0], a[2] / a[0]];
    }

    pub fn next(&mut self, input: Frame) -> Frame {
        let mut out = [0.0; 2];
        for side in 0..2 {
            let x = input[side];
            let y = self.b[0] * x + self.state[0][side];
            self.state[0][side] = self.b[1] * x - self.a[0] * y + self.state[1][side];
            self.state[1][side] = self.b[2] * x - self.a[1] * y;
            out[side] = y;
        }
        out
    }

    pub fn clear(&mut self) {
        self.state = Default::default();
    }
}

/// The last moments of a sound.
pub struct Line {
    frames: Vec<Frame>,
    at: usize,
}

impl Line {
    pub fn new(seconds: f32, rate: f32) -> Self {
        Self {
            frames: vec![[0.0; 2]; (seconds * rate) as usize + 4],
            at: 0,
        }
    }

    pub fn write(&mut self, frame: Frame) {
        self.frames[self.at] = frame;
        self.at = (self.at + 1) % self.frames.len();
    }

    /// What was written `delay` writes ago. 1 is the last one.
    pub fn read(&self, delay: usize) -> Frame {
        let delay = delay.clamp(1, self.frames.len());
        self.frames[(self.at + self.frames.len() - delay) % self.frames.len()]
    }

    pub fn read_between(&self, delay: f32) -> Frame {
        let delay = delay.clamp(1.0, (self.frames.len() - 1) as f32);
        let part = delay.fract();
        let (a, b) = (self.read(delay as usize), self.read(delay as usize + 1));
        [a[0] + (b[0] - a[0]) * part, a[1] + (b[1] - a[1]) * part]
    }

    pub fn clear(&mut self) {
        self.frames.fill([0.0; 2]);
    }
}

/// Holds back what is loud.
pub struct Compressor {
    /// Decibels taken away now.
    reduction: f32,
    attack: f32,
    release: f32,
}

impl Compressor {
    pub fn new(attack: f32, release: f32, rate: f32) -> Self {
        Self {
            reduction: 0.0,
            attack: speed(attack, rate),
            release: speed(release, rate),
        }
    }

    pub fn next(&mut self, input: Frame, threshold: f32, ratio: f32) -> Frame {
        let peak = input[0].abs().max(input[1].abs()).max(1e-6);
        let over = (20.0 * peak.log10() - threshold).max(0.0);
        let wanted = over * (1.0 - 1.0 / ratio);
        let speed = if wanted > self.reduction {
            self.attack
        } else {
            self.release
        };
        self.reduction += (wanted - self.reduction) * speed;
        let gain = 10f32.powf(-self.reduction / 20.0);
        [input[0] * gain, input[1] * gain]
    }

    pub fn clear(&mut self) {
        self.reduction = 0.0;
    }
}

/// A room, after Jezar's Freeverb: eight echoes side by side, then four that blur them.
pub struct Reverb {
    combs: [[Comb; 8]; 2],
    blurs: [[Blur; 4]; 2],
}

struct Comb {
    line: Vec<f32>,
    at: usize,
    dull: f32,
}

struct Blur {
    line: Vec<f32>,
    at: usize,
}

impl Reverb {
    pub fn new(rate: f32) -> Self {
        const COMBS: [f32; 8] = [
            1116.0, 1188.0, 1277.0, 1356.0, 1422.0, 1491.0, 1557.0, 1617.0,
        ];
        const BLURS: [f32; 4] = [556.0, 441.0, 341.0, 225.0];
        const SPREAD: f32 = 23.0;
        let line = |length: f32, side: usize| {
            vec![0.0; ((length + SPREAD * side as f32) * rate / 44_100.0) as usize]
        };
        Self {
            combs: [0, 1].map(|side| {
                COMBS.map(|l| Comb {
                    line: line(l, side),
                    at: 0,
                    dull: 0.0,
                })
            }),
            blurs: [0, 1].map(|side| {
                BLURS.map(|l| Blur {
                    line: line(l, side),
                    at: 0,
                })
            }),
        }
    }

    pub fn next(&mut self, input: Frame) -> Frame {
        const FEEDBACK: f32 = 0.88;
        const DAMPING: f32 = 0.25;
        let mono = (input[0] + input[1]) * 0.045;
        [0, 1].map(|side| {
            let mut sum = 0.0;
            for comb in &mut self.combs[side] {
                let out = comb.line[comb.at];
                comb.dull = out + (comb.dull - out) * DAMPING;
                comb.line[comb.at] = mono + comb.dull * FEEDBACK;
                comb.at = (comb.at + 1) % comb.line.len();
                sum += out;
            }
            for blur in &mut self.blurs[side] {
                let old = blur.line[blur.at];
                blur.line[blur.at] = sum + old * 0.5;
                blur.at = (blur.at + 1) % blur.line.len();
                sum = old - sum;
            }
            sum
        })
    }

    pub fn clear(&mut self) {
        self.combs.iter_mut().flatten().for_each(|comb| {
            comb.line.fill(0.0);
            comb.dull = 0.0;
        });
        self.blurs
            .iter_mut()
            .flatten()
            .for_each(|blur| blur.line.fill(0.0));
    }
}
