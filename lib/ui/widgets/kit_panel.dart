import 'package:material_ui/material_ui.dart';

import '../scope.dart';
import '../strings.dart';
import 'fields.dart';

class KitPanel extends StatelessWidget {
  const KitPanel({super.key});

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.kits, state.selected.group),
    (context, studio, view) {
      final (kits, group) = view;
      return Panel(
        title: Strings.kits,
        children: [
          Text(Strings.kitsHint),
          OutlinedButton(
            onPressed: () async {
              final name = await askText(
                context,
                Strings.kitName,
                'Kit ${kits.length + 1}',
              );
              if (name != null) await studio.projects.saveKit(name);
            },
            child: Text(Strings.saveKit(group)),
          ),
          for (final kit in kits)
            Row(
              children: [
                Expanded(child: Text(kit.name)),
                if (!kit.builtIn)
                  IconButton(
                    tooltip: Strings.remove,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await confirm(
                        context,
                        Strings.confirmRemove,
                        Strings.remove,
                      )) {
                        await studio.projects.removeKit(kit);
                      }
                    },
                  ),
                OutlinedButton(
                  onPressed: () async {
                    if (await confirm(
                      context,
                      Strings.confirmLoadKit,
                      Strings.loadKit(group),
                    )) {
                      studio.projects.loadKit(kit);
                    }
                  },
                  child: Text(Strings.loadKit(group)),
                ),
              ],
            ),
        ],
      );
    },
  );
}
