import 'dart:convert';
import 'dart:typed_data';

import '../domain/project.dart';
import '../domain/sound.dart';
import 'ports.dart';
import 'projects.dart';
import 'settings.dart';
import 'sounds.dart';
import 'state.dart';

const _format = 'open-beatbox-backup';
const _version = 1;
const _index = 'backup.json';

/// Moves work to another device in one file. Restoring never overwrites or deletes anything.
///
/// The file is a ZIP: an index in JSON, and beside it the sounds as WAV, which any program can
/// open. The web version of Open BeatBox reads and writes the same file.
class Backup {
  Backup(
    this._state,
    this._engine,
    this._files,
    this._projects,
    this._sounds,
    this._settings,
    this._createId,
  );

  final AppState _state;
  final AudioEngine _engine;
  final Files _files;
  final Projects _projects;
  final Sounds _sounds;
  final Settings _settings;
  final String Function() _createId;

  Future<void> saveEverything() => _working(() async {
    await _projects.flush();
    final saved = await _projects.all();
    await _save('Open BeatBox.zip', {
      'settings': _settings.portable(),
      'projects': [
        for (final project in saved.isEmpty ? [_state.project] : saved)
          project.toJson(),
      ],
      'kits': [
        for (final kit in _state.kits)
          if (!kit.builtIn) kit.toJson(),
      ],
    }, _state.sounds);
  });

  /// One project with the sounds it uses, to give to somebody.
  Future<void> saveProject() => _working(() async {
    final project = _state.project;
    final used = soundsOf(project);
    await _save('${project.name}.zip', {
      'settings': const <String, dynamic>{},
      'projects': [project.toJson()],
      'kits': const <Object>[],
    }, _state.sounds.where((sound) => used.contains(sound.id)));
  });

  Future<void> _save(
    String name,
    Map<String, dynamic> content,
    Iterable<SoundInfo> sounds,
  ) async {
    final files = <String, Uint8List>{};
    final samples = <Map<String, dynamic>>[];
    for (final (:id, name: title, :builtIn) in sounds) {
      final sound = builtIn ? null : await _sounds.read(id);
      if (sound == null) continue;
      final number = '${files.length + 1}'.padLeft(3, '0');
      final file = 'samples/$number ${safeName(title)}.wav';
      files[file] = encodeWav(sound, exact: true);
      samples.add({'id': id, 'name': title, 'file': file});
    }
    final index = {
      'format': _format,
      'version': _version,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
      ...content,
      'samples': samples,
    };
    files[_index] = utf8.encode(jsonEncode(index));
    await _files.save(safeName(name), await _files.zip(files));
  }

  Future<void> restore() => _working(() async {
    final file = await _files.pickBackup();
    if (file != null) await restoreFrom(await file.read());
  });

  Future<void> restoreFrom(Uint8List file) async {
    _state.update(() => _state.restored = null);
    final _Contents contents;
    try {
      // The whole file is checked before anything is written.
      contents = _Contents(await _files.unzip(file));
    } on Object {
      _state.update(() => _state.notice = Notice.importFailed);
      return;
    }
    await _projects.flush();
    final report = RestoreReport();
    // Sounds first, so that nothing ever points to a sound that is not there yet.
    await _addSounds(contents, report);
    await _addKits(contents, report);
    final added = await _addProjects(contents, report);
    if (contents.index['settings'] case final Map<String, dynamic> settings) {
      _settings.apply(settings);
    }
    if (added != null) await _projects.open(added);
    _state.update(() => _state.restored = report);
  }

  Future<void> _addSounds(_Contents contents, RestoreReport report) async {
    for (final sample in contents.list('samples')) {
      final id = sample['id'] as String;
      // A sound never changes once it is recorded, so the same id is the same sound.
      if (_sounds.has(id)) {
        report.alreadyHere++;
        continue;
      }
      final data = contents.file(sample['file'] as String);
      final sound = data == null ? null : await _engine.decode(data);
      if (sound == null) {
        report.unreadable++;
        continue;
      }
      await _sounds.add(sample['name'] as String, sound, withId: id);
      report.sounds++;
    }
  }

  Future<void> _addKits(_Contents contents, RestoreReport report) async {
    for (final json in contents.list('kits')) {
      final kit = attempt(() => Kit.fromJson(json));
      if (kit == null || kit.pads.length != padsPerGroup) {
        report.unreadable++;
      } else if (_state.kits.any((other) => other.id == kit.id)) {
        report.alreadyHere++;
      } else {
        await _projects.addKit(kit);
        report.kits++;
      }
    }
  }

  /// Gives the id of the latest project that was not here before.
  Future<String?> _addProjects(_Contents contents, RestoreReport report) async {
    final here = await _projects.all();
    final createdAt = (contents.index['createdAt'] as num).toInt();
    final day = DateTime.fromMillisecondsSinceEpoch(createdAt)
        .toIso8601String()
        .substring(0, 10);
    Project? latest;

    for (final json in contents.list('projects')) {
      final project = attempt(() => Project.fromJson(json));
      if (project == null) {
        report.unreadable++;
        continue;
      }
      final copy = project.copyWith(
        id: _createId(),
        name: '${project.name} ($day)',
      );
      final hasTwin = here.any((other) => other.id == project.id);
      if (here.any(
        (other) =>
            other.id == project.id && _sameWork(other, project) ||
            _sameWork(other, copy),
      )) {
        report.alreadyHere++;
        continue;
      }
      final incoming = hasTwin ? copy : project;
      await _projects.add(incoming);
      hasTwin ? report.copies++ : report.projects++;
      if (incoming.updatedAt >= (latest?.updatedAt ?? 0)) latest = incoming;
    }
    return latest?.id;
  }

  /// Large files take a while: the screen says so, and nobody starts twice.
  Future<void> _working(Future<void> Function() work) async {
    if (_state.working) return;
    _state.update(() => _state.working = true);
    try {
      await work();
    } on Object {
      _state.update(() => _state.notice = Notice.backupFailed);
    } finally {
      _state.update(() => _state.working = false);
    }
  }
}

/// Equal in everything that can be heard or read.
bool _sameWork(Project a, Project b) => _contentOf(a) == _contentOf(b);

String _contentOf(Project project) =>
    jsonEncode(project.copyWith(id: '', updatedAt: 0).toJson());

/// A name every system accepts for a file.
String safeName(String name) =>
    name.replaceAll(RegExp(r'[^\p{L}\p{N} ._-]', unicode: true), '_').trim();

class _Contents {
  _Contents(this._entries) {
    // Somebody may have unzipped and zipped it again, which puts everything inside a folder.
    final name = _entries.keys.firstWhere(
      (name) => name == _index || name.endsWith('/$_index'),
    );
    _folder = name.substring(0, name.length - _index.length);
    index = jsonDecode(utf8.decode(_entries[name]!)) as Map<String, dynamic>;
    final known =
        index['format'] == _format &&
        (index['version'] as num) <= _version &&
        index['createdAt'] is num;
    if (!known) throw const FormatException('Not a backup');
    ['samples', 'kits', 'projects'].forEach(list);
  }

  final Map<String, Uint8List> _entries;
  late final String _folder;
  late final Map<String, dynamic> index;

  List<Map<String, dynamic>> list(String name) =>
      (index[name] as List).cast<Map<String, dynamic>>();

  Uint8List? file(String name) => _entries['$_folder$name'];
}
