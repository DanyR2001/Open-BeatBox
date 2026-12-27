import 'package:material_ui/material_ui.dart';

import '../../domain/project.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/fields.dart';

class MixerPage extends StatelessWidget {
  const MixerPage({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var group = 0; group < groupCount; group++) _GroupStrip(group),
      const _MasterStrip(),
    ],
  );
}

String _percent(double value) => '${(value * 100).round()}';

class _GroupStrip extends StatelessWidget {
  const _GroupStrip(this.index);
  final int index;

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.project.groups[index], state.selected.group == index),
    (context, studio, view) {
      final (group, selected) = view;
      void edit(Group Function(Group group) change) =>
          studio.state.edit((project) => project.editGroup(index, change));
      return Panel(
        title: '${Strings.groupLabel} ${groupName(index)}',
        children: [
          Container(height: 6, color: BoxColors.groups[index]),
          ControlRow(
            children: [
              LabelledSlider(
                label: '${Strings.volume}: ${_percent(group.volume)}',
                value: group.volume,
                onChanged: (value) =>
                    edit((group) => group.copyWith(volume: value)),
              ),
              LabelledSlider(
                label: '${Strings.pan}: ${_percent(group.pan)}',
                min: -1,
                value: group.pan,
                // An even number of stops, so that the centre is one of them.
                divisions: 40,
                onChanged: (value) =>
                    edit((group) => group.copyWith(pan: value)),
              ),
              Check(
                label: Strings.mute,
                value: group.muted,
                onChanged: (_) => studio.actions.toggleMute(index),
              ),
            ],
          ),
          ControlRow(
            children: [
              for (final (slot, effect) in group.effects.indexed)
                EffectEditor(
                  label: Strings.effectNumber(slot),
                  slot: effect,
                  onChanged: (change) => studio.state.edit(
                    (project) =>
                        project.editEffect((group: index, slot: slot), change),
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}

class _MasterStrip extends StatelessWidget {
  const _MasterStrip();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.project.masterVolume, state.project.masterEffects),
    (context, studio, view) {
      final (volume, effects) = view;
      return Panel(
        title: 'Master',
        children: [
          LabelledSlider(
            label: '${Strings.volume}: ${_percent(volume)}',
            value: volume,
            onChanged: (value) => studio.state.edit(
              (project) => project.copyWith(masterVolume: value),
            ),
          ),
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
      );
    },
  );
}
