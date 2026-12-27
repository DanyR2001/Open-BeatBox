import 'clock.dart';
import 'effects.dart';
import 'envelope.dart';
import 'pattern.dart';
import 'scales.dart';
import 'song.dart';

const groupCount = 4;
const padsPerGroup = 16;
const patternsPerGroup = 16;
const effectSlots = 2;
const chokeGroups = 4;
const minBpm = 40.0;
const maxBpm = 240.0;
const defaultVolume = 0.8;

/// The format of the web version, so projects can move between the two.
/// Version 2 added decay, sustain, mute and scenes, 3 effects under the joystick,
/// 4 swing, scales and notes placed in ticks instead of sixteenths.
const projectVersion = 4;

typedef PadRef = ({int group, int pad});

/// One number for each pad of the four groups, as the engine wants it.
extension PadKey on PadRef {
  int get key => group * padsPerGroup + pad;
}

/// Changes one item of a list and leaves the others as they are.
extension ReplaceAt<T> on List<T> {
  List<T> replaceAt(int index, T Function(T item) change) => [
    for (final (i, item) in indexed) i == index ? change(item) : item,
  ];
}

double _number(Map<String, dynamic> json, String key, double otherwise) =>
    (json[key] as num?)?.toDouble() ?? otherwise;

class PadSettings {
  const PadSettings({
    this.sampleId,
    this.volume = defaultVolume,
    this.start = 0,
    this.end = 1,
    this.semitones = 0,
    this.attack = 0,
    this.hold = 0,
    this.decay = 0,
    this.sustain = 1,
    this.release = 0.03,
    this.curve = 0,
    this.filter = const PadFilter(),
    this.bend = const PitchBend(),
    this.gate = false,
    this.loop = false,
    this.choke = 0,
  });

  factory PadSettings.fromJson(Map<String, dynamic> json) => PadSettings(
    sampleId: json['sampleId'] as String?,
    volume: _number(json, 'volume', defaultVolume),
    start: _number(json, 'start', 0),
    end: _number(json, 'end', 1),
    semitones: _number(json, 'semitones', 0),
    attack: _number(json, 'attack', 0),
    decay: _number(json, 'decay', 0),
    sustain: _number(json, 'sustain', 1),
    release: _number(json, 'release', 0.03),
    hold: _number(json, 'hold', 0),
    curve: _number(json, 'curve', 0),
    filter: switch (json['filter']) {
      final Map<String, dynamic> filter => PadFilter.fromJson(filter),
      _ => const PadFilter(),
    },
    bend: switch (json['bend']) {
      final Map<String, dynamic> bend => PitchBend.fromJson(bend),
      _ => const PitchBend(),
    },
    gate: json['mode'] == 'gate',
    loop: json['loop'] as bool? ?? false,
    choke: (json['choke'] as num?)?.toInt() ?? 0,
  );

  final String? sampleId;
  final double volume;

  /// Trim points as fractions of the sample length.
  final double start;
  final double end;
  final double semitones;

  /// Envelope: times in seconds, sustain as a fraction of the volume.
  final double attack;
  final double hold;
  final double decay;
  final double sustain;
  final double release;

  /// From 0, straight lines, to 1, where most of the movement comes first.
  final double curve;
  final PadFilter filter;
  final PitchBend bend;

  /// It stops when the pad is released, instead of playing to the end.
  final bool gate;
  final bool loop;

  /// 0 is none. Pads that share a choke group cut each other off.
  final int choke;

  /// Another sound, from its start to its end.
  PadSettings withSample(String? id) => PadSettings(
    sampleId: id,
    volume: volume,
    semitones: semitones,
    attack: attack,
    decay: decay,
    sustain: sustain,
    release: release,
    hold: hold,
    curve: curve,
    filter: filter,
    bend: bend,
    gate: gate,
    loop: loop,
    choke: choke,
  );

  PadSettings copyWith({
    double? volume,
    double? start,
    double? end,
    double? semitones,
    double? attack,
    double? decay,
    double? sustain,
    double? release,
    double? hold,
    double? curve,
    PadFilter? filter,
    PitchBend? bend,
    bool? gate,
    bool? loop,
    int? choke,
  }) => PadSettings(
    sampleId: sampleId,
    volume: volume ?? this.volume,
    start: start ?? this.start,
    end: end ?? this.end,
    semitones: semitones ?? this.semitones,
    attack: attack ?? this.attack,
    decay: decay ?? this.decay,
    sustain: sustain ?? this.sustain,
    release: release ?? this.release,
    hold: hold ?? this.hold,
    curve: curve ?? this.curve,
    filter: filter ?? this.filter,
    bend: bend ?? this.bend,
    gate: gate ?? this.gate,
    loop: loop ?? this.loop,
    choke: choke ?? this.choke,
  );

  Map<String, dynamic> toJson() => {
    'sampleId': sampleId,
    'volume': volume,
    'start': start,
    'end': end,
    'semitones': semitones,
    'attack': attack,
    'decay': decay,
    'sustain': sustain,
    'release': release,
    'hold': hold,
    'curve': curve,
    'filter': filter.toJson(),
    'bend': bend.toJson(),
    'mode': gate ? 'gate' : 'oneShot',
    'loop': loop,
    'choke': choke,
  };
}

/// Ready-made envelopes to start from.
enum EnvelopePreset {
  plain,
  short,
  punch,
  soft,
  swell,
  pluck;

  PadSettings applyTo(PadSettings pad) {
    final rest = pad.copyWith(
      attack: 0,
      hold: 0,
      decay: 0,
      sustain: 1,
      release: 0.03,
      curve: 0,
      filter: const PadFilter(),
      bend: const PitchBend(),
    );
    return switch (this) {
      plain => rest,
      short => rest.copyWith(decay: 0.2, sustain: 0, curve: 0.5),
      punch => rest.copyWith(
        hold: 0.03,
        decay: 0.25,
        sustain: 0.3,
        curve: 0.6,
        bend: const PitchBend(semitones: 12, time: 0.06),
      ),
      // The release is only heard on pads that are held.
      soft => rest.copyWith(
        attack: 0.35,
        decay: 0.5,
        sustain: 0.8,
        release: 1,
        curve: 0.3,
        gate: true,
      ),
      swell => rest.copyWith(attack: 1.2),
      pluck => rest.copyWith(
        decay: 0.6,
        sustain: 0.2,
        curve: 0.5,
        filter: const PadFilter(
          kind: FilterKind.lowpass,
          cutoff: 0.3,
          resonance: 0.5,
          amount: 0.6,
        ),
      ),
    };
  }
}

/// One sound played across the sixteen pads.
class Melodic {
  const Melodic({
    this.enabled = false,
    this.source = 0,
    this.root = 0,
    this.scale = Scale.chromatic,
  });

  factory Melodic.fromJson(Map<String, dynamic> json) => Melodic(
    enabled: json['enabled'] as bool? ?? false,
    source: (json['source'] as num?)?.toInt() ?? 0,
    root: (json['root'] as num?)?.toInt() ?? 0,
    scale: Scale.values.asNameMap()[json['scale']] ?? Scale.chromatic,
  );

  final bool enabled;

  /// Pad that owns the sound.
  final int source;

  /// Semitones of the lowest pad, relative to the original pitch.
  final int root;
  final Scale scale;

  Melodic copyWith({bool? enabled, int? source, int? root, Scale? scale}) =>
      Melodic(
        enabled: enabled ?? this.enabled,
        source: source ?? this.source,
        root: root ?? this.root,
        scale: scale ?? this.scale,
      );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'source': source,
    'root': root,
    'scale': scale.name,
  };
}

/// The sound a pad makes, and how high.
typedef Voice = ({PadSettings settings, double semitones});

class Group {
  const Group({
    this.volume = defaultVolume,
    this.muted = false,
    this.pan = 0,
    required this.pads,
    required this.effects,
    this.melodic = const Melodic(),
    required this.patterns,
    this.activePattern = 0,
  });

  factory Group.create([List<String> sampleIds = const []]) => Group(
    pads: List.generate(
      padsPerGroup,
      (index) => PadSettings(sampleId: sampleIds.elementAtOrNull(index)),
    ),
    effects: List.filled(effectSlots, const EffectSlot()),
    patterns: List.filled(patternsPerGroup, const Pattern()),
  );

  factory Group.fromJson(Map<String, dynamic> json, int version) {
    final group = Group(
      volume: _number(json, 'volume', defaultVolume),
      muted: json['muted'] as bool? ?? false,
      pan: _number(json, 'pan', 0),
      pads: [
        for (final pad in json['pads'] as List)
          PadSettings.fromJson(pad as Map<String, dynamic>),
      ],
      effects: [
        for (final slot in json['effects'] as List)
          EffectSlot.fromJson(slot as Map<String, dynamic>),
      ],
      melodic: Melodic.fromJson(json['melodic'] as Map<String, dynamic>),
      patterns: [
        for (final pattern in json['patterns'] as List)
          Pattern.fromJson(pattern as Map<String, dynamic>, version),
      ],
      activePattern: (json['activePattern'] as num?)?.toInt() ?? 0,
    );
    if (group.pads.length != padsPerGroup ||
        group.patterns.length != patternsPerGroup ||
        group.effects.length != effectSlots) {
      throw const FormatException('Wrong shape of a group');
    }
    return group;
  }

  final double volume;
  final bool muted;

  /// From -1, left, to 1.
  final double pan;
  final List<PadSettings> pads;
  final List<EffectSlot> effects;
  final Melodic melodic;
  final List<Pattern> patterns;
  final int activePattern;

  Pattern get pattern => patterns[activePattern];

  /// Which sound a pad makes, taking melodic mode into account.
  Voice? voiceOf(int pad) {
    final settings = pads[melodic.enabled ? melodic.source : pad];
    if (settings.sampleId == null) return null;
    final step = melodic.enabled
        ? melodic.root + melodic.scale.semitones(pad)
        : 0;
    return (settings: settings, semitones: settings.semitones + step);
  }

  Group copyWith({
    double? volume,
    bool? muted,
    double? pan,
    List<PadSettings>? pads,
    List<EffectSlot>? effects,
    Melodic? melodic,
    List<Pattern>? patterns,
    int? activePattern,
  }) => Group(
    volume: volume ?? this.volume,
    muted: muted ?? this.muted,
    pan: pan ?? this.pan,
    pads: pads ?? this.pads,
    effects: effects ?? this.effects,
    melodic: melodic ?? this.melodic,
    patterns: patterns ?? this.patterns,
    activePattern: activePattern ?? this.activePattern,
  );

  Map<String, dynamic> toJson() => {
    'volume': volume,
    'muted': muted,
    'pan': pan,
    'pads': [for (final pad in pads) pad.toJson()],
    'effects': [for (final slot in effects) slot.toJson()],
    'melodic': melodic.toJson(),
    'patterns': [for (final pattern in patterns) pattern.toJson()],
    'activePattern': activePattern,
  };
}

/// Where an effect slot lives. A null group is the master output.
typedef EffectTarget = ({int? group, int slot});

/// Never changes: every edit gives a new project, and keeps the parts that stay the same.
class Project {
  const Project({
    required this.id,
    required this.name,
    this.updatedAt = 0,
    this.bpm = 92,
    this.swing = straight,
    this.masterVolume = defaultVolume,
    required this.groups,
    this.masterEffects = _joystickEffects,
    this.scenes = const [],
  });

  factory Project.create({
    required String id,
    required String name,
    List<List<String>> kits = const [],
  }) => Project(
    id: id,
    name: name,
    groups: List.generate(
      groupCount,
      (index) => Group.create(kits.elementAtOrNull(index) ?? const []),
    ),
  );

  /// Reads data from disk or from somebody else's file, of any earlier version.
  /// Throws when it cannot be understood.
  factory Project.fromJson(Map<String, dynamic> json) {
    final version = (json['version'] as num).toInt();
    if (version < 1 || version > projectVersion) {
      throw const FormatException('Unknown version');
    }
    final masterEffects = [
      for (final slot in json['masterEffects'] as List)
        EffectSlot.fromJson(slot as Map<String, dynamic>),
    ];
    // Before version 3 these started empty, and the joystick seemed to do nothing.
    final neverUsed =
        version < 3 && masterEffects.every((e) => e.type == EffectType.none);
    final groups = [
      for (final group in json['groups'] as List)
        Group.fromJson(group as Map<String, dynamic>, version),
    ];
    if (groups.length != groupCount) {
      throw const FormatException('Wrong number of groups');
    }
    return Project(
      id: json['id'] as String,
      name: json['name'] as String,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      bpm: (json['bpm'] as num).toDouble().clamp(minBpm, maxBpm),
      swing: _number(json, 'swing', straight),
      masterVolume: _number(json, 'masterVolume', defaultVolume),
      groups: groups,
      masterEffects: neverUsed || masterEffects.length != effectSlots
          ? _joystickEffects
          : masterEffects,
      scenes: [
        for (final scene in json['scenes'] as List? ?? const [])
          Scene.fromJson(scene as Map<String, dynamic>),
      ],
    );
  }

  /// Something to hear at once under the joystick, and silent until it moves.
  static const _joystickEffects = [
    EffectSlot(type: EffectType.filter),
    EffectSlot(type: EffectType.delay, amount: 0),
  ];

  final String id;
  final String name;

  /// Milliseconds since 1970.
  final int updatedAt;
  final double bpm;

  /// It changes what is heard, never where notes are written.
  final double swing;
  final double masterVolume;
  final List<Group> groups;
  final List<EffectSlot> masterEffects;

  /// The song: scenes played one after the other.
  final List<Scene> scenes;

  PadSettings pad(PadRef ref) => groups[ref.group].pads[ref.pad];

  EffectSlot effect(EffectTarget target) => switch (target.group) {
    null => masterEffects,
    final group => groups[group].effects,
  }[target.slot];

  Project copyWith({
    String? id,
    String? name,
    int? updatedAt,
    double? bpm,
    double? swing,
    double? masterVolume,
    List<Group>? groups,
    List<EffectSlot>? masterEffects,
    List<Scene>? scenes,
  }) => Project(
    id: id ?? this.id,
    name: name ?? this.name,
    updatedAt: updatedAt ?? this.updatedAt,
    bpm: bpm ?? this.bpm,
    swing: swing ?? this.swing,
    masterVolume: masterVolume ?? this.masterVolume,
    groups: groups ?? this.groups,
    masterEffects: masterEffects ?? this.masterEffects,
    scenes: scenes ?? this.scenes,
  );

  Project editGroup(int index, Group Function(Group group) change) =>
      copyWith(groups: groups.replaceAt(index, change));

  Project editPad(PadRef ref, PadSettings Function(PadSettings pad) change) =>
      editGroup(
        ref.group,
        (group) => group.copyWith(pads: group.pads.replaceAt(ref.pad, change)),
      );

  Project editPattern(
    int group,
    int index,
    Pattern Function(Pattern pattern) change,
  ) => editGroup(
    group,
    (target) =>
        target.copyWith(patterns: target.patterns.replaceAt(index, change)),
  );

  Project editEffect(
    EffectTarget target,
    EffectSlot Function(EffectSlot slot) change,
  ) => switch (target.group) {
    null => copyWith(
      masterEffects: masterEffects.replaceAt(target.slot, change),
    ),
    final group => editGroup(
      group,
      (g) => g.copyWith(effects: g.effects.replaceAt(target.slot, change)),
    ),
  };

  Map<String, dynamic> toJson() => {
    'version': projectVersion,
    'id': id,
    'name': name,
    'updatedAt': updatedAt,
    'bpm': bpm,
    'swing': swing,
    'masterVolume': masterVolume,
    'groups': [for (final group in groups) group.toJson()],
    'masterEffects': [for (final slot in masterEffects) slot.toJson()],
    'scenes': [for (final scene in scenes) scene.toJson()],
  };
}

const _padsPerRow = 4;

/// The box sends its pads from the bottom row up, but the numbers printed on the cardboard start
/// from the top row. The same sum converts in both directions.
int flipRows(int pad) =>
    padsPerGroup -
    _padsPerRow -
    pad ~/ _padsPerRow * _padsPerRow +
    pad % _padsPerRow;

/// Number printed next to a pad, from 1 to 16.
int printedNumber(int pad) => flipRows(pad) + 1;

/// The sounds and pad settings of a whole group, saved to be used again.
class Kit {
  const Kit({
    required this.id,
    required this.name,
    required this.pads,
    this.builtIn = false,
  });

  factory Kit.fromJson(Map<String, dynamic> json) => Kit(
    id: json['id'] as String,
    name: json['name'] as String,
    pads: [
      for (final pad in json['pads'] as List)
        PadSettings.fromJson(pad as Map<String, dynamic>),
    ],
  );

  final String id;
  final String name;
  final List<PadSettings> pads;
  final bool builtIn;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'pads': [for (final pad in pads) pad.toJson()],
  };
}
