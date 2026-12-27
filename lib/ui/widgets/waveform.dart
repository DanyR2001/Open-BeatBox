import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/slicing.dart';
import '../../domain/sound.dart';
import '../theme.dart';
import 'handle_drag.dart';

const _height = 130.0;

/// A finger this close to an edge or to a cut means that one.
const _reach = 26.0;

enum _Edge { start, end }

/// A sound, the part of it that is played, and where it is cut.
/// The red edges are dragged; two fingers zoom, and one moves along.
class Waveform extends StatefulWidget {
  const Waveform({
    required this.sound,
    required this.view,
    required this.smallestView,
    required this.region,
    required this.slices,
    required this.onView,
    required this.onTrim,
    this.onCut,
    super.key,
  });
  final Sound sound;

  /// What is on screen.
  final Region view;
  final double smallestView;
  final Region region;
  final List<Region> slices;
  final ValueChanged<Region> onView;
  final ValueChanged<Region> onTrim;

  /// A tap at a place of the sound. [reach] says how far the finger can be from what it meant.
  final void Function(double place, double reach)? onCut;

  @override
  State<Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<Waveform> {
  List<double> _peaks = const [];
  Object? _drawn;

  /// What was on screen when the fingers came down, and the place of the sound between them.
  Region _before = (start: 0, end: 1);
  double _grabbed = 0;

  double get _span => widget.view.end - widget.view.start;

  double _place(double x, double width) =>
      (widget.view.start + x / width * _span).clamp(0, 1);

  _Edge? _edgeAt(double x, double width) {
    double distance(double place) =>
        ((place - widget.view.start) / _span * width - x).abs();
    final toStart = distance(widget.region.start);
    final toEnd = distance(widget.region.end);
    if (min(toStart, toEnd) > _reach) return null;
    // When they are on top of each other, the one that can move to this side.
    if ((toStart - toEnd).abs() < 1) {
      return widget.region.start > 0.5 ? _Edge.start : _Edge.end;
    }
    return toStart < toEnd ? _Edge.start : _Edge.end;
  }

  void _trim(_Edge edge, double x, double width) {
    final (:start, :end) = widget.region;
    final place = _place(x, width);
    final smallest = min(0.5, 0.005 / widget.sound.duration);
    widget.onTrim(switch (edge) {
      _Edge.start => (start: max(0.0, min(place, end - smallest)), end: end),
      _Edge.end => (start: start, end: min(1.0, max(place, start + smallest))),
    });
  }

  void _zoom(ScaleUpdateDetails fingers, double width) {
    final view = zoomed(
      _before,
      fingers.scale,
      _grabbed,
      smallest: widget.smallestView,
    );
    final span = view.end - view.start;
    final under = view.start + fingers.localFocalPoint.dx / width * span;
    widget.onView(movedBy(view, _grabbed - under));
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
      return GestureDetector(
        onScaleStart: (fingers) {
          _before = widget.view;
          _grabbed = _place(fingers.localFocalPoint.dx, width);
        },
        onScaleUpdate: (fingers) => _zoom(fingers, width),
        onTapUp: widget.onCut == null
            ? null
            : (tap) => widget.onCut!(
                _place(tap.localPosition.dx, width),
                _reach / width * _span,
              ),
        child: HandleDrag<_Edge>(
          handleAt: (place) => _edgeAt(place.dx, width),
          onDrag: (edge, place) => _trim(edge, place.dx, width),
          child: CustomPaint(
            size: Size(width, _height),
            painter: _WavePainter(
              peaks: _peaks,
              view: widget.view,
              region: widget.region,
              slices: widget.slices,
            ),
          ),
        ),
      );
    },
  );
}

/// The whole sound in small, with a frame around what the waveform shows. Drag it to move.
class WaveformOverview extends StatelessWidget {
  const WaveformOverview({
    required this.sound,
    required this.view,
    required this.region,
    required this.onView,
    super.key,
  });
  final Sound sound;
  final Region view;
  final Region region;
  final ValueChanged<Region> onView;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final width = size.maxWidth;
      void show(double x) =>
          onView(centredOn(x / width, view.end - view.start));
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (tap) => show(tap.localPosition.dx),
        onHorizontalDragUpdate: (drag) => show(drag.localPosition.dx),
        child: Stack(
          children: [
            _WholeSound(sound: sound, region: region, width: width),
            Positioned(
              left: view.start * width,
              width: max(6, (view.end - view.start) * width),
              top: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: BoxColors.yellow.withValues(alpha: 0.35),
                  border: Border.all(color: BoxColors.ink, width: 2),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Kept apart, so that moving the frame does not measure the whole sound again.
class _WholeSound extends StatefulWidget {
  const _WholeSound({
    required this.sound,
    required this.region,
    required this.width,
  });
  final Sound sound;
  final Region region;
  final double width;

  @override
  State<_WholeSound> createState() => _WholeSoundState();
}

class _WholeSoundState extends State<_WholeSound> {
  static const Region _whole = (start: 0, end: 1);
  late List<double> _peaks = _measure();

  List<double> _measure() =>
      peaks(widget.sound, _whole, max(1, widget.width ~/ 2));

  @override
  void didUpdateWidget(_WholeSound old) {
    super.didUpdateWidget(old);
    if (old.sound != widget.sound || old.width != widget.width) {
      _peaks = _measure();
    }
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(widget.width, 36),
    painter: _WavePainter(
      peaks: _peaks,
      view: _whole,
      region: widget.region,
      slices: const [],
      edges: false,
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.peaks,
    required this.view,
    required this.region,
    required this.slices,
    this.edges = true,
  });
  final List<double> peaks;
  final Region view;
  final Region region;
  final List<Region> slices;
  final bool edges;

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
    if (!edges) return;
    final edge = Paint()
      ..color = BoxColors.red
      ..strokeWidth = 4;
    for (final (place, side) in [(region.start, 1.0), (region.end, -1.0)]) {
      // An edge that is off screen is not drawn, so it does not seem to be at the border.
      if (place < view.start || place > view.end) continue;
      final at = x(place).clamp(2.0, size.width - 2);
      canvas
        ..drawLine(Offset(at, 0), Offset(at, size.height), edge)
        ..drawCircle(Offset(at + side * 6, middle), 9, edge);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}
