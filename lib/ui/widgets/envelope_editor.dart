import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/envelope.dart';
import '../../domain/project.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import 'fields.dart';
import 'handle_drag.dart';

/// What an envelope moves.
enum EnvelopeTarget { volume, filter, pitch }

/// How the volume, the filter and the pitch of the selected pad move after a hit.
class EnvelopeEditor extends StatefulWidget {
  const EnvelopeEditor({super.key});

  @override
  State<EnvelopeEditor> createState() => _EnvelopeEditorState();
}

class _EnvelopeEditorState extends State<EnvelopeEditor> {
  EnvelopeTarget _target = EnvelopeTarget.volume;

  @override
  Widget build(BuildContext context) =>
      Watch((state) => state.pad, (context, studio, pad) {
        final edit = studio.actions.editSelectedPad;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Text(Strings.presets),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final preset in EnvelopePreset.values)
                  PressButton(
                    label: Strings.preset(preset),
                    dense: true,
                    onPressed: () => edit(preset.applyTo),
                  ),
              ],
            ),
            Tabs(
              options: EnvelopeTarget.values,
              isOn: (target) => target == _target,
              nameOf: Strings.envelopeTarget,
              onChosen: (target) => setState(() => _target = target),
            ),
            ...switch (_target) {
              EnvelopeTarget.volume => _volume(pad, edit),
              EnvelopeTarget.filter => _filter(pad.filter, edit),
              EnvelopeTarget.pitch => _pitch(pad.bend, edit),
            },
          ],
        );
      });

  List<Widget> _volume(PadSettings pad, _Edit edit) => [
    _VolumeGraph(pad: pad, edit: edit),
    Text(Strings.envelopeHint),
    ControlRow(
      children: [
        _TimeSlider(
          Strings.attack,
          pad.attack,
          (value) => edit((pad) => pad.copyWith(attack: value)),
        ),
        _TimeSlider(
          Strings.hold,
          pad.hold,
          (value) => edit((pad) => pad.copyWith(hold: value)),
        ),
        _TimeSlider(
          Strings.decay,
          pad.decay,
          (value) => edit((pad) => pad.copyWith(decay: value)),
        ),
        _PartSlider(
          Strings.sustain,
          pad.sustain,
          (value) => edit((pad) => pad.copyWith(sustain: value)),
        ),
        _TimeSlider(
          Strings.release,
          pad.release,
          (value) => edit((pad) => pad.copyWith(release: value)),
        ),
        _PartSlider(
          Strings.curve,
          pad.curve,
          (value) => edit((pad) => pad.copyWith(curve: value)),
        ),
        Check(
          label: Strings.gate,
          value: pad.gate,
          onChanged: (gate) => edit((pad) => pad.copyWith(gate: gate)),
        ),
      ],
    ),
    if (!pad.gate) Text(Strings.releaseHint),
  ];

  List<Widget> _filter(PadFilter filter, _Edit edit) {
    void change(PadFilter filter) =>
        edit((pad) => pad.copyWith(filter: filter));
    return [
      Tabs(
        options: FilterKind.values,
        isOn: (kind) => kind == filter.kind,
        nameOf: Strings.filterKind,
        dense: true,
        onChosen: (kind) => change(filter.copyWith(kind: kind)),
      ),
      Text(Strings.filterHint),
      if (filter.kind != FilterKind.off) ...[
        _Graph([
          for (final time in _times)
            (filter.cutoff + filter.amount * _filterAt(filter, time)).clamp(
              0.0,
              1.0,
            ),
        ]),
        ControlRow(
          children: [
            LabelledSlider(
              label: '${Strings.cutoff}: ${_hertz(filter.cutoff)}',
              value: filter.cutoff,
              width: 220,
              onChanged: (value) => change(filter.copyWith(cutoff: value)),
            ),
            _PartSlider(
              Strings.resonance,
              filter.resonance,
              (value) => change(filter.copyWith(resonance: value)),
            ),
            LabelledSlider(
              label: '${Strings.movement}: ${(filter.amount * 100).round()}%',
              value: filter.amount,
              min: -1,
              divisions: 40,
              width: 220,
              onChanged: (value) => change(filter.copyWith(amount: value)),
            ),
            _TimeSlider(
              Strings.attack,
              filter.attack,
              (value) => change(filter.copyWith(attack: value)),
            ),
            _TimeSlider(
              Strings.decay,
              filter.decay,
              (value) => change(filter.copyWith(decay: value)),
            ),
            _PartSlider(
              Strings.sustain,
              filter.sustain,
              (value) => change(filter.copyWith(sustain: value)),
            ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _pitch(PitchBend bend, _Edit edit) {
    void change(PitchBend bend) => edit((pad) => pad.copyWith(bend: bend));
    final semitones = bend.semitones.round();
    return [
      Text(Strings.bendHint),
      _Graph([
        for (final time in _times)
          0.5 +
              bend.semitones /
                  PitchBend.furthest /
                  2 *
                  (time < bend.time ? pow(1 - time / bend.time, 3) : 0),
      ]),
      ControlRow(
        children: [
          LabelledSlider(
            label: '${Strings.bendFrom}: ${semitones > 0 ? '+' : ''}$semitones',
            value: bend.semitones,
            min: -PitchBend.furthest,
            max: PitchBend.furthest,
            divisions: 2 * PitchBend.furthest.round(),
            onChanged: (value) => change(bend.copyWith(semitones: value)),
          ),
          _TimeSlider(
            Strings.bendTime,
            bend.time,
            (value) => change(bend.copyWith(time: value)),
          ),
        ],
      ),
    ];
  }
}

typedef _Edit = void Function(PadSettings Function(PadSettings pad) change);

/// Moments drawn in a graph, from the hit to two seconds later.
final _times = List.generate(161, (index) => index / 80);

double _filterAt(PadFilter filter, double time) {
  final PadFilter(:attack, :decay, :sustain) = filter;
  if (time < attack) return time / attack;
  if (time < attack + decay) {
    return 1 - (1 - sustain) * (time - attack) / decay;
  }
  return sustain;
}

String _hertz(double cutoff) {
  final hertz = hertzOf(cutoff);
  return hertz < 1000
      ? '${hertz.round()} Hz'
      : '${(hertz / 1000).toStringAsFixed(1)} kHz';
}

class _TimeSlider extends StatelessWidget {
  const _TimeSlider(this.label, this.seconds, this.onChanged);
  final String label;
  final double seconds;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => LabelledSlider(
    label: seconds < 1
        ? '$label: ${(seconds * 1000).round()} ms'
        : '$label: ${seconds.toStringAsFixed(2)} s',
    value: placeOfStage(seconds),
    width: 220,
    onChanged: (place) => onChanged(stageAt(place)),
  );
}

class _PartSlider extends StatelessWidget {
  const _PartSlider(this.label, this.value, this.onChanged);
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => LabelledSlider(
    label: '$label: ${(value * 100).round()}%',
    value: value,
    width: 220,
    onChanged: onChanged,
  );
}

const _graphHeight = 130.0;
const _margin = 12.0;

/// A line from the left to the right, with heights from 0 to 1.
class _Graph extends StatelessWidget {
  const _Graph(this.heights);
  final List<double> heights;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, _graphHeight),
    painter: _GraphPainter((size) {
      final tall = size.height - 2 * _margin;
      return [
        for (final (index, height) in heights.indexed)
          Offset(
            index / (heights.length - 1) * size.width,
            _margin + (1 - height) * tall,
          ),
      ];
    }, const []),
  );
}

enum _Point { attack, decay, release }

/// The volume, with points to drag. Each stage has its own share of the width, so no stage
/// pushes the others off the drawing.
class _VolumeGraph extends StatelessWidget {
  const _VolumeGraph({required this.pad, required this.edit});
  final PadSettings pad;
  final _Edit edit;

  static const _shares = (attack: 0.22, hold: 0.16, decay: 0.26, sustain: 0.1);
  static const _releaseShare = 0.22;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final wide = size.maxWidth - 2 * _margin;
      const tall = _graphHeight - 2 * _margin;
      double y(double level) => _margin + (1 - level) * tall;

      final risen = _margin + placeOfStage(pad.attack) * _shares.attack * wide;
      final held = risen + placeOfStage(pad.hold) * _shares.hold * wide;
      final fallen = held + placeOfStage(pad.decay) * _shares.decay * wide;
      final released = fallen + _shares.sustain * wide;
      final ended = released + placeOfStage(pad.release) * _releaseShare * wide;
      final points = {
        _Point.attack: Offset(risen, y(1)),
        _Point.decay: Offset(fallen, y(pad.sustain)),
        _Point.release: Offset(ended, y(0)),
      };

      const parts = 24;
      final line = [
        for (var i = 0; i <= parts; i++)
          Offset(
            _margin + (risen - _margin) * i / parts,
            y(1 - easedFall(i / parts, pad.curve)),
          ),
        for (var i = 0; i <= parts; i++)
          Offset(
            held + (fallen - held) * i / parts,
            y(
              pad.sustain + (1 - pad.sustain) * easedFall(i / parts, pad.curve),
            ),
          ),
        for (var i = 0; i <= parts; i++)
          Offset(
            released + (ended - released) * i / parts,
            y(pad.sustain * easedFall(i / parts, 0.5)),
          ),
      ];

      return HandleDrag<_Point>(
        handleAt: (place) {
          final near = points.entries.reduce(
            (a, b) => (a.value - place).distance <= (b.value - place).distance
                ? a
                : b,
          );
          return (near.value - place).distance < 34 ? near.key : null;
        },
        onDrag: (point, place) {
          double time(double from, double share) =>
              stageAt((place.dx - from) / (share * wide));
          final level = (1 - (place.dy - _margin) / tall).clamp(0.0, 1.0);
          edit(
            (pad) => switch (point) {
              _Point.attack => pad.copyWith(
                attack: time(_margin, _shares.attack),
              ),
              _Point.decay => pad.copyWith(
                decay: time(held, _shares.decay),
                sustain: level,
              ),
              _Point.release => pad.copyWith(
                release: time(released, _releaseShare),
              ),
            },
          );
        },
        child: CustomPaint(
          size: Size(size.maxWidth, _graphHeight),
          painter: _GraphPainter((_) => line, points.values.toList()),
        ),
      );
    },
  );
}

class _GraphPainter extends CustomPainter {
  _GraphPainter(this.line, this.points);
  final List<Offset> Function(Size size) line;
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = BoxColors.boardLight)
      ..drawPath(
        Path()..addPolygon(line(size), false),
        Paint()
          ..color = BoxColors.red
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    for (final point in points) {
      canvas
        ..drawCircle(point, 9, Paint()..color = BoxColors.paper)
        ..drawCircle(
          point,
          9,
          Paint()
            ..color = BoxColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
    }
  }

  @override
  bool shouldRepaint(_GraphPainter old) => true;
}
