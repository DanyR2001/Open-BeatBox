import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../application/studio.dart';
import '../domain/controller.dart';
import '../domain/project.dart';

/// The left of a computer keyboard as sixteen pads, by place and not by letter.
const _pads = [
  PhysicalKeyboardKey.digit1,
  PhysicalKeyboardKey.digit2,
  PhysicalKeyboardKey.digit3,
  PhysicalKeyboardKey.digit4,
  PhysicalKeyboardKey.keyQ,
  PhysicalKeyboardKey.keyW,
  PhysicalKeyboardKey.keyE,
  PhysicalKeyboardKey.keyR,
  PhysicalKeyboardKey.keyA,
  PhysicalKeyboardKey.keyS,
  PhysicalKeyboardKey.keyD,
  PhysicalKeyboardKey.keyF,
  PhysicalKeyboardKey.keyZ,
  PhysicalKeyboardKey.keyX,
  PhysicalKeyboardKey.keyC,
  PhysicalKeyboardKey.keyV,
];

/// Plays pads from the keyboard. Space plays and Backspace undoes, or redoes with Shift.
bool handleKey(Studio studio, KeyEvent event) {
  // While somebody types, the keys are letters and numbers.
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused?.findAncestorStateOfType<EditableTextState>() != null) {
    return false;
  }
  final keyboard = HardwareKeyboard.instance;
  if (keyboard.isControlPressed || keyboard.isMetaPressed) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyZ) {
      return false;
    }
    keyboard.isShiftPressed ? studio.history.redo() : studio.history.undo();
    return true;
  }

  final index = _pads.indexOf(event.physicalKey);
  if (index >= 0) {
    if (event is! KeyRepeatEvent) {
      studio.control(PadEvent(flipRows(index), pressed: event is KeyDownEvent));
    }
    return true;
  }
  if (event is! KeyDownEvent) return false;
  switch (event.logicalKey) {
    case LogicalKeyboardKey.space:
      studio.actions.togglePlay();
    case LogicalKeyboardKey.backspace when keyboard.isShiftPressed:
      studio.history.redo();
    case LogicalKeyboardKey.backspace:
      studio.history.undo();
    default:
      return false;
  }
  return true;
}
