import 'package:material_ui/material_ui.dart';

import '../../domain/effects.dart';
import '../strings.dart';
import '../theme.dart';

/// A sheet of paper on the board, with a printed title.
class Panel extends StatelessWidget {
  const Panel({required this.title, required this.children, super.key});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: BoxColors.paper,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: BoxColors.ink, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(title, style: printed.copyWith(fontSize: 22)),
        ...children,
      ],
    ),
  );
}

class SmallTitle extends StatelessWidget {
  const SmallTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: printed.copyWith(fontSize: 18));
}

/// Puts controls side by side, and on more lines when they do not fit.
class ControlRow extends StatelessWidget {
  const ControlRow({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );
}

/// A choice from a list.
class Choice<T> extends StatelessWidget {
  const Choice({
    required this.label,
    required this.value,
    required this.options,
    required this.nameOf,
    required this.onChanged,
    this.width = 220,
    super.key,
  });

  final String label;
  final T value;
  final List<T> options;
  final String Function(T option) nameOf;
  final ValueChanged<T> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) {
    // The value could have gone away, like speakers that were unplugged.
    final index = options.indexOf(value);
    return SizedBox(
      width: width,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          contentPadding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: index < 0 ? null : index,
            isDense: true,
            isExpanded: true,
            items: [
              for (final (index, option) in options.indexed)
                DropdownMenuItem(
                  value: index,
                  child: Text(nameOf(option), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (index) {
              if (index != null) onChanged(options[index]);
            },
          ),
        ),
      ),
    );
  }
}

/// A few choices that are always in sight.
class Tabs<T> extends StatelessWidget {
  const Tabs({
    required this.options,
    required this.isOn,
    required this.nameOf,
    required this.onChosen,
    this.colorOf,
    this.dense = false,
    super.key,
  });

  final List<T> options;
  final bool Function(T option) isOn;
  final String Function(T option) nameOf;
  final ValueChanged<T> onChosen;
  final Color Function(T option)? colorOf;
  final bool dense;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [
      for (final option in options)
        PressButton(
          label: nameOf(option),
          on: isOn(option),
          color: colorOf?.call(option) ?? BoxColors.ink,
          dense: dense,
          onPressed: () => onChosen(option),
        ),
    ],
  );
}

/// A flat button that stays coloured while it is on.
class PressButton extends StatelessWidget {
  const PressButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.on = false,
    this.color = BoxColors.ink,
    this.dense = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool on;
  final Color color;
  final bool dense;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = !on
        ? BoxColors.ink
        : color.computeLuminance() > 0.4
        ? BoxColors.ink
        : BoxColors.paper;
    return Semantics(
      toggled: on,
      child: Opacity(
        opacity: onPressed == null ? 0.4 : 1,
        child: Material(
          color: on ? color : BoxColors.boardLight,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: BoxColors.ink, width: 1.5),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: dense ? 8 : 12,
                vertical: dense ? 5 : 9,
              ),
              child: icon == null
                  ? Text(
                      label,
                      style: printed.copyWith(
                        color: ink,
                        fontSize: dense ? 13 : 15,
                      ),
                    )
                  : Icon(icon, color: ink, size: 20, semanticLabel: label),
            ),
          ),
        ),
      ),
    );
  }
}

class Check extends StatelessWidget {
  const Check({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onChanged(!value),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Checkbox(value: value, onChanged: (on) => onChanged(on ?? false)),
        Flexible(child: Text(label)),
      ],
    ),
  );
}

class LabelledSlider extends StatelessWidget {
  const LabelledSlider({
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.width = 260,
    super.key,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final double width;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

class EffectEditor extends StatelessWidget {
  const EffectEditor({
    required this.label,
    required this.slot,
    required this.onChanged,
    super.key,
  });
  final String label;
  final EffectSlot slot;
  final void Function(EffectSlot Function(EffectSlot slot) change) onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Choice(
          label: label,
          value: slot.type,
          options: EffectType.values,
          nameOf: Strings.effect,
          width: 260,
          onChanged: (type) => onChanged((slot) => slot.copyWith(type: type)),
        ),
        if (slot.type != EffectType.none) ...[
          LabelledSlider(
            label: '${Strings.amount}: ${(slot.amount * 100).round()}',
            value: slot.amount,
            onChanged: (amount) =>
                onChanged((slot) => slot.copyWith(amount: amount)),
          ),
          Check(
            label: Strings.on,
            value: slot.enabled,
            onChanged: (on) => onChanged((slot) => slot.copyWith(enabled: on)),
          ),
        ],
      ],
    ),
  );
}

/// Asks before something that cannot be taken back.
Future<bool> confirm(BuildContext context, String question, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

/// Asks for a short text. Null means that nothing should happen.
Future<String?> askText(
  BuildContext context,
  String title,
  String start, {
  TextInputType? keyboard,
}) => showDialog<String>(
  context: context,
  builder: (context) =>
      _TextDialog(title: title, start: start, keyboard: keyboard),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.start, this.keyboard});
  final String title;
  final String start;
  final TextInputType? keyboard;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.start)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.start.length,
    );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final text = _text.text.trim();
    Navigator.pop(context, text.isEmpty ? null : text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: 40,
      keyboardType: widget.keyboard,
      onSubmitted: (_) => _done(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(Strings.cancel),
      ),
      FilledButton(onPressed: _done, child: const Text(Strings.ok)),
    ],
  );
}
