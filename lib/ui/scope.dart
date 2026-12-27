import 'package:material_ui/material_ui.dart';

import '../application/state.dart';
import '../application/studio.dart';

/// Hands the studio to every widget below.
class StudioScope extends InheritedWidget {
  const StudioScope({required this.studio, required super.child, super.key});
  final Studio studio;

  static Studio of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StudioScope>()!.studio;

  @override
  bool updateShouldNotify(StudioScope old) => old.studio != studio;
}

/// Builds again only when the part of the state it looks at changes. Playing music changes the
/// state many times a second, and most of the screen does not care.
class Watch<T> extends StatefulWidget {
  const Watch(this.select, this.builder, {super.key});

  final T Function(AppState state) select;
  final Widget Function(BuildContext context, Studio studio, T value) builder;

  @override
  State<Watch<T>> createState() => _WatchState<T>();
}

class _WatchState<T> extends State<Watch<T>> {
  Studio? _studio;
  late T _value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_studio != null) return;
    final studio = _studio = StudioScope.of(context);
    _value = widget.select(studio.state);
    studio.state.addListener(_changed);
  }

  @override
  void didUpdateWidget(Watch<T> old) {
    super.didUpdateWidget(old);
    _value = widget.select(_studio!.state);
  }

  @override
  void dispose() {
    _studio?.state.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final value = widget.select(_studio!.state);
    if (value != _value) setState(() => _value = value);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _studio!, _value);
}
