//! The connection to the speakers.

use crate::devices::{DeviceInfo, describe};
use crate::dsp::Frame;
use crate::synth::{Command, Synth};
use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use cpal::{
    BufferSize, Device, FromSample, SampleFormat, SizedSample, StreamConfig, SupportedBufferSize,
};
use crossbeam_queue::ArrayQueue;
use serde::Serialize;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicU64, Ordering};
use std::time::Instant;

/// What the audio thread shares with the others, without locks.
pub struct Wires {
    pub commands: ArrayQueue<Command>,
    /// Delay of the hits that were played, in milliseconds.
    pub delays: ArrayQueue<f32>,
    /// Times the computer did not deliver the sound in time.
    pub dropouts: AtomicU32,
    /// The speakers went away: they have to be opened again.
    pub lost: AtomicBool,
    /// Audio time of the next sound that can still be changed.
    now: AtomicF64,
    /// Audio time that is being heard, minus the time since `epoch`.
    heard: AtomicF64,
    epoch: Instant,
    playing: AtomicU64,
    pub capture: Capture,
    /// Loudest peak of the last moments.
    level: AtomicU32,
}

#[derive(Default)]
struct AtomicF64(AtomicU64);

impl AtomicF64 {
    fn get(&self) -> f64 {
        f64::from_bits(self.0.load(Ordering::Relaxed))
    }
    fn set(&self, value: f64) {
        self.0.store(value.to_bits(), Ordering::Relaxed);
    }
}

/// Keeps a copy of what goes to the speakers, between two moments.
pub struct Capture {
    /// Emptied many times a second by a thread that can take its time.
    pub frames: ArrayQueue<Frame>,
    from: AtomicF64,
    to: AtomicF64,
    pub rate: AtomicU32,
}

impl Default for Capture {
    fn default() -> Self {
        Self {
            frames: ArrayQueue::new(1 << 17),
            from: AtomicF64::default(),
            to: AtomicF64::default(),
            rate: AtomicU32::new(48_000),
        }
    }
}

impl Capture {
    /// Nothing is copied when both are the same.
    pub fn set(&self, from: f64, to: f64) {
        self.to.set(from);
        self.from.set(from);
        self.to.set(to);
    }

    fn push(&self, start: f64, rate: f64, frames: &[Frame]) {
        let place = |time: f64| {
            ((time - start) * rate)
                .round()
                .clamp(0.0, frames.len() as f64)
        };
        let (from, to) = (place(self.from.get()), place(self.to.get()));
        for frame in &frames[(from as usize).min(to as usize)..to as usize] {
            let _ = self.frames.push(*frame);
        }
    }
}

impl Default for Wires {
    fn default() -> Self {
        Self {
            commands: ArrayQueue::new(1024),
            delays: ArrayQueue::new(256),
            dropouts: AtomicU32::new(0),
            lost: AtomicBool::new(false),
            now: AtomicF64::default(),
            heard: AtomicF64::default(),
            epoch: Instant::now(),
            playing: AtomicU64::new(0),
            capture: Capture::default(),
            level: AtomicU32::new(0),
        }
    }
}

impl Wires {
    pub fn now(&self) -> f64 {
        self.now.get()
    }

    /// Audio time that was coming out of the speakers at a moment.
    pub fn heard_at(&self, at: Instant) -> f64 {
        const LONGEST_DELAY: f64 = 0.5;
        let now = self.now();
        let heard = self.heard.get() + at.saturating_duration_since(self.epoch).as_secs_f64();
        heard.clamp(now - LONGEST_DELAY, now)
    }

    pub fn is_playing(&self, key: u8) -> bool {
        self.playing.load(Ordering::Relaxed) >> key & 1 == 1
    }

    pub fn level(&self) -> f32 {
        f32::from_bits(self.level.load(Ordering::Relaxed))
    }
}

#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SpeakerInfo {
    pub name: String,
    pub sample_rate: u32,
    /// Frames asked for, or `None` when the system decides.
    pub buffer: Option<u32>,
}

pub struct Speakers {
    pub info: SpeakerInfo,
    _stream: cpal::Stream,
}

pub fn outputs() -> Vec<DeviceInfo> {
    cpal::default_host()
        .output_devices()
        .map_or_else(|_| Vec::new(), describe)
}

fn name(device: &Device) -> String {
    device
        .description()
        .map_or_else(|_| "?".into(), |d| d.name().to_owned())
}

impl Speakers {
    /// `output` is an id from [`outputs`], or `None` for the default of the system.
    pub fn open(
        output: Option<&str>,
        buffer: Option<u32>,
        wires: Arc<Wires>,
    ) -> Result<Self, String> {
        let host = cpal::default_host();
        let device = match output {
            Some(id) => host
                .output_devices()
                .map_err(|e| e.to_string())?
                .find(|d| d.id().is_ok_and(|found| found.to_string() == id)),
            None => host.default_output_device(),
        }
        .ok_or("output not found")?;

        let supported = device.default_output_config().map_err(|e| e.to_string())?;
        let mut config = supported.config();
        let buffer = buffer.map(|frames| match supported.buffer_size() {
            SupportedBufferSize::Range { min, max } => frames.clamp(*min, *max),
            SupportedBufferSize::Unknown => frames,
        });
        config.buffer_size = buffer.map_or(BufferSize::Default, BufferSize::Fixed);

        let open = match supported.sample_format() {
            SampleFormat::F32 => stream::<f32>,
            SampleFormat::I16 => stream::<i16>,
            SampleFormat::I32 => stream::<i32>,
            SampleFormat::U8 => stream::<u8>,
            other => return Err(format!("unsupported format {other}")),
        };
        let stream = open(&device, config, wires).map_err(|e| e.to_string())?;
        stream.play().map_err(|e| e.to_string())?;
        Ok(Self {
            info: SpeakerInfo {
                name: name(&device),
                sample_rate: config.sample_rate,
                buffer,
            },
            _stream: stream,
        })
    }
}

fn stream<T: SizedSample + FromSample<f32>>(
    device: &Device,
    config: StreamConfig,
    wires: Arc<Wires>,
) -> Result<cpal::Stream, cpal::Error> {
    let mut synth = Synth::new(config.sample_rate, wires.now());
    let channels = usize::from(config.channels);
    let rate = f64::from(config.sample_rate);
    wires
        .capture
        .rate
        .store(config.sample_rate, Ordering::Relaxed);
    let errors = wires.clone();
    let mut block = [[0.0f32; 2]; 256];
    let mut level = 0.0f32;
    device.build_output_stream(
        config,
        move |out: &mut [T], info: &cpal::OutputCallbackInfo| {
            let now = Instant::now();
            let times = info.timestamp();
            let ahead = times
                .playback
                .checked_duration_since(times.callback)
                .unwrap_or_default();
            let since_epoch = (now + ahead).saturating_duration_since(wires.epoch);
            wires.heard.set(synth.now() - since_epoch.as_secs_f64());

            while let Some(command) = wires.commands.pop() {
                if let Command::Play(_, Some(at)) = &command {
                    let delay = now.saturating_duration_since(*at) + ahead;
                    let _ = wires.delays.push(delay.as_secs_f32() * 1000.0);
                }
                synth.handle(command);
            }
            for out in out.chunks_mut(channels * block.len()) {
                let frames = &mut block[..out.len() / channels];
                let start = synth.now();
                synth.render(frames);
                wires.capture.push(start, rate, frames);
                for (out, [left, right]) in out.chunks_mut(channels).zip(frames) {
                    level = (level * 0.9998).max(left.abs()).max(right.abs());
                    match out {
                        [mono] => *mono = T::from_sample((*left + *right) * 0.5),
                        [a, b, rest @ ..] => {
                            *a = T::from_sample(*left);
                            *b = T::from_sample(*right);
                            rest.fill(T::from_sample(0.0));
                        }
                        [] => {}
                    }
                }
            }
            wires.now.set(synth.now());
            wires.playing.store(synth.playing(), Ordering::Relaxed);
            wires.level.store(level.to_bits(), Ordering::Relaxed);
        },
        move |error| match error.kind() {
            cpal::ErrorKind::Xrun => {
                errors.dropouts.fetch_add(1, Ordering::Relaxed);
            }
            cpal::ErrorKind::DeviceNotAvailable | cpal::ErrorKind::StreamInvalidated => {
                errors.lost.store(true, Ordering::Relaxed);
            }
            _ => {}
        },
        None,
    )
}
