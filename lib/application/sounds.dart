import '../domain/project.dart';
import '../domain/slicing.dart';
import '../domain/sound.dart';
import 'history.dart';
import 'ports.dart';
import 'state.dart';

const _collection = 'sounds';

/// Every sound: built in, imported and recorded. All of them are listed, but the user's own are in
/// memory only while the open project uses them, and only once, in the engine.
class Sounds {
  Sounds(this._state, this._engine, this._store, this._history, this._createId);

  final AppState _state;
  final AudioEngine _engine;
  final DocumentStore _store;
  final History _history;
  final String Function() _createId;
  final _loading = <String, Future<bool>>{};

  /// The user's own sounds that are in the engine.
  final _loaded = <String>{};
  Project? _seen;

  Future<void> start() async {
    final own = [
      for (final json in await _store.list(_collection))
        if (json case {'id': final String id, 'name': final String name})
          (id: id, name: name, builtIn: false),
    ]..sort((a, b) => a.id.compareTo(b.id));
    _state.update(() => _state.sounds = [..._state.sounds, ...own]);
    _state.addListener(_follow);
    _follow();
  }

  bool has(String id) => _state.sounds.any((sound) => sound.id == id);

  /// The audio, wherever it is.
  Future<Sound?> read(String id) async {
    final here = _engine.audioOf(id);
    if (here != null) return here;
    final file = await _store.readBytes(_collection, '$id.wav');
    return file == null ? null : _engine.decode(file);
  }

  Future<String> add(String name, Sound sound, {String? withId}) async {
    final id = withId ?? _createId();
    // The description comes last: without it, a file cut short is simply not there.
    await _store.writeBytes(
      _collection,
      '$id.wav',
      encodeWav(sound, exact: true),
    );
    await _store.write(_collection, id, {'id': id, 'name': name});
    _keep(id, sound);
    _state.update(
      () => _state.sounds = [
        ..._state.sounds,
        (id: id, name: name, builtIn: false),
      ],
    );
    return id;
  }

  /// Plays a sound outside the pads.
  Future<void> preview(String id) async {
    if (await _fetch(id)) _engine.preview(id);
  }

  /// Puts files on consecutive pads, from the given one and round again from pad 1.
  Future<void> import(List<PickedFile> files, PadRef ref) async {
    final first = flipRows(ref.pad);
    var placed = 0;
    for (final file in files) {
      final sound = await _engine.decode(await file.read());
      if (sound == null) {
        _state.update(() => _state.notice = Notice.soundUnreadable);
        continue;
      }
      final dot = file.name.lastIndexOf('.');
      final name = dot > 0 ? file.name.substring(0, dot) : file.name;
      final id = await add(name, sound);
      if (placed == padsPerGroup) continue;
      assign((
        group: ref.group,
        pad: flipRows((first + placed++) % padsPerGroup),
      ), id);
    }
  }

  void assign(PadRef ref, String? id, {double start = 0}) => _state.edit(
    (project) => project.editPad(
      ref,
      (pad) => pad.withSample(id).copyWith(start: start),
    ),
  );

  /// Puts parts of one sound on the pads of a group.
  void assignSlices(int group, String id, Map<int, Region> slices) =>
      _state.edit(
        (project) => project.editGroup(
          group,
          (target) => target.copyWith(
            pads: [
              for (final (index, pad) in target.pads.indexed)
                switch (slices[index]) {
                  null => pad,
                  (:final start, :final end) =>
                    pad.withSample(id).copyWith(start: start, end: end),
                },
            ],
          ),
        ),
      );

  Future<void> remove(String id) async {
    if (await _isUsed(id)) {
      _state.update(() => _state.notice = Notice.soundInUse);
      return;
    }
    await _store.remove(_collection, id);
    await _store.removeBytes(_collection, '$id.wav');
    _forget(id);
    // Going back to a pad with this sound would leave it silent.
    _history.clear();
    _state.update(
      () => _state.sounds = _state.sounds.where((s) => s.id != id).toList(),
    );
  }

  Future<bool> _isUsed(String id) async {
    bool on(List<PadSettings> pads) => pads.any((pad) => pad.sampleId == id);
    if (_state.kits.any((kit) => on(kit.pads))) return true;
    if (_state.project.groups.any((group) => on(group.pads))) return true;
    // Projects that are closed need their sounds too.
    return (await _store.list('projects')).any(
      (json) => (json['groups'] as List? ?? const []).any(
        (group) => (group['pads'] as List? ?? const []).any(
          (pad) => pad['sampleId'] == id,
        ),
      ),
    );
  }

  /// Keeps in memory what the project uses, and lets go of the rest when another one opens.
  void _follow() {
    final before = _seen;
    final project = _state.project;
    if (identical(before, project)) return;
    _seen = project;
    final used = soundsOf(project);
    for (final id in used) {
      if (has(id)) _fetch(id);
    }
    if (before?.id != project.id) {
      _loaded.difference(used).toList().forEach(_forget);
    }
  }

  /// Brings a sound into the engine. False when there is no such sound.
  Future<bool> _fetch(String id) {
    if (_loaded.contains(id) || id.startsWith(factoryPrefix)) {
      return Future.value(true);
    }
    // Curly braces: a removed future must not become the result.
    return _loading[id] ??= _load(id).whenComplete(() {
      _loading.remove(id);
    });
  }

  Future<bool> _load(String id) async {
    final sound = await read(id);
    if (sound != null) _keep(id, sound);
    return sound != null;
  }

  void _keep(String id, Sound sound) {
    _engine.load(id, sound);
    _loaded.add(id);
    // Waveforms and pads wait for this.
    _state.update(() => _state.soundsLoaded++);
  }

  void _forget(String id) {
    _loaded.remove(id);
    _engine.unload(id);
  }
}

Set<String> soundsOf(Project project) => {
  for (final group in project.groups)
    for (final pad in group.pads) ?pad.sampleId,
};
