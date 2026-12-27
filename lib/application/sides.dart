import '../domain/pattern.dart';
import '../domain/project.dart';
import 'state.dart';

enum SideAction {
  selectGroup,
  muteGroup,
  play,
  stop,
  record,
  loop,
  choke,
  roll,
  metronome,
  steps,
  undo,
  redo,
  tap,
  soft,
  normal,
  loud,
  length,
  pattern,
  group;

  /// What the pads do while the button is held, if it is one of those buttons.
  PadShortcut? get shortcut => switch (this) {
    length => PadShortcut.length,
    pattern => PadShortcut.pattern,
    group => PadShortcut.group,
    _ => null,
  };
}

/// [on] is shown as lit on screen. [group] is for the actions on one group.
typedef SideCommand = ({SideAction action, bool on, int? group});

/// A few buttons do one thing when tapped and another when held together with a pad.
/// A tap can only be told apart when the button comes back up.
PadShortcut? holdOf(int button, AppState state) {
  if (state.shift) return null;
  if (button == 6) return PadShortcut.punch;
  if (button == 5 && state.page == AppPage.sample) return PadShortcut.sample;
  return null;
}

/// What the seven side buttons do right now. Both the box and the screen read this.
List<SideCommand> sideCommands(AppState state) {
  SideCommand command(SideAction action, {bool on = false, int? group}) =>
      (action: action, on: on, group: group);
  final play = command(SideAction.play, on: state.playing);
  final record = command(SideAction.record, on: state.recording);

  if (state.page == AppPage.sequence) {
    if (state.shift) {
      return [
        command(SideAction.tap),
        command(SideAction.redo),
        record,
        command(SideAction.soft, on: state.accent == Accent.soft),
        command(SideAction.normal, on: state.accent == Accent.normal),
        command(SideAction.loud, on: state.accent == Accent.loud),
        command(SideAction.undo),
      ];
    }
    bool held(PadShortcut shortcut) => state.padShortcut == shortcut;
    return [
      play,
      command(SideAction.stop),
      record,
      command(SideAction.length, on: held(PadShortcut.length)),
      command(SideAction.pattern, on: held(PadShortcut.pattern)),
      command(SideAction.group, on: held(PadShortcut.group)),
      command(SideAction.steps, on: state.stepEntry),
    ];
  }
  return [
    for (var group = 0; group < groupCount; group++)
      state.shift
          ? command(
              SideAction.muteGroup,
              group: group,
              on: state.project.groups[group].muted,
            )
          : command(
              SideAction.selectGroup,
              group: group,
              on: state.selected.group == group,
            ),
    if (state.shift) ...[
      record,
      command(SideAction.roll, on: state.roll),
      command(SideAction.metronome, on: state.metronome != MetronomeMode.off),
    ] else ...[
      play,
      command(SideAction.loop, on: state.pad.loop),
      command(SideAction.choke, on: state.pad.choke > 0),
    ],
  ];
}
