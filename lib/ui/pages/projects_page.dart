import 'package:material_ui/material_ui.dart';

import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/fields.dart';

class ProjectsPage extends StatelessWidget {
  const ProjectsPage({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [_ProjectList(), _BackupPanel()],
  );
}

class _BackupPanel extends StatelessWidget {
  const _BackupPanel();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.working, state.restored),
    (context, studio, view) {
      final (working, restored) = view;
      final backup = studio.backup;
      return Panel(
        title: Strings.backup,
        children: [
          Text(Strings.backupHint),
          ControlRow(
            children: [
              for (final (label, action) in [
                (Strings.saveEverything, backup.saveEverything),
                (Strings.shareProject, backup.saveProject),
                (Strings.openFile, backup.restore),
              ])
                PressButton(label: label, onPressed: working ? null : action),
              if (working) Text(Strings.working),
            ],
          ),
          if (restored != null)
            for (final line in Strings.restored(restored)) Text(line),
        ],
      );
    },
  );
}

class _ProjectList extends StatelessWidget {
  const _ProjectList();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (
      state.projects,
      state.project.id,
      state.project.name,
      state.projectCursor,
    ),
    (context, studio, view) {
      final (projects, currentId, name, cursor) = view;
      return Panel(
        title: name,
        children: [
          ControlRow(
            children: [
              OutlinedButton(
                onPressed: () async {
                  final typed = await askText(
                    context,
                    Strings.projectName,
                    name,
                  );
                  if (typed != null) {
                    studio.state.edit(
                      (project) => project.copyWith(name: typed),
                    );
                  }
                },
                child: Text(Strings.projectName),
              ),
              FilledButton(
                onPressed: () async {
                  final typed = await askText(
                    context,
                    Strings.newProject,
                    'Beat ${projects.length + 1}',
                  );
                  if (typed != null) await studio.projects.create(typed);
                },
                child: Text(Strings.newProject),
              ),
            ],
          ),
          Text(Strings.autosave),
          for (final project in projects)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: project.id == cursor ? BoxColors.boardLight : null,
                border: const Border(
                  top: BorderSide(color: BoxColors.boardLight),
                ),
              ),
              child: Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: Text(
                      project.name,
                      style: printed.copyWith(fontSize: 17),
                    ),
                  ),
                  if (project.id == currentId)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(Strings.current),
                    )
                  else ...[
                    IconButton(
                      tooltip: Strings.remove,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (await confirm(
                          context,
                          '${project.name}: ${Strings.confirmRemove}',
                          Strings.remove,
                        )) {
                          await studio.projects.remove(project.id);
                        }
                      },
                    ),
                    OutlinedButton(
                      onPressed: () => studio.projects.open(project.id),
                      child: Text(Strings.open),
                    ),
                  ],
                ],
              ),
            ),
        ],
      );
    },
  );
}
