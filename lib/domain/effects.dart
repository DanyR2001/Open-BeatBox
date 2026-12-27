/// Every effect is driven by a single amount from 0 to 1, so one knob is enough.
/// The order is the one of `Effect` in `rust/src/bus.rs`.
enum EffectType {
  none,
  filter,
  reverb,
  delay,
  overdrive,
  bitcrusher,
  lofi,
  isolator,
  compressor;

  /// Filter and isolator do nothing in the middle and work in both directions.
  bool get isBipolar => this == filter || this == isolator;
}

class EffectSlot {
  const EffectSlot({
    this.type = EffectType.none,
    this.amount = 0.5,
    this.enabled = true,
  });

  factory EffectSlot.fromJson(Map<String, dynamic> json) => EffectSlot(
    type: EffectType.values.asNameMap()[json['type']] ?? EffectType.none,
    amount: (json['amount'] as num).toDouble(),
    enabled: json['enabled'] as bool? ?? true,
  );

  final EffectType type;
  final double amount;
  final bool enabled;

  /// What is really heard.
  EffectType get active => enabled ? type : EffectType.none;

  EffectSlot copyWith({EffectType? type, double? amount, bool? enabled}) =>
      EffectSlot(
        type: type ?? this.type,
        amount: amount ?? this.amount,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'amount': amount,
    'enabled': enabled,
  };
}

const _deadZone = 0.08;

/// Bends a stored amount with the joystick. The centre (0.5) leaves it untouched and the two ends
/// reach 0 and 1, so releasing the stick always restores the sound.
double bendAmount(double amount, double stick) {
  final tilt = (stick - 0.5) * 2;
  // The stick never rests exactly at the centre. The bend grows from the edge of this zone, so
  // there is no jump when the stick leaves it or comes back.
  final size = tilt.abs() <= _deadZone
      ? 0.0
      : (tilt.abs() - _deadZone) / (1 - _deadZone);
  return tilt > 0 ? amount + (1 - amount) * size : amount * (1 - size);
}

/// Effects on everything, played like pads: each one lasts as long as its pad is held.
/// The order is the one of the bits in `rust/src/punch.rs`.
enum PunchEffect {
  lowpass,
  highpass,
  repeat4,
  repeat8,
  repeat16,
  gate,
  echo,
  crush,
}

/// How strong they are until the joystick says otherwise.
const punchAmount = 0.7;
