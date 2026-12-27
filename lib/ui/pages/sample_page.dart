import 'package:material_ui/material_ui.dart';

import '../../application/ports.dart';
import '../../application/state.dart';
import '../../domain/project.dart';
import '../../domain/sound.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/envelope_editor.dart';
import '../widgets/fields.dart';
import '../widgets/kit_panel.dart';
import '../widgets/slicer.dart';

const _takeBars = [0, 1, 2, 4];

/// Brings sounds in and shapes them.
class SamplePage extends StatelessWidget {
  const SamplePage({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [_SoundPanel(), _Library(), KitPanel()],
  );
}

class _SoundPanel extends StatelessWidget {
  const _SoundPanel();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.selected, state.pad.sampleId, state.sounds),
    (context, studio, view) {
      final (selected, id, _) = view;
      final place =
          '${groupName(selected.group)}${printedNumber(selected.pad)}';
      return Panel(
        title:
            '${Strings.pads} $place: '
            '${studio.state.soundName(id) ?? Strings.empty}',
        children: [
          const _Recorder(),
          if (id == null)
            Text(Strings.noSound)
          else ...[
            // Another sound starts with its own zoom and cuts.
            _Shape(key: ValueKey(id), id: id),
            SmallTitle(Strings.knobPage(KnobPage.envelope)),
            const EnvelopeEditor(),
          ],
        ],
      );
    },
  );
}

/// The waveform of a sound, as soon as it is in memory.
class _Shape extends StatefulWidget {
  const _Shape({required this.id, super.key});
  final String id;

  @override
  State<_Shape> createState() => _ShapeState();
}

class _ShapeState extends State<_Shape> {
  Sound? _sound;

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.soundsLoaded, state.pad.start, state.pad.end),
    (context, studio, view) {
      final (_, start, end) = view;
      final sound = _sound ??= studio.engine.audioOf(widget.id);
      if (sound == null || sound.frames == 0) return Text(Strings.working);
      return Slicer(
        soundId: widget.id,
        sound: sound,
        region: (start: start, end: end),
      );
    },
  );
}

class _Recorder extends StatelessWidget {
  const _Recorder();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (
      state.input,
      state.take,
      state.device.microphones,
      state.inputName,
      state.skipSilence,
      state.waitForSound,
      state.takeBars,
    ),
    (context, studio, view) {
      final (input, take, microphones, name, skip, wait, bars) = view;
      final state = studio.state;
      final update = state.update;
      final names = {
        for (final device in microphones) device.name: Strings.device(device),
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          ControlRow(
            children: [
              PressButton(
                label: take == null
                    ? Strings.microphoneStart
                    : Strings.microphoneStop,
                on: take != null,
                color: BoxColors.red,
                onPressed: () => studio.sampler.toggle(state.selected),
              ),
              PressButton(
                label: Strings.importAudio,
                onPressed: studio.importAudio,
              ),
              if (input == InputState.open && take == null) ...[
                PressButton(
                  label: Strings.recover,
                  onPressed: () => studio.sampler.recover(state.selected),
                ),
                PressButton(
                  label: Strings.closeInput,
                  onPressed: studio.sampler.close,
                ),
              ],
            ],
          ),
          Text(
            take == null
                ? Strings.inputState(input)
                : take.waiting
                ? Strings.waitingForSound
                : Strings.recordingNow,
          ),
          ControlRow(
            children: [
              Check(
                label: Strings.skipSilence,
                value: skip,
                onChanged: (on) => update(() => state.skipSilence = on),
              ),
              Check(
                label: Strings.waitForSound,
                value: wait,
                onChanged: (on) => update(() => state.waitForSound = on),
              ),
              Choice(
                label: Strings.takeLength,
                value: bars,
                options: _takeBars,
                nameOf: Strings.takeBars,
                width: 170,
                onChanged: (bars) => update(() => state.takeBars = bars),
              ),
              if (names.isNotEmpty)
                Choice<String?>(
                  label: Strings.input,
                  value: name,
                  options: [null, ...names.keys],
                  nameOf: (name) => names[name] ?? Strings.systemDefault,
                  width: 260,
                  onChanged: studio.sampler.choose,
                ),
            ],
          ),
        ],
      );
    },
  );
}

enum _Source { all, own, builtIn }

/// Every sound, to hear and to put on the selected pad.
class _Library extends StatefulWidget {
  const _Library();

  @override
  State<_Library> createState() => _LibraryState();
}

class _LibraryState extends State<_Library> {
  _Source _source = _Source.all;
  String _search = '';

  bool _isShown(SoundInfo sound) =>
      (_source == _Source.all ||
          sound.builtIn == (_source == _Source.builtIn)) &&
      sound.name.toLowerCase().contains(_search.toLowerCase());

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.sounds, state.pad.sampleId, state.soundCursor),
    (context, studio, view) {
      final (sounds, current, cursor) = view;
      final shown = sounds.where(_isShown).toList();
      return Panel(
        title: Strings.library,
        children: [
          ControlRow(
            children: [
              SizedBox(
                width: 200,
                child: TextField(
                  decoration: InputDecoration(
                    labelText: Strings.search,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (text) => setState(() => _search = text),
                ),
              ),
              Tabs(
                options: _Source.values,
                isOn: (option) => option == _source,
                nameOf: (option) => switch (option) {
                  _Source.all => Strings.allSounds,
                  _Source.own => Strings.ownSounds,
                  _Source.builtIn => Strings.builtInSounds,
                },
                onChosen: (option) => setState(() => _source = option),
              ),
            ],
          ),
          if (shown.isEmpty) Text(Strings.nothingFound),
          if (shown.isNotEmpty)
            SizedBox(
              height: 300,
              child: ListView.builder(
                primary: false,
                itemCount: shown.length,
                itemExtent: 48,
                itemBuilder: (context, index) {
                  final sound = shown[index];
                  return Container(
                    color: sound.id == (cursor ?? current)
                        ? BoxColors.boardLight
                        : null,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: Strings.listen,
                          icon: const Icon(Icons.volume_up),
                          onPressed: () => studio.sounds.preview(sound.id),
                        ),
                        Expanded(
                          child: Text(
                            sound.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!sound.builtIn)
                          IconButton(
                            tooltip: Strings.remove,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              if (await confirm(
                                context,
                                '${sound.name}: ${Strings.confirmRemove}',
                                Strings.remove,
                              )) {
                                await studio.sounds.remove(sound.id);
                              }
                            },
                          ),
                        PressButton(
                          label: Strings.useSound,
                          on: sound.id == current,
                          onPressed: () => studio.sounds.assign(
                            studio.state.selected,
                            sound.id,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      );
    },
  );
}
