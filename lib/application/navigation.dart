import '../domain/controller.dart';
import '../domain/project.dart';
import 'actions.dart';
import 'projects.dart';
import 'sounds.dart';
import 'state.dart';

const _volumeStep = 0.04;
const _padsPerRow = 4;

/// Moving around with the joystick, page by page. Down and right are 1, up and left are -1.
/// Where left and right have no job, they change page. The wording is in `Strings.navigation`.
class Navigation {
  Navigation(this._state, this._actions, this._sounds, this._projects);

  final AppState _state;
  final Actions _actions;
  final Sounds _sounds;
  final Projects _projects;

  /// True when holding the stick there should do it again.
  bool move(Push push) {
    final (:axis, :direction) = push;
    final act = _state.shift ? null : _moves(axis);
    if (act != null) {
      act(direction);
      return true;
    }
    if (axis == StickAxis.x) _actions.movePage(direction);
    return false;
  }

  void Function(int direction)? _moves(StickAxis axis) =>
      switch ((_state.page, axis)) {
        (AppPage.perform || AppPage.sample, StickAxis.x) => _moveAlongRow,
        (AppPage.perform, StickAxis.y) => (direction) => _movePad(
          -direction * _padsPerRow,
        ),
        (AppPage.sample, StickAxis.y) => _moveSound,
        (AppPage.sequence, StickAxis.x) => _actions.moveBar,
        (AppPage.sequence, StickAxis.y) => _movePad,
        (AppPage.song, _) => _actions.moveSceneCursor,
        (AppPage.mixer, StickAxis.x) => (direction) => _actions.selectGroup(
          (_state.selected.group + direction).clamp(0, groupCount - 1),
        ),
        (AppPage.mixer, StickAxis.y) => (direction) => _state.edit(
          (project) => project.editGroup(
            _state.selected.group,
            (g) => g.copyWith(
              volume: (g.volume - direction * _volumeStep).clamp(0, 1),
            ),
          ),
        ),
        (AppPage.projects, StickAxis.y) => _moveProject,
        _ => null,
      };

  void press() {
    switch (_state.page) {
      case AppPage.perform || AppPage.sequence:
        final id = _state.pad.sampleId;
        if (id != null) _sounds.preview(id);
      case AppPage.sample:
        final id = _state.soundCursor;
        if (id != null) _sounds.assign(_state.selected, id);
      case AppPage.song:
        if (_state.project.scenes.isNotEmpty) {
          _actions.playSong(_state.sceneCursor);
        }
      case AppPage.mixer:
        _actions.toggleMute(_state.selected.group);
      case AppPage.projects:
        final id = _state.projectCursor;
        if (id != null && id != _state.project.id) _projects.open(id);
      case AppPage.settings || AppPage.guide:
        break;
    }
  }

  /// At the end of a row it goes round, so every push moves something.
  void _moveAlongRow(int direction) {
    final column = _state.selected.pad % _padsPerRow;
    _movePad((column + direction) % _padsPerRow - column);
  }

  void _moveSound(int direction) {
    final list = _state.sounds;
    final current = _state.soundCursor ?? _state.pad.sampleId;
    final at = list.indexWhere((sound) => sound.id == current);
    final next = list[(at + direction).clamp(0, list.length - 1)].id;
    _state.update(() => _state.soundCursor = next);
    _sounds.preview(next);
  }

  void _movePad(int offset) {
    final pad = (_state.selected.pad + offset) % padsPerGroup;
    _actions.selectPad((group: _state.selected.group, pad: pad));
  }

  void _moveProject(int direction) {
    final list = _state.projects;
    if (list.isEmpty) return;
    final at = list.indexWhere((item) => item.id == _state.projectCursor);
    final next = at < 0 ? 0 : (at + direction).clamp(0, list.length - 1);
    _state.update(() => _state.projectCursor = list[next].id);
  }
}
