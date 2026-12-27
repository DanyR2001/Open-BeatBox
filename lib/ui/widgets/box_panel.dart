import 'package:material_ui/material_ui.dart';

import '../../application/sides.dart';
import '../../application/state.dart';
import '../../domain/controller.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import 'fields.dart';
import 'knobs.dart';
import 'pad_grid.dart';
import 'stick.dart';

/// Joystick and knobs, the upper part of the front panel.
class BoxControls extends StatelessWidget {
  const BoxControls({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      StickPad(),
      SizedBox(width: 10),
      Expanded(child: Knobs()),
    ],
  );
}

/// The front panel of the BeatBox, showing what each control does right now.
class BoxPanel extends StatelessWidget {
  const BoxPanel({required this.controls, super.key});

  /// Low screens have no room for joystick and knobs above the pads.
  final bool controls;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(8),
    child: Column(
      spacing: 6,
      children: [
        if (controls) const BoxControls(),
        const _PadModes(),
        const Expanded(
          child: Row(
            spacing: 6,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 78, child: _SideButtons()),
              Expanded(child: PadGrid()),
            ],
          ),
        ),
      ],
    ),
  );
}

enum _PadMode { sounds, levels, punch }

/// What the pads do: their own sounds, sixteen strengths of one sound, or effects.
class _PadModes extends StatelessWidget {
  const _PadModes();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.padShortcut == PadShortcut.punch
        ? _PadMode.punch
        : state.levels
        ? _PadMode.levels
        : _PadMode.sounds,
    (context, studio, mode) => Tabs(
      options: _PadMode.values,
      isOn: (option) => option == mode,
      nameOf: (option) => switch (option) {
        _PadMode.sounds => Strings.padSounds,
        _PadMode.levels => Strings.padLevels,
        _PadMode.punch => Strings.padPunch,
      },
      dense: true,
      onChosen: (mode) => studio.state.update(() {
        studio.state
          ..levels = mode == _PadMode.levels
          ..padShortcut = mode == _PadMode.punch ? PadShortcut.punch : null
          ..punches = const {};
      }),
    ),
  );
}

class _SideButtons extends StatelessWidget {
  const _SideButtons();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (
      [for (final command in sideCommands(state)) '$command'].join(),
      state.shift,
    ),
    (context, studio, view) {
      final (_, shift) = view;
      return Column(
        children: [
          for (final (button, command) in sideCommands(studio.state).indexed)
            Expanded(
              child: _SideButton(
                label: Strings.side(command),
                on: command.on,
                color: command.group == null
                    ? BoxColors.yellow
                    : BoxColors.groups[command.group!],
                onPressed: () {
                  final shortcut = command.action.shortcut;
                  if (shortcut != null) {
                    studio.actions.setPadShortcut(command.on ? null : shortcut);
                    return;
                  }
                  studio
                    ..control(SideEvent(button, pressed: true))
                    ..control(SideEvent(button, pressed: false));
                },
              ),
            ),
          Expanded(
            child: _SideButton(
              label: Strings.shift,
              on: shift,
              color: BoxColors.paper,
              onPressed: () => studio.control(ShiftEvent(pressed: !shift)),
            ),
          ),
        ],
      );
    },
  );
}

class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.label,
    required this.on,
    required this.color,
    required this.onPressed,
  });
  final String label;
  final bool on;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Semantics(
      toggled: on,
      child: Material(
        color: on ? color : BoxColors.boardLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: BoxColors.ink, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: printed.copyWith(
                fontSize: 14,
                color: on && color.computeLuminance() < 0.4
                    ? Colors.white
                    : BoxColors.ink,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
