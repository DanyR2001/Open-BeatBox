import 'clock.dart';

const maxScenes = 64;

/// One section of the song: a pattern, or silence, for each group.
class Scene {
  const Scene({required this.id, required this.bars, required this.patterns});

  factory Scene.fromJson(Map<String, dynamic> json) => Scene(
    id: json['id'] as String,
    bars: (json['bars'] as num).toInt(),
    patterns: [
      for (final pattern in json['patterns'] as List)
        (pattern as num?)?.toInt(),
    ],
  );

  final String id;
  final int bars;

  /// Index of the pattern each group plays, or null for silence.
  final List<int?> patterns;

  int get ticks => bars * ticksPerBar;

  Scene copyWith({String? id, int? bars, List<int?>? patterns}) => Scene(
    id: id ?? this.id,
    bars: bars ?? this.bars,
    patterns: patterns ?? this.patterns,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'bars': bars,
    'patterns': patterns,
  };
}

int songTicks(Iterable<Scene> scenes) =>
    scenes.fold(0, (sum, scene) => sum + scene.ticks);

/// Tick of the song at which a scene begins.
int sceneStart(List<Scene> scenes, int index) => songTicks(scenes.take(index));

/// Where the song is after a number of ticks: a scene, and a tick counted from its start.
/// The song starts over when it ends.
(int scene, int tick)? locate(List<Scene> scenes, int absolute) {
  final total = songTicks(scenes);
  if (total == 0) return null;
  var tick = absolute % total;
  for (final (index, scene) in scenes.indexed) {
    if (tick < scene.ticks) return (index, tick);
    tick -= scene.ticks;
  }
  return null;
}
