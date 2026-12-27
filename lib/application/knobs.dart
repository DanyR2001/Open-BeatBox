import '../domain/clock.dart';
import '../domain/project.dart';
import 'state.dart';

/// What a knob controls. Its wording lives in the interface.
enum KnobTarget {
  tempo,
  swing,
  master,
  groupVolume,
  groupPan,
  groupEffect,
  masterEffect,
  volume,
  pitch,
  start,
  end,
  attack,
  decay,
  sustain,
  release,
}

typedef ProjectEdit = Project Function(Project project);

class Knob {
  const Knob({
    required this.target,
    this.index = 0,
    required this.value,
    required this.display,
    this.dimmed = false,
    this.turn = 0.01,
    required this.set,
    required this.press,
  });

  final KnobTarget target;

  /// Which group or which effect.
  final int index;

  /// Position between 0 and 1.
  final double value;
  final String display;
  final bool dimmed;

  /// How far one message of the encoder goes. It sends about four for each click.
  final double turn;
  final ProjectEdit Function(double value) set;
  final ProjectEdit press;
}

const _maxSemitones = 24;
const _maxAttack = 1.0;
const _maxDecay = 2.0;
const _maxRelease = 2.0;
const _minRegion = 0.005;

String _percent(double value) => '${(value * 100).round()}';
String _seconds(double value) => '${value.toStringAsFixed(2)} s';
String _short(double value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

/// The four knobs as they are right now, for both the screen and the box.
List<Knob> currentKnobs(AppState state) {
  final group = state.selected.group;
  if (state.shift && state.page == AppPage.sequence) return _groove(state);
  return switch (state.knobPage) {
    KnobPage.mixer => [
      for (var index = 0; index < groupCount; index++)
        state.shift ? _pan(state, index) : _volume(state, index),
    ],
    KnobPage.effects => [
      _effect(state, (group: group, slot: 0)),
      _effect(state, (group: group, slot: 1)),
      _effect(state, (group: null, slot: 0)),
      _effect(state, (group: null, slot: 1)),
    ],
    KnobPage.sound => _sound(state),
    KnobPage.envelope => _envelope(state),
  };
}

/// On the Sequence page Shift gives the knobs that shape the groove.
List<Knob> _groove(AppState state) {
  final Project(:bpm, :swing, :masterVolume) = state.project;
  const span = maxBpm - minBpm;
  return [
    Knob(
      target: KnobTarget.tempo,
      value: (bpm - minBpm) / span,
      display: _short(bpm),
      turn: 0.25 / span,
      set: (value) {
        final next = ((minBpm + value * span) * 4).roundToDouble() / 4;
        return (project) => project.copyWith(bpm: next);
      },
      press: (project) => project.copyWith(bpm: bpm.roundToDouble()),
    ),
    Knob(
      target: KnobTarget.swing,
      value: (swing - straight) / (maxSwing - straight),
      display: '${swing.round()}%',
      set: (value) =>
          (project) =>
              project.copyWith(swing: straight + value * (maxSwing - straight)),
      press: (project) => project.copyWith(swing: straight),
    ),
    Knob(
      target: KnobTarget.master,
      value: masterVolume,
      display: _percent(masterVolume),
      set: (value) =>
          (project) => project.copyWith(masterVolume: value),
      press: (project) => project.copyWith(masterVolume: defaultVolume),
    ),
    _pan(state, state.selected.group),
  ];
}

Knob _volume(AppState state, int index) {
  final volume = state.project.groups[index].volume;
  ProjectEdit set(double value) =>
      (project) => project.editGroup(index, (g) => g.copyWith(volume: value));
  return Knob(
    target: KnobTarget.groupVolume,
    index: index,
    value: volume,
    display: _percent(volume),
    set: set,
    press: set(defaultVolume),
  );
}

Knob _pan(AppState state, int index) {
  final pan = state.project.groups[index].pan;
  final amount = (pan * 100).round();
  ProjectEdit set(double value) =>
      (project) =>
          project.editGroup(index, (g) => g.copyWith(pan: value * 2 - 1));
  return Knob(
    target: KnobTarget.groupPan,
    index: index,
    value: (pan + 1) / 2,
    display: amount == 0 ? '0' : '${amount < 0 ? '←' : '→'} ${amount.abs()}',
    set: set,
    press: set(0.5),
  );
}

Knob _effect(AppState state, EffectTarget target) {
  final slot = state.project.effect(target);
  return Knob(
    target: target.group == null
        ? KnobTarget.masterEffect
        : KnobTarget.groupEffect,
    index: target.slot,
    value: slot.amount,
    display: _percent(slot.amount),
    dimmed: slot.active.index == 0,
    set: (value) =>
        (project) =>
            project.editEffect(target, (s) => s.copyWith(amount: value)),
    press: (project) =>
        project.editEffect(target, (s) => s.copyWith(enabled: !s.enabled)),
  );
}

/// A knob for one number of the selected pad, which goes from 0 to [max].
Knob _padKnob(
  AppState state,
  KnobTarget target, {
  required double value,
  double max = 1,
  required double rest,
  String Function(double value) display = _percent,
  required PadSettings Function(PadSettings pad, double value) change,
}) {
  final ref = state.selected;
  ProjectEdit set(double value) =>
      (project) => project.editPad(ref, (pad) => change(pad, value));
  return Knob(
    target: target,
    value: value / max,
    display: display(value),
    set: (value) => set(value * max),
    press: set(rest),
  );
}

List<Knob> _sound(AppState state) {
  final pad = state.pad;
  final semitones = pad.semitones;
  ProjectEdit pitch(double value) =>
      (project) => project.editPad(
        state.selected,
        (pad) => pad.copyWith(semitones: value),
      );
  return [
    _padKnob(
      state,
      KnobTarget.volume,
      value: pad.volume,
      rest: defaultVolume,
      change: (pad, value) => pad.copyWith(volume: value),
    ),
    Knob(
      target: KnobTarget.pitch,
      value: (semitones + _maxSemitones) / (2 * _maxSemitones),
      display: '${semitones > 0 ? '+' : ''}${_short(semitones)}',
      set: (value) =>
          pitch(((value * 2 - 1) * _maxSemitones * 4).roundToDouble() / 4),
      press: pitch(0),
    ),
    _padKnob(
      state,
      KnobTarget.start,
      value: pad.start,
      rest: 0,
      change: (pad, value) => pad.copyWith(
        start: value.clamp(0, (pad.end - _minRegion).clamp(0, 1)),
      ),
    ),
    _padKnob(
      state,
      KnobTarget.end,
      value: pad.end,
      rest: 1,
      change: (pad, value) => pad.copyWith(
        end: value.clamp((pad.start + _minRegion).clamp(0, 1), 1),
      ),
    ),
  ];
}

List<Knob> _envelope(AppState state) {
  final pad = state.pad;
  return [
    _padKnob(
      state,
      KnobTarget.attack,
      value: pad.attack,
      max: _maxAttack,
      rest: 0,
      display: _seconds,
      change: (pad, value) => pad.copyWith(attack: value),
    ),
    _padKnob(
      state,
      KnobTarget.decay,
      value: pad.decay,
      max: _maxDecay,
      rest: 0,
      display: _seconds,
      change: (pad, value) => pad.copyWith(decay: value),
    ),
    _padKnob(
      state,
      KnobTarget.sustain,
      value: pad.sustain,
      rest: 1,
      change: (pad, value) => pad.copyWith(sustain: value),
    ),
    _padKnob(
      state,
      KnobTarget.release,
      value: pad.release,
      max: _maxRelease,
      rest: 0.03,
      display: _seconds,
      change: (pad, value) => pad.copyWith(release: value),
    ),
  ];
}

extension KnobActions on AppState {
  void setKnob(int index, double value) =>
      edit(currentKnobs(this)[index].set(value.clamp(0, 1)));

  void turnKnob(int index, int direction) {
    final knob = currentKnobs(this)[index];
    setKnob(index, knob.value + direction * knob.turn);
  }

  void pressKnob(int index) => edit(currentKnobs(this)[index].press);
}
