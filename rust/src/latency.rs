//! How long a hit takes to reach the speakers, as far as the computer can tell.
//! The travel along the USB cable and inside the sound card is not included.

use serde::Serialize;
use std::collections::VecDeque;

const REMEMBERED: usize = 200;

#[derive(Default)]
pub struct Latency {
    recent: VecDeque<f32>,
    hits: u64,
}

/// Milliseconds.
#[derive(Debug, Clone, Default, PartialEq, Serialize)]
pub struct LatencyReport {
    pub hits: u64,
    pub last: f32,
    pub median: f32,
    pub worst: f32,
}

impl Latency {
    pub fn add(&mut self, milliseconds: f32) {
        if self.recent.len() == REMEMBERED {
            self.recent.pop_front();
        }
        self.recent.push_back(milliseconds);
        self.hits += 1;
    }

    pub fn report(&self) -> Option<LatencyReport> {
        let last = *self.recent.back()?;
        let mut sorted: Vec<f32> = self.recent.iter().copied().collect();
        sorted.sort_by(f32::total_cmp);
        Some(LatencyReport {
            hits: self.hits,
            last,
            median: sorted[sorted.len() / 2],
            worst: sorted[sorted.len() - 1],
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reports_the_recent_hits() {
        let mut latency = Latency::default();
        assert_eq!(latency.report(), None);
        (0..REMEMBERED).for_each(|_| latency.add(50.0));
        (0..REMEMBERED - 2).for_each(|_| latency.add(5.0));
        latency.add(9.0);
        latency.add(7.0);
        let expected = LatencyReport {
            hits: 400,
            last: 7.0,
            median: 5.0,
            worst: 9.0,
        };
        assert_eq!(latency.report(), Some(expected));
    }
}
