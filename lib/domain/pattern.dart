import 'clock.dart';

/// Lengths offered by the hardware shortcut, in bars.
const patternLengths = [1, 2, 4, 8, 16, 32];

/// How hard a hit is. The pads of the box cannot tell, so it is chosen beforehand.
enum Accent {
  soft(0.45),
  normal(1),
  loud(1.5);

  const Accent(this.velocity);
  final double velocity;

  static Accent of(double velocity) => velocity < 0.75
      ? soft
      : velocity > 1.2
      ? loud
      : normal;
}

/// Sixteen strengths for one sound, from the first pad to the last, up to the loudest accent.
double levelVelocity(int pad) => (pad + 1) / 16 * Accent.loud.velocity;

class Note {
  const Note({required this.tick, required this.pad, required this.velocity});

  /// Position from the start of the pattern.
  final int tick;
  final int pad;

  /// 1 is a normal hit.
  final double velocity;

  Map<String, dynamic> toJson() => {
    'tick': tick,
    'pad': pad,
    'velocity': velocity,
  };
}

class Pattern {
  const Pattern({this.bars = 1, this.notes = const []});

  factory Pattern.fromJson(Map<String, dynamic> json, int version) => Pattern(
    bars: (json['bars'] as num).toInt(),
    notes: [
      for (final note in json['notes'] as List)
        Note(
          // Before version 4 a note was on one of the 16 steps of a bar.
          tick: version < 4
              ? (note['step'] as num).toInt() * ticksPerSixteenth
              : (note['tick'] as num).toInt(),
          pad: (note['pad'] as num).toInt(),
          velocity: (note['velocity'] as num).toDouble(),
        ),
    ],
  );

  final int bars;
  final List<Note> notes;

  int get ticks => bars * ticksPerBar;

  /// Notes from one tick up to, but not including, another.
  Iterable<Note> between(int from, int to) =>
      notes.where((note) => note.tick >= from && note.tick < to);

  /// A pad has at most one hit on a tick: the last one written.
  Pattern add(Note note) => Pattern(
    bars: bars,
    notes: [
      for (final other in notes)
        if (other.tick != note.tick || other.pad != note.pad) other,
      note,
    ],
  );

  /// Empties a cell of the grid, or writes into it when it is empty.
  Pattern toggle(Note note, int size) {
    bool inside(Note other) =>
        other.pad == note.pad &&
        other.tick >= note.tick &&
        other.tick < note.tick + size;
    return notes.any(inside)
        ? Pattern(
            bars: bars,
            notes: notes.where((other) => !inside(other)).toList(),
          )
        : add(note);
  }

  /// Notes past the new end are kept, so shortening a pattern can be undone by lengthening it.
  Pattern withBars(int bars) => Pattern(bars: bars, notes: notes);

  Map<String, dynamic> toJson() => {
    'bars': bars,
    'notes': [for (final note in notes) note.toJson()],
  };
}
