import '../domain/controller.dart';
import '../domain/effects.dart';
import '../domain/pattern.dart';
import '../domain/project.dart';
import 'actions.dart';
import 'history.dart';
import 'joystick.dart';
import 'knobs.dart';
import 'performer.dart';
import 'sampler.dart';
import 'sides.dart';
import 'state.dart';

/// A button held longer than this was not a tap.
const _tap = Duration(milliseconds: 400);

/// Something that, while it is going on, wants the pads for itself.
abstract interface class PadTaker {
  /// True when it used the pad. [heard] is the audio time that was being heard.
  bool takePad(PadRef ref, double? heard);
}

/// Gives a meaning to each control of the BeatBox, depending on the page on screen.
/// The pads and buttons on the screen send the same events, so the two cannot drift apart.
class Hardware {
  Hardware(
    this._state,
    this._actions,
    this._performer,
    this._joystick,
    this._history,
    this._sampler,
    this._takers, [
    this._now = DateTime.now,
  ]);

  final AppState _state;
  final Actions _actions;
  final Performer _performer;
  final Joystick _joystick;
  final History _history;
  final Sampler _sampler;
  final List<PadTaker> _takers;
  final DateTime Function() _now;

  /// What to do when each held pad comes up, so its release reaches what it started.
  final _heldPads = <int, void Function()>{};

  /// Button that will act when it comes up, unless a pad is used or too much time goes by.
  ({SideCommand command, DateTime since})? _waiting;

  /// Button that is changing what the pads do. A mode chosen on screen has none.
  int? _shortcutButton;

  void handle(ControllerEvent event) {
    switch (event) {
      case PadEvent(:final pad, pressed: true):
        _padDown(pad, event);
      case PadEvent(:final pad):
        _padUp(pad);
      case SideEvent(:final button, pressed: true):
        _sideDown(button);
      case SideEvent(:final button):
        _sideUp(button);
      case ShiftEvent(:final pressed):
        _state.update(() => _state.shift = pressed);
        _joystick.shiftChanged();
      case KnobTurnEvent(:final knob, :final direction):
        _state.turnKnob(knob, direction);
      case KnobPressEvent(:final knob, pressed: true):
        // With Shift, each knob opens one of the four knob pages.
        if (_state.shift) {
          _state.update(() => _state.knobPage = KnobPage.values[knob]);
        } else {
          _state.pressKnob(knob);
        }
      case KnobPressEvent():
        break;
      case StickMoveEvent(:final axis, :final value):
        final reversed = axis == StickAxis.x
            ? _state.stickReversedX
            : _state.stickReversedY;
        _joystick.move(axis, reversed ? 1 - value : value);
      case StickPressEvent(:final pressed):
        // Shift + stick switches the box to Mode 2, so it is not used here.
        if (!_state.shift) _joystick.press(pressed: pressed);
    }
  }

  /// Lets go of everything, when the box can no longer tell us.
  void releaseAll() {
    _heldPads.keys.toList().forEach(_padUp);
    _waiting = null;
    _shortcutButton = null;
    _state.update(() {
      _state
        ..shift = false
        ..padShortcut = null
        ..punches = const {};
    });
    _joystick.release();
  }

  void _padDown(int pad, PadEvent event) {
    _padUp(pad);
    final ref = (group: _state.selected.group, pad: pad);
    if (_takers.any((taker) => taker.takePad(ref, event.heard))) return;
    if (_state.padShortcut case final shortcut?) {
      _waiting = null;
      _useShortcut(shortcut, pad);
    } else if (_state.shift) {
      _actions.selectPad(ref);
    } else if (_state.page == AppPage.sequence && _state.stepEntry) {
      _actions.togglePadStep(flipRows(pad));
    } else if (_state.levels) {
      final sound = _state.selected;
      _performer
        ..press(
          sound,
          velocity: levelVelocity(pad),
          heard: event.heard,
          played: event.played,
        )
        ..light(sound, on: false)
        ..light(ref, on: true);
      _heldPads[pad] = () => _performer
        ..release(sound)
        ..light(ref, on: false);
    } else {
      _performer.press(ref, heard: event.heard, played: event.played);
      _heldPads[pad] = () => _performer.release(ref);
    }
  }

  void _padUp(int pad) => _heldPads.remove(pad)?.call();

  /// Shortcuts follow the numbers printed on the box.
  void _useShortcut(PadShortcut shortcut, int pad) {
    final index = flipRows(pad);
    switch (shortcut) {
      case PadShortcut.pattern:
        _actions.selectPattern(index);
      case PadShortcut.group:
        if (index < groupCount) _actions.selectGroup(index);
      case PadShortcut.length:
        final bars = patternLengths.elementAtOrNull(index);
        if (bars != null) _actions.setPatternLength(bars);
      case PadShortcut.sample:
        _sampler.begin((group: _state.selected.group, pad: pad));
        _heldPads[pad] = _sampler.end;
      case PadShortcut.punch:
        final effect = PunchEffect.values.elementAtOrNull(index);
        if (effect == null) return;
        _actions.punch(effect, on: true);
        _heldPads[pad] = () => _actions.punch(effect, on: false);
    }
  }

  void _sideDown(int button) {
    final command = sideCommands(_state)[button];
    final hold = holdOf(button, _state);
    if (hold != null || command.action.shortcut != null) {
      _shortcutButton = button;
    }
    if (hold == null) {
      _run(command);
      return;
    }
    _waiting = (command: command, since: _now());
    _setShortcut(hold);
  }

  void _sideUp(int button) {
    if (button != _shortcutButton) return;
    _shortcutButton = null;
    _setShortcut(null);
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null && _now().difference(waiting.since) < _tap) {
      _run(waiting.command);
    }
  }

  void _setShortcut(PadShortcut? shortcut) =>
      _state.update(() => _state.padShortcut = shortcut);

  void _run(SideCommand command) {
    final group = command.group ?? 0;
    switch (command.action) {
      case SideAction.length || SideAction.pattern || SideAction.group:
        _setShortcut(command.action.shortcut);
      case SideAction.selectGroup:
        _actions.selectGroup(group);
      case SideAction.muteGroup:
        _actions.toggleMute(group);
      case SideAction.play:
        _actions.togglePlay();
      case SideAction.stop:
        _actions.stop();
      case SideAction.record:
        _actions.toggleRecord();
      case SideAction.loop:
        _actions.toggleLoop();
      case SideAction.choke:
        _actions.nextChoke();
      case SideAction.roll:
        _actions.toggleRoll();
      case SideAction.metronome:
        _actions.nextMetronome();
      case SideAction.steps:
        _actions.toggleStepEntry();
      case SideAction.undo:
        _history.undo();
      case SideAction.redo:
        _history.redo();
      case SideAction.tap:
        _actions.tapTempo();
      case SideAction.soft:
        _actions.setAccent(Accent.soft);
      case SideAction.normal:
        _actions.setAccent(Accent.normal);
      case SideAction.loud:
        _actions.setAccent(Accent.loud);
    }
  }
}
