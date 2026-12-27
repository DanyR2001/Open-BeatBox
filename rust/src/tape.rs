//! Sound as it arrives from a microphone. It remembers the last seconds, or everything since a
//! moment that somebody asked to keep, and gives back any part of it.

use crate::dsp::Frame;
use std::collections::VecDeque;

/// How far back it remembers when nobody is recording, in seconds.
const MEMORY: f64 = 26.0;

pub struct Tape {
    rate: f64,
    /// Place of the first frame that is still here, counted since the start.
    first: u64,
    frames: VecDeque<Frame>,
    keep: Option<f64>,
}

impl Tape {
    pub fn new(rate: u32) -> Self {
        let rate = f64::from(rate);
        Self {
            rate,
            first: 0,
            frames: VecDeque::with_capacity((rate * (MEMORY + 1.0)) as usize),
            keep: None,
        }
    }

    pub fn rate(&self) -> u32 {
        self.rate as u32
    }

    pub fn start(&self) -> f64 {
        self.first as f64 / self.rate
    }

    /// End of what has arrived, in seconds.
    pub fn end(&self) -> f64 {
        (self.first + self.frames.len() as u64) as f64 / self.rate
    }

    pub fn push(&mut self, frames: impl Iterator<Item = Frame>) {
        self.frames.extend(frames);
        let limit = (self.end() - MEMORY).min(self.keep.unwrap_or(f64::INFINITY));
        let old = self.index(limit).min(self.frames.len());
        self.frames.drain(..old);
        self.first += old as u64;
    }

    /// From here on nothing is forgotten, until this is called with `None`.
    pub fn keep(&mut self, from: Option<f64>) {
        self.keep = from;
    }

    /// First moment after `from` that is louder than `level`.
    pub fn first_above(&self, level: f32, from: f64) -> Option<f64> {
        let from = self.index(from);
        self.frames
            .iter()
            .skip(from)
            .position(|[l, r]| l.abs().max(r.abs()) > level)
            .map(|found| (self.first + (from + found) as u64) as f64 / self.rate)
    }

    pub fn cut(&self, from: f64, to: f64) -> Vec<Frame> {
        let end = self.index(to).min(self.frames.len());
        let start = self.index(from).min(end);
        self.frames.range(start..end).copied().collect()
    }

    fn index(&self, time: f64) -> usize {
        ((time * self.rate).round() - self.first as f64).max(0.0) as usize
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn remembers_the_last_seconds_or_what_was_asked() {
        let mut tape = Tape::new(100);
        tape.push((0..5_000).map(|i| [i as f32; 2]));
        assert_eq!((tape.start(), tape.end()), (24.0, 50.0));
        assert_eq!(tape.cut(30.0, 30.02), [[3_000.0; 2], [3_001.0; 2]]);
        assert_eq!(tape.first_above(4_000.5, 0.0), Some(40.01));
        assert_eq!(tape.first_above(9_000.0, 0.0), None);

        tape.keep(Some(45.0));
        tape.push((0..5_000).map(|_| [0.0; 2]));
        assert_eq!(tape.start(), 45.0);
        tape.keep(None);
        tape.push(std::iter::once([0.0; 2]));
        assert_eq!(tape.start(), 74.01);
    }
}
