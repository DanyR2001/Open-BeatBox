import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/slicing.dart';
import '../../domain/sound.dart';
import '../theme.dart';

const _height = 130.0;

/// A finger this close to an edge or to a cut means that one.
const _reach = 22.0;

/// A sound, the part of it that is played, and where it is cut.
class Waveform extends StatefulWidget {
  const Waveform({
    required this.sound,
    required this.view,
    required this.region,
    required this.slices,
    required this.onTrim,
    this.onCut,
    super.key,
  });
  final Sound sound;

  /// What is on screen.
  final Region view;
  final Region region;
  final List<Region> slices;
  final ValueChanged<Region> onTrim;

  /// A tap at a place of the sound. [reach] says how far the finger can be from what it meant.
  final void Function(double place, double reach)? onCut;

  @override
  State<Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<Waveform> {
  List<double> _peaks = const [];
  Object? _drawn;
  bool? _draggingStart;

  double get _span => widget.view.end - widget.view.start;

  double _place(double x, double width) =>
      (widget.view.start + x / width * _span).clamp(0, 1);

  void _drag(double x, double width) {
    final (:start, :end) = widget.region;
    final place = _place(x, width);
    final smallest = min(0.5, 0.005 / widget.sound.duration);
    widget.onTrim(
      _draggingStart!
          ? (start: max(0.0, min(place, end - smallest)), end: end)
          : (start: start, end: min(1.0, max(place, start + smallest))),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final width = size.maxWidth;
      final wanted = (widget.sound, widget.view, width);
      if (_drawn != wanted) {
        _drawn = wanted;
        _peaks = peaks(widget.sound, widget.view, max(1, width ~/ 2));
      }
      double x(double place) => (place - widget.view.start) / _span * width;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (drag) {
          final toStart = (drag.localPosition.dx - x(widget.region.start))
              .abs();
          final toEnd = (drag.localPosition.dx - x(widget.region.end)).abs();
          _draggingStart = toStart == toEnd
              ? drag.localPosition.dx < x(widget.region.start)
              : toStart < toEnd;
        },
        onHorizontalDragUpdate: (drag) => _drag(drag.localPosition.dx, width),
        onTapUp: widget.onCut == null
            ? null
            : (tap) => widget.onCut!(
                _place(tap.localPosition.dx, width),
                _reach / width * _span,
              ),
        child: CustomPaint(
          size: Size(width, _height),
          painter: _WavePainter(
            peaks: _peaks,
            view: widget.view,
            region: widget.region,
            slices: widget.slices,
          ),
        ),
      );
    },
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.peaks,
    required this.view,
    required this.region,
    required this.slices,
  });
  final List<double> peaks;
  final Region view;
  final Region region;
  final List<Region> slices;

  @override
  void paint(Canvas canvas, Size size) {
    double x(double place) =>
        (place - view.start) / (view.end - view.start) * size.width;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = BoxColors.boardLight);

    final middle = size.height / 2;
    final column = size.width / peaks.length;
    final line = Paint()..strokeWidth = max(1, column * 0.8);
    for (final (index, peak) in peaks.indexed) {
      final at = (index + 0.5) * column;
      final inside = at >= x(region.start) && at <= x(region.end);
      final half = max(0.5, min(1, peak) * (middle - 4));
      canvas.drawLine(
        Offset(at, middle - half),
        Offset(at, middle + half),
        line..color = inside ? BoxColors.ink : BoxColors.boardEdge,
      );
    }
    for (final slice in slices.skip(1)) {
      final at = x(slice.start);
      canvas.drawLine(
        Offset(at, 0),
        Offset(at, size.height),
        Paint()
          ..color = BoxColors.blue
          ..strokeWidth = 2,
      );
    }
    final edge = Paint()
      ..color = BoxColors.red
      ..strokeWidth = 4;
    for (final (place, side) in [(region.start, 1.0), (region.end, -1.0)]) {
      final at = x(place).clamp(2.0, size.width - 2);
      canvas
        ..drawLine(Offset(at, 0), Offset(at, size.height), edge)
        ..drawCircle(Offset(at + side * 6, middle), 9, edge);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}
