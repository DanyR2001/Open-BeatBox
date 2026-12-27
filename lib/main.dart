import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'adapters/device_files.dart';
import 'adapters/file_store.dart';
import 'adapters/native_engine.dart';
import 'application/studio.dart';
import 'ui/app.dart';
import 'ui/strings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final folder = await getApplicationSupportDirectory();
  final engine = NativeEngine();
  final studio = Studio(
    engine: engine,
    microphone: engine,
    files: DeviceFiles(),
    recordingName: Strings.recordingName,
    store: FileStore(Directory('${folder.path}/studio')),
    createId: _createId,
  );
  await studio.start();
  runApp(OpenBeatBoxApp(studio: studio));
}

final _random = Random();

String _createId() {
  final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  return '$time-${_random.nextInt(1 << 32).toRadixString(36)}';
}
