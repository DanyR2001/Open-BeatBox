import 'dart:math';

/// Longest stage of an envelope, in seconds.
const longestStage = 4.0;

/// Time for a place from 0 to 1 on a control. Short times get most of the room, because there a
/// few milliseconds make a difference.
double stageAt(double place) =>
    longestStage * pow(place.clamp(0.0, 1.0), 3).toDouble();

double placeOfStage(double seconds) =>
    pow((seconds / longestStage).clamp(0.0, 1.0), 1 / 3).toDouble();

/// Height of an envelope while it falls or rises, with [passed] from 0 to 1.
/// The same shape as `stages` in `rust/src/synth.rs`.
double easedFall(double passed, double curve) =>
    pow(1 - passed, 1 + curve * 4).toDouble();

/// The order is the one of `filter` in `rust/src/lib.rs`.
enum FilterKind { off, lowpass, highpass }

/// A filter that moves by itself every time the pad is hit.
class PadFilter {
  const PadFilter({
    this.kind = FilterKind.off,
    this.cutoff = 0.4,
    this.resonance = 0.3,
    this.amount = 0.5,
    this.attack = 0,
    this.decay = 0.3,
    this.sustain = 0,
  });

  factory PadFilter.fromJson(Map<String, dynamic> json) {
    double number(String key, double otherwise) =>
        (json[key] as num?)?.toDouble() ?? otherwise;
    const rest = PadFilter();
    return PadFilter(
      kind: FilterKind.values.asNameMap()[json['kind']] ?? rest.kind,
      cutoff: number('cutoff', rest.cutoff),
      resonance: number('resonance', rest.resonance),
      amount: number('amount', rest.amount),
      attack: number('attack', rest.attack),
      decay: number('decay', rest.decay),
      sustain: number('sustain', rest.sustain),
    );
  }

  final FilterKind kind;

  /// From 0, the lowest, to 1. See [hertzOf].
  final double cutoff;
  final double resonance;

  /// How far the envelope moves the cutoff, from -1 to 1.
  final double amount;
  final double attack;
  final double decay;
  final double sustain;

  PadFilter copyWith({
    FilterKind? kind,
    double? cutoff,
    double? resonance,
    double? amount,
    double? attack,
    double? decay,
    double? sustain,
  }) => PadFilter(
    kind: kind ?? this.kind,
    cutoff: cutoff ?? this.cutoff,
    resonance: resonance ?? this.resonance,
    amount: amount ?? this.amount,
    attack: attack ?? this.attack,
    decay: decay ?? this.decay,
    sustain: sustain ?? this.sustain,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'cutoff': cutoff,
    'resonance': resonance,
    'amount': amount,
    'attack': attack,
    'decay': decay,
    'sustain': sustain,
  };
}

/// The same scale as `PadFilter::hertz` in `rust/src/synth.rs`.
double hertzOf(double cutoff) => 30 * pow(600, cutoff).toDouble();

/// The pitch starts some semitones away and comes back to its place.
class PitchBend {
  const PitchBend({this.semitones = 0, this.time = 0.1});

  factory PitchBend.fromJson(Map<String, dynamic> json) => PitchBend(
    semitones: (json['semitones'] as num?)?.toDouble() ?? 0,
    time: (json['time'] as num?)?.toDouble() ?? 0.1,
  );

  static const furthest = 48.0;

  final double semitones;
  final double time;

  PitchBend copyWith({double? semitones, double? time}) => PitchBend(
    semitones: semitones ?? this.semitones,
    time: time ?? this.time,
  );

  Map<String, dynamic> toJson() => {'semitones': semitones, 'time': time};
}
