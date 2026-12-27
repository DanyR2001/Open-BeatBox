import 'dart:math';

import '../domain/clock.dart';
import '../domain/effects.dart';
import '../domain/pattern.dart';
import '../domain/project.dart';
import '../domain/song.dart';
import 'ports.dart';
import 'sequencer.dart';
import 'state.dart';

/// Place of the bar on screen that a pad stands for, counting from the pad printed 1.
({int tick, int size})? stepOfPad(AppState state, int index) {
  // With more columns than pads, they stay sixteenths.
  final size = max(ticksPerSixteenth, state.grid.columnTicks);
  final tick = index * size;
  return tick < ticksPerBar
      ? (tick: state.bar * ticksPerBar + tick, size: size)
      : null;
}

/// Everything a button can do, whether it is on the screen or on the box.
class Actions {
  Actions(this._state, this._engine, this._sequencer, this._createId);

  final AppState _state;
  final AudioEngine _engine;
  final Sequencer _sequencer;
  final String Function() _createId;
  final _taps = TapTempo();

  void showPage(AppPage page) => _state.update(() {
    _state
      ..page = page
      ..padShortcut = null;
    if (page == AppPage.sample) _state.knobPage = KnobPage.sound;
    if (page == AppPage.mixer) _state.knobPage = KnobPage.mixer;
  });

  void movePage(int offset) {
    final next = (_state.page.index + offset) % AppPage.values.length;
    showPage(AppPage.values[next]);
  }

  void selectGroup(int group) => _state.update(() {
    _state
      ..selected = (group: group, pad: _state.selected.pad)
      ..bar = 0;
  });

  void selectPad(PadRef ref) => _state.update(() => _state.selected = ref);

  /// On the song page this plays the song; elsewhere it loops the active patterns.
  /// On the sequencer page the pads write into the loop straight away.
  /// Only plays. Writing is always asked for, with [toggleRecord].
  void togglePlay() {
    if (_state.playing) {
      _sequencer.stop();
    } else if (_state.page == AppPage.song &&
        _state.project.scenes.isNotEmpty) {
      playSong(0);
    } else {
      _startLoop(recording: false);
    }
  }

  /// Starts the patterns, with a bar to get ready when they are going to be written.
  void _startLoop({required bool recording}) {
    _state.update(() {
      _state
        ..songMode = false
        ..recording = recording;
    });
    _sequencer.start(countIn: recording && _state.countInOn);
  }

  void playSong(int scene) {
    _sequencer.stop();
    _state.update(() {
      _state
        ..songMode = true
        ..sceneCursor = scene;
    });
    _sequencer.start(from: sceneStart(_state.project.scenes, scene));
  }

  void stop() {
    _sequencer.stop();
    _engine.stopAll();
  }

  /// Writes what is played on the pads, starting the music when it is stopped.
  void toggleRecord() {
    if (_state.playing) {
      _state.update(() => _state.recording = !_state.recording);
    } else {
      _startLoop(recording: true);
    }
  }

  void toggleRoll() => _state.update(() => _state.roll = !_state.roll);

  void setRollRate(Grid rate) => _state.update(() {
    _state
      ..rollRate = rate
      ..roll = true;
  });

  void toggleMute(int group) => _state.edit(
    (project) => project.editGroup(group, (g) => g.copyWith(muted: !g.muted)),
  );

  /// Off, only while recording, always.
  void nextMetronome() => _state.update(() {
    const modes = MetronomeMode.values;
    _state.metronome = modes[(_state.metronome.index + 1) % modes.length];
  });

  /// Tap in time, twice or more.
  void tapTempo() {
    final bpm = _taps.tap(_engine.heardNow);
    if (bpm != null) setBpm(bpm);
  }

  void setBpm(double bpm) => _state.edit(
    (project) => project.copyWith(bpm: bpm.clamp(minBpm, maxBpm)),
  );

  void setAccent(Accent accent) => _state.update(() => _state.accent = accent);

  void punch(PunchEffect effect, {required bool on}) => _state.update(
    () => _state.punches = on
        ? {..._state.punches, effect}
        : _state.punches.difference({effect}),
  );

  /// Nobody can hold a button and press a pad with one finger, so on screen it stays down.
  void setPadShortcut(PadShortcut? shortcut) =>
      _state.update(() => _state.padShortcut = shortcut);

  void toggleStepEntry() =>
      _state.update(() => _state.stepEntry = !_state.stepEntry);

  /// While the patterns loop, the new one waits for its turn.
  void selectPattern(int index) {
    final group = _state.selected.group;
    if (_state.playing && !_state.songMode) {
      final already = _state.group.activePattern == index;
      _state.update(
        () => _state.queued = _state.queued.replaceAt(
          group,
          (_) => already ? null : index,
        ),
      );
      return;
    }
    _state.update(() {
      _state
        ..bar = 0
        ..project = _state.project.editGroup(
          group,
          (g) => g.copyWith(activePattern: index),
        );
    });
  }

  void setPatternLength(int bars) => _state.update(() {
    _state
      ..project = _editActive((pattern) => pattern.withBars(bars))
      ..bar = min(_state.bar, bars - 1);
  });

  void clearPattern() =>
      _state.edit((_) => _editActive((pattern) => Pattern(bars: pattern.bars)));

  /// Looking at another bar stops the grid from following the music.
  void moveBar(int offset) => _state.update(() {
    _state
      ..bar = (_state.bar + offset).clamp(0, _state.pattern.bars - 1)
      ..follow = false;
  });

  /// Writes in a cell of the grid on screen, or empties it.
  void toggleCell(int tick, int pad, {int? size}) {
    final note = Note(tick: tick, pad: pad, velocity: _state.accent.velocity);
    _state.edit(
      (_) => _editActive(
        (pattern) => pattern.toggle(note, size ?? _state.grid.columnTicks),
      ),
    );
  }

  /// One of the sixteen pads as a step of the selected sound.
  void togglePadStep(int index) {
    final step = stepOfPad(_state, index);
    if (step != null) {
      toggleCell(step.tick, _state.selected.pad, size: step.size);
    }
  }

  void toggleLoop() => editSelectedPad((pad) => pad.copyWith(loop: !pad.loop));

  void nextChoke() => editSelectedPad(
    (pad) => pad.copyWith(choke: (pad.choke + 1) % (chokeGroups + 1)),
  );

  void editSelectedPad(PadSettings Function(PadSettings pad) change) =>
      _state.edit((project) => project.editPad(_state.selected, change));

  /// Adds a scene made of the patterns that are active now.
  void addScene() => _editScenes((scenes) {
    final patterns = [
      for (final group in _state.project.groups)
        group.pattern.notes.isEmpty ? null : group.activePattern,
    ];
    final bars = [
      for (final group in _state.project.groups)
        if (group.pattern.notes.isNotEmpty) group.pattern.bars,
    ].fold(1, max);
    return [...scenes, Scene(id: _createId(), bars: bars, patterns: patterns)];
  });

  void editScene(int index, Scene Function(Scene scene) change) =>
      _editScenes((scenes) => scenes.replaceAt(index, change));

  void duplicateScene(int index) => _editScenes(
    (scenes) => [
      ...scenes.take(index + 1),
      scenes[index].copyWith(id: _createId()),
      ...scenes.skip(index + 1),
    ],
  );

  void moveScene(int index, int offset) => _editScenes((scenes) {
    final other = index + offset;
    if (other < 0 || other >= scenes.length) return scenes;
    return [...scenes]
      ..[index] = scenes[other]
      ..[other] = scenes[index];
  });

  void removeScene(int index) =>
      _editScenes((scenes) => [...scenes]..removeAt(index));

  void moveSceneCursor(int offset) => _state.update(() {
    final last = max(0, _state.project.scenes.length - 1);
    _state.sceneCursor = (_state.sceneCursor + offset).clamp(0, last);
  });

  Project _editActive(Pattern Function(Pattern pattern) change) => _state
      .project
      .editPattern(_state.selected.group, _state.group.activePattern, change);

  void _editScenes(List<Scene> Function(List<Scene> scenes) change) {
    _state.edit(
      (project) => project.copyWith(
        scenes: change(project.scenes).take(maxScenes).toList(),
      ),
    );
    moveSceneCursor(0);
    // Without scenes there is no song left to play.
    if (_state.songMode && _state.project.scenes.isEmpty) _sequencer.stop();
  }
}
