/// 96 per quarter note: 1/32 is 12 ticks and an eighth triplet is 32, so everything stays whole.
const ticksPerBeat = 96;
const ticksPerBar = ticksPerBeat * 4;
const ticksPerSixteenth = ticksPerBeat ~/ 4;

double tickDuration(double bpm) => 60 / bpm / ticksPerBeat;

/// A point where a tick is known to fall at a given audio time, at a given tempo.
class ClockAnchor {
  const ClockAnchor({
    required this.tick,
    required this.time,
    required this.bpm,
  });
  final int tick;
  final double time;
  final double bpm;

  double timeOf(num tick) => time + (tick - this.tick) * tickDuration(bpm);
  double tickAt(double time) => tick + (time - this.time) / tickDuration(bpm);
}

/// Swing moves the second sixteenth of each pair: 50 is straight, 66 is close to a triplet.
const straight = 50.0;
const maxSwing = 75.0;
const _pair = ticksPerSixteenth * 2;
const _triplet = 16;

bool _isTriplet(int tick) => tick % _triplet == 0 && tick % _pair != 0;

/// Where a written tick is heard. Triplets already have their own feel and stay where they are.
double swingTick(int tick, double swing) {
  if (swing == straight || _isTriplet(tick)) return tick.toDouble();
  final position = tick % _pair;
  final knee = _pair * swing / 100;
  final heard = position < _pair / 2
      ? position * knee / (_pair / 2)
      : knee + (position - _pair / 2) * (_pair - knee) / (_pair / 2);
  return tick - position + heard;
}

/// The opposite: the place in the straight grid of something heard over a swinging beat.
double unswingTick(double tick, double swing) {
  final position = tick % _pair;
  final knee = _pair * swing / 100;
  final written = position < knee
      ? position * (_pair / 2) / knee
      : _pair / 2 + (position - knee) * (_pair / 2) / (_pair - knee);
  return tick - position + written;
}

/// Step sizes for writing and showing notes, in ticks.
enum Grid {
  eighth('1/8', 48),
  eighthTriplet('1/8T', 32),
  sixteenth('1/16', 24),
  sixteenthTriplet('1/16T', 16),
  thirtySecond('1/32', 12),
  free('free', 1);

  const Grid(this.id, this.ticks);

  /// How it is saved.
  final String id;
  final int ticks;

  /// Free playing has no columns of its own, so it is shown over sixteenths.
  int get columnTicks => this == free ? ticksPerSixteenth : ticks;

  /// Note repeat speeds.
  static const rolls = [
    eighth,
    eighthTriplet,
    sixteenth,
    sixteenthTriplet,
    thirtySecond,
  ];
}

/// Snaps a hit to the closest place on the grid, which may be the one that is about to come.
/// [tick] is where it was heard, swing included.
int quantize(double tick, Grid grid, double swing) {
  if (grid == Grid.free) {
    final written = unswingTick(tick, swing).round();
    // A free hit that lands on a triplet by chance must not be read as one when it swings.
    return swing != straight && _isTriplet(written) ? written + 1 : written;
  }
  final size = grid.ticks;
  final isTripletGrid = size % _triplet == 0 && size != _pair;
  final even = isTripletGrid ? tick : unswingTick(tick, swing);
  return (even / size).round() * size;
}

/// Finds the tempo of somebody tapping in time.
class TapTempo {
  static const _longestGap = 2.0;
  static const _counted = 8;
  final _times = <double>[];

  /// Adds a tap, in seconds. One tap says nothing yet, and a pause starts over.
  double? tap(double time) {
    if (_times.isNotEmpty && time - _times.last > _longestGap) _times.clear();
    _times.add(time);
    if (_times.length > _counted) _times.removeAt(0);
    final span = _times.last - _times.first;
    if (span <= 0) return null;
    return (60 * (_times.length - 1) / span).roundToDouble();
  }
}
