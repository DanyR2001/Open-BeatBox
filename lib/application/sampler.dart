import 'dart:async';
import 'dart:math';

import '../domain/clock.dart';
import '../domain/project.dart';
import '../domain/slicing.dart';
import 'ports.dart';
import 'sounds.dart';
import 'state.dart';

/// Loud enough to be a sound and not the room.
const _soundLevel = 0.05;

/// The attack begins a little before it gets loud.
const _attack = 0.01;
const _timer = Duration(milliseconds: 25);
const _recoverable = 25.0;
const _shortestTake = 0.05;

/// Records onto pads from an input that is already open, so attacks are never cut.
class Sampler {
  Sampler(this._state, this._microphone, this._sounds, this._nameOf);

  final AppState _state;
  final Microphone _microphone;
  final Sounds _sounds;

  /// Name of the next recording, in the language of the user.
  final String Function(int number) _nameOf;
  double? _from;
  Timer? _watching;
  Future<bool>? _opening;

  /// The input stays open until [close], and the screen says so.
  Future<bool> open() {
    if (_state.input == InputState.open) return Future.value(true);
    return _opening ??= _open().whenComplete(() {
      _opening = null;
    });
  }

  void close() {
    _stopWatching();
    _microphone.close();
    _state.update(() {
      _state
        ..input = InputState.closed
        ..take = null;
    });
  }

  /// Chooses the microphone by name. Null means that the system decides.
  Future<void> choose(String? name) async {
    _state.update(() => _state.inputName = name);
    if (_state.input != InputState.open) return;
    close();
    await open();
  }

  Future<void> begin(PadRef ref) async {
    if (_state.take != null) return;
    _state.update(() => _state.take = (ref: ref, waiting: true));
    if (!await open()) return;
    // The pad may have been let go while the system was asking for permission.
    final from = _microphone.end;
    if (_state.take == null || from == null) return;
    _from = from;
    _microphone.keep(from);
    _state.update(() => _state.take = (ref: ref, waiting: _state.waitForSound));
    _watching = Timer.periodic(_timer, (_) => _watch());
  }

  Future<void> end() async {
    final take = _state.take;
    final from = _from;
    _stopWatching();
    _state.update(() => _state.take = null);
    final now = _microphone.end;
    if (take != null && !take.waiting && from != null && now != null) {
      final to = min(now, from + _longest);
      if (to - from >= _shortestTake) {
        await _save(take.ref, from, to, skipSilence: _state.skipSilence);
      }
    }
    _microphone.keep(null);
  }

  /// The button on screen: once to start, once to stop.
  Future<void> toggle(PadRef ref) => _state.take == null ? begin(ref) : end();

  /// Puts on a pad what came in during the last seconds, even if nobody was recording.
  Future<void> recover(PadRef ref) async {
    final to = _microphone.end;
    if (to == null) return;
    final earliest = max(_microphone.start ?? 0.0, to - _recoverable);
    final from = _microphone.firstAbove(_soundLevel, earliest);
    if (from == null) {
      _state.update(() => _state.notice = Notice.nothingToRecover);
      return;
    }
    await _save(ref, max(earliest, from - _attack), to, skipSilence: false);
  }

  Future<bool> _open() async {
    _state.update(() => _state.input = InputState.opening);
    final opened =
        await _microphone.allow() && await _microphone.open(_state.inputName);
    // The page may have changed in the meantime: an input nobody sees must not stay open.
    if (_state.input != InputState.opening) {
      _microphone.close();
      return false;
    }
    _state.update(() {
      _state.input = opened ? InputState.open : InputState.closed;
      if (!opened) {
        _state
          ..take = null
          ..notice = Notice.microphoneFailed;
      }
    });
    return opened;
  }

  void _watch() {
    final take = _state.take;
    final from = _from;
    final now = _microphone.end;
    if (take == null || from == null) return;
    if (now == null) {
      // The microphone was unplugged.
      close();
      return;
    }
    if (take.waiting) {
      final sound = _microphone.firstAbove(_soundLevel, from);
      if (sound == null) return;
      _from = max(from, sound - _attack);
      _state.update(() => _state.take = (ref: take.ref, waiting: false));
    }
    if (now - _from! >= _longest) end();
  }

  double get _longest => _state.takeBars == 0
      ? double.infinity
      : _state.takeBars * ticksPerBar * tickDuration(_state.project.bpm);

  Future<void> _save(
    PadRef ref,
    double from,
    double to, {
    required bool skipSilence,
  }) async {
    final sound = _microphone.cut(from, to);
    if (sound == null || sound.frames == 0) return;
    final own = _state.sounds.where((sound) => !sound.builtIn).length;
    try {
      final id = await _sounds.add(_nameOf(own + 1), sound);
      _sounds.assign(ref, id, start: skipSilence ? leadingSilence(sound) : 0);
    } on Object {
      _state.update(() => _state.notice = Notice.saveFailed);
    }
  }

  void _stopWatching() {
    _watching?.cancel();
    _watching = null;
    _from = null;
  }
}
