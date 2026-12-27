import 'dart:math';
import 'dart:typed_data';

/// Recorded audio, always in stereo.
class Sound {
  const Sound({required this.rate, required this.samples});

  /// Frames in a second.
  final int rate;

  /// Left and right, one frame after the other.
  final Float32List samples;

  int get frames => samples.length ~/ 2;
  double get duration => frames / rate;

  /// How loud a frame is.
  double at(int frame) =>
      max(samples[frame * 2].abs(), samples[frame * 2 + 1].abs());

  Sound louder(double gain) => Sound(
    rate: rate,
    samples: Float32List.fromList([for (final x in samples) x * gain]),
  );
}

const _headerSize = 44;

/// Encodes as WAV. 16 bits are for sharing; 32-bit floats keep every value exactly as it is.
Uint8List encodeWav(Sound sound, {bool exact = false}) {
  final bytes = exact ? 4 : 2;
  final dataSize = sound.samples.length * bytes;
  final file = Uint8List(_headerSize + dataSize);
  final view = ByteData.sublistView(file);
  void text(int offset, String value) => file.setAll(offset, value.codeUnits);

  text(0, 'RIFF');
  view.setUint32(4, file.length - 8, Endian.little);
  text(8, 'WAVEfmt ');
  view
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, exact ? 3 : 1, Endian.little)
    ..setUint16(22, 2, Endian.little)
    ..setUint32(24, sound.rate, Endian.little)
    ..setUint32(28, sound.rate * 2 * bytes, Endian.little)
    ..setUint16(32, 2 * bytes, Endian.little)
    ..setUint16(34, bytes * 8, Endian.little);
  text(36, 'data');
  view.setUint32(40, dataSize, Endian.little);

  for (final (index, sample) in sound.samples.indexed) {
    final offset = _headerSize + index * bytes;
    if (exact) {
      view.setFloat32(offset, sample, Endian.little);
    } else {
      final value = (sample.clamp(-1, 1) * 32767).round();
      view.setInt16(offset, value, Endian.little);
    }
  }
  return file;
}
