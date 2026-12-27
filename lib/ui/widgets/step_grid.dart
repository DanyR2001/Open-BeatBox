import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/clock.dart';
import '../../domain/pattern.dart';
import '../../domain/project.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';

const _rowHeight = 30.0;
const _nameWidth = 84.0;
const _smallestCell = 18.0;

/// One bar of the pattern: a row for each pad and a column for each step of the grid.
class StepGrid extends StatelessWidget {
  const StepGrid({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox(width: _nameWidth, child: _Names()),
      Expanded(
        child: LayoutBuilder(
          builder: (context, size) =>
              Watch((state) => state.grid.columnTicks, (context, studio, step) {
                final columns = ticksPerBar ~/ step;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: max(size.maxWidth, columns * _smallestCell),
                    height: _rowHeight * padsPerGroup,
                    child: _Cells(step: step),
                  ),
                );
              }),
        ),
      ),
    ],
  );
}

class _Names extends StatelessWidget {
  const _Names();

  @override
  Widget build(
    BuildContext context,
  ) => Watch((state) => (state.selected, state.group.pads), (
    context,
    studio,
    view,
  ) {
    final (selected, pads) = view;
    return Column(
      children: [
        for (final (pad, settings) in pads.indexed)
          InkWell(
            onTap: () =>
                studio.actions.selectPad((group: selected.group, pad: pad)),
            child: Container(
              height: _rowHeight,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.centerLeft,
              color: pad == selected.pad ? BoxColors.boardLight : null,
              child: Text(
                '${printedNumber(pad)} '
                '${studio.state.soundName(settings.sampleId) ?? Strings.empty}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
      ],
    );
  });
}

class _Cells extends StatelessWidget {
  const _Cells({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.pattern, state.bar, state.selected),
    (context, studio, view) {
      final (pattern, bar, selected) = view;
      final start = bar * ticksPerBar;
      return GestureDetector(
        onTapUp: (tap) {
          final width = context.size?.width ?? 1;
          final at = tap.localPosition;
          final column = at.dx * ticksPerBar / width ~/ step;
          final pad = (at.dy ~/ _rowHeight).clamp(0, padsPerGroup - 1);
          studio.actions.toggleCell(start + column * step, pad);
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _NotesPainter(
                notes: pattern.between(start, start + ticksPerBar).toList(),
                start: start,
                step: step,
                selected: selected.pad,
                color: BoxColors.groups[selected.group],
              ),
            ),
            _Playhead(start: start, step: step),
          ],
        ),
      );
    },
  );
}

/// Shows where the music is. Kept apart so that the grid is not drawn again at every step.
class _Playhead extends StatelessWidget {
  const _Playhead({required this.start, required this.step});
  final int start;
  final int step;

  @override
  Widget build(BuildContext context) => Watch(
    (state) {
      final tick = state.playhead?[state.selected.group];
      if (tick == null || tick < start || tick >= start + ticksPerBar) {
        return null;
      }
      return (tick - start) ~/ step;
    },
    (context, studio, column) => IgnorePointer(
      child: CustomPaint(
        painter: _PlayheadPainter(column, ticksPerBar ~/ step),
      ),
    ),
  );
}

class _PlayheadPainter extends CustomPainter {
  _PlayheadPainter(this.column, this.columns);
  final int? column;
  final int columns;

  @override
  void paint(Canvas canvas, Size size) {
    final column = this.column;
    if (column == null) return;
    final width = size.width / columns;
    canvas.drawRect(
      Rect.fromLTWH(column * width, 0, width, size.height),
      Paint()..color = BoxColors.yellow.withValues(alpha: 0.4),
    );
  }

  @override
  bool shouldRepaint(_PlayheadPainter old) =>
      old.column != column || old.columns != columns;
}

class _NotesPainter extends CustomPainter {
  _NotesPainter({
    required this.notes,
    required this.start,
    required this.step,
    required this.selected,
    required this.color,
  });
  final List<Note> notes;
  final int start;
  final int step;
  final int selected;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final perTick = size.width / ticksPerBar;
    final cell = step * perTick;
    canvas.drawRect(
      Rect.fromLTWH(0, selected * _rowHeight, size.width, _rowHeight),
      Paint()..color = BoxColors.boardLight,
    );
    final thin = Paint()..color = BoxColors.boardLight;
    final strong = Paint()
      ..color = BoxColors.boardEdge
      ..strokeWidth = 2;
    for (var row = 0; row <= padsPerGroup; row++) {
      final y = row * _rowHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
    }
    for (var tick = 0; tick <= ticksPerBar; tick += step) {
      final x = tick * perTick;
      final beat = tick % ticksPerBeat == 0;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        beat ? strong : thin,
      );
    }
    for (final note in notes) {
      final accent = Accent.of(note.velocity);
      final inset = accent == Accent.soft ? 8.0 : 4.0;
      final body = Rect.fromLTWH(
        (note.tick - start) * perTick + 2,
        note.pad * _rowHeight + inset,
        max(6, cell - 4),
        _rowHeight - inset * 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(4)),
        Paint()..color = accent == Accent.loud ? BoxColors.ink : color,
      );
    }
  }

  @override
  bool shouldRepaint(_NotesPainter old) => true;
}
