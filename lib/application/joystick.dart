import 'dart:async';

import '../domain/controller.dart';
import '../domain/effects.dart';
import 'navigation.dart';
import 'ports.dart';
import 'state.dart';

/// A push counts past the first value and ends below the second, so a shaky hand counts once.
/// Few sticks reach the end on every side, so half the way is not asked for.
const _pushAt = 0.35;
const _letGoAt = 0.15;

const _repeatDelay = Duration(milliseconds: 400);
const _repeat = Duration(milliseconds: 130);

/// Holding the stick down this long switches between moving around and bending effects.
const _hold = Duration(milliseconds: 500);

/// The joystick has two jobs, and `stickMode` says which one it is doing.
///
/// - navigate: each push is one step, repeated while it is held; a press confirms.
/// - effects: the position bends the two master effects; a press locks them where they are.
///
/// With Shift, left and right change page in both.
class Joystick {
  Joystick(this._state, this._navigation);

  final AppState _state;
  final Navigation _navigation;

  /// Where the real stick is, even while the effects are locked elsewhere.
  Stick _position = stickCentre;
  Push? _push;
  Timer? _repeating;
  Timer? _holding;

  void move(StickAxis axis, double value) {
    _position = axis == StickAxis.x
        ? (x: value, y: _position.y)
        : (x: _position.x, y: value);
    // Pressing the stick also tilts it a little.
    if (_holding != null) return;
    if (_state.punches.isNotEmpty || _state.padShortcut == PadShortcut.punch) {
      // The pads cannot feel pressure, so the stick says how strong the held effects are.
      final (:x, :y) = _position;
      final furthest = (x - 0.5).abs() > (y - 0.5).abs() ? x : y;
      _state.update(() => _state.punch = bendAmount(punchAmount, furthest));
      return;
    }
    if (_state.stickMode == StickMode.effects && !_state.shift) {
      _bend(_position);
    } else {
      _readPush();
    }
  }

  void press({required bool pressed}) {
    if (pressed) {
      _holding?.cancel();
      _holding = Timer(_hold, () {
        _holding = null;
        final navigating = _state.stickMode == StickMode.navigate;
        setMode(navigating ? StickMode.effects : StickMode.navigate);
      });
      return;
    }
    // Held long enough: the mode has already changed and this is only the finger lifting.
    if (_holding == null) return;
    _stopHolding();
    if (_state.stickMode == StickMode.effects) {
      toggleLock();
    } else {
      _navigation.press();
    }
  }

  void setMode(StickMode mode) {
    _endPush();
    _state.update(() => _state.stickMode = mode);
    _bendToStick();
  }

  /// Keeps the effects where they are, or gives them back to the stick.
  void toggleLock() {
    final locked = _state.stickLocked;
    _state.update(() => _state.stickLocked = !locked);
    if (locked) _bendToStick();
  }

  /// Bends from the screen, where a finger can also move effects that are locked.
  void place(Stick stick) => _state.update(() => _state.stick = stick);

  /// The finger left the screen.
  void letGo() => _bend(_position);

  /// The last held effect was let go.
  void punchesEnded() {
    _state.update(() => _state.punch = punchAmount);
    if (_state.stickMode == StickMode.effects) _bend(_position);
  }

  void shiftChanged() {
    _endPush();
    if (!_state.shift && _state.stickMode == StickMode.effects) {
      _bend(_position);
    }
  }

  /// The box can no longer tell us what is held. Locked effects stay.
  void release() {
    _position = stickCentre;
    _stopHolding();
    _endPush();
    _bend(stickCentre);
  }

  /// Another project is open: effects locked for one song would be a surprise in the next.
  void reset() {
    _state.update(() => _state.stickLocked = false);
    release();
  }

  void _bendToStick() =>
      _bend(_state.stickMode == StickMode.effects ? _position : stickCentre);

  void _bend(Stick stick) {
    if (!_state.stickLocked) place(stick);
  }

  void _readPush() {
    final x = (_position.x - 0.5) * 2;
    final y = (0.5 - _position.y) * 2;
    if (_push case (:final axis, :final direction)) {
      // Until the stick comes back, a diagonal does not count as a second push.
      if ((axis == StickAxis.x ? x : y) * direction > _letGoAt) return;
      _endPush();
    }
    final axis = x.abs() >= y.abs() ? StickAxis.x : StickAxis.y;
    final tilt = axis == StickAxis.x ? x : y;
    if (tilt.abs() < _pushAt) return;
    final push = (axis: axis, direction: tilt > 0 ? 1 : -1);
    _push = push;
    _state.update(() => _state.stickPush = push);
    _step(push, _repeatDelay);
  }

  void _step(Push push, Duration wait) {
    // One page per push: running through them would be disorienting.
    if (!_navigation.move(push)) return;
    _repeating = Timer(wait, () => _step(push, _repeat));
  }

  void _endPush() {
    _repeating?.cancel();
    _repeating = null;
    if (_push == null) return;
    _push = null;
    _state.update(() => _state.stickPush = null);
  }

  void _stopHolding() {
    _holding?.cancel();
    _holding = null;
  }
}
