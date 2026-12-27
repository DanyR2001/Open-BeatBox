import 'package:material_ui/material_ui.dart';

import '../guide.dart';
import '../theme.dart';

/// The user guide: the list of its chapters, each one opening where it is.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [for (final chapter in guide) _ChapterTile(chapter)],
  );
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile(this.chapter);
  final Chapter chapter;

  @override
  Widget build(BuildContext context) {
    final (:title, :steps, :text, :controls) = chapter;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: BoxColors.paper,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: BoxColors.ink, width: 1.5),
        ),
        child: ExpansionTile(
          title: Text(title, style: printed.copyWith(fontSize: 20)),
          shape: const Border(),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          children: [
            for (final (index, step) in steps.indexed)
              _Paragraph('${index + 1}. $step'),
            ...text.map(_Paragraph.new),
            for (final (control, action) in controls)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        control,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Expanded(flex: 3, child: Text(action)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(text));
}
