import 'dart:async';

import '../domain/clock.dart';
import 'ports.dart';
import 'state.dart';

const _collection = 'settings';
const _id = 'settings';

/// Keeps how somebody likes to work from one visit to the next.
class Settings {
  Settings(this._state, this._store);

  final AppState _state;
  final DocumentStore _store;
  String _saved = '';

  Future<void> start() async {
    final json = await _store.read(_collection, _id);
    if (json != null) apply(json);
    _saved = '${_current()}';
    _state.addListener(() {
      final now = _current();
      if ('$now' == _saved) return;
      _saved = '$now';
      unawaited(_store.write(_collection, _id, now));
    });
  }

  /// What makes sense on another device as well: its speakers and delays are its own.
  Map<String, dynamic> portable() => {
    'metronome': _state.metronome.name,
    'countIn': _state.countInOn,
    'rollRate': _state.rollRate.id,
    'grid': _state.grid.id,
    'switchAtLoop': _state.switchAtLoop,
    'stickMode': _state.stickMode.name,
    'skipSilence': _state.skipSilence,
    'waitForSound': _state.waitForSound,
    'takeBars': _state.takeBars,
  };

  Map<String, dynamic> _current() => {
    ...portable(),
    'language': _state.language,
    'stickReversedX': _state.stickReversedX,
    'stickReversedY': _state.stickReversedY,
    'output': _state.outputName,
    'buffer': _state.buffer,
    'input': _state.inputName,
    'latency': _state.latency,
  };

  /// Changes only what [json] talks about.
  void apply(Map<String, dynamic> json) {
    T read<T>(String key, T otherwise) =>
        json.containsKey(key) && json[key] is T ? json[key] as T : otherwise;
    T choose<T>(String key, Map<String, T> options, T otherwise) =>
        options[json[key]] ?? otherwise;
    final grids = {for (final grid in Grid.values) grid.id: grid};

    _state.update(() {
      _state
        ..metronome = choose(
          'metronome',
          MetronomeMode.values.asNameMap(),
          _state.metronome,
        )
        ..countInOn = read('countIn', _state.countInOn)
        ..rollRate = choose('rollRate', grids, _state.rollRate)
        ..grid = choose('grid', grids, _state.grid)
        ..switchAtLoop = read('switchAtLoop', _state.switchAtLoop)
        ..stickMode = choose(
          'stickMode',
          StickMode.values.asNameMap(),
          _state.stickMode,
        )
        ..skipSilence = read('skipSilence', _state.skipSilence)
        ..waitForSound = read('waitForSound', _state.waitForSound)
        ..takeBars = read('takeBars', _state.takeBars)
        ..language = read('language', _state.language)
        ..stickReversedX = read('stickReversedX', _state.stickReversedX)
        ..stickReversedY = read('stickReversedY', _state.stickReversedY)
        ..outputName = read('output', _state.outputName)
        ..buffer = read('buffer', _state.buffer)
        ..inputName = read('input', _state.inputName)
        ..latency = read('latency', _state.latency);
    });
  }
}
