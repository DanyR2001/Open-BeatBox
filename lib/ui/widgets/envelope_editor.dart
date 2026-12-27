import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/project.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import 'fields.dart';

/// Time the sound is held in the drawing, only so that the sustain has some width.
const _hold = 0.5;

/// Attack, decay, sustain and release of the selected pad, with a drawing of their shape.
class EnvelopeEditor extends StatelessWidget {
  const EnvelopeEditor({super.key});

  @override
  Widget build(BuildContext context) =>
      Watch((state) => state.pad, (context, studio, pad) {
        final edit = studio.actions.editSelectedPad;
        Widget slider(
          String label,
          double value,
          double largest,
          PadSettings Function(PadSettings pad, double value) change,
        ) => LabelledSlider(
          label: '$label: ${value.toStringAsFixed(2)}',
          value: value,
          max: largest,
          width: 220,
          onChanged: (value) => edit((pad) => change(pad, value)),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            SizedBox(
              height: 70,
              width: double.infinity,
              child: CustomPaint(painter: _EnvelopePainter(pad)),
            ),
            ControlRow(
              children: [
                slider(
                  Strings.attack,
                  pad.attack,
                  1,
                  (pad, value) => pad.copyWith(attack: value),
                ),
                slider(
                  Strings.decay,
                  pad.decay,
                  2,
                  (pad, value) => pad.copyWith(decay: value),
                ),
                slider(
                  Strings.sustain,
                  pad.sustain,
                  1,
                  (pad, value) => pad.copyWith(sustain: value),
                ),
                slider(
                  Strings.release,
                  pad.release,
                  2,
                  (pad, value) => pad.copyWith(release: value),
                ),
              ],
            ),
          ],
        );
      });
}

class _EnvelopePainter extends CustomPainter {
  _EnvelopePainter(this.pad);
  final PadSettings pad;

  @override
  void paint(Canvas canvas, Size size) {
    final PadSettings(:attack, :decay, :sustain, :release) = pad;
    final held = attack + decay + _hold;
    final end = max(0.01, held + release);
    Offset at(double time, double level) =>
        Offset(time / end * size.width, (1 - level) * (size.height - 4) + 2);
    final corners = [
      at(0, 0),
      at(attack, 1),
      at(attack + decay, sustain),
      at(held, sustain),
      at(end, 0),
    ];
    canvas.drawPath(
      Path()..addPolygon(corners, false),
      Paint()
        ..color = BoxColors.red
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_EnvelopePainter old) => old.pad != pad;
}
