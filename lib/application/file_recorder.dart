import '../domain/sound.dart';
import 'ports.dart';
import 'state.dart';

/// Records everything that is heard, to share it as a file.
class FileRecorder {
  FileRecorder(this._state, this._engine, this._files);

  final AppState _state;
  final AudioEngine _engine;
  final Files _files;

  Future<void> toggle() async {
    if (_state.resampling != null) return;
    if (!_state.capturing) {
      _engine.capture(_engine.now, double.infinity);
      _state.update(() => _state.capturing = true);
      return;
    }
    final sound = _engine.takeCapture();
    _state.update(() => _state.capturing = false);
    if (sound.frames == 0) {
      _state.update(() => _state.notice = Notice.captureFailed);
      return;
    }
    await _files.save('${_state.project.name}.wav', encodeWav(sound));
  }
}
