import 'package:material_ui/material_ui.dart';

import '../../application/studio.dart';
import '../../domain/pattern.dart';
import '../../domain/project.dart';
import '../../domain/song.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/fields.dart';

class SongPage extends StatelessWidget {
  const SongPage({super.key});

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (
      state.project.scenes,
      state.sceneCursor,
      state.scene,
      state.playing && state.songMode,
      // Whether each pattern is empty is written next to its number.
      state.project.groups,
    ),
    (context, studio, view) {
      final (scenes, cursor, heard, playing, _) = view;
      return Panel(
        title: Strings.scene,
        children: [
          Text(Strings.songHint),
          ControlRow(
            children: [
              PressButton(
                label: playing ? Strings.stopSong : Strings.playSong,
                on: playing,
                color: BoxColors.green,
                onPressed: scenes.isEmpty
                    ? null
                    : playing
                    ? studio.actions.stop
                    : () => studio.actions.playSong(0),
              ),
              PressButton(
                label: Strings.addScene,
                onPressed: scenes.length < maxScenes
                    ? studio.actions.addScene
                    : null,
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (index, scene) in scenes.indexed)
                _SceneCard(
                  key: ValueKey(scene.id),
                  studio: studio,
                  index: index,
                  scene: scene,
                  isLast: index == scenes.length - 1,
                  isHeard: index == heard,
                  isCursor: index == cursor,
                ),
            ],
          ),
        ],
      );
    },
  );
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({
    required this.studio,
    required this.index,
    required this.scene,
    required this.isLast,
    required this.isHeard,
    required this.isCursor,
    super.key,
  });
  final Studio studio;
  final int index;
  final Scene scene;
  final bool isLast;
  final bool isHeard;
  final bool isCursor;

  @override
  Widget build(BuildContext context) {
    final actions = studio.actions;
    return Container(
      width: 250,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isHeard ? BoxColors.yellow : BoxColors.boardLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCursor ? BoxColors.red : BoxColors.ink,
          width: isCursor ? 3 : 1.5,
        ),
      ),
      child: Column(
        spacing: 10,
        children: [
          Row(
            children: [
              Expanded(child: SmallTitle('${Strings.scene} ${index + 1}')),
              PressButton(
                label: Strings.playFromHere,
                icon: Icons.play_arrow,
                onPressed: () => actions.playSong(index),
              ),
            ],
          ),
          Choice(
            label: Strings.bars,
            value: scene.bars,
            options: patternLengths,
            nameOf: (bars) => '$bars',
            onChanged: (bars) =>
                actions.editScene(index, (scene) => scene.copyWith(bars: bars)),
          ),
          for (var group = 0; group < groupCount; group++) _pattern(group),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: Strings.moveEarlier,
                icon: const Icon(Icons.arrow_back),
                onPressed: index == 0
                    ? null
                    : () => actions.moveScene(index, -1),
              ),
              IconButton(
                tooltip: Strings.moveLater,
                icon: const Icon(Icons.arrow_forward),
                onPressed: isLast ? null : () => actions.moveScene(index, 1),
              ),
              IconButton(
                tooltip: Strings.duplicate,
                icon: const Icon(Icons.copy),
                onPressed: () => actions.duplicateScene(index),
              ),
              IconButton(
                tooltip: Strings.remove,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => actions.removeScene(index),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pattern(int group) {
    final patterns = studio.state.project.groups[group].patterns;
    return Choice<int?>(
      label: '${Strings.groupLabel} ${groupName(group)}',
      value: scene.patterns.elementAtOrNull(group),
      options: [null, for (var i = 0; i < patternsPerGroup; i++) i],
      nameOf: (pattern) => pattern == null
          ? Strings.silence
          : patterns[pattern].notes.isEmpty
          ? '${pattern + 1} (${Strings.empty.toLowerCase()})'
          : '${pattern + 1}',
      onChanged: (pattern) => studio.actions.editScene(
        index,
        (scene) => scene.copyWith(
          patterns: [
            for (var i = 0; i < groupCount; i++)
              i == group ? pattern : scene.patterns.elementAtOrNull(i),
          ],
        ),
      ),
    );
  }
}
