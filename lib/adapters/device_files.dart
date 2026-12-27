import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';

import '../application/ports.dart';

/// The windows of the system for choosing and saving files.
class DeviceFiles implements Files {
  @override
  Future<List<PickedFile>> pickAudio() async {
    // Android and iOS hide files with an unusual type, so everything is shown: what is not audio
    // is refused when it is read.
    final files = await FilePicker.pickFiles();
    return [for (final file in files) _picked(file)];
  }

  @override
  Future<PickedFile?> pickBackup() async {
    final file = await FilePicker.pickFile();
    return file == null ? null : _picked(file);
  }

  PickedFile _picked(PlatformFile file) =>
      (name: file.name, read: file.readAsBytes);

  @override
  Future<void> save(String name, Uint8List bytes) => FilePicker.saveFile(
    fileName: name,
    bytes: bytes,
    mimeType: name.endsWith('.wav') ? 'audio/wav' : 'application/zip',
  );

  @override
  Future<Uint8List> zip(Map<String, Uint8List> files) =>
      Isolate.run(() => _zip(files));

  @override
  Future<Map<String, Uint8List>> unzip(Uint8List file) =>
      Isolate.run(() => _unzip(file));
}

Uint8List _zip(Map<String, Uint8List> files) {
  final archive = Archive();
  for (final MapEntry(key: name, value: bytes) in files.entries) {
    // Sounds hardly get smaller, and squeezing them takes long.
    archive.add(ArchiveFile.noCompress(name, bytes.length, bytes));
  }
  return ZipEncoder().encodeBytes(archive);
}

Map<String, Uint8List> _unzip(Uint8List file) => {
  for (final entry in ZipDecoder().decodeBytes(file))
    if (entry.isFile) entry.name: entry.content,
};
