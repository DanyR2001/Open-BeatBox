import 'dart:typed_data';

import '../domain/controller.dart';
import '../domain/effects.dart';
import '../domain/project.dart';
import '../domain/sound.dart';

/// What the application needs from the outside world. Adapters implement these.
abstract interface class AudioEngine {
  /// Audio clock, in seconds.
  double get now;

  /// Audio time that is coming out of the speakers now.
  double get heardNow;

  /// Loads the sounds that come with the app, and says what they are.
  List<FactoryKit> loadFactory();

  /// Reads an audio file of any common kind. Null when it is something else.
  Future<Sound?> decode(Uint8List file);

  void load(String id, Sound sound);
  void unload(String id);

  /// The audio of a sound that is loaded.
  Sound? audioOf(String id);

  /// Copies what goes to the speakers between two moments of the audio clock.
  void capture(double from, double to);

  /// Stops copying and gives what there is.
  Sound takeCapture();

  /// Brings volumes and effects in line with the project.
  void applyMix(Project project, Stick stick);

  /// Effects on everything that are held now. [beat] is the audio time of any beat.
  void applyPunches(
    Set<PunchEffect> held,
    double amount,
    double bpm,
    double beat,
  );

  void play(PadRef ref, Voice voice, double velocity, double when);

  /// What a pad of the box plays by itself, before the application knows. Null is nothing.
  void setLive(int pad, PadRef ref, Voice? voice, double velocity);
  void release(PadRef ref, double when);
  bool isPlaying(PadRef ref);
  void stopAll();

  /// Plays a sound once, outside the pads.
  void preview(String soundId, {double start = 0, double end = 1});
  void stopPreview();
  void click(double when, {required bool accent});
  void stopClicks();

  /// Loudest peak being heard now, from 0 to 1.
  double get level;

  /// Chooses the speakers. Null means that the system decides.
  void openSpeakers({String? output, int? buffer});
  DeviceStatus get status;

  /// Every message of the box. The event is null when it is not part of Mode 1.
  set onMessage(
    void Function(List<int> bytes, ControllerEvent? event)? listener,
  );
}

/// Where the joystick is, from 0 to 1. Up and right are 1.
typedef Stick = ({double x, double y});
const Stick stickCentre = (x: 0.5, y: 0.5);

/// Sounds that come with the app have an id that starts like this.
const factoryPrefix = 'factory/';

typedef SoundInfo = ({String id, String name, bool builtIn});
typedef FactoryKit = ({String name, List<SoundInfo> sounds});

enum DeviceKind { builtIn, headphones, usb, bluetooth, hdmi, other }

typedef AudioDevice = ({String id, String name, DeviceKind kind});
typedef Speakers = ({String name, int sampleRate, int? buffer});

/// Milliseconds from the hit to the speakers.
typedef Latency = ({int hits, double last, double median, double worst});

class DeviceStatus {
  const DeviceStatus({
    this.inputs = const [],
    this.outputs = const [],
    this.microphones = const [],
    this.speakers,
    this.latency,
    this.dropouts = 0,
    this.midiError,
    this.audioError,
  });

  /// Names of the MIDI devices we listen to.
  final List<String> inputs;
  final List<AudioDevice> outputs;

  /// Known only after one was opened.
  final List<AudioDevice> microphones;
  final Speakers? speakers;
  final Latency? latency;

  /// Times the sound did not arrive in time.
  final int dropouts;
  final String? midiError;
  final String? audioError;
}

/// Small documents, kept by collection and id.
abstract interface class DocumentStore {
  Future<List<Map<String, dynamic>>> list(String collection);
  Future<Map<String, dynamic>?> read(String collection, String id);
  Future<void> write(String collection, String id, Map<String, dynamic> value);
  Future<void> remove(String collection, String id);

  /// Files beside the documents.
  Future<Uint8List?> readBytes(String collection, String name);
  Future<void> writeBytes(String collection, String name, Uint8List bytes);
  Future<void> removeBytes(String collection, String name);
}

/// An input that remembers the last seconds. Times are in seconds since it was opened, and null
/// when it is closed.
abstract interface class Microphone {
  /// Asks for permission, where the system wants it.
  Future<bool> allow();

  /// Opens the microphone with that name, or the one the system prefers.
  Future<bool> open(String? name);
  void close();
  double? get start;
  double? get end;

  /// From this moment on nothing is forgotten. Null goes back to the last seconds only.
  void keep(double? from);

  /// First moment louder than [level].
  double? firstAbove(double level, double from);
  Sound? cut(double from, double to);
}

typedef PickedFile = ({String name, Future<Uint8List> Function() read});

/// Files that the user chooses.
abstract interface class Files {
  Future<List<PickedFile>> pickAudio();
  Future<PickedFile?> pickBackup();
  Future<void> save(String name, Uint8List bytes);
  Future<Uint8List> zip(Map<String, Uint8List> files);
  Future<Map<String, Uint8List>> unzip(Uint8List file);
}
