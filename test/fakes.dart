import 'dart:typed_data';

import 'package:open_beatbox/application/ports.dart';
import 'package:open_beatbox/application/studio.dart';
import 'package:open_beatbox/domain/controller.dart';
import 'package:open_beatbox/domain/effects.dart';
import 'package:open_beatbox/domain/project.dart';
import 'package:open_beatbox/domain/sound.dart';

typedef Played = ({PadRef ref, double velocity, double when});

/// Remembers what it was asked to play. The clock moves only when a test moves it.
class FakeEngine implements AudioEngine {
  @override
  double now = 0;
  final played = <Played>[];
  final clicks = <double>[];
  final live = <int, Voice?>{};
  final previewed = <String>[];
  final loaded = <String, Sound>{};
  (double, double)? captured;
  void Function(List<int> bytes, ControllerEvent? event)? listener;

  @override
  DeviceStatus status = const DeviceStatus();

  @override
  double get heardNow => now;
  @override
  double get level => 0;

  @override
  List<FactoryKit> loadFactory() => [
    for (final kit in ['Drums', 'Bass', 'Chords', 'FX'])
      (
        name: kit,
        sounds: [
          for (var i = 0; i < 16; i++)
            (id: '$factoryPrefix$kit-$i', name: '$kit $i', builtIn: true),
        ],
      ),
  ];

  @override
  void play(PadRef ref, Voice voice, double velocity, double when) =>
      played.add((ref: ref, velocity: velocity, when: when));
  @override
  void setLive(int pad, PadRef ref, Voice? voice, double velocity) =>
      live[pad] = voice;
  @override
  void click(double when, {required bool accent}) => clicks.add(when);
  @override
  bool isPlaying(PadRef ref) => false;
  @override
  set onMessage(
    void Function(List<int> bytes, ControllerEvent? event)? listener,
  ) => this.listener = listener;

  @override
  void applyMix(Project project, Stick stick) {}
  @override
  void applyPunches(
    Set<PunchEffect> held,
    double amount,
    double bpm,
    double beat,
  ) {}
  @override
  void release(PadRef ref, double when) {}
  @override
  void stopAll() {}
  @override
  void preview(String soundId, {double start = 0, double end = 1}) =>
      previewed.add(soundId);
  @override
  void stopPreview() {}
  @override
  Future<Sound?> decode(Uint8List file) async =>
      file.isEmpty ? null : silence(1);
  @override
  void load(String id, Sound sound) => loaded[id] = sound;
  @override
  void unload(String id) => loaded.remove(id);
  @override
  Sound? audioOf(String id) => loaded[id];
  @override
  void capture(double from, double to) => captured = (from, to);
  @override
  Sound takeCapture() => silence(1);
  @override
  void stopClicks() {}
  @override
  void openSpeakers({String? output, int? buffer}) {}
}

/// [seconds] of sound, at a thousand frames each.
Sound silence(double seconds) =>
    Sound(rate: 1000, samples: Float32List((seconds * 1000).round() * 2));

class FakeMicrophone implements Microphone {
  bool allowed = true;
  @override
  double? end;

  @override
  Future<bool> allow() async => allowed;
  @override
  Future<bool> open(String? name) async {
    end = 0;
    return true;
  }

  @override
  void close() => end = null;
  @override
  double? get start => 0;
  @override
  void keep(double? from) {}
  @override
  double? firstAbove(double level, double from) => from;
  @override
  Sound? cut(double from, double to) => silence(to - from);
}

/// Keeps the last file that was saved, and gives it back.
class FakeFiles implements Files {
  Map<String, Uint8List> saved = {};

  @override
  Future<List<PickedFile>> pickAudio() async => const [];
  @override
  Future<PickedFile?> pickBackup() async =>
      (name: 'backup.zip', read: () async => Uint8List(0));
  @override
  Future<void> save(String name, Uint8List bytes) async {}
  @override
  Future<Uint8List> zip(Map<String, Uint8List> files) async {
    saved = files;
    return Uint8List(0);
  }

  @override
  Future<Map<String, Uint8List>> unzip(Uint8List file) async => saved;
}

class MemoryStore implements DocumentStore {
  final _files = <String, Uint8List>{};

  @override
  Future<Uint8List?> readBytes(String collection, String name) async =>
      _files['$collection/$name'];
  @override
  Future<void> writeBytes(
    String collection,
    String name,
    Uint8List bytes,
  ) async => _files['$collection/$name'] = bytes;
  @override
  Future<void> removeBytes(String collection, String name) async =>
      _files.remove('$collection/$name');

  final _documents = <String, Map<String, Map<String, dynamic>>>{};

  Map<String, Map<String, dynamic>> _of(String collection) =>
      _documents.putIfAbsent(collection, () => {});

  @override
  Future<List<Map<String, dynamic>>> list(String collection) async =>
      _of(collection).values.toList();
  @override
  Future<Map<String, dynamic>?> read(String collection, String id) async =>
      _of(collection)[id];
  @override
  Future<void> write(
    String collection,
    String id,
    Map<String, dynamic> value,
  ) async => _of(collection)[id] = value;
  @override
  Future<void> remove(String collection, String id) async =>
      _of(collection).remove(id);
}

var _ids = 0;

Studio createStudio(
  FakeEngine engine, {
  MemoryStore? store,
  FakeMicrophone? microphone,
  FakeFiles? files,
}) {
  return Studio(
    engine: engine,
    store: store ?? MemoryStore(),
    microphone: microphone ?? FakeMicrophone(),
    files: files ?? FakeFiles(),
    recordingName: (number) => 'Recording $number',
    createId: () => 'id-${_ids++}',
  );
}
