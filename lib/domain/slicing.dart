import 'dart:math';

import 'sound.dart';

/// A part of a sound, as fractions of its length.
typedef Region = ({double start, double end});

List<Region> sliceEvenly(Region region, int count) {
  final size = (region.end - region.start) / count;
  return [
    for (var index = 0; index < count; index++)
      (
        start: region.start + index * size,
        end: region.start + (index + 1) * size,
      ),
  ];
}

/// Cuts a region at the given points. Points outside it are ignored.
List<Region> sliceAt(Region region, Iterable<double> cuts) {
  final inside =
      cuts.where((cut) => cut > region.start && cut < region.end).toList()
        ..sort();
  return _between([region.start, ...inside], region.end);
}

List<Region> _between(List<double> starts, double end) => [
  for (final (index, start) in starts.indexed)
    (start: start, end: starts.elementAtOrNull(index + 1) ?? end),
];

/// Where the sound begins, so that a recording can skip the wait.
double leadingSilence(Sound sound) {
  var peak = 0.0;
  for (var frame = 0; frame < sound.frames; frame++) {
    peak = max(peak, sound.at(frame));
  }
  // Below this level there is only background noise.
  if (peak < 0.02) return 0;
  var first = 0;
  while (sound.at(first) <= peak * 0.12) {
    first++;
  }
  final margin = (sound.rate * 0.004).round();
  return max(0, first - margin) / sound.frames;
}

/// Cuts a region at its attacks: a slice starts where the energy jumps well above the energy just
/// before it. [sensitivity] goes from 0 to 1.
List<Region> sliceByAttacks(
  Sound sound,
  Region region, {
  required double sensitivity,
  required int maxSlices,
}) {
  final size = max(1, (sound.rate * 0.01).round());
  final first = (region.start * sound.frames).floor();
  final last = (region.end * sound.frames).floor();
  const smallestGap = 6;

  final energy = <double>[];
  for (var from = first; from + size <= last; from += size) {
    var sum = 0.0;
    for (var frame = from; frame < from + size; frame++) {
      sum += pow(sound.at(frame), 2);
    }
    energy.add(sqrt(sum / size));
  }
  final threshold = energy.fold(0.0, max) * (0.5 - 0.45 * sensitivity);
  if (threshold == 0) return [region];

  final cuts = <int>[];
  for (final (index, value) in energy.indexed) {
    final before = index == 0
        ? 0.0
        : energy.sublist(max(0, index - 3), index).reduce(min);
    final farEnough = cuts.isEmpty || index - cuts.last >= smallestGap;
    if (value - before > threshold && farEnough) cuts.add(index);
  }
  if (cuts.isEmpty) return [region];
  return _between([
    for (final index in cuts.take(maxSlices))
      (first + index * size) / sound.frames,
  ], region.end);
}

/// Loudest value in each of [columns] parts of a region, to draw it.
List<double> peaks(Sound sound, Region region, int columns) {
  final first = region.start * sound.frames;
  final size = (region.end - region.start) * sound.frames / columns;
  // Very long parts are only looked at here and there.
  final step = max(1, size ~/ 400);
  return List.generate(columns, (column) {
    final from = (first + column * size).floor().clamp(0, sound.frames);
    final to = max(from + 1, (first + (column + 1) * size).floor());
    var peak = 0.0;
    for (var frame = from; frame < min(to, sound.frames); frame += step) {
      peak = max(peak, sound.at(frame));
    }
    return peak;
  });
}

/// Shows a [factor] times smaller part of the sound. What is at [around] stays where it is.
Region zoomed(
  Region view,
  double factor,
  double around, {
  required double smallest,
}) {
  final span = view.end - view.start;
  final wanted = (span / factor).clamp(min(1.0, smallest), 1.0).toDouble();
  final before = (around - view.start) / span;
  return _inside(around - before * wanted, wanted);
}

/// Moves along the sound without going past its ends.
Region movedBy(Region view, double distance) =>
    _inside(view.start + distance, view.end - view.start);

/// A part [span] long with [place] in the middle, or as close as the ends allow.
Region centredOn(double place, double span) =>
    _inside(place - min(1.0, span) / 2, min(1.0, span));

Region _inside(double start, double span) {
  final from = start.clamp(0.0, 1.0 - span);
  return (start: from, end: from + span);
}
