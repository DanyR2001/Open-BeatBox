import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../application/ports.dart';

/// Keeps each document in its own JSON file, in one folder for each collection.
class FileStore implements DocumentStore {
  FileStore(this._root);

  final Directory _root;

  /// Writes and deletions happen one at a time, in the order they were asked.
  Future<void> _last = Future.value();

  @override
  Future<List<Map<String, dynamic>>> list(String collection) async {
    final folder = _folder(collection);
    if (!folder.existsSync()) return const [];
    return [
      await for (final file in folder.list())
        if (file is File && file.path.endsWith('.json')) ?await _decode(file),
    ];
  }

  @override
  Future<Map<String, dynamic>?> read(String collection, String id) =>
      _decode(_file(collection, id));

  @override
  Future<void> write(
    String collection,
    String id,
    Map<String, dynamic> value,
  ) => _inTurn(() async {
    await _folder(collection).create(recursive: true);
    final file = _file(collection, id);
    // Losing power halfway must not leave a broken file in place of a good one.
    final draft = File('${file.path}.new');
    await draft.writeAsString(jsonEncode(value), flush: true);
    await draft.rename(file.path);
  });

  @override
  Future<void> remove(String collection, String id) => _inTurn(() async {
    final file = _file(collection, id);
    if (file.existsSync()) await file.delete();
  });

  @override
  Future<Uint8List?> readBytes(String collection, String name) async {
    final file = _beside(collection, name);
    return file.existsSync() ? file.readAsBytes() : null;
  }

  @override
  Future<void> writeBytes(String collection, String name, Uint8List bytes) =>
      _inTurn(() async {
        await _folder(collection).create(recursive: true);
        await _beside(collection, name).writeAsBytes(bytes, flush: true);
      });

  @override
  Future<void> removeBytes(String collection, String name) => _inTurn(() async {
    final file = _beside(collection, name);
    if (file.existsSync()) await file.delete();
  });

  Future<void> _inTurn(Future<void> Function() action) {
    final done = _last.then((_) => action());
    _last = done.catchError((_) {});
    return done;
  }

  Directory _folder(String collection) =>
      Directory('${_root.path}/$collection');

  File _file(String collection, String id) => _beside(collection, '$id.json');

  File _beside(String collection, String name) =>
      File('${_folder(collection).path}/${Uri.encodeComponent(name)}');

  Future<Map<String, dynamic>?> _decode(File file) async {
    try {
      return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    } on Object {
      return null;
    }
  }
}
