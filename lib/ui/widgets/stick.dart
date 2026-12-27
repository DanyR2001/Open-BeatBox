import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/ports.dart';
import '../../application/state.dart';
import '../../domain/controller.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import 'fields.dart';

const _size = 72.0;

/// A finger that moves less than this is a press of the stick.
const _still = 8.0;

/// The joystick. It moves with the real one, and a finger can use it as well.
class StickPad extends StatelessWidget {
  const StickPad({super.key});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      const _Ball(),
      Watch((state) => (state.stickMode, state.stickLocked), (
        context,
        studio,
        view,
      ) {
        final (mode, locked) = view;
        final next = mode == StickMode.navigate
            ? StickMode.effects
            : StickMode.navigate;
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            PressButton(
              label: Strings.stickMode(mode),
              dense: true,
              on: mode == StickMode.effects,
              color: BoxColors.yellow,
              onPressed: () => studio.joystick.setMode(next),
            ),
            if (locked)
              PressButton(
                label: Strings.locked,
                icon: Icons.lock,
                dense: true,
                on: true,
                color: BoxColors.red,
                onPressed: studio.joystick.toggleLock,
              ),
          ],
        );
      }),
    ],
  );
}

class _Ball extends StatefulWidget {
  const _Ball();

  @override
  State<_Ball> createState() => _BallState();
}

class _BallState extends State<_Ball> {
  int? _finger;
  Offset _from = Offset.zero;
  bool _moved = false;
  Stick? _touch;

  void _down(PointerDownEvent event) {
    if (_finger != null) return;
    _finger = event.pointer;
    _from = event.localPosition;
    _moved = false;
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _finger) return;
    final travelled = event.localPosition - _from;
    if (!_moved && travelled.distance < _still) return;
    _moved = true;
    final x = (0.5 + travelled.dx / _size).clamp(0.0, 1.0);
    final y = (0.5 - travelled.dy / _size).clamp(0.0, 1.0);
    setState(() => _touch = (x: x, y: y));
    final studio = StudioScope.of(context);
    if (studio.state.stickMode == StickMode.effects && !studio.state.shift) {
      studio.joystick.place((x: x, y: y));
    } else {
      studio.joystick
        ..move(StickAxis.x, x)
        ..move(StickAxis.y, y);
    }
  }

  void _up(PointerEvent event) {
    if (event.pointer != _finger) return;
    _finger = null;
    setState(() => _touch = null);
    final joystick = StudioScope.of(context).joystick;
    if (_moved) {
      joystick
        ..move(StickAxis.x, 0.5)
        ..move(StickAxis.y, 0.5)
        ..letGo();
    } else if (event is PointerUpEvent) {
      joystick
        ..press(pressed: true)
        ..press(pressed: false);
    }
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    // Takes the finger at once, so that the page does not scroll under it.
    gestures: {
      EagerGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
            EagerGestureRecognizer.new,
            (_) {},
          ),
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Watch((state) => (state.stick, state.stickPush), (
        context,
        studio,
        view,
      ) {
        final (stick, push) = view;
        final at = _touch ?? _shown(stick, push);
        return Semantics(
          label: Strings.stick,
          child: Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: BoxColors.ink,
              border: Border.all(color: BoxColors.boardEdge, width: 3),
            ),
            alignment: Alignment((at.x - 0.5) * 1.6, (0.5 - at.y) * 1.6),
            child: Container(
              width: _size * 0.45,
              height: _size * 0.45,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: BoxColors.red,
              ),
            ),
          ),
        );
      }),
    ),
  );

  Stick _shown(Stick stick, Push? push) => switch (push) {
    null => stick,
    (axis: StickAxis.x, :final direction) => (x: 0.5 + direction * 0.5, y: 0.5),
    (axis: StickAxis.y, :final direction) => (x: 0.5, y: 0.5 - direction * 0.5),
  };
}
