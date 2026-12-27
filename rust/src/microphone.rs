//! The connection to a microphone or any other audio input.

use crate::devices::{DeviceInfo, kind_of};
use crate::tape::Tape;
use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use cpal::{Device, FromSample, SampleFormat, SizedSample, StreamConfig};
use std::sync::{Arc, Mutex, PoisonError};

pub type SharedTape = Arc<Mutex<Tape>>;

pub struct Microphone {
    pub name: String,
    pub tape: SharedTape,
    _stream: cpal::Stream,
}

pub fn microphones() -> Vec<DeviceInfo> {
    let Ok(devices) = cpal::default_host().input_devices() else {
        return Vec::new();
    };
    crate::devices::describe(devices)
}

impl Microphone {
    /// `input` is an id from [`microphones`], or `None` for the default of the system.
    pub fn open(input: Option<&str>) -> Result<Self, String> {
        let host = cpal::default_host();
        let chosen = input.and_then(|id| {
            host.input_devices()
                .ok()?
                .find(|d| d.id().is_ok_and(|found| found.to_string() == id))
        });
        let device = chosen
            .or_else(|| host.default_input_device())
            .ok_or("input not found")?;
        let supported = device.default_input_config().map_err(|e| e.to_string())?;
        let config = supported.config();
        let tape = Arc::new(Mutex::new(Tape::new(config.sample_rate)));
        let open = match supported.sample_format() {
            SampleFormat::F32 => stream::<f32>,
            SampleFormat::I16 => stream::<i16>,
            SampleFormat::I32 => stream::<i32>,
            SampleFormat::U8 => stream::<u8>,
            other => return Err(format!("unsupported format {other}")),
        };
        let stream = open(&device, config, tape.clone()).map_err(|e| e.to_string())?;
        stream.play().map_err(|e| e.to_string())?;
        let (name, _) = kind_of(&device).ok_or("input not found")?;
        Ok(Self {
            name,
            tape,
            _stream: stream,
        })
    }
}

fn stream<T: SizedSample>(
    device: &Device,
    config: StreamConfig,
    tape: SharedTape,
) -> Result<cpal::Stream, cpal::Error>
where
    f32: FromSample<T>,
{
    let channels = usize::from(config.channels.max(1));
    device.build_input_stream(
        config,
        move |data: &[T], _: &cpal::InputCallbackInfo| {
            // A mono microphone goes to both sides.
            let frames = data.chunks_exact(channels).map(|frame| {
                [frame[0], frame[1.min(channels - 1)]].map(<f32 as FromSample<T>>::from_sample_)
            });
            tape.lock()
                .unwrap_or_else(PoisonError::into_inner)
                .push(frames);
        },
        |_| {},
        None,
    )
}
