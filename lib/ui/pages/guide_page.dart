import 'package:material_ui/material_ui.dart';

import '../guide.dart';
import '../strings.dart';
import '../theme.dart';

/// The user guide: the list of its chapters, each one opening where it is, and a search.
class GuidePage extends StatefulWidget {
  const GuidePage({super.key});

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _typed,
    builder: (context, typed, _) {
      final query = typed.text.trim();
      final found = searchGuide(query);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: _typed,
              decoration: InputDecoration(
                labelText: Strings.searchGuide,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: Strings.close,
                        icon: const Icon(Icons.close),
                        onPressed: _typed.clear,
                      ),
              ),
            ),
          ),
          if (found.isEmpty) Text(Strings.notInGuide),
          for (final chapter in found)
            _ChapterTile(
              chapter,
              // Another search opens its results again.
              key: ValueKey((query, chapter.title)),
              open: query.isNotEmpty,
            ),
        ],
      );
    },
  );
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile(this.chapter, {required this.open, super.key});
  final Chapter chapter;
  final bool open;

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
          initiallyExpanded: open,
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
