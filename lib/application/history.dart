import '../domain/pattern.dart';
import '../domain/project.dart';
import '../domain/song.dart';
import 'state.dart';

const _maxUndo = 100;

/// Turning a knob makes many small changes: those that follow each other closely are one.
const _sameGesture = Duration(milliseconds: 600);

typedef _Content = ({
  List<PadSettings> pads,
  List<Pattern> patterns,
  Melodic melodic,
});

_Content _contentOf(Group group) =>
    (pads: group.pads, patterns: group.patterns, melodic: group.melodic);

/// What can be undone: notes, pads and scenes. Volumes and effects are left alone.
class _Snapshot {
  _Snapshot(Project project, this.gesture, this.at)
    : groups = project.groups.map(_contentOf).toList(),
      scenes = project.scenes;

  final List<_Content> groups;
  final List<Scene> scenes;

  /// Changes with the same name are undone together.
  final String? gesture;
  DateTime at;
}

/// Watches the project, so that every change can be undone without asking for it.
/// Edits never modify what is already there, so keeping the old version costs almost nothing.
class History {
  History(this._state, [this._now = DateTime.now]) : _seen = _state.project {
    _state.addListener(_watch);
  }

  final AppState _state;
  final DateTime Function() _now;
  final _undo = <_Snapshot>[];
  final _redo = <_Snapshot>[];
  Project _seen;
  String? _gesture;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Everything changed under the same name is undone in one go.
  void group(String gesture, void Function() change) {
    _gesture = gesture;
    try {
      change();
    } finally {
      _gesture = null;
    }
  }

  void clear() {
    _undo.clear();
    _redo.clear();
  }

  void undo() => _move(_undo, _redo);
  void redo() => _move(_redo, _undo);

  void _watch() {
    final before = _seen;
    final project = _state.project;
    if (identical(before, project)) return;
    _seen = project;
    if (before.id != project.id) {
      clear();
      return;
    }
    final changed = _changedGroup(before, project.groups.map(_contentOf));
    if (changed < 0 && identical(before.scenes, project.scenes)) return;

    _redo.clear();
    final gesture = _gesture ?? _knobGesture(before, project, changed);
    final last = _undo.lastOrNull;
    if (gesture != null &&
        last?.gesture == gesture &&
        (_gesture != null || _now().difference(last!.at) < _sameGesture)) {
      last!.at = _now();
      return;
    }
    _undo.add(_Snapshot(before, gesture, _now()));
    if (_undo.length > _maxUndo) _undo.removeAt(0);
  }

  int _changedGroup(Project project, Iterable<_Content> others) {
    for (final (index, other) in others.indexed) {
      final group = project.groups[index];
      if (!identical(group.pads, other.pads) ||
          !identical(group.patterns, other.patterns) ||
          !identical(group.melodic, other.melodic)) {
        return index;
      }
    }
    return -1;
  }

  /// A name for changes to one pad, so a turn of a knob is one step.
  String? _knobGesture(Project before, Project after, int group) {
    if (group < 0) return null;
    final was = before.groups[group];
    final now = after.groups[group];
    if (!identical(was.patterns, now.patterns)) return null;
    final pads = [
      for (var pad = 0; pad < padsPerGroup; pad++)
        if (!identical(was.pads[pad], now.pads[pad])) pad,
    ];
    return pads.length == 1 ? 'pad $group:${pads.single}' : null;
  }

  void _move(List<_Snapshot> from, List<_Snapshot> to) {
    if (from.isEmpty) return;
    final snapshot = from.removeLast();
    final project = _state.project;
    to.add(_Snapshot(project, null, _now()));
    final changed = _changedGroup(project, snapshot.groups);
    final restored = project.copyWith(
      scenes: snapshot.scenes,
      groups: [
        for (final (index, group) in project.groups.indexed)
          group.copyWith(
            pads: snapshot.groups[index].pads,
            patterns: snapshot.groups[index].patterns,
            melodic: snapshot.groups[index].melodic,
          ),
      ],
    );
    _seen = restored;
    _state.update(() {
      _state.project = restored;
      // Show where something changed, otherwise it would seem that nothing happened.
      if (changed >= 0) {
        _state.selected = (group: changed, pad: _state.selected.pad);
      }
    });
  }
}
