//! Keeps MIDI and speakers connected on a thread of its own, so a pad reaches the speakers
//! without passing through the interface.

use crate::clip::Clip;
use crate::controller::{PAD_COUNT, pressed_pad};
use crate::devices::DeviceInfo;
use crate::dsp::Frame;
use crate::inputs::Inputs;
use crate::latency::{Latency, LatencyReport};
use crate::microphone::{Microphone, SharedTape, microphones};
use crate::punch::Punches;
use crate::speakers::{SpeakerInfo, Speakers, Wires, outputs};
use crate::synth::{Command, Mix, Play, Sample};
use serde::Serialize;
use std::collections::HashMap;
use std::sync::atomic::Ordering;
use std::sync::mpsc::{Receiver, Sender, TryRecvError, channel};
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

const REFRESH: Duration = Duration::from_secs(1);
const PAUSE: Duration = Duration::from_millis(20);

enum Request {
    Open {
        output: Option<String>,
        buffer: Option<u32>,
    },
    /// Opens a microphone.
    Listen {
        input: Option<String>,
    },
    CloseMicrophone,
    Stop,
}

/// Tells the interface about a MIDI message: its three bytes, whether the engine already played
/// it, and the audio time that was being heard.
pub type Listener = extern "C" fn(u8, u8, u8, bool, f64);

/// Everything the interface shows about the devices.
#[derive(Clone, Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Status {
    inputs: Vec<String>,
    outputs: Vec<DeviceInfo>,
    speakers: Option<SpeakerInfo>,
    latency: Option<LatencyReport>,
    dropouts: u32,
    midi_error: Option<String>,
    audio_error: Option<String>,
    /// Listed only after one was opened, because looking for them can be slow.
    microphones: Vec<DeviceInfo>,
    /// The one that is open.
    microphone: Option<String>,
    microphone_error: Option<String>,
}

struct Shared {
    wires: Arc<Wires>,
    status: Mutex<Status>,
    samples: Mutex<HashMap<u32, Arc<Sample>>>,
    /// Sounds that were unloaded while they could still be playing. The audio thread must never
    /// be the last to let go of one, because giving memory back takes time.
    retired: Mutex<Vec<Arc<Sample>>>,
    /// What each pad of the box plays at once, without asking the interface.
    live: Mutex<[Option<Play>; PAD_COUNT as usize]>,
    mix: Mutex<(Mix, Punches)>,
    listener: Option<Listener>,
    tape: Mutex<Option<SharedTape>>,
    captured: Mutex<Vec<Frame>>,
}

fn lock<T>(mutex: &Mutex<T>) -> MutexGuard<'_, T> {
    mutex.lock().unwrap_or_else(PoisonError::into_inner)
}

impl Shared {
    fn new(listener: Option<Listener>) -> Self {
        Self {
            wires: Arc::default(),
            status: Mutex::default(),
            samples: Mutex::default(),
            retired: Mutex::default(),
            live: Mutex::default(),
            mix: Mutex::default(),
            listener,
            tape: Mutex::default(),
            captured: Mutex::default(),
        }
    }

    /// Moves what the audio thread has copied to where there is room for all of it.
    fn collect(&self) -> MutexGuard<'_, Vec<Frame>> {
        let mut captured = lock(&self.captured);
        while let Some(frame) = self.wires.capture.frames.pop() {
            captured.push(frame);
        }
        captured
    }

    /// Called by the MIDI driver. The sound goes first, the interface after.
    fn receive(&self, bytes: &[u8]) {
        let at = Instant::now();
        let mut played = false;
        if let Some(pad) = pressed_pad(bytes) {
            let live = lock(&self.live)[usize::from(pad)].clone();
            if let Some(play) = live {
                played = self
                    .wires
                    .commands
                    .push(Command::Play(play, Some(at)))
                    .is_ok();
            }
        }
        if let (&[status, key, value], Some(listener)) = (bytes, self.listener) {
            listener(status, key, value, played, self.wires.heard_at(at));
        }
    }
}

pub struct Engine {
    shared: Arc<Shared>,
    requests: Sender<Request>,
    thread: Option<JoinHandle<()>>,
}

impl Engine {
    pub fn start(listener: Option<Listener>) -> Self {
        let shared = Arc::new(Shared::new(listener));
        let (requests, inbox) = channel();
        let worker = shared.clone();
        let thread = std::thread::spawn(move || run(&worker, &inbox));
        Self {
            shared,
            requests,
            thread: Some(thread),
        }
    }

    pub fn status(&self) -> Status {
        lock(&self.shared.status).clone()
    }

    pub fn wires(&self) -> &Wires {
        &self.shared.wires
    }

    pub fn send(&self, command: Command) {
        // It only fails when there are no speakers, and then nobody would hear it.
        let _ = self.shared.wires.commands.push(command);
    }

    /// Treat bytes as if the box had sent them.
    pub fn receive(&self, bytes: &[u8]) {
        self.shared.receive(bytes);
    }

    pub fn open(&self, output: Option<String>, buffer: Option<u32>) {
        let _ = self.requests.send(Request::Open { output, buffer });
    }

    pub fn listen(&self, input: Option<String>) {
        lock(&self.shared.status).microphone_error = None;
        let _ = self.requests.send(Request::Listen { input });
    }

    pub fn close_microphone(&self) {
        let _ = self.requests.send(Request::CloseMicrophone);
    }

    pub fn tape(&self) -> Option<SharedTape> {
        lock(&self.shared.tape).clone()
    }

    /// Starts to copy what goes to the speakers between two moments.
    pub fn capture(&self, from: f64, to: f64) {
        self.wires().capture.set(0.0, 0.0);
        self.shared.collect().clear();
        self.wires().capture.set(from, to);
    }

    /// Stops copying and gives what there is.
    pub fn take_capture(&self) -> Clip {
        self.wires().capture.set(0.0, 0.0);
        let frames = std::mem::take(&mut *self.shared.collect());
        let rate = self.wires().capture.rate.load(Ordering::Relaxed);
        Clip { frames, rate }
    }

    pub fn load(&self, id: u32, frames: Vec<Frame>, rate: u32) {
        let old = lock(&self.shared.samples).insert(id, Arc::new(Sample { frames, rate }));
        self.retire(old);
    }

    pub fn unload(&self, id: u32) {
        let old = lock(&self.shared.samples).remove(&id);
        self.retire(old);
    }

    fn retire(&self, sample: Option<Arc<Sample>>) {
        let mut retired = lock(&self.shared.retired);
        retired.retain(|sample| Arc::strong_count(sample) > 1);
        retired.extend(sample);
    }

    pub fn sample(&self, id: u32) -> Option<Arc<Sample>> {
        lock(&self.shared.samples).get(&id).cloned()
    }

    pub fn set_live(&self, pad: u8, play: Option<Play>) {
        if let Some(slot) = lock(&self.shared.live).get_mut(usize::from(pad)) {
            *slot = play;
        }
    }

    pub fn set_mix(&self, mix: Mix) {
        lock(&self.shared.mix).0 = mix;
        self.send(Command::Mix(mix));
    }

    pub fn set_punches(&self, punches: Punches) {
        lock(&self.shared.mix).1 = punches;
        self.send(Command::Punches(punches));
    }
}

impl Drop for Engine {
    fn drop(&mut self) {
        let _ = self.requests.send(Request::Stop);
        if let Some(thread) = self.thread.take() {
            let _ = thread.join();
        }
    }
}

fn run(shared: &Arc<Shared>, inbox: &Receiver<Request>) {
    let listener = shared.clone();
    let mut inputs = Inputs::new(move |bytes| listener.receive(bytes));
    let mut wanted = (None, Some(64));
    let mut speakers = open(shared, &wanted);
    let mut latency = Latency::default();
    let mut refreshed: Option<Instant> = None;
    let mut microphone: Option<Microphone> = None;

    loop {
        match inbox.try_recv() {
            Ok(Request::Open { output, buffer }) => {
                wanted = (output, buffer);
                // The old stream must be closed first: some systems lend a device only once.
                drop(speakers.take());
                latency = Latency::default();
                shared.wires.dropouts.store(0, Ordering::Relaxed);
                speakers = open(shared, &wanted);
            }
            Ok(Request::Listen { input }) => {
                drop(microphone.take());
                let found = microphones();
                let result = Microphone::open(input.as_deref());
                let mut status = lock(&shared.status);
                status.microphones = found;
                status.microphone_error = result.as_ref().err().cloned();
                microphone = result.ok();
                status.microphone = microphone.as_ref().map(|m| m.name.clone());
                *lock(&shared.tape) = microphone.as_ref().map(|m| m.tape.clone());
            }
            Ok(Request::CloseMicrophone) => {
                drop(microphone.take());
                *lock(&shared.tape) = None;
                lock(&shared.status).microphone = None;
            }
            Ok(Request::Stop) | Err(TryRecvError::Disconnected) => return,
            Err(TryRecvError::Empty) => {}
        }

        if refreshed.is_none_or(|at| at.elapsed() >= REFRESH) {
            refreshed = Some(Instant::now());
            let error = inputs.refresh().err();
            let found = outputs();
            {
                let mut status = lock(&shared.status);
                status.inputs = inputs.names();
                status.outputs = found;
                status.midi_error = error;
            }
            if shared.wires.lost.swap(false, Ordering::Relaxed) || speakers.is_none() {
                drop(speakers.take());
                speakers = open(shared, &wanted);
            }
        }

        drop(shared.collect());
        while let Some(delay) = shared.wires.delays.pop() {
            latency.add(delay);
        }
        {
            let mut status = lock(&shared.status);
            status.latency = latency.report();
            status.dropouts = shared.wires.dropouts.load(Ordering::Relaxed);
        }
        pause();
    }
}

fn open(shared: &Shared, (output, buffer): &(Option<String>, Option<u32>)) -> Option<Speakers> {
    // What was played while there were no speakers should not all sound together now.
    while shared.wires.commands.pop().is_some() {}
    let (mix, punches) = *lock(&shared.mix);
    let _ = shared.wires.commands.push(Command::Mix(mix));
    let _ = shared.wires.commands.push(Command::Punches(punches));
    let result = Speakers::open(output.as_deref(), *buffer, shared.wires.clone());
    let mut status = lock(&shared.status);
    status.audio_error = result.as_ref().err().cloned();
    let speakers = result.ok();
    status.speakers = speakers.as_ref().map(|s| s.info.clone());
    speakers
}

/// Core MIDI tells which devices come and go only to a thread that runs its run loop.
#[cfg(target_vendor = "apple")]
fn pause() {
    use core_foundation::runloop::{CFRunLoop, CFRunLoopRunResult, kCFRunLoopDefaultMode};
    // SAFETY: reading a constant of the system.
    let mode = unsafe { kCFRunLoopDefaultMode };
    if CFRunLoop::run_in_mode(mode, PAUSE, false) == CFRunLoopRunResult::Finished {
        std::thread::sleep(PAUSE);
    }
}

#[cfg(not(target_vendor = "apple"))]
fn pause() {
    std::thread::sleep(PAUSE);
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::AtomicU32;

    static TOLD: AtomicU32 = AtomicU32::new(0);

    extern "C" fn tell(_: u8, key: u8, _: u8, played: bool, _: f64) {
        TOLD.store(u32::from(key) * 10 + u32::from(played), Ordering::Relaxed);
    }

    #[test]
    fn a_live_pad_plays_without_the_interface() {
        let shared = Shared::new(Some(tell));
        shared.receive(&[0x90, 55, 127]);
        assert!(shared.wires.commands.is_empty());
        assert_eq!(TOLD.load(Ordering::Relaxed), 550);

        let sample = Arc::new(Sample {
            frames: vec![[0.0; 2]; 10],
            rate: 48_000,
        });
        lock(&shared.live)[3] = Some(Play {
            key: 3,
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
            filter: Default::default(),
            bend: Default::default(),
            level: 1.0,
            when: 0.0,
        });
        shared.receive(&[0x90, 55, 127]);
        assert!(
            matches!(shared.wires.commands.pop(), Some(Command::Play(play, Some(_))) if play.key == 3)
        );
        assert_eq!(TOLD.load(Ordering::Relaxed), 551);
    }
}
