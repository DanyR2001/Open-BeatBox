import 'dart:async';

import '../domain/controller.dart';
import '../domain/project.dart';
import 'actions.dart';
import 'backup.dart';
import 'calibrator.dart';
import 'file_recorder.dart';
import 'hardware.dart';
import 'history.dart';
import 'joystick.dart';
import 'live_slicer.dart';
import 'navigation.dart';
import 'performer.dart';
import 'ports.dart';
import 'projects.dart';
import 'resampler.dart';
import 'sampler.dart';
import 'sequencer.dart';
import 'settings.dart';
import 'sounds.dart';
import 'state.dart';

const _logLength = 50;
const _watchDevices = Duration(milliseconds: 250);

/// Wires the application together. The interface and the tests both talk to this object.
class Studio {
  Studio._({
    required this.state,
    required this.engine,
    required this.history,
    required this.sequencer,
    required this.actions,
    required this.projects,
    required this.joystick,
    required this.hardware,
    required this.sounds,
    required this.sampler,
    required this.liveSlicer,
    required this.resampler,
    required this.calibrator,
    required this.fileRecorder,
    required this.backup,
    required this._files,
    required this._settings,
  });

  factory Studio({
    required AudioEngine engine,
    required DocumentStore store,
    required Microphone microphone,
    required Files files,
    required String Function(int number) recordingName,
    required String Function() createId,
  }) {
    final factory = engine.loadFactory();
    final kitIds = [
      for (final kit in factory) [for (final sound in kit.sounds) sound.id],
    ];
    final state =
        AppState(Project.create(id: createId(), name: 'Beat 1', kits: kitIds))
          ..sounds = [for (final kit in factory) ...kit.sounds]
          ..kits = [
            for (final (index, kit) in factory.indexed)
              Kit(
                id: 'factory/$index',
                name: kit.name,
                pads: Group.create(kitIds[index]).pads,
                builtIn: true,
              ),
          ];
    final history = History(state);
    final sequencer = Sequencer(state, engine, history);
    final performer = Performer(state, engine, sequencer);
    final actions = Actions(state, engine, sequencer, createId);
    final projects = Projects(
      state,
      store,
      createId: createId,
      factoryKits: kitIds,
      onSwitch: sequencer.stop,
    );
    final sounds = Sounds(state, engine, store, history, createId);
    final sampler = Sampler(state, microphone, sounds, recordingName);
    final liveSlicer = LiveSlicer(state, engine, sounds);
    final resampler = Resampler(state, engine, sequencer, sounds);
    final calibrator = Calibrator(state, engine);
    final settings = Settings(state, store);
    final joystick = Joystick(
      state,
      Navigation(state, actions, sounds, projects),
    );
    return Studio._(
      state: state,
      engine: engine,
      history: history,
      sequencer: sequencer,
      actions: actions,
      projects: projects,
      joystick: joystick,
      hardware: Hardware(
        state,
        actions,
        performer,
        joystick,
        history,
        sampler,
        [resampler, liveSlicer, calibrator],
      ),
      sounds: sounds,
      sampler: sampler,
      liveSlicer: liveSlicer,
      resampler: resampler,
      calibrator: calibrator,
      fileRecorder: FileRecorder(state, engine, files),
      backup: Backup(
        state,
        engine,
        files,
        projects,
        sounds,
        settings,
        createId,
      ),
      files: files,
      settings: settings,
    ).._listen();
  }

  final AppState state;
  final AudioEngine engine;
  final History history;
  final Sequencer sequencer;
  final Actions actions;
  final Projects projects;
  final Joystick joystick;
  final Hardware hardware;
  final Sounds sounds;
  final Sampler sampler;
  final LiveSlicer liveSlicer;
  final Resampler resampler;
  final Calibrator calibrator;
  final FileRecorder fileRecorder;
  final Backup backup;
  final Files _files;
  final Settings _settings;

  Timer? _watching;
  Object? _mixed;
  Object? _punched;
  Object? _live;
  bool _punching = false;
  String _projectId = '';

  /// Reads what was saved, then starts looking after the devices.
  Future<void> start() async {
    await _settings.start();
    openSpeakers();
    await sounds.start();
    await projects.start();
    _watching = Timer.periodic(_watchDevices, (_) => _refreshDevices());
  }

  void dispose() {
    _watching?.cancel();
    engine.onMessage = null;
  }

  /// Chooses the speakers by name. Null means that the system decides.
  void chooseOutput(String? name) {
    state.update(() => state.outputName = name);
    openSpeakers();
  }

  void chooseBuffer(int? buffer) {
    state.update(() => state.buffer = buffer);
    openSpeakers();
  }

  void openSpeakers() {
    final wanted = state.outputName;
    final output = engine.status.outputs
        .where((output) => output.name == wanted)
        .firstOrNull;
    _openedOutput = output?.id;
    engine.openSpeakers(output: output?.id, buffer: state.buffer);
  }

  String? _openedOutput;

  void _refreshDevices() {
    final wasConnected = state.connected;
    final status = engine.status;
    state.update(() => state.device = status);
    if (wasConnected && !state.connected) hardware.releaseAll();
    // The speakers chosen last time may be plugged in later than the app starts.
    final wanted = status.outputs
        .where((output) => output.name == state.outputName)
        .firstOrNull;
    if (wanted?.id != _openedOutput) openSpeakers();
  }

  void _listen() {
    engine.onMessage = (bytes, event) {
      final message = Message(bytes, event);
      state.messages = [message, ...state.messages.take(_logLength - 1)];
      if (event != null) hardware.handle(event);
      if (state.page == AppPage.settings) state.update(() {});
    };
    state.addListener(_follow);
    _follow();
  }

  /// Hands to the engine what changed.
  void _follow() {
    final project = state.project;
    final mix = (project, state.stick);
    if (mix != _mixed) {
      _mixed = mix;
      engine.applyMix(project, state.stick);
    }
    final punches = (state.punches, state.punch, project.bpm);
    if (punches != _punched) {
      _punched = punches;
      engine.applyPunches(
        state.punches,
        state.punch,
        project.bpm,
        sequencer.timeOf(0),
      );
    }
    _prepareLivePads();

    if (state.page != AppPage.sample) _leaveSamplePage();
    final punching =
        state.punches.isNotEmpty || state.padShortcut == PadShortcut.punch;
    final ended = _punching && !punching;
    _punching = punching;
    if (ended) joystick.punchesEnded();
    if (project.id != _projectId) {
      _projectId = project.id;
      joystick.reset();
    }
  }

  /// An input or a sound that nobody sees must not go on.
  void _leaveSamplePage() {
    if (state.input != InputState.closed) sampler.close();
    if (state.liveCut != null) liveSlicer.cancel();
  }

  /// Tells the engine what each pad of the box would play, so that it does not have to ask.
  void _prepareLivePads() {
    final group = state.group;
    final selected = state.selected;
    final free =
        state.padShortcut == null &&
        !state.shift &&
        !state.roll &&
        !state.levels &&
        state.placing == null &&
        state.liveCut == null &&
        state.calibrating == null &&
        !(state.page == AppPage.sequence && state.stepEntry);
    final live = (
      free,
      selected.group,
      group.pads,
      group.melodic,
      state.accent,
      state.soundsLoaded,
    );
    if (live == _live) return;
    _live = live;
    for (var pad = 0; pad < padsPerGroup; pad++) {
      final voice = free ? group.voiceOf(pad) : null;
      // A second press stops a loop, and only the performer knows which one it is.
      final loops =
          voice != null && voice.settings.loop && !voice.settings.gate;
      engine.setLive(
        pad,
        (group: selected.group, pad: pad),
        loops ? null : voice,
        state.accent.velocity,
      );
    }
  }

  /// Files that the user chooses go on the selected pad and on the ones after it.
  Future<void> importAudio() async {
    final ref = state.selected;
    await sounds.import(await _files.pickAudio(), ref);
  }

  /// The screen acts as a second BeatBox.
  void control(ControllerEvent event) => hardware.handle(event);
}
