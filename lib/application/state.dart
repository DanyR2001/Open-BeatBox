import 'package:flutter/foundation.dart';

import '../domain/clock.dart';
import '../domain/controller.dart';
import '../domain/effects.dart';
import '../domain/pattern.dart';
import '../domain/project.dart';
import '../domain/slicing.dart';
import 'ports.dart';

enum AppPage {
  perform,
  sequence,
  song,
  sample,
  mixer,
  projects,
  settings,
  guide,
}

/// What the four knobs control.
enum KnobPage { mixer, effects, sound, envelope }

/// What the pads do while a side button is held.
enum PadShortcut { length, pattern, group, punch, sample }

/// The metronome can be silent, help while recording, or never stop.
enum MetronomeMode { off, recording, always }

/// What the joystick is for: moving around, or bending the master effects.
enum StickMode { navigate, effects }

/// A push of the joystick. 1 is right or down, the way lists are read.
typedef Push = ({StickAxis axis, int direction});

/// Problems shown to the user; the interface owns the wording.
enum Notice {
  saveFailed,
  openFailed,
  soundUnreadable,
  soundInUse,
  microphoneFailed,
  nothingToRecover,
  loopFailed,
  captureFailed,
  importFailed,
  backupFailed,
}

enum InputState { closed, opening, open }

/// How a sound is cut into slices.
enum CutMode { even, attacks, manual, live }

/// A sound being sliced by ear: which pad was pressed at which point of it.
class LiveCut {
  const LiveCut({
    required this.soundId,
    required this.group,
    required this.region,
    this.startedAt,
    this.marks = const {},
  });
  final String soundId;
  final int group;
  final Region region;

  /// Audio time, or null while it waits for the first pad.
  final double? startedAt;
  final Map<int, double> marks;

  LiveCut started(double time) => LiveCut(
    soundId: soundId,
    group: group,
    region: region,
    startedAt: time,
    marks: marks,
  );
  LiveCut marked(int pad, double start) => LiveCut(
    soundId: soundId,
    group: group,
    region: region,
    startedAt: startedAt,
    marks: {...marks, pad: start},
  );
}

/// What a restore did, so that it can be told.
class RestoreReport {
  int projects = 0;

  /// Projects that were different here: both versions are kept.
  int copies = 0;
  int sounds = 0;
  int kits = 0;
  int alreadyHere = 0;
  int unreadable = 0;
}

typedef ProjectSummary = ({String id, String name, int updatedAt});

/// A message of the box. The event is null when it is not part of Mode 1.
class Message {
  const Message(this.bytes, this.event);
  final List<int> bytes;
  final ControllerEvent? event;
  bool get recognised => event != null;
}

/// Everything the interface shows. It changes only inside [update], which tells who listens once.
class AppState extends ChangeNotifier {
  AppState(this.project);

  Project project;
  List<ProjectSummary> projects = const [];
  List<SoundInfo> sounds = const [];
  List<Kit> kits = const [];

  AppPage page = AppPage.perform;
  PadRef selected = (group: 0, pad: 0);
  KnobPage knobPage = KnobPage.mixer;
  bool shift = false;
  PadShortcut? padShortcut;

  /// On the sequencer page the pads are the 16 steps of the selected sound.
  bool stepEntry = false;
  int bar = 0;
  Grid grid = Grid.sixteenth;

  /// How hard the next notes are, played or written.
  Accent accent = Accent.normal;

  /// The pads play the selected sound at sixteen strengths.
  bool levels = false;

  /// The grid turns its pages along with the music.
  bool follow = true;

  StickMode stickMode = StickMode.navigate;

  /// How far the effects are bent.
  Stick stick = stickCentre;

  /// The effects stay bent when the stick goes back.
  bool stickLocked = false;
  Push? stickPush;

  /// For boxes whose stick is mounted the other way round.
  bool stickReversedX = false;
  bool stickReversedY = false;
  int sceneCursor = 0;
  String? projectCursor;

  bool playing = false;
  bool recording = false;
  MetronomeMode metronome = MetronomeMode.recording;
  bool countInOn = false;

  /// Beat of the count-in, from 1.
  int? countIn;
  bool songMode = false;

  /// Scene being heard.
  int? scene;

  /// Tick of its pattern that each group is playing.
  List<int>? playhead;

  /// Pattern that waits for its turn in each group.
  List<int?> queued = List.filled(groupCount, null);

  /// A waiting pattern comes in when the old one ends, instead of at the next bar.
  bool switchAtLoop = false;
  bool roll = false;
  Grid rollRate = Grid.sixteenth;

  Set<PunchEffect> punches = const {};
  double punch = punchAmount;

  /// Pads held down or just played, by key.
  Set<int> lit = const {};

  DeviceStatus device = const DeviceStatus();
  List<Message> messages = const [];

  /// Remembered by name, because ids can change every time.
  String? outputName;
  int? buffer = 64;
  Notice? notice;

  /// Null follows the device.
  String? language;

  /// What the measured delay of the speakers leaves out, in seconds.
  double latency = 0;

  /// Good hits so far, while the delay is being measured.
  int? calibrating;

  /// Grows when a sound arrives in the engine.
  int soundsLoaded = 0;
  String? soundCursor;

  InputState input = InputState.closed;
  String? inputName;

  /// Recording onto a pad, or waiting for a sound to start.
  ({PadRef ref, bool waiting})? take;
  bool skipSilence = true;
  bool waitForSound = false;

  /// A take stops by itself after these bars. 0 is never.
  int takeBars = 0;

  LiveCut? liveCut;

  /// The loop is being turned into a sound: which group, or all, and which time round.
  ({int? group, int round})? resampling;

  /// Sound that waits for the pad it will live on.
  String? placing;

  /// Everything heard is being copied to a file.
  bool capturing = false;

  /// A backup is being made or read.
  bool working = false;
  RestoreReport? restored;

  Group get group => project.groups[selected.group];
  PadSettings get pad => project.pad(selected);
  Pattern get pattern => group.pattern;
  bool get connected => device.inputs.isNotEmpty;

  String? soundName(String? id) =>
      sounds.where((sound) => sound.id == id).firstOrNull?.name;

  void update(void Function() change) {
    change();
    notifyListeners();
  }

  void edit(Project Function(Project project) change) =>
      update(() => project = change(project));
}
