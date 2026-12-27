import 'dart:async';
import 'dart:math';

import '../domain/clock.dart';
import '../domain/pattern.dart';
import '../domain/project.dart';
import '../domain/song.dart';
import 'history.dart';
import 'ports.dart';
import 'state.dart';

const _lookahead = 0.12;
const _startDelay = 0.06;
const _timer = Duration(milliseconds: 25);

/// Notes are handed to the audio clock in pieces this long. Every bar is made of whole pieces.
const _piece = 12;

/// From a tick on, a group plays a pattern, starting from its first step.
typedef _Turn = ({int from, int pattern});

/// What a group plays at a moment: a pattern, or silence, and a tick from where it came in.
typedef _Lane = ({int? pattern, int tick});

/// Plays the active pattern of all four groups, or the scenes of the song.
///
/// Timers are imprecise, so each round only decides which notes fall in the next fraction of a
/// second and hands them to the audio clock, which is exact.
class Sequencer {
  Sequencer(this._state, this._engine, this._history);

  final AppState _state;
  final AudioEngine _engine;
  final History _history;

  ClockAnchor? _anchor;
  int _nextTick = 0;
  Timer? _ticking;

  /// For each group, which pattern plays from when.
  List<List<_Turn>> _turns = const [];

  /// Notes just played by hand in a place that has not been scheduled yet.
  final _alreadyHeard = <(int tick, int key)>{};
  int _takes = 0;
  int _shown = -1;

  /// With a count-in, a bar of clicks comes before the first note.
  void start({int from = 0, bool countIn = false}) {
    if (_anchor != null) return;
    final project = _state.project;
    final first = countIn ? from - ticksPerBar : from;
    _anchor = ClockAnchor(
      tick: first,
      time: _engine.now + _startDelay,
      bpm: project.bpm,
    );
    _nextTick = first;
    _takes++;
    _shown = -1;
    _turns = [
      for (final group in project.groups)
        [(from: 0, pattern: group.activePattern)],
    ];
    _ticking = Timer.periodic(_timer, (_) => _advance());
    _state.update(() {
      _state.playing = true;
      _state.follow = true;
    });
    _advance();
  }

  void stop() {
    _ticking?.cancel();
    _ticking = null;
    _anchor = null;
    _alreadyHeard.clear();
    _engine
      ..stopAll()
      ..stopClicks();
    // Whatever was waiting for its turn is what somebody wanted to hear next.
    _activate(_state.queued);
    _state.update(() {
      _state
        ..playing = false
        ..recording = false
        ..playhead = null
        ..countIn = null
        ..scene = null
        ..queued = List.filled(groupCount, null);
    });
  }

  /// Audio time at which a tick is heard, swing included.
  double timeOf(int tick) =>
      _anchor?.timeOf(swingTick(tick, _state.project.swing)) ?? _engine.now;

  /// Writes a pad played by hand, given the moment that was being heard.
  /// Gives the place it took, or null when nothing is playing.
  int? record(PadRef ref, double velocity, double heard, {Grid? grid}) {
    final anchor = _anchor;
    if (anchor == null) return null;
    final played = anchor.tickAt(heard);
    final tick = quantize(played, grid ?? _state.grid, _state.project.swing);
    // The first hit after the count-in is often a little early.
    if (tick < 0 && played < -ticksPerSixteenth) return tick;
    write(ref, velocity, max(0, tick));
    return tick;
  }

  /// Writes a note in an exact place of the performance.
  void write(PadRef ref, double velocity, int absolute) {
    if (!_state.recording) return;
    final lane = _placeOf(absolute).lanes[ref.group];
    final index = lane.pattern;
    if (index == null) return;
    final length = _state.project.groups[ref.group].patterns[index].ticks;

    if (absolute >= _nextTick) _alreadyHeard.add((absolute, ref.key));
    final note = Note(
      tick: lane.tick % length,
      pad: ref.pad,
      velocity: velocity,
    );
    // One time round the loop is one attempt, and is undone as one.
    final round = 'take $_takes/${ref.group}/$index/${absolute ~/ length}';
    _history.group(
      round,
      () => _state.edit(
        (project) => project.editPattern(
          ref.group,
          index,
          (pattern) => pattern.add(note),
        ),
      ),
    );
  }

  /// Next place for note repeat: strictly after [tick] and not yet gone by.
  int nextRoll(int tick, Grid rate) {
    var next = tick + rate.ticks;
    while (timeOf(next) < _engine.now) {
      next += rate.ticks;
    }
    return next;
  }

  void _advance() {
    if (_anchor == null) return;
    _followTempo();
    while (_anchor!.timeOf(_nextTick) < _engine.now + _lookahead) {
      _takeTurns(_nextTick);
      _schedule(_nextTick);
      _nextTick += _piece;
    }
    _show(max(_anchor!.tick, _anchor!.tickAt(_engine.heardNow).floor()));
  }

  void _followTempo() {
    final anchor = _anchor!;
    final bpm = _state.project.bpm;
    if (bpm == anchor.bpm) return;
    _anchor = ClockAnchor(
      tick: _nextTick,
      time: anchor.timeOf(_nextTick),
      bpm: bpm,
    );
  }

  /// Lets the patterns that are waiting come in, if this is the right moment.
  void _takeTurns(int tick) {
    if (_state.songMode || tick <= 0 || tick % ticksPerBar != 0) return;
    for (final (group, pattern) in _state.queued.indexed) {
      final current = _turns[group].last;
      if (pattern == null || current.pattern == pattern) continue;
      final playing = _state.project.groups[group].patterns[current.pattern];
      final roundDone = (tick - current.from) % playing.ticks == 0;
      if (!_state.switchAtLoop || roundDone) {
        _turns[group].add((from: tick, pattern: pattern));
      }
    }
  }

  void _schedule(int from) {
    final project = _state.project;
    // After a long stall, for example in the background, skip what is already in the past.
    if (timeOf(from) < _engine.now - _lookahead) return;

    final clicks =
        from < 0 ||
        _state.metronome == MetronomeMode.always ||
        (_state.metronome == MetronomeMode.recording && _state.recording);
    if (clicks && _state.resampling == null && from % ticksPerBeat == 0) {
      _engine.click(timeOf(from), accent: from % ticksPerBar == 0);
    }
    if (from < 0) return;

    final lanes = _placeOf(from).lanes;
    for (final (index, group) in project.groups.indexed) {
      final lane = lanes[index];
      final wanted = _state.resampling?.group ?? index;
      if (lane.pattern == null || wanted != index) continue;
      final pattern = group.patterns[lane.pattern!];
      final position = lane.tick % pattern.ticks;
      for (final note in pattern.between(position, position + _piece)) {
        final ref = (group: index, pad: note.pad);
        final tick = from + note.tick - position;
        if (_alreadyHeard.remove((tick, ref.key))) continue;
        final voice = group.voiceOf(note.pad);
        if (voice == null) continue;
        final time = timeOf(tick);
        _engine.play(ref, voice, note.velocity, time);
        if (voice.settings.gate) {
          final length = ticksPerSixteenth * tickDuration(project.bpm);
          _engine.release(ref, time + length);
        }
      }
    }
  }

  ({int? scene, List<_Lane> lanes}) _placeOf(int absolute) {
    final project = _state.project;
    final place = _state.songMode ? locate(project.scenes, absolute) : null;
    if (place != null) {
      final (scene, tick) = place;
      return (
        scene: scene,
        lanes: [
          for (var group = 0; group < groupCount; group++)
            (
              pattern: project.scenes[scene].patterns.elementAtOrNull(group),
              tick: tick,
            ),
        ],
      );
    }
    return (
      scene: null,
      lanes: [
        for (final (index, group) in project.groups.indexed)
          if (_turns[index].lastWhere(
                (turn) => turn.from <= absolute,
                orElse: () => (from: 0, pattern: group.activePattern),
              )
              case (:final from, :final pattern))
            (pattern: pattern, tick: absolute - from),
      ],
    );
  }

  /// Moves the display to what is being heard.
  void _show(int absolute) {
    if (absolute < 0) {
      final countIn = (absolute + ticksPerBar) ~/ ticksPerBeat + 1;
      if (_state.countIn != countIn) {
        _state.update(() => _state.countIn = countIn);
      }
      return;
    }
    // Fine enough for every grid, without drawing the page again at every round.
    final spot = Object.hash(absolute ~/ 12, absolute ~/ 16);
    if (spot == _shown) return;
    _shown = spot;
    final (:scene, :lanes) = _placeOf(absolute);
    _activate([for (final lane in lanes) lane.pattern]);
    final playhead = [
      for (final (index, lane) in lanes.indexed)
        lane.tick % _state.project.groups[index].pattern.ticks,
    ];
    _state.update(() {
      _state
        ..playhead = playhead
        ..scene = scene
        ..countIn = null;
      if (_state.follow) {
        _state.bar = playhead[_state.selected.group] ~/ ticksPerBar;
      }
    });
  }

  /// What is heard becomes what is on screen.
  void _activate(List<int?> patterns) {
    final groups = _state.project.groups;
    final changed = groups.indexed.any(
      (item) =>
          (patterns[item.$1] ?? item.$2.activePattern) != item.$2.activePattern,
    );
    if (!changed) return;
    _state.update(() {
      _state.project = _state.project.copyWith(
        groups: [
          for (final (index, group) in groups.indexed)
            group.copyWith(activePattern: patterns[index]),
        ],
      );
      _state.queued = [
        for (final (index, waiting) in _state.queued.indexed)
          waiting == patterns[index] ? null : waiting,
      ];
    });
  }
}
