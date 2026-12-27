import 'package:material_ui/material_ui.dart';

import '../../domain/project.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import 'fields.dart';

/// Turns the loop, or one group of it, into a single sound.
class ResamplePanel extends StatefulWidget {
  const ResamplePanel({super.key});

  @override
  State<ResamplePanel> createState() => _ResamplePanelState();
}

class _ResamplePanelState extends State<ResamplePanel> {
  int? _group;

  @override
  Widget build(BuildContext context) => Watch((state) => state.resampling, (
    context,
    studio,
    running,
  ) {
    void start() {
      final loops = studio.state.sounds.where((s) => s.name.startsWith('Loop'));
      studio.resampler.start(_group, 'Loop ${loops.length + 1}');
    }

    return Panel(
      title: Strings.resample,
      children: [
        Text(Strings.resampleHint),
        ControlRow(
          children: [
            Choice<int?>(
              label: Strings.resampleWhat,
              value: _group,
              options: [null, for (var i = 0; i < groupCount; i++) i],
              nameOf: (group) => group == null
                  ? Strings.resampleAll
                  : '${Strings.groupLabel} ${groupName(group)}',
              width: 160,
              onChanged: (group) => setState(() => _group = group),
            ),
            PressButton(
              label: running == null ? Strings.resampleStart : Strings.cancel,
              on: running != null,
              color: BoxColors.red,
              onPressed: running == null ? start : studio.resampler.cancel,
            ),
            if (running != null) Text(Strings.resampleRound(running.round)),
          ],
        ),
      ],
    );
  });
}
