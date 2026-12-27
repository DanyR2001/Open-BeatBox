import 'dart:async';
import 'dart:math';

import '../domain/project.dart';
import 'hardware.dart';
import 'ports.dart';
import 'sequencer.dart';
import 'sounds.dart';
import 'state.dart';

const _timer = Duration(milliseconds: 50);

/// Turns the loop, with all its effects, into one sound for a pad.
class Resampler implements PadTaker {
  Resampler(this._state, this._engine, this._sequencer, this._sounds);

  final AppState _state;
  final AudioEngine _engine;
  final Sequencer _sequencer;
  final Sounds _sounds;
  Timer? _watching;

  /// Records one group, or all of them, for exactly one time round the longest pattern.
  void start(int? group, String name) {
    cancel();
    _sequencer.stop();
    final lengths = [
      for (final (index, target) in _state.project.groups.indexed)
        if ((group ?? index) == index && target.pattern.notes.isNotEmpty)
          target.pattern.ticks,
    ];
    if (lengths.isEmpty || _state.capturing) {
      _state.update(() => _state.notice = Notice.loopFailed);
      return;
    }
    final length = lengths.reduce(max);
    _state.update(() {
      _state
        ..songMode = false
        ..recording = false
        ..resampling = (group: group, round: 1);
    });
    _sequencer.start();
    // The second time round starts with the echoes of the first, so the sound loops without a seam.
    final from = _sequencer.timeOf(length);
    final to = _sequencer.timeOf(length * 2);
    _engine.capture(from, to);
    _watching = Timer.periodic(_timer, (_) {
      if (_engine.now >= from && _state.resampling?.round == 1) {
        _state.update(() => _state.resampling = (group: group, round: 2));
      }
      if (_engine.now >= to) _finish(name);
    });
  }

  Future<void> _finish(String name) async {
    final sound = _engine.takeCapture();
    _stop();
    if (sound.frames == 0) {
      _state.update(() => _state.notice = Notice.loopFailed);
      return;
    }
    // The new sound goes through the volumes again: take them out, or it would get quieter.
    final volumes = _state.project.masterVolume * defaultVolume;
    final gain = 1 / max(0.05, volumes * volumes);
    final id = await _sounds.add(name, sound.louder(gain));
    _state.update(() => _state.placing = id);
  }

  /// The next pad gets the sound, as loud as it was, whatever the volume of its group.
  @override
  bool takePad(PadRef ref, double? heard) {
    final id = _state.placing;
    if (id == null) return false;
    final group = _state.project.groups[ref.group].volume;
    final volume = min(1.0, defaultVolume / max(group, 0.1));
    _state.update(() {
      _state
        ..placing = null
        ..selected = ref
        // Whatever the pad did to its old sound does not belong to this one.
        ..project = _state.project.editPad(
          ref,
          (_) => PadSettings(sampleId: id, volume: volume),
        );
    });
    return true;
  }

  void cancel() {
    if (_state.resampling == null) return;
    _engine.takeCapture();
    _stop();
  }

  void _stop() {
    _watching?.cancel();
    _sequencer.stop();
    _state.update(() => _state.resampling = null);
  }
}
