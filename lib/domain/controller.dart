/// What the physical BeatBox can say, independent of MIDI.
sealed class ControllerEvent {
  const ControllerEvent();
}

/// Pads are counted from the bottom left, then to the right and upwards.
class PadEvent extends ControllerEvent {
  const PadEvent(
    this.pad, {
    required this.pressed,
    this.heard,
    this.played = false,
  });
  final int pad;
  final bool pressed;

  /// Audio time that was being heard when it happened. Left out, it means now.
  final double? heard;

  /// The engine has already made its sound.
  final bool played;
}

class SideEvent extends ControllerEvent {
  const SideEvent(this.button, {required this.pressed});
  final int button;
  final bool pressed;
}

class ShiftEvent extends ControllerEvent {
  const ShiftEvent({required this.pressed});
  final bool pressed;
}

class KnobTurnEvent extends ControllerEvent {
  const KnobTurnEvent(this.knob, this.direction);
  final int knob;

  /// 1 or -1.
  final int direction;
}

class KnobPressEvent extends ControllerEvent {
  const KnobPressEvent(this.knob, {required this.pressed});
  final int knob;
  final bool pressed;
}

enum StickAxis { x, y }

class StickMoveEvent extends ControllerEvent {
  const StickMoveEvent(this.axis, this.value);
  final StickAxis axis;

  /// From 0 to 1, about 0.5 at rest.
  final double value;
}

class StickPressEvent extends ControllerEvent {
  const StickPressEvent({required this.pressed});
  final bool pressed;
}

/// Decodes one MIDI message sent by the stock firmware in Mode 1. Null for anything that is not
/// part of that protocol. See `docs/protocol.md`.
ControllerEvent? decodeModeOne(
  int status,
  int key,
  int value, {
  double? heard,
  bool played = false,
}) {
  final pressed = value > 0;
  return switch ((status, key)) {
    (0x80 || 0x90, >= 52 && < 68) => PadEvent(
      key - 52,
      pressed: status == 0x90 && pressed,
      heard: heard,
      played: played,
    ),
    (0xb0, >= 30 && < 37) => SideEvent(key - 30, pressed: pressed),
    (0xb0, 37) => StickPressEvent(pressed: pressed),
    (0xb0, >= 39 && < 43) => KnobPressEvent(key - 39, pressed: pressed),
    (0xb0, 43) => ShiftEvent(pressed: pressed),
    (0xb0, 73) => StickMoveEvent(StickAxis.x, value / 127),
    (0xb0, 74) => StickMoveEvent(StickAxis.y, value / 127),
    (0xb0, >= 75 && < 79) => KnobTurnEvent(key - 75, pressed ? 1 : -1),
    _ => null,
  };
}
