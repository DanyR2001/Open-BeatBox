import 'package:material_ui/material_ui.dart';

import '../../domain/clock.dart';
import '../../domain/project.dart';
import '../../domain/scales.dart';
import '../scope.dart';
import '../strings.dart';
import '../widgets/fields.dart';

/// The selected pad, its group, and what bends everything.
class PerformPage extends StatelessWidget {
  const PerformPage({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [_PadPanel(), _GroupPanel(), _MasterPanel()],
  );
}

class _PadPanel extends StatelessWidget {
  const _PadPanel();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.selected, state.pad, state.sounds),
    (context, studio, view) {
      final (selected, pad, sounds) = view;
      final edit = studio.actions.editSelectedPad;
      return Panel(
        title:
            '${Strings.pads} ${groupName(selected.group)}'
            '${printedNumber(selected.pad)}',
        children: [
          ControlRow(
            children: [
              Choice(
                label: Strings.chooseSound,
                value: pad.sampleId,
                options: [null, for (final sound in sounds) sound.id],
                nameOf: (id) => studio.state.soundName(id) ?? Strings.empty,
                onChanged: (id) => edit((pad) => pad.withSample(id)),
              ),
              Choice(
                label: Strings.whenPressed,
                value: pad.gate,
                options: const [false, true],
                nameOf: (gate) => gate ? Strings.gate : Strings.oneShot,
                onChanged: (gate) => edit((pad) => pad.copyWith(gate: gate)),
              ),
              Choice(
                label: Strings.choke,
                value: pad.choke,
                options: List.generate(chokeGroups + 1, (index) => index),
                nameOf: (choke) => choke == 0 ? Strings.chokeNone : '$choke',
                width: 110,
                onChanged: (choke) => edit((pad) => pad.copyWith(choke: choke)),
              ),
              Check(
                label: Strings.loop,
                value: pad.loop,
                onChanged: (loop) => edit((pad) => pad.copyWith(loop: loop)),
              ),
            ],
          ),
          Text(Strings.chokeHint),
        ],
      );
    },
  );
}

class _GroupPanel extends StatelessWidget {
  const _GroupPanel();

  @override
  Widget build(BuildContext context) => Watch(
    (state) =>
        (state.selected, state.group.melodic, state.roll, state.rollRate),
    (context, studio, view) {
      final (selected, melodic, roll, rollRate) = view;
      void edit(Melodic Function(Melodic melodic) change) => studio.state.edit(
        (project) => project.editGroup(
          selected.group,
          (group) => group.copyWith(melodic: change(group.melodic)),
        ),
      );
      return Panel(
        title: '${Strings.groupLabel} ${groupName(selected.group)}',
        children: [
          Check(
            label: Strings.melodic,
            value: melodic.enabled,
            onChanged: (enabled) => edit(
              (melodic) =>
                  melodic.copyWith(enabled: enabled, source: selected.pad),
            ),
          ),
          if (melodic.enabled) ...[
            ControlRow(
              children: [
                LabelledSlider(
                  label: '${Strings.root}: ${noteName(melodic.root)}',
                  min: -24,
                  max: 12,
                  divisions: 36,
                  value: melodic.root.toDouble(),
                  onChanged: (root) =>
                      edit((melodic) => melodic.copyWith(root: root.round())),
                ),
                Choice(
                  label: Strings.scaleLabel,
                  value: melodic.scale,
                  options: Scale.values,
                  nameOf: Strings.scale,
                  onChanged: (scale) =>
                      edit((melodic) => melodic.copyWith(scale: scale)),
                ),
              ],
            ),
            Text(Strings.scaleHint),
          ],
          SmallTitle(Strings.roll),
          ControlRow(
            children: [
              Check(
                label: Strings.rollHint,
                value: roll,
                onChanged: (_) => studio.actions.toggleRoll(),
              ),
              Tabs(
                options: Grid.rolls,
                isOn: (rate) => rate == rollRate,
                nameOf: (rate) => rate.id,
                dense: true,
                onChosen: studio.actions.setRollRate,
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _MasterPanel extends StatelessWidget {
  const _MasterPanel();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.project.masterEffects,
    (context, studio, effects) => Panel(
      title: Strings.masterEffects,
      children: [
        Text(Strings.stickHint),
        ControlRow(
          children: [
            for (final (index, slot) in effects.indexed)
              EffectEditor(
                label: Strings.stickAxes[index],
                slot: slot,
                onChanged: (change) => studio.state.edit(
                  (project) =>
                      project.editEffect((group: null, slot: index), change),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
