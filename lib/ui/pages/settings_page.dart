import 'package:material_ui/material_ui.dart';

import '../../application/calibrator.dart';
import '../../application/state.dart';
import '../../domain/controller.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/fields.dart';

const _buffers = [null, 64, 128, 256, 512];

String _hex(List<int> bytes) => [
  for (final byte in bytes)
    byte.toRadixString(16).padLeft(2, '0').toUpperCase(),
].join(' ');

/// Language, speakers, timing, and what the box is saying.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [_General(), _Speakers(), _Timing(), _Box()],
  );
}

class _General extends StatelessWidget {
  const _General();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.language,
    (context, studio, language) => Panel(
      title: Strings.page(AppPage.settings),
      children: [
        Choice<String?>(
          label: Strings.language,
          value: language,
          options: const [null, 'it', 'en'],
          nameOf: Strings.languageName,
          width: 240,
          onChanged: (language) =>
              studio.state.update(() => studio.state.language = language),
        ),
        PressButton(
          label: Strings.page(AppPage.guide),
          onPressed: () => studio.actions.showPage(AppPage.guide),
        ),
      ],
    ),
  );
}

class _Timing extends StatelessWidget {
  const _Timing();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.calibrating, state.latency),
    (context, studio, view) {
      final (hits, latency) = view;
      final calibrator = studio.calibrator;
      return Panel(
        title: Strings.timing,
        children: [
          Text(Strings.timingHint),
          ControlRow(
            children: [
              PressButton(
                label: hits == null ? Strings.calibrate : Strings.cancel,
                on: hits != null,
                color: BoxColors.red,
                onPressed: hits == null ? calibrator.start : calibrator.cancel,
              ),
              if (hits != null) Text(Strings.calibrating(hits, hitsNeeded)),
              LabelledSlider(
                label: Strings.correction((latency * 1000).round()),
                value: latency,
                min: -longestLatency,
                max: longestLatency,
                divisions: 600,
                onChanged: calibrator.set,
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _Speakers extends StatelessWidget {
  const _Speakers();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (state.device, state.outputName, state.buffer),
    (context, studio, view) {
      final (device, outputName, buffer) = view;
      final names = {
        for (final output in device.outputs)
          output.name: Strings.device(output),
      };
      final speakers = device.speakers;
      final latency = device.latency;
      return Panel(
        title: Strings.speakers,
        children: [
          ControlRow(
            children: [
              Choice<String?>(
                label: Strings.outputLabel,
                value: outputName,
                options: [null, ...names.keys],
                nameOf: (name) => names[name] ?? Strings.systemDefault,
                width: 280,
                onChanged: studio.chooseOutput,
              ),
              Choice<int?>(
                label: Strings.buffer,
                value: buffer,
                options: _buffers,
                nameOf: (buffer) => '${buffer ?? Strings.automatic}',
                width: 140,
                onChanged: studio.chooseBuffer,
              ),
            ],
          ),
          Text(Strings.bufferHint),
          if (speakers != null)
            Text(
              '${speakers.name}, ${speakers.sampleRate} Hz'
              '${speakers.buffer == null ? '' : ', ${speakers.buffer}'}',
            ),
          if (latency != null) Text(Strings.latency(latency)),
          if (device.dropouts > 0) Text(Strings.dropouts(device.dropouts)),
          if (device.audioError case final error?) Text(error),
        ],
      );
    },
  );
}

class _Box extends StatelessWidget {
  const _Box();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => (
      state.device.inputs,
      state.device.midiError,
      state.messages,
      state.stickReversedX,
      state.stickReversedY,
    ),
    (context, studio, view) {
      final (inputs, error, messages, reversedX, reversedY) = view;
      final state = studio.state;
      return Panel(
        title: 'BeatBox',
        children: [
          Text(
            inputs.isEmpty ? Strings.waitingForBox : Strings.connected(inputs),
          ),
          if (error != null) Text(error),
          if (messages.any((message) => !message.recognised))
            Text(Strings.modeHint),
          const SmallTitle(Strings.stick),
          Text(Strings.stickReverseHint),
          ControlRow(
            children: [
              Check(
                label: Strings.reverseX,
                value: reversedX,
                onChanged: (on) =>
                    state.update(() => state.stickReversedX = on),
              ),
              Check(
                label: Strings.reverseY,
                value: reversedY,
                onChanged: (on) =>
                    state.update(() => state.stickReversedY = on),
              ),
            ],
          ),
          if (_stickNow(messages) case (final x?, final y?))
            Text(Strings.stickPosition(x, y)),
          SmallTitle(Strings.messages),
          if (messages.isEmpty) Text(Strings.noMessages),
          for (final message in messages.take(20))
            Text(
              message.recognised
                  ? _hex(message.bytes)
                  : '${_hex(message.bytes)}  ${Strings.notRecognised}',
            ),
        ],
      );
    },
  );
}

/// Last position the joystick sent, in percent.
(int?, int?) _stickNow(List<Message> messages) {
  int? last(StickAxis axis) {
    for (final Message(:event) in messages) {
      if (event case StickMoveEvent(axis: final a, :final value)
          when a == axis) {
        return (value * 100).round();
      }
    }
    return null;
  }

  final (x, y) = (last(StickAxis.x), last(StickAxis.y));
  return x == null && y == null ? (null, null) : (x ?? 50, y ?? 50);
}
