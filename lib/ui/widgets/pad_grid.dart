import 'package:material_ui/material_ui.dart';

import '../../application/actions.dart';
import '../../application/state.dart';
import '../../domain/controller.dart';
import '../../domain/effects.dart';
import '../../domain/pattern.dart';
import '../../domain/project.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';

const _side = 4;

/// The sixteen pads. Several fingers can play at once, and a pad sounds when it is touched, not
/// when it is let go.
class PadGrid extends StatelessWidget {
  const PadGrid({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var row = _side - 1; row >= 0; row--)
        Expanded(
          child: Row(
            children: [
              for (var column = 0; column < _side; column++)
                Expanded(child: _Pad(row * _side + column)),
            ],
          ),
        ),
    ],
  );
}

typedef _Face = ({String label, bool lit});

/// What a pad would do if it were pressed now.
_Face _faceOf(AppState state, int pad) {
  final group = state.group;
  final index = flipRows(pad);
  switch (state.padShortcut) {
    case PadShortcut.pattern:
      return (label: '${index + 1}', lit: group.activePattern == index);
    case PadShortcut.punch:
      final effect = PunchEffect.values.elementAtOrNull(index);
      return effect == null
          ? (label: '', lit: false)
          : (label: Strings.punch(effect), lit: state.punches.contains(effect));
    case PadShortcut.group:
      return (
        label: index < groupCount ? groupName(index) : '',
        lit: state.selected.group == index,
      );
    case PadShortcut.length:
      final bars = patternLengths.elementAtOrNull(index);
      return (label: '${bars ?? ''}', lit: bars == state.pattern.bars);
    case PadShortcut.sample || null:
      break;
  }
  if (state.page == AppPage.sequence && state.stepEntry) {
    final step = stepOfPad(state, index);
    if (step == null) return (label: '', lit: false);
    final notes = state.pattern.between(step.tick, step.tick + step.size);
    return (
      label: '${index + 1}',
      lit: notes.any((note) => note.pad == state.selected.pad),
    );
  }
  final played = state.lit.contains(
    (group: state.selected.group, pad: pad).key,
  );
  if (state.levels) {
    final share = levelVelocity(pad) / Accent.loud.velocity;
    return (label: '${(share * 100).round()}%', lit: played);
  }
  final melodic = group.melodic;
  final source = melodic.enabled ? melodic.source : pad;
  final name = state.soundName(group.pads[source].sampleId);
  if (melodic.enabled && name != null) {
    final note = melodic.root + melodic.scale.semitones(pad);
    return (label: noteName(note), lit: played);
  }
  return (label: name ?? '', lit: played);
}

class _Pad extends StatefulWidget {
  const _Pad(this.pad);
  final int pad;

  @override
  State<_Pad> createState() => _PadState();
}

class _PadState extends State<_Pad> {
  final _fingers = <int>{};

  void _send({required bool pressed}) =>
      StudioScope.of(context).control(PadEvent(widget.pad, pressed: pressed));

  void _down(PointerDownEvent event) {
    _fingers.add(event.pointer);
    if (_fingers.length == 1) _send(pressed: true);
  }

  void _up(PointerEvent event) {
    if (_fingers.remove(event.pointer) && _fingers.isEmpty) {
      _send(pressed: false);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    key: ValueKey('pad-${widget.pad}'),
    behavior: HitTestBehavior.opaque,
    onPointerDown: _down,
    onPointerUp: _up,
    onPointerCancel: _up,
    child: Watch(
      (state) => (
        face: _faceOf(state, widget.pad),
        group: state.selected.group,
        selected: state.selected.pad == widget.pad,
      ),
      (context, studio, view) {
        final color = BoxColors.groups[view.group];
        final number = printedNumber(widget.pad);
        final (:label, :lit) = view.face;
        return Semantics(
          button: true,
          label: '${Strings.pads} $number: $label',
          excludeSemantics: true,
          onTap: () {
            _send(pressed: true);
            _send(pressed: false);
          },
          child: Container(
            margin: const EdgeInsets.all(3),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: lit ? Color.lerp(color, Colors.white, 0.65) : color,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: view.selected ? BoxColors.paper : BoxColors.ink,
                width: view.selected ? 4 : 2,
              ),
            ),
            child: Stack(
              children: [
                Text(
                  '$number',
                  style: printed.copyWith(
                    fontSize: 12,
                    color: _inkOn(color, lit),
                  ),
                ),
                Center(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: printed.copyWith(
                      fontSize: 15,
                      height: 1,
                      color: _inkOn(color, lit),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Color _inkOn(Color color, bool lit) =>
    lit || color == BoxColors.yellow ? BoxColors.ink : Colors.white;
