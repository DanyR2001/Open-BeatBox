import 'dart:async';

import '../domain/project.dart';
import 'hardware.dart';
import 'ports.dart';
import 'state.dart';

const _beat = 0.6;
const hitsNeeded = 8;
const _clicks = 24;
const longestLatency = 0.3;

/// Measures what is left of the delay between a click and a pad hit in time with it. The system
/// reports the delay of the speakers, but not all of it, and nobody is a metronome.
class Calibrator implements PadTaker {
  Calibrator(this._state, this._engine);

  final AppState _state;
  final AudioEngine _engine;
  final _gaps = <double>[];
  double _firstClick = 0;
  Timer? _ending;

  void start() {
    cancel();
    _gaps.clear();
    _firstClick = _engine.now + 0.5;
    for (var click = 0; click < _clicks; click++) {
      _engine.click(_firstClick + click * _beat, accent: click % 4 == 0);
    }
    _state.update(() => _state.calibrating = 0);
    _ending = Timer(
      Duration(milliseconds: ((_clicks + 2) * _beat * 1000).round()),
      cancel,
    );
  }

  @override
  bool takePad(PadRef ref, double? heard) {
    if (_state.calibrating == null) return false;
    final beats = ((heard ?? _engine.heardNow) - _firstClick) / _beat;
    // The first clicks are for finding the beat.
    if (beats < 1.5) return true;
    _gaps.add((beats - beats.round()) * _beat);
    _state.update(() => _state.calibrating = _gaps.length);
    if (_gaps.length < hitsNeeded) return true;
    _gaps.sort();
    set(_gaps[_gaps.length ~/ 2]);
    cancel();
    return true;
  }

  void set(double latency) => _state.update(
    () => _state.latency = latency.clamp(-longestLatency, longestLatency),
  );

  void cancel() {
    if (_state.calibrating == null) return;
    _ending?.cancel();
    _engine.stopClicks();
    _state.update(() => _state.calibrating = null);
  }
}
