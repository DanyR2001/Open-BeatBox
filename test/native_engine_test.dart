import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_beatbox/adapters/native_engine.dart';
import 'package:open_beatbox/domain/controller.dart';
import 'package:open_beatbox/domain/project.dart';
import 'package:open_beatbox/domain/sound.dart';

void main() {
  test('Dart and Rust understand each other', () async {
    final engine = NativeEngine();
    addTearDown(engine.dispose);
    final kits = engine.loadFactory();
    expect(kits, hasLength(groupCount));
    final ids = [
      for (final kit in kits)
        for (final sound in kit.sounds) sound.id,
    ];
    expect(ids.toSet(), hasLength(ids.length));

    final group = Group.create([for (final s in kits.first.sounds) s.id]);
    const ref = (group: 0, pad: 0);
    engine.setLive(0, ref, group.voiceOf(0), 1);
    final events = <ControllerEvent?>[];
    engine.onMessage = (_, event) => events.add(event);
    engine.receive(0x90, 52, 127);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      events.single,
      isA<PadEvent>()
          .having((e) => e.pad, 'pad', 0)
          .having((e) => e.pressed, 'pressed', true)
          .having((e) => e.played, 'played', true),
    );
    expect(engine.status.inputs, isA<List<String>>());
  });

  test('sounds go to Rust and come back the same', () async {
    final engine = NativeEngine();
    addTearDown(engine.dispose);
    final sound = Sound(
      rate: 32000,
      samples: Float32List.fromList([0, 0.25, -0.5, 1]),
    );
    engine.load('mine', sound);
    expect(engine.audioOf('mine')!.samples, sound.samples);

    final read = await engine.decode(encodeWav(sound, exact: true));
    expect(read!.rate, 32000);
    expect(read.samples, sound.samples);
    expect(await engine.decode(Uint8List(100)), isNull);
    expect(engine.end, isNull);
  });
}
