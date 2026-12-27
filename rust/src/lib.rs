//! The part of Open BeatBox that must be fast: MIDI in, sound out.
//! The functions below are what Dart sees; `lib/adapters/native_engine.dart` is the other side.
//!
//! In all of them `engine` comes from [`obb_start`], and pointers are valid during the call.
#![allow(clippy::missing_safety_doc)]

mod bus;
mod clip;
mod controller;
mod devices;
mod dsp;
mod engine;
mod inputs;
mod kit;
mod latency;
mod microphone;
mod punch;
mod speakers;
mod synth;
mod tape;

#[cfg(target_os = "android")]
mod android;

use bus::{BusMix, EFFECT_SLOTS, Effect, Slot};
use clip::Clip;
use engine::{Engine, Listener};
use punch::Punches;
use serde::Serialize;
use std::ffi::{CStr, CString, c_char};
use std::ptr;
use std::slice;
use std::sync::PoisonError;
use std::time::Duration;
use std::time::Instant;
use synth::{Command, FilterKind, GROUPS, Mix, PadFilter, PitchBend, Play};
use tape::Tape;

/// Mirrors `PlaySettings` in Dart. See [`Play`] for what each one means.
#[repr(C)]
pub struct PlaySettings {
    when: f64,
    sample: u32,
    start: f32,
    end: f32,
    semitones: f32,
    attack: f32,
    decay: f32,
    sustain: f32,
    release: f32,
    level: f32,
    hold: f32,
    curve: f32,
    cutoff: f32,
    resonance: f32,
    filter_amount: f32,
    filter_attack: f32,
    filter_decay: f32,
    filter_sustain: f32,
    bend: f32,
    bend_time: f32,
    key: u8,
    choke: u8,
    looped: u8,
    /// 0 is none, 1 a lowpass, 2 a highpass.
    filter: u8,
}

impl PlaySettings {
    fn resolve(&self, engine: &Engine) -> Option<Play> {
        Some(Play {
            key: self.key & 63,
            sample: engine.sample(self.sample)?,
            choke: self.choke,
            looped: self.looped != 0,
            start: self.start,
            end: self.end,
            semitones: self.semitones,
            attack: self.attack,
            hold: self.hold,
            decay: self.decay,
            sustain: self.sustain,
            release: self.release,
            curve: self.curve,
            filter: PadFilter {
                kind: match self.filter {
                    1 => FilterKind::Lowpass,
                    2 => FilterKind::Highpass,
                    _ => FilterKind::Off,
                },
                cutoff: self.cutoff,
                resonance: self.resonance,
                amount: self.filter_amount,
                attack: self.filter_attack,
                decay: self.filter_decay,
                sustain: self.filter_sustain,
            },
            bend: PitchBend {
                semitones: self.bend,
                time: self.bend_time,
            },
            level: self.level,
            when: self.when,
        })
    }
}

/// `listener` hears every message of the box, and can be called from any thread.
#[unsafe(no_mangle)]
pub extern "C" fn obb_start(listener: Option<Listener>) -> *mut Engine {
    Box::into_raw(Box::new(Engine::start(listener)))
}

/// The engine cannot be used afterwards, and its listener is not called any more.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_stop(engine: *mut Engine) {
    drop(unsafe { Box::from_raw(engine) });
}

/// Loads the factory sounds with ids from 0 up, and describes them as JSON for [`obb_free`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_factory(engine: *const Engine) -> *mut c_char {
    #[derive(Serialize)]
    struct Kit {
        name: &'static str,
        sounds: Vec<String>,
    }
    let engine = unsafe { &*engine };
    let mut id = 0;
    let kits: Vec<Kit> = kit::kits()
        .into_iter()
        .map(|(name, sounds)| {
            let load = |sound: kit::Sound| {
                engine.load(
                    id,
                    sound.samples.iter().map(|x| [*x; 2]).collect(),
                    kit::RATE,
                );
                id += 1;
                sound.name
            };
            Kit {
                name,
                sounds: sounds.into_iter().map(load).collect(),
            }
        })
        .collect();
    to_json(&kits)
}

/// `samples` holds `frames` times `channels` values, one frame after the other.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_load(
    engine: *const Engine,
    id: u32,
    samples: *const f32,
    frames: u32,
    channels: u32,
    rate: u32,
) {
    let channels = channels.max(1) as usize;
    let samples = unsafe { slice::from_raw_parts(samples, frames as usize * channels) };
    let frames = samples
        .chunks(channels)
        .map(|f| [f[0], f[1.min(channels - 1)]])
        .collect();
    unsafe { &*engine }.load(id, frames, rate.max(1));
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_unload(engine: *const Engine, id: u32) {
    unsafe { &*engine }.unload(id);
}

/// Audio time, in seconds.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_now(engine: *const Engine) -> f64 {
    unsafe { &*engine }.wires().now()
}

/// Audio time that was coming out of the speakers some microseconds ago.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_heard(engine: *const Engine, ago: u32) -> f64 {
    let now = Instant::now();
    let at = now
        .checked_sub(Duration::from_micros(ago.into()))
        .unwrap_or(now);
    unsafe { &*engine }.wires().heard_at(at)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_play(engine: *const Engine, settings: *const PlaySettings) {
    let engine = unsafe { &*engine };
    if let Some(play) = unsafe { &*settings }.resolve(engine) {
        engine.send(Command::Play(play, None));
    }
}

/// What a pad of the box plays at once. Null when only the interface knows what to do.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_live(engine: *const Engine, pad: u8, settings: *const PlaySettings) {
    let engine = unsafe { &*engine };
    engine.set_live(
        pad,
        unsafe { settings.as_ref() }.and_then(|s| s.resolve(engine)),
    );
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_release(engine: *const Engine, key: u8, when: f64) {
    unsafe { &*engine }.send(Command::Release { key, when });
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_is_playing(engine: *const Engine, key: u8) -> bool {
    unsafe { &*engine }.wires().is_playing(key & 63)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_stop_all(engine: *const Engine) {
    unsafe { &*engine }.send(Command::StopAll);
}

/// Play a part of a sample once, outside the pads.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_preview(engine: *const Engine, id: u32, start: f32, end: f32) {
    let engine = unsafe { &*engine };
    if let Some(sample) = engine.sample(id) {
        engine.send(Command::Preview { sample, start, end });
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_stop_preview(engine: *const Engine) {
    unsafe { &*engine }.send(Command::StopPreview);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_click(engine: *const Engine, when: f64, accent: bool) {
    unsafe { &*engine }.send(Command::Click { when, accent });
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_stop_clicks(engine: *const Engine) {
    unsafe { &*engine }.send(Command::StopClicks);
}

const BUS_VALUES: usize = 2 + 2 * EFFECT_SLOTS;

/// `values` holds the tempo, then volume, pan and for each effect its type and amount: first for
/// the four groups, then for the master output.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_mix(engine: *const Engine, values: *const f32) {
    let values = unsafe { slice::from_raw_parts(values, 1 + BUS_VALUES * (GROUPS + 1)) };
    let bus = |index: usize| {
        let v = &values[1 + index * BUS_VALUES..];
        BusMix {
            volume: v[0],
            pan: v[1],
            slots: std::array::from_fn(|slot| Slot {
                effect: Effect::from_index(v[2 + slot * 2] as usize),
                amount: v[3 + slot * 2],
            }),
        }
    };
    let mix = Mix {
        groups: std::array::from_fn(bus),
        master: bus(GROUPS),
        bpm: values[0],
    };
    unsafe { &*engine }.set_mix(mix);
}

/// `held` has one bit for each effect.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_punch(
    engine: *const Engine,
    held: u32,
    amount: f32,
    bpm: f32,
    beat: f64,
) {
    unsafe { &*engine }.set_punches(Punches {
        held,
        amount,
        bpm,
        beat,
    });
}

/// Loudest peak being heard now, from 0 to 1.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_level(engine: *const Engine) -> f32 {
    unsafe { &*engine }.wires().level()
}

/// Treat three bytes as if the box had sent them, to try the app without one.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_receive(engine: *const Engine, status: u8, key: u8, value: u8) {
    unsafe { &*engine }.receive(&[status, key, value]);
}

/// Choose the speakers. A null `output` is the default of the system, and so is a `buffer` of 0.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_open(engine: *const Engine, output: *const c_char, buffer: u32) {
    let output = (!output.is_null()).then(|| {
        unsafe { CStr::from_ptr(output) }
            .to_string_lossy()
            .into_owned()
    });
    unsafe { &*engine }.open(output, (buffer > 0).then_some(buffer));
}

/// Everything the interface shows about the devices, as JSON for [`obb_free`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_status(engine: *const Engine) -> *mut c_char {
    to_json(&unsafe { &*engine }.status())
}

fn to_json(value: &impl Serialize) -> *mut c_char {
    serde_json::to_string(value)
        .ok()
        .and_then(|json| CString::new(json).ok())
        .map_or(ptr::null_mut(), CString::into_raw)
}

/// `text` comes from this library and is not used afterwards.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_free(text: *mut c_char) {
    if !text.is_null() {
        drop(unsafe { CString::from_raw(text) });
    }
}

/// The sound loaded with an id, for [`obb_clip_free`], or null.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_sample(engine: *const Engine, id: u32) -> *mut Clip {
    give(unsafe { &*engine }.sample(id).map(|sample| Clip {
        frames: sample.frames.clone(),
        rate: sample.rate,
    }))
}

/// Opens a microphone: `input` is an id from the status, or null for the default of the system.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_listen(engine: *const Engine, input: *const c_char) {
    let input = (!input.is_null()).then(|| {
        unsafe { CStr::from_ptr(input) }
            .to_string_lossy()
            .into_owned()
    });
    unsafe { &*engine }.listen(input);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_close_microphone(engine: *const Engine) {
    unsafe { &*engine }.close_microphone();
}

/// Asks something to the tape of the open microphone.
fn with_tape<T>(engine: *const Engine, otherwise: T, ask: impl FnOnce(&mut Tape) -> T) -> T {
    match unsafe { &*engine }.tape() {
        Some(tape) => ask(&mut tape.lock().unwrap_or_else(PoisonError::into_inner)),
        None => otherwise,
    }
}

/// End of what the microphone has heard, in seconds since it was opened. NaN when it is closed.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_tape_end(engine: *const Engine) -> f64 {
    with_tape(engine, f64::NAN, |tape| tape.end())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_tape_start(engine: *const Engine) -> f64 {
    with_tape(engine, f64::NAN, |tape| tape.start())
}

/// From this moment on nothing is forgotten. NaN goes back to the last seconds only.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_tape_keep(engine: *const Engine, from: f64) {
    with_tape(engine, (), |tape| {
        tape.keep((!from.is_nan()).then_some(from))
    });
}

/// First moment louder than `level` after `from`, or NaN.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_tape_first_above(engine: *const Engine, level: f32, from: f64) -> f64 {
    with_tape(engine, f64::NAN, |tape| {
        tape.first_above(level, from).unwrap_or(f64::NAN)
    })
}

fn give(clip: Option<Clip>) -> *mut Clip {
    clip.map_or(ptr::null_mut(), |clip| Box::into_raw(Box::new(clip)))
}

/// What the microphone heard between two moments, for [`obb_clip_free`]. Null when it is closed.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_tape_cut(engine: *const Engine, from: f64, to: f64) -> *mut Clip {
    give(with_tape(engine, None, |tape| {
        Some(Clip {
            frames: tape.cut(from, to),
            rate: tape.rate(),
        })
    }))
}

/// Starts to copy what goes to the speakers between two moments of the audio clock.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_capture(engine: *const Engine, from: f64, to: f64) {
    unsafe { &*engine }.capture(from, to);
}

/// Stops copying and gives what there is, for [`obb_clip_free`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_capture_take(engine: *const Engine) -> *mut Clip {
    give(Some(unsafe { &*engine }.take_capture()))
}

/// Reads an audio file, for [`obb_clip_free`]. Null when it is not one. Needs no engine, so it can
/// run on any thread.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_decode(file: *const u8, length: u32) -> *mut Clip {
    let file = unsafe { slice::from_raw_parts(file, length as usize) }.to_vec();
    // A strange file must not take the whole app with it.
    give(
        std::panic::catch_unwind(|| Clip::decode(file))
            .ok()
            .flatten(),
    )
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_clip_rate(clip: *const Clip) -> u32 {
    unsafe { &*clip }.rate
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_clip_frames(clip: *const Clip) -> u32 {
    unsafe { &*clip }.frames.len() as u32
}

/// Left and right, one frame after the other.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_clip_samples(clip: *const Clip) -> *const f32 {
    unsafe { &*clip }.frames.as_ptr().cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn obb_clip_free(clip: *mut Clip) {
    if !clip.is_null() {
        drop(unsafe { Box::from_raw(clip) });
    }
}
