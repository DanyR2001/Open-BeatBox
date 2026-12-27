import 'dart:async';

import '../domain/project.dart';
import '../domain/slicing.dart';
import 'hardware.dart';
import 'ports.dart';
import 'sounds.dart';
import 'state.dart';

const _shortestSlice = 0.02;

/// Slicing by ear: the sound runs, and each pad marks where its own slice begins.
class LiveSlicer implements PadTaker {
  LiveSlicer(this._state, this._engine, this._sounds);

  final AppState _state;
  final AudioEngine _engine;
  final Sounds _sounds;
  Timer? _ending;
  double _duration = 0;

  /// Waits for the first pad, which starts the sound.
  void arm(String soundId, Region region) {
    final duration = _engine.audioOf(soundId)?.duration;
    if (duration == null) return;
    _duration = duration;
    _state.update(
      () => _state.liveCut = LiveCut(
        soundId: soundId,
        group: _state.selected.group,
        region: region,
      ),
    );
  }

  @override
  bool takePad(PadRef ref, double? heard) {
    final cut = _state.liveCut;
    if (cut == null) return false;
    final LiveCut(:region, :startedAt, :marks) = cut;

    if (startedAt == null) {
      final now = _engine.now;
      _engine.preview(cut.soundId, start: region.start, end: region.end);
      _mark(cut.started(now), ref.pad, region.start);
      final length = (region.end - region.start) * _duration + 0.2;
      _ending = Timer(Duration(milliseconds: (length * 1000).round()), finish);
      return true;
    }
    final elapsed = (heard ?? _engine.heardNow) - _state.latency - startedAt;
    final start = region.start + elapsed / _duration;
    final tooClose = (start - marks.values.last) * _duration < _shortestSlice;
    if (!marks.containsKey(ref.pad) && !tooClose && start < region.end) {
      _mark(cut, ref.pad, start);
    }
    return true;
  }

  void _mark(LiveCut cut, int pad, double start) =>
      _state.update(() => _state.liveCut = cut.marked(pad, start));

  /// Each slice ends where the next begins.
  void finish() {
    final cut = _state.liveCut;
    cancel();
    if (cut == null || cut.marks.isEmpty) return;
    final slices = sliceAt(cut.region, cut.marks.values.skip(1));
    _sounds.assignSlices(
      cut.group,
      cut.soundId,
      Map.fromIterables(cut.marks.keys, slices),
    );
  }

  void cancel() {
    _ending?.cancel();
    _ending = null;
    if (_state.liveCut?.startedAt != null) _engine.stopPreview();
    if (_state.liveCut != null) _state.update(() => _state.liveCut = null);
  }
}
