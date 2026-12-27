import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../application/knobs.dart';
import '../../application/state.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import 'fields.dart';

/// How far a finger travels from one end of a knob to the other.
const _travel = 220.0;

/// The four knobs, and what they control now.
class Knobs extends StatelessWidget {
  const Knobs({super.key});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Watch(
        (state) => (
          state.project,
          state.shift,
          state.knobPage,
          state.selected,
          state.page,
        ),
        (context, studio, _) => Row(
          children: [
            for (final (index, knob) in currentKnobs(studio.state).indexed)
              Expanded(
                child: _Dial(
                  knob: knob,
                  onChanged: (value) => studio.state.setKnob(index, value),
                  onPressed: () => studio.state.pressKnob(index),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 4),
      Watch(
        (state) => state.knobPage,
        (context, studio, page) => Tabs(
          options: KnobPage.values,
          isOn: (option) => option == page,
          nameOf: Strings.knobPage,
          dense: true,
          onChosen: (page) =>
              studio.state.update(() => studio.state.knobPage = page),
        ),
      ),
    ],
  );
}

class _Dial extends StatefulWidget {
  const _Dial({
    required this.knob,
    required this.onChanged,
    required this.onPressed,
  });
  final Knob knob;
  final ValueChanged<double> onChanged;
  final VoidCallback onPressed;

  @override
  State<_Dial> createState() => _DialState();
}

class _DialState extends State<_Dial> {
  /// Kept apart, because a rounded value would swallow small movements.
  double _value = 0;

  void _start(DragStartDetails _) => _value = widget.knob.value;

  void _turn(double pixels) {
    _value = (_value + pixels / _travel).clamp(0, 1);
    widget.onChanged(_value);
  }

  @override
  Widget build(BuildContext context) {
    final knob = widget.knob;
    final label = Strings.knob(knob);
    return Semantics(
      label: label,
      value: '${(knob.value * 100).round()}%',
      increasedValue: '${(min(1, knob.value + 0.05) * 100).round()}%',
      decreasedValue: '${(max(0, knob.value - 0.05) * 100).round()}%',
      excludeSemantics: true,
      onIncrease: () => widget.onChanged(min(1, knob.value + 0.05)),
      onDecrease: () => widget.onChanged(max(0, knob.value - 0.05)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: widget.onPressed,
        onVerticalDragStart: _start,
        onVerticalDragUpdate: (drag) => _turn(-drag.delta.dy),
        onHorizontalDragStart: _start,
        onHorizontalDragUpdate: (drag) => _turn(drag.delta.dx),
        child: Opacity(
          opacity: knob.dimmed ? 0.45 : 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 46,
                child: CustomPaint(painter: _DialPainter(knob.value)),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: printed.copyWith(fontSize: 13),
              ),
              Text(knob.display, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.value);
  final double value;

  static const _from = pi * 0.75;
  static const _sweep = pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final arc = Rect.fromCircle(center: centre, radius: radius - 3);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(arc, _from, _sweep, false, line..color = BoxColors.boardEdge)
      ..drawArc(arc, _from, _sweep * value, false, line..color = BoxColors.red)
      ..drawCircle(centre, radius - 9, Paint()..color = BoxColors.ink);
    final angle = _from + _sweep * value;
    final hand = Offset(cos(angle), sin(angle));
    canvas.drawLine(
      centre + hand * (radius - 18),
      centre + hand * (radius - 11),
      line
        ..color = BoxColors.paper
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.value != value;
}
