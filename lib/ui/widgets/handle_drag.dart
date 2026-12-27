import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Drags points of a drawing. A finger that lands on one takes it at once, so the page does not
/// scroll away; anywhere else it is left to whoever wants it.
class HandleDrag<T extends Object> extends StatefulWidget {
  const HandleDrag({
    required this.handleAt,
    required this.onDrag,
    required this.child,
    super.key,
  });

  /// The point under a place of the drawing, if there is one.
  final T? Function(Offset place) handleAt;
  final void Function(T handle, Offset place) onDrag;
  final Widget child;

  @override
  State<HandleDrag<T>> createState() => _HandleDragState<T>();
}

class _HandleDragState<T extends Object> extends State<HandleDrag<T>> {
  T? _held;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    gestures: {
      _EagerPan: GestureRecognizerFactoryWithHandlers<_EagerPan>(
        _EagerPan.new,
        (pan) => pan
          ..take = ((place) => (_held = widget.handleAt(place)) != null)
          ..onUpdate = (drag) {
            if (_held case final held?) widget.onDrag(held, drag.localPosition);
          },
      ),
    },
    child: widget.child,
  );
}

class _EagerPan extends PanGestureRecognizer {
  bool Function(Offset place)? take;

  /// Only the first finger counts.
  int? _pointer;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null || !(take?.call(event.localPosition) ?? false)) return;
    _pointer = event.pointer;
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    super.didStopTrackingLastPointer(pointer);
  }
}
