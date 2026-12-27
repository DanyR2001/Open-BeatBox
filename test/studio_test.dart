import 'package:flutter_test/flutter_test.dart';
import 'package:open_beatbox/application/state.dart';
import 'package:open_beatbox/domain/controller.dart';
import 'package:open_beatbox/domain/envelope.dart';
import 'package:open_beatbox/domain/pattern.dart';
import 'package:open_beatbox/domain/project.dart';

import 'fakes.dart';

void main() {
  const pad = (group: 0, pad: 3);

  /// Lets the timers of the sequencer run together with the audio clock.
  Future<void> pass(WidgetTester tester, FakeEngine engine, double time) async {
    for (var passed = 0.0; passed < time; passed += 0.025) {
      engine.now += 0.025;
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  testWidgets('what is played on the pads is written and comes back', (
    tester,
  ) async {
    final engine = FakeEngine();
    final studio = createStudio(engine);
    studio.actions
      ..setBpm(120)
      ..toggleRecord();
    // The loop starts after 0.06 s, and a beat lasts half a second.
    await pass(tester, engine, 0.55);
    studio
      ..control(PadEvent(pad.pad, pressed: true))
      ..control(PadEvent(pad.pad, pressed: false));

    final note = studio.state.pattern.notes.single;
    expect((note.pad, note.tick), (pad.pad, 96));

    engine.played.clear();
    await pass(tester, engine, 2);
    expect(engine.played.single.when, closeTo(0.06 + 0.5 + 2, 0.001));

    studio.actions.stop();
    studio.history.undo();
    expect(studio.state.pattern.notes, isEmpty);
  });

  testWidgets('play only plays, and record starts and stops writing', (
    tester,
  ) async {
    final engine = FakeEngine();
    final studio = createStudio(engine);
    void hit() => studio
      ..control(PadEvent(pad.pad, pressed: true))
      ..control(PadEvent(pad.pad, pressed: false));

    studio.actions
      ..showPage(AppPage.sequence)
      ..togglePlay();
    await pass(tester, engine, 0.55);
    hit();
    expect(studio.state.pattern.notes, isEmpty);

    studio.actions.toggleRecord();
    hit();
    expect(studio.state.pattern.notes, hasLength(1));

    studio.actions.toggleRecord();
    expect(studio.state.playing, isTrue);
    studio.actions.stop();
  });

  test('an envelope is saved whole, and older projects have a plain one', () {
    final pad = EnvelopePreset.pluck
        .applyTo(const PadSettings())
        .copyWith(hold: 0.2, bend: const PitchBend(semitones: -5, time: 0.3));
    final json = pad.toJson();
    expect(PadSettings.fromJson(json).toJson(), json);
    json
      ..remove('hold')
      ..remove('curve')
      ..remove('filter')
      ..remove('bend');
    final older = PadSettings.fromJson(json);
    expect((older.hold, older.filter.kind), (0, FilterKind.off));
    expect(placeOfStage(stageAt(0.4)), closeTo(0.4, 1e-9));
  });

  testWidgets('a pattern chosen while playing waits for the next bar', (
    tester,
  ) async {
    final engine = FakeEngine();
    final studio = createStudio(engine);
    studio.actions
      ..setBpm(120)
      ..togglePlay();
    await pass(tester, engine, 0.5);
    studio.actions.selectPattern(5);
    expect(studio.state.group.activePattern, 0);
    await pass(tester, engine, 2);
    expect(studio.state.group.activePattern, 5);
    studio.actions.stop();
  });

  testWidgets('a song plays its scenes', (tester) async {
    final engine = FakeEngine();
    final studio = createStudio(engine);
    studio.actions
      ..setBpm(120)
      ..toggleCell(0, pad.pad)
      ..addScene()
      ..playSong(0);
    await pass(tester, engine, 0.3);
    expect(engine.played.single.ref, pad);
    expect(studio.state.scene, 0);
    studio.actions.stop();
  });

  test('the engine plays by itself only pads that play their own sound', () {
    final engine = FakeEngine();
    final studio = createStudio(engine);
    expect(engine.live[pad.pad], isNotNull);

    studio.actions
      ..showPage(AppPage.sequence)
      ..toggleStepEntry();
    expect(engine.live[pad.pad], isNull);
    studio.actions.toggleStepEntry();
    expect(engine.live[pad.pad], isNotNull);

    studio.actions
      ..selectPad(pad)
      ..toggleLoop();
    expect(engine.live[pad.pad], isNull);
  });

  test('a sound the engine has already played is not played twice', () {
    final engine = FakeEngine();
    createStudio(engine);
    engine.listener!([0x90, 55, 127], const PadEvent(3, pressed: true));
    expect(engine.played, hasLength(1));
    engine.listener!([
      0x90,
      55,
      127,
    ], const PadEvent(3, pressed: true, played: true));
    expect(engine.played, hasLength(1));
  });

  testWidgets('projects are saved by themselves and open again', (
    tester,
  ) async {
    final store = MemoryStore();
    final first = createStudio(FakeEngine(), store: store);
    await first.start();
    first.actions
      ..setAccent(Accent.loud)
      ..toggleCell(24, 7)
      ..editSelectedPad((pad) => pad.copyWith(choke: 2));
    await tester.pump(const Duration(seconds: 1));
    first.dispose();

    final second = createStudio(FakeEngine(), store: store);
    await second.start();
    second.dispose();
    final note = second.state.pattern.notes.single;
    expect((note.tick, note.pad, note.velocity), (24, 7, 1.5));
    expect(second.state.pad.choke, 2);
    expect(second.state.projects, hasLength(1));
  });

  test('a project survives the way to a file and back', () {
    final project = createStudio(FakeEngine()).state.project;
    final json = project.toJson();
    expect(Project.fromJson(json).toJson(), json);
  });

  testWidgets('a take goes on its pad and is still there next time', (
    tester,
  ) async {
    final store = MemoryStore();
    final microphone = FakeMicrophone();
    final first = createStudio(
      FakeEngine(),
      store: store,
      microphone: microphone,
    );
    await first.start();
    first.actions.showPage(AppPage.sample);
    await first.sampler.begin(pad);
    microphone.end = 2;
    await first.sampler.end();
    final id = first.state.project.pad(pad).sampleId!;
    expect(first.state.soundName(id), 'Recording 1');
    await tester.pump(const Duration(seconds: 1));

    // The input must not stay open where nobody sees it.
    first.actions.showPage(AppPage.mixer);
    expect(first.state.input, InputState.closed);
    first.dispose();

    final engine = FakeEngine();
    final second = createStudio(engine, store: store);
    await second.start();
    await tester.pump();
    expect(engine.loaded, contains(id));
    second.dispose();
  });

  testWidgets('a loop becomes a sound for the next pad', (tester) async {
    final engine = FakeEngine();
    final studio = createStudio(engine);
    studio.actions
      ..setBpm(120)
      ..toggleCell(0, 0);
    studio.resampler.start(null, 'Loop 1');
    // The second time round a bar of two seconds.
    expect(engine.captured!.$1, closeTo(2.06, 0.001));
    expect(engine.captured!.$2, closeTo(4.06, 0.001));
    await pass(tester, engine, 4.3);
    final id = studio.state.placing;
    expect(id, isNotNull);
    studio.control(PadEvent(pad.pad, pressed: true));
    expect(studio.state.project.pad(pad).sampleId, id);
    expect(studio.state.placing, isNull);
  });

  test('slicing by ear cuts where each pad is pressed', () async {
    final engine = FakeEngine();
    final studio = createStudio(engine);
    studio.actions.showPage(AppPage.sample);
    final id = await studio.sounds.add('Long', silence(2));
    studio.liveSlicer.arm(id, (start: 0, end: 1));
    studio.control(const PadEvent(5, pressed: true));
    engine.now = 0.5;
    studio.control(const PadEvent(6, pressed: true));
    studio.liveSlicer.finish();
    final pads = studio.state.group.pads;
    expect((pads[5].start, pads[5].end), (0, 0.25));
    expect((pads[6].start, pads[6].end), (0.25, 1));
    expect(pads[6].sampleId, id);
  });

  test('a backup brings everything to another device, once', () async {
    final files = FakeFiles();
    final old = createStudio(FakeEngine(), files: files);
    final id = await old.sounds.add('Voice', silence(1));
    old.sounds.assign(pad, id);
    await old.projects.saveKit('Mine');
    await old.backup.saveEverything();

    final other = createStudio(FakeEngine(), files: files);
    await other.backup.restore();
    expect(other.state.notice, isNull);
    expect(other.state.project.pad(pad).sampleId, id);
    expect(other.state.soundName(id), 'Voice');
    expect(other.state.kits.last.name, 'Mine');

    await other.backup.restore();
    final report = other.state.restored!;
    expect((report.alreadyHere, report.projects, report.copies), (3, 0, 0));
  });

  test('left goes left even from the first pad', () {
    final studio = createStudio(FakeEngine());
    studio
      ..control(const StickMoveEvent(StickAxis.x, 0.2))
      ..control(const StickMoveEvent(StickAxis.x, 0.5));
    expect(studio.state.selected.pad, 3);
  });
}
