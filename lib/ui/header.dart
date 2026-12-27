import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../application/state.dart';
import '../domain/project.dart';
import 'scope.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets/fields.dart';

/// Transport and tempo, in sight on every page.
class Header extends StatelessWidget {
  const Header({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: LayoutBuilder(
      builder: (context, size) => ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final child in <Widget>[
            const _Transport(),
            const _Connection(),
            const _Tempo(),
            const _Click(),
            if (size.maxWidth > 700) const _MasterVolume(),
            const _LevelMeter(),
            const _FileButton(),
            const _GuideButton(),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(child: child),
            ),
        ],
      ),
    ),
  );
}

class _Transport extends StatelessWidget {
  const _Transport();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.playing, state.recording, state.countIn),
    (context, studio, view) {
      final (playing, recording, countIn) = view;
      return Row(
        spacing: 6,
        children: [
          PressButton(
            label: playing ? Strings.stop : Strings.play,
            icon: playing ? Icons.stop : Icons.play_arrow,
            on: playing,
            color: BoxColors.green,
            onPressed: studio.actions.togglePlay,
          ),
          PressButton(
            label: Strings.record,
            icon: Icons.fiber_manual_record,
            on: recording,
            color: BoxColors.red,
            onPressed: studio.actions.toggleRecord,
          ),
          if (countIn != null)
            Text('$countIn', style: printed.copyWith(fontSize: 26)),
        ],
      );
    },
  );
}

class _Tempo extends StatelessWidget {
  const _Tempo();

  @override
  Widget build(BuildContext context) => Watch((state) => state.project.bpm, (
    context,
    studio,
    bpm,
  ) {
    final text = bpm == bpm.roundToDouble()
        ? '${bpm.round()}'
        : bpm.toStringAsFixed(2);
    return Row(
      spacing: 4,
      children: [
        PressButton(
          label: '−',
          onPressed: () => studio.actions.setBpm(bpm - 1),
        ),
        InkWell(
          onTap: () async {
            final typed = await askText(
              context,
              'BPM (${minBpm.round()}–${maxBpm.round()})',
              text,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
            );
            final value = double.tryParse((typed ?? '').replaceAll(',', '.'));
            if (value != null) studio.actions.setBpm(value);
          },
          child: SizedBox(
            width: 48,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(text, style: printed.copyWith(fontSize: 20, height: 1)),
                const Text('BPM', style: TextStyle(fontSize: 10, height: 1)),
              ],
            ),
          ),
        ),
        PressButton(
          label: '+',
          onPressed: () => studio.actions.setBpm(bpm + 1),
        ),
        PressButton(label: Strings.tap, onPressed: studio.actions.tapTempo),
      ],
    );
  });
}

class _Click extends StatelessWidget {
  const _Click();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.metronome, state.countInOn),
    (context, studio, view) {
      final (metronome, countIn) = view;
      return Row(
        spacing: 6,
        children: [
          PressButton(
            label: Strings.metronome(metronome),
            on: metronome != MetronomeMode.off,
            onPressed: studio.actions.nextMetronome,
          ),
          PressButton(
            label: Strings.countIn(on: countIn),
            on: countIn,
            onPressed: () =>
                studio.state.update(() => studio.state.countInOn = !countIn),
          ),
        ],
      );
    },
  );
}

class _MasterVolume extends StatelessWidget {
  const _MasterVolume();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.project.masterVolume,
    (context, studio, volume) => Row(
      children: [
        Text('Master', style: printed.copyWith(fontSize: 14)),
        SizedBox(
          width: 130,
          child: Slider(
            value: volume,
            onChanged: (value) => studio.state.edit(
              (project) => project.copyWith(masterVolume: value),
            ),
          ),
        ),
      ],
    ),
  );
}

class _LevelMeter extends StatefulWidget {
  const _LevelMeter();

  @override
  State<_LevelMeter> createState() => _LevelMeterState();
}

class _LevelMeterState extends State<_LevelMeter> {
  final _level = ValueNotifier<double>(0);
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 60), (_) {
      _level.value = StudioScope.of(context).engine.level.clamp(0, 1);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _level.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ValueListenableBuilder(
      valueListenable: _level,
      builder: (context, level, _) => SizedBox(
        width: 60,
        height: 10,
        child: LinearProgressIndicator(
          value: level,
          backgroundColor: BoxColors.boardEdge,
          color: level > 0.95 ? BoxColors.red : BoxColors.green,
        ),
      ),
    ),
  );
}

class _FileButton extends StatelessWidget {
  const _FileButton();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.capturing,
    (context, studio, capturing) => PressButton(
      label: capturing ? Strings.captureStop : Strings.capture,
      on: capturing,
      color: BoxColors.red,
      onPressed: studio.fileRecorder.toggle,
    ),
  );
}

class _GuideButton extends StatelessWidget {
  const _GuideButton();

  @override
  Widget build(BuildContext context) => PressButton(
    label: Strings.page(AppPage.guide),
    onPressed: () => StudioScope.of(context).actions.showPage(AppPage.guide),
  );
}

class _Connection extends StatelessWidget {
  const _Connection();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.connected,
    (context, studio, connected) => IconButton(
      icon: Icon(
        connected ? Icons.usb : Icons.usb_off,
        color: connected ? BoxColors.green : BoxColors.ink,
      ),
      tooltip: connected ? 'BeatBox' : Strings.waitingForBox,
      onPressed: () => studio.actions.showPage(AppPage.settings),
    ),
  );
}
