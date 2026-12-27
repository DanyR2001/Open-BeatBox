import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

import '../application/ports.dart';
import '../domain/controller.dart';
import '../domain/effects.dart';
import '../domain/project.dart';
import '../domain/sound.dart';

final class _Handle extends Opaque {}

final class _Clip extends Opaque {}

typedef _Engine = Pointer<_Handle>;
typedef _Listener = Void Function(Uint8, Uint8, Uint8, Bool, Double);

/// Mirrors `PlaySettings` in `rust/src/lib.rs`.
final class _PlaySettings extends Struct {
  @Double()
  external double when;
  @Uint32()
  external int sample;
  @Float()
  external double start;
  @Float()
  external double end;
  @Float()
  external double semitones;
  @Float()
  external double attack;
  @Float()
  external double decay;
  @Float()
  external double sustain;
  @Float()
  external double release;
  @Float()
  external double level;
  @Float()
  external double hold;
  @Float()
  external double curve;
  @Float()
  external double cutoff;
  @Float()
  external double resonance;
  @Float()
  external double filterAmount;
  @Float()
  external double filterAttack;
  @Float()
  external double filterDecay;
  @Float()
  external double filterSustain;
  @Float()
  external double bend;
  @Float()
  external double bendTime;
  @Uint8()
  external int key;
  @Uint8()
  external int choke;
  @Uint8()
  external int looped;
  @Uint8()
  external int filter;
}

@Native<_Engine Function(Pointer<NativeFunction<_Listener>>)>(
  symbol: 'obb_start',
)
external _Engine _start(Pointer<NativeFunction<_Listener>> listener);

@Native<Void Function(_Engine)>(symbol: 'obb_stop')
external void _stop(_Engine engine);

@Native<Pointer<Utf8> Function(_Engine)>(symbol: 'obb_factory')
external Pointer<Utf8> _factory(_Engine engine);

@Native<Double Function(_Engine)>(symbol: 'obb_now', isLeaf: true)
external double _now(_Engine engine);

@Native<Double Function(_Engine, Uint32)>(symbol: 'obb_heard', isLeaf: true)
external double _heard(_Engine engine, int agoMicroseconds);

@Native<Void Function(_Engine, Pointer<_PlaySettings>)>(symbol: 'obb_play')
external void _play(_Engine engine, Pointer<_PlaySettings> settings);

@Native<Void Function(_Engine, Uint8, Pointer<_PlaySettings>)>(
  symbol: 'obb_live',
)
external void _live(_Engine engine, int pad, Pointer<_PlaySettings> settings);

@Native<Void Function(_Engine, Uint8, Double)>(symbol: 'obb_release')
external void _release(_Engine engine, int key, double when);

@Native<Bool Function(_Engine, Uint8)>(symbol: 'obb_is_playing', isLeaf: true)
external bool _isPlaying(_Engine engine, int key);

@Native<Void Function(_Engine)>(symbol: 'obb_stop_all')
external void _stopAll(_Engine engine);

@Native<Void Function(_Engine, Uint32, Float, Float)>(symbol: 'obb_preview')
external void _preview(_Engine engine, int id, double start, double end);

@Native<Void Function(_Engine, Double, Bool)>(symbol: 'obb_click')
external void _click(_Engine engine, double when, bool accent);

@Native<Void Function(_Engine)>(symbol: 'obb_stop_clicks')
external void _stopClicks(_Engine engine);

@Native<Void Function(_Engine, Pointer<Float>)>(symbol: 'obb_mix')
external void _mix(_Engine engine, Pointer<Float> values);

@Native<Void Function(_Engine, Uint32, Float, Float, Double)>(
  symbol: 'obb_punch',
)
external void _punch(
  _Engine engine,
  int held,
  double amount,
  double bpm,
  double beat,
);

@Native<Float Function(_Engine)>(symbol: 'obb_level', isLeaf: true)
external double _level(_Engine engine);

@Native<Void Function(_Engine, Uint8, Uint8, Uint8)>(symbol: 'obb_receive')
external void _send(_Engine engine, int status, int key, int value);

@Native<Void Function(_Engine, Pointer<Utf8>, Uint32)>(symbol: 'obb_open')
external void _open(_Engine engine, Pointer<Utf8> output, int buffer);

@Native<Pointer<Utf8> Function(_Engine)>(symbol: 'obb_status')
external Pointer<Utf8> _status(_Engine engine);

@Native<Void Function(Pointer<Utf8>)>(symbol: 'obb_free')
external void _free(Pointer<Utf8> text);

@Native<Void Function(_Engine)>(symbol: 'obb_stop_preview')
external void _stopPreview(_Engine engine);

@Native<Void Function(_Engine, Uint32)>(symbol: 'obb_unload')
external void _unload(_Engine engine, int id);

@Native<Pointer<_Clip> Function(_Engine, Uint32)>(symbol: 'obb_sample')
external Pointer<_Clip> _sample(_Engine engine, int id);

@Native<Void Function(_Engine, Double, Double)>(symbol: 'obb_capture')
external void _capture(_Engine engine, double from, double to);

@Native<Pointer<_Clip> Function(_Engine)>(symbol: 'obb_capture_take')
external Pointer<_Clip> _captureTake(_Engine engine);

@Native<Void Function(_Engine, Pointer<Utf8>)>(symbol: 'obb_listen')
external void _listen(_Engine engine, Pointer<Utf8> input);

@Native<Void Function(_Engine)>(symbol: 'obb_close_microphone')
external void _closeMicrophone(_Engine engine);

@Native<Double Function(_Engine)>(symbol: 'obb_tape_start')
external double _tapeStart(_Engine engine);

@Native<Double Function(_Engine)>(symbol: 'obb_tape_end')
external double _tapeEnd(_Engine engine);

@Native<Void Function(_Engine, Double)>(symbol: 'obb_tape_keep')
external void _tapeKeep(_Engine engine, double from);

@Native<Double Function(_Engine, Float, Double)>(symbol: 'obb_tape_first_above')
external double _tapeFirstAbove(_Engine engine, double level, double from);

@Native<Pointer<_Clip> Function(_Engine, Double, Double)>(
  symbol: 'obb_tape_cut',
)
external Pointer<_Clip> _tapeCut(_Engine engine, double from, double to);

@Native<Void Function(_Engine, Uint32, Pointer<Float>, Uint32, Uint32, Uint32)>(
  symbol: 'obb_load',
)
external void _load(
  _Engine engine,
  int id,
  Pointer<Float> samples,
  int frames,
  int channels,
  int rate,
);

@Native<Pointer<_Clip> Function(Pointer<Uint8>, Uint32)>(symbol: 'obb_decode')
external Pointer<_Clip> _decode(Pointer<Uint8> file, int length);

@Native<Uint32 Function(Pointer<_Clip>)>(symbol: 'obb_clip_rate')
external int _clipRate(Pointer<_Clip> clip);

@Native<Uint32 Function(Pointer<_Clip>)>(symbol: 'obb_clip_frames')
external int _clipFrames(Pointer<_Clip> clip);

@Native<Pointer<Float> Function(Pointer<_Clip>)>(symbol: 'obb_clip_samples')
external Pointer<Float> _clipSamples(Pointer<_Clip> clip);

@Native<Void Function(Pointer<_Clip>)>(symbol: 'obb_clip_free')
external void _clipFree(Pointer<_Clip> clip);

/// Copies a clip to Dart and gives its memory back.
Sound? _takeClip(Pointer<_Clip> clip) {
  if (clip == nullptr) return null;
  try {
    final frames = _clipFrames(clip);
    return Sound(
      rate: _clipRate(clip),
      samples: frames == 0
          ? Float32List(0)
          : Float32List.fromList(_clipSamples(clip).asTypedList(frames * 2)),
    );
  } finally {
    _clipFree(clip);
  }
}

Sound? _decodeFile(Uint8List file) {
  final memory = malloc<Uint8>(file.isEmpty ? 1 : file.length);
  try {
    memory.asTypedList(file.length).setAll(0, file);
    return _takeClip(_decode(memory, file.length));
  } finally {
    malloc.free(memory);
  }
}

double? _orNull(double time) => time.isNaN ? null : time;

/// The engine written in Rust. The functions above mirror `rust/src/lib.rs`.
class NativeEngine implements AudioEngine, Microphone {
  NativeEngine() {
    _callback = NativeCallable<_Listener>.listener(_receive)
      ..keepIsolateAlive = false;
    _engine = _start(_callback.nativeFunction);
  }

  late final NativeCallable<_Listener> _callback;
  late final _Engine _engine;

  /// The engine knows its sounds by number.
  final _numbers = <String, int>{};
  int _nextNumber = 0;
  void Function(List<int> bytes, ControllerEvent? event)? _onMessage;
  String _statusText = '';
  DeviceStatus _lastStatus = const DeviceStatus();

  @override
  set onMessage(
    void Function(List<int> bytes, ControllerEvent? event)? listener,
  ) => _onMessage = listener;

  void _receive(int status, int key, int value, bool played, double heard) =>
      _onMessage?.call([
        status,
        key,
        value,
      ], decodeModeOne(status, key, value, heard: heard, played: played));

  /// Treats a message as if the box had sent it.
  void receive(int status, int key, int value) =>
      _send(_engine, status, key, value);

  @override
  double get now => _now(_engine);

  @override
  double get heardNow => _heard(_engine, 0);

  @override
  double get level => _level(_engine);

  @override
  List<FactoryKit> loadFactory() {
    final kits = jsonDecode(_take(_factory(_engine))) as List;
    return [
      for (final kit in kits)
        (
          name: kit['name'] as String,
          sounds: [
            for (final name in (kit['sounds'] as List).cast<String>())
              _number(name),
          ],
        ),
    ];
  }

  SoundInfo _number(String name) {
    final id = '$factoryPrefix${name.toLowerCase().replaceAll(' ', '-')}';
    _numbers[id] = _nextNumber++;
    return (id: id, name: name, builtIn: true);
  }

  @override
  Future<Sound?> decode(Uint8List file) => Isolate.run(() => _decodeFile(file));

  @override
  void load(String id, Sound sound) {
    unload(id);
    final Sound(:samples, :frames, :rate) = sound;
    final number = _numbers[id] = _nextNumber++;
    final memory = malloc<Float>(samples.isEmpty ? 1 : samples.length);
    memory.asTypedList(samples.length).setAll(0, samples);
    _load(_engine, number, memory, frames, 2, rate);
    malloc.free(memory);
  }

  @override
  void unload(String id) {
    final number = _numbers.remove(id);
    if (number != null) _unload(_engine, number);
  }

  @override
  Sound? audioOf(String id) {
    final number = _numbers[id];
    return number == null ? null : _takeClip(_sample(_engine, number));
  }

  @override
  void capture(double from, double to) => _capture(_engine, from, to);

  @override
  Sound takeCapture() => _takeClip(_captureTake(_engine))!;

  @override
  void applyMix(Project project, Stick stick) => using((arena) {
    final values = [
      project.bpm,
      for (final group in project.groups) ...[
        group.muted ? 0.0 : group.volume,
        group.pan,
        for (final slot in group.effects) ..._slot(slot, slot.amount),
      ],
      project.masterVolume,
      0.0,
      for (final (index, slot) in project.masterEffects.indexed)
        ..._slot(slot, bendAmount(slot.amount, index == 0 ? stick.x : stick.y)),
    ];
    final memory = arena<Float>(values.length);
    memory.asTypedList(values.length).setAll(0, values);
    _mix(_engine, memory);
  });

  List<double> _slot(EffectSlot slot, double amount) => [
    slot.active.index.toDouble(),
    amount,
  ];

  @override
  void applyPunches(
    Set<PunchEffect> held,
    double amount,
    double bpm,
    double beat,
  ) {
    final bits = held.fold(0, (bits, effect) => bits | 1 << effect.index);
    _punch(_engine, bits, amount, bpm, beat);
  }

  @override
  void play(PadRef ref, Voice voice, double velocity, double when) =>
      _withSettings(
        ref,
        voice,
        velocity,
        when,
        (settings) => _play(_engine, settings),
      );

  @override
  void setLive(int pad, PadRef ref, Voice? voice, double velocity) {
    if (voice == null || !_numbers.containsKey(voice.settings.sampleId)) {
      _live(_engine, pad, nullptr);
      return;
    }
    _withSettings(
      ref,
      voice,
      velocity,
      0,
      (settings) => _live(_engine, pad, settings),
    );
  }

  void _withSettings(
    PadRef ref,
    Voice voice,
    double velocity,
    double when,
    void Function(Pointer<_PlaySettings> settings) use,
  ) {
    final (:settings, :semitones) = voice;
    final number = _numbers[settings.sampleId];
    if (number == null) return;
    using((arena) {
      final memory = arena<_PlaySettings>();
      memory.ref
        ..when = when
        ..sample = number
        ..start = settings.start
        ..end = settings.end
        ..semitones = semitones
        ..attack = settings.attack
        ..decay = settings.decay
        ..sustain = settings.sustain
        ..release = settings.release
        ..hold = settings.hold
        ..curve = settings.curve
        ..cutoff = settings.filter.cutoff
        ..resonance = settings.filter.resonance
        ..filterAmount = settings.filter.amount
        ..filterAttack = settings.filter.attack
        ..filterDecay = settings.filter.decay
        ..filterSustain = settings.filter.sustain
        ..filter = settings.filter.kind.index
        ..bend = settings.bend.semitones
        ..bendTime = settings.bend.semitones == 0 ? 0 : settings.bend.time
        ..level = settings.volume * settings.volume * velocity
        ..key = ref.key
        ..choke = settings.choke
        ..looped = settings.loop ? 1 : 0;
      use(memory);
    });
  }

  @override
  void release(PadRef ref, double when) => _release(_engine, ref.key, when);

  @override
  bool isPlaying(PadRef ref) => _isPlaying(_engine, ref.key);

  @override
  void stopAll() => _stopAll(_engine);

  @override
  void preview(String soundId, {double start = 0, double end = 1}) {
    final number = _numbers[soundId];
    if (number != null) _preview(_engine, number, start, end);
  }

  @override
  void stopPreview() => _stopPreview(_engine);

  @override
  void click(double when, {required bool accent}) =>
      _click(_engine, when, accent);

  @override
  void stopClicks() => _stopClicks(_engine);

  @override
  void openSpeakers({String? output, int? buffer}) => using((arena) {
    final id = output?.toNativeUtf8(allocator: arena) ?? nullptr;
    _open(_engine, id, buffer ?? 0);
  });

  @override
  DeviceStatus get status {
    final text = _take(_status(_engine));
    if (text != _statusText) {
      _statusText = text;
      _lastStatus = _readStatus(jsonDecode(text) as Map<String, dynamic>);
    }
    return _lastStatus;
  }

  String _take(Pointer<Utf8> text) {
    try {
      return text.toDartString();
    } finally {
      _free(text);
    }
  }

  static const _permission = MethodChannel('open_beatbox/microphone');

  /// Android asks only when told to. The other systems ask by themselves when it is opened.
  @override
  Future<bool> allow() async =>
      !Platform.isAndroid ||
      (await _permission.invokeMethod<bool>('allow') ?? false);

  @override
  Future<bool> open(String? name) async {
    final id = status.microphones
        .where((device) => device.name == name)
        .firstOrNull
        ?.id;
    using((arena) {
      _listen(_engine, id?.toNativeUtf8(allocator: arena) ?? nullptr);
    });
    // The first sound arrives a little after.
    for (var tries = 0; tries < 60; tries++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if ((end ?? 0) > 0) return true;
    }
    close();
    return false;
  }

  @override
  void close() => _closeMicrophone(_engine);

  @override
  double? get start => _orNull(_tapeStart(_engine));

  @override
  double? get end => _orNull(_tapeEnd(_engine));

  @override
  void keep(double? from) => _tapeKeep(_engine, from ?? double.nan);

  @override
  double? firstAbove(double level, double from) =>
      _orNull(_tapeFirstAbove(_engine, level, from));

  @override
  Sound? cut(double from, double to) => _takeClip(_tapeCut(_engine, from, to));

  void dispose() {
    _stop(_engine);
    _callback.close();
  }
}

DeviceStatus _readStatus(Map<String, dynamic> json) => DeviceStatus(
  inputs: (json['inputs'] as List).cast<String>(),
  outputs: _devices(json['outputs'] as List),
  microphones: _devices(json['microphones'] as List),
  speakers: switch (json['speakers']) {
    final Map<String, dynamic> speakers => (
      name: speakers['name'] as String,
      sampleRate: speakers['sampleRate'] as int,
      buffer: speakers['buffer'] as int?,
    ),
    _ => null,
  },
  latency: switch (json['latency']) {
    final Map<String, dynamic> latency => (
      hits: latency['hits'] as int,
      last: (latency['last'] as num).toDouble(),
      median: (latency['median'] as num).toDouble(),
      worst: (latency['worst'] as num).toDouble(),
    ),
    _ => null,
  },
  dropouts: json['dropouts'] as int,
  midiError: json['midiError'] as String?,
  audioError: json['audioError'] as String?,
);

List<AudioDevice> _devices(List<dynamic> json) => [
  for (final device in json)
    (
      id: device['id'] as String,
      name: device['name'] as String,
      kind: DeviceKind.values.asNameMap()[device['kind']] ?? DeviceKind.other,
    ),
];
