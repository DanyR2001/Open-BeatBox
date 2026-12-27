import 'package:material_ui/material_ui.dart';

import '../../domain/clock.dart';
import '../../domain/pattern.dart';
import '../../domain/project.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/fields.dart';
import '../widgets/resample_panel.dart';
import '../widgets/step_grid.dart';

/// Patterns, step by step.
class SequencePage extends StatelessWidget {
  const SequencePage({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [_PatternPanel(), ResamplePanel()],
  );
}

class _PatternPanel extends StatelessWidget {
  const _PatternPanel();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.selected.group, state.group.activePattern),
    (context, studio, view) {
      final (group, pattern) = view;
      return Panel(
        title: '${Strings.pattern} ${groupName(group)}${pattern + 1}',
        children: [
          Tabs(
            options: List.generate(groupCount, (index) => index),
            isOn: (index) => index == group,
            nameOf: (index) => '${Strings.groupLabel} ${groupName(index)}',
            colorOf: (index) => BoxColors.groups[index],
            dense: true,
            onChosen: studio.actions.selectGroup,
          ),
          const _Patterns(),
          const _BarTools(),
          const StepGrid(),
          Watch(
            (state) => state.recording,
            (context, studio, recording) =>
                Text(recording ? Strings.writing : Strings.notWriting),
          ),
          const _WritingTools(),
          const _PatternTools(),
        ],
      );
    },
  );
}

class _Patterns extends StatelessWidget {
  const _Patterns();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (
      state.group.patterns,
      state.group.activePattern,
      state.queued[state.selected.group],
    ),
    (context, studio, view) {
      final (patterns, active, queued) = view;
      return Tabs(
        options: List.generate(patternsPerGroup, (index) => index),
        isOn: (index) => index == active || index == queued,
        // A dot marks the patterns that have notes.
        nameOf: (index) =>
            '${index + 1}${patterns[index].notes.isEmpty ? '' : ' •'}',
        colorOf: (index) => index == queued ? BoxColors.yellow : BoxColors.ink,
        dense: true,
        onChosen: studio.actions.selectPattern,
      );
    },
  );
}

class _BarTools extends StatelessWidget {
  const _BarTools();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.bar, state.pattern.bars, state.project),
    (context, studio, view) {
      final (bar, bars, _) = view;
      final history = studio.history;
      return ControlRow(
        children: [
          PressButton(
            label: Strings.previousBar,
            icon: Icons.arrow_back,
            onPressed: bar == 0 ? null : () => studio.actions.moveBar(-1),
          ),
          Text('${Strings.bar} ${bar + 1} / $bars'),
          PressButton(
            label: Strings.nextBar,
            icon: Icons.arrow_forward,
            onPressed: bar >= bars - 1 ? null : () => studio.actions.moveBar(1),
          ),
          PressButton(
            label: Strings.undo,
            icon: Icons.undo,
            onPressed: history.canUndo ? history.undo : null,
          ),
          PressButton(
            label: Strings.redo,
            icon: Icons.redo,
            onPressed: history.canRedo ? history.redo : null,
          ),
        ],
      );
    },
  );
}

/// How the next notes are written.
class _WritingTools extends StatelessWidget {
  const _WritingTools();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.grid, state.accent, state.project.swing),
    (context, studio, view) {
      final (grid, accent, swing) = view;
      return ControlRow(
        children: [
          Choice(
            label: Strings.gridLabel,
            value: grid,
            options: Grid.values,
            nameOf: Strings.grid,
            width: 150,
            onChanged: (grid) =>
                studio.state.update(() => studio.state.grid = grid),
          ),
          Tabs(
            options: Accent.values,
            isOn: (option) => option == accent,
            nameOf: Strings.accent,
            onChosen: studio.actions.setAccent,
          ),
          LabelledSlider(
            label: '${Strings.swing} ${swing.round()}%',
            min: straight,
            max: maxSwing,
            value: swing,
            onChanged: (swing) => studio.state.edit(
              (project) => project.copyWith(swing: swing.roundToDouble()),
            ),
          ),
        ],
      );
    },
  );
}

class _PatternTools extends StatelessWidget {
  const _PatternTools();

  @override
  Widget build(BuildContext context) => Watch(
    (state) =>
        (state.pattern.bars, state.switchAtLoop, state.follow, state.stepEntry),
    (context, studio, view) {
      final (bars, switchAtLoop, follow, stepEntry) = view;
      final state = studio.state;
      return ControlRow(
        children: [
          Choice(
            label: Strings.length,
            value: bars,
            options: patternLengths,
            nameOf: (bars) => '$bars',
            width: 150,
            onChanged: studio.actions.setPatternLength,
          ),
          Choice(
            label: Strings.switchAt,
            value: switchAtLoop,
            options: const [false, true],
            nameOf: (atLoop) =>
                atLoop ? Strings.switchAtLoop : Strings.switchAtBar,
            onChanged: (value) =>
                state.update(() => state.switchAtLoop = value),
          ),
          Check(
            label: Strings.follow,
            value: follow,
            onChanged: (value) => state.update(() => state.follow = value),
          ),
          Check(
            label: Strings.stepEntry,
            value: stepEntry,
            onChanged: (_) => studio.actions.toggleStepEntry(),
          ),
          OutlinedButton(
            onPressed: studio.actions.clearPattern,
            child: Text(Strings.clear),
          ),
        ],
      );
    },
  );
}
