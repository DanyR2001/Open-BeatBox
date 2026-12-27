import 'dart:async';

import '../domain/clock.dart';
import '../domain/project.dart';
import 'ports.dart';
import 'sequencer.dart';
import 'state.dart';

const _rollTimer = Duration(milliseconds: 20);
const _rollLookahead = 0.04;

/// Playing pads by hand, from the box or from the screen.
class Performer {
  Performer(this._state, this._engine, this._sequencer);

  final AppState _state;
  final AudioEngine _engine;
  final Sequencer _sequencer;
  final _rolls = <int, Timer>{};

  /// [heard] is what was coming out of the speakers when the pad was touched: people play along
  /// with what they hear. With [played], the engine has already made the sound.
  void press(
    PadRef ref, {
    double? velocity,
    double? heard,
    bool played = false,
  }) {
    final strength = velocity ?? _state.accent.velocity;
    final moment = (heard ?? _engine.heardNow) - _state.latency;
    _state.update(() {
      _state.selected = ref;
      _state.lit = {..._state.lit, ref.key};
    });
    final voice = _voiceOf(ref);
    if (voice == null) return;
    if (_state.roll) {
      _startRoll(ref, strength, moment);
      return;
    }
    final PadSettings(:loop, :gate) = voice.settings;
    if (loop && !gate && !played && _engine.isPlaying(ref)) {
      _engine.release(ref, _engine.now);
      return;
    }
    if (!played) _engine.play(ref, voice, strength, _engine.now);
    _sequencer.record(ref, strength, moment);
  }

  void release(PadRef ref) {
    light(ref, on: false);
    _stopRoll(ref);
    if (_voiceOf(ref)?.settings.gate ?? false) {
      _engine.release(ref, _engine.now);
    }
  }

  void light(PadRef ref, {required bool on}) => _state.update(
    () => _state.lit = on
        ? {..._state.lit, ref.key}
        : _state.lit.difference({ref.key}),
  );

  /// Repeats the pad while it is held, locked to the sequencer when it is running.
  void _startRoll(PadRef ref, double velocity, double heard) {
    _stopRoll(ref);
    final now = _engine.now;
    _play(ref, velocity, now);
    // Repeats are written in their own places, whatever the grid: what is heard is what stays.
    final tick = _sequencer.record(ref, velocity, heard, grid: _state.rollRate);
    final round = tick == null
        ? _freeRoll(ref, velocity, now)
        : _lockedRoll(ref, velocity, tick);
    _rolls[ref.key] = Timer.periodic(_rollTimer, (_) => round());
  }

  void Function() _lockedRoll(PadRef ref, double velocity, int first) {
    var next = _sequencer.nextRoll(first, _state.rollRate);
    return () {
      if (!_state.playing) return;
      while (_sequencer.timeOf(next) < _engine.now + _rollLookahead) {
        _play(ref, velocity, _sequencer.timeOf(next));
        _sequencer.write(ref, velocity, next);
        next = _sequencer.nextRoll(next, _state.rollRate);
      }
    };
  }

  void Function() _freeRoll(PadRef ref, double velocity, double first) {
    var last = first;
    return () {
      final gap = _state.rollRate.ticks * tickDuration(_state.project.bpm);
      while (last + gap < _engine.now + _rollLookahead) {
        last += gap;
        _play(ref, velocity, last);
      }
    };
  }

  void _stopRoll(PadRef ref) => _rolls.remove(ref.key)?.cancel();

  void _play(PadRef ref, double velocity, double when) {
    final voice = _voiceOf(ref);
    if (voice != null) _engine.play(ref, voice, velocity, when);
  }

  Voice? _voiceOf(PadRef ref) =>
      _state.project.groups[ref.group].voiceOf(ref.pad);
}
