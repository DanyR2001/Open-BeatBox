import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_beatbox/application/state.dart';
import 'package:open_beatbox/ui/app.dart';
import 'package:open_beatbox/ui/widgets/pad_grid.dart';

import 'fakes.dart';

const _screens = {
  'phone': Size(412, 915),
  'phone on its side': Size(915, 412),
  'tablet': Size(1280, 800),
  'tablet upright': Size(800, 1280),
};

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(
        File(file).readAsBytes().then((bytes) => bytes.buffer.asByteData()),
      );
    }
    await loader.load();
  }

  await load('Barlow', ['fonts/Barlow-Regular.ttf', 'fonts/Barlow-Bold.ttf']);
  await load('Barlow Condensed', ['fonts/BarlowCondensed-Bold.ttf']);
}

void main() {
  setUpAll(_loadFonts);

  for (final MapEntry(key: name, value: size) in _screens.entries) {
    testWidgets('every page fits on a $name', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final studio = createStudio(FakeEngine());
      studio.actions
        ..toggleCell(0, 3)
        ..addScene();
      final id = await studio.sounds.add('Voice', silence(1));
      studio.sounds.assign(studio.state.selected, id);
      studio.state.language = Platform.environment['SHOT_LANGUAGE'] ?? 'en';
      await tester.pumpWidget(OpenBeatBoxApp(studio: studio));
      for (final page in AppPage.values) {
        studio.actions.showPage(page);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: page.name);
        if (Platform.environment['SHOTS'] case final folder?) {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('$folder/$name-${page.name}.png'),
          );
        }
      }
    });
  }

  testWidgets('two fingers play two pads', (tester) async {
    final engine = FakeEngine();
    await tester.pumpWidget(OpenBeatBoxApp(studio: createStudio(engine)));
    final pads = find.descendant(
      of: find.byType(PadGrid),
      matching: find.byWidgetPredicate(
        (widget) => widget.key.toString().contains('pad-'),
      ),
    );
    final first = await tester.startGesture(tester.getCenter(pads.at(0)));
    final second = await tester.startGesture(tester.getCenter(pads.at(5)));
    expect(engine.played.map((played) => played.ref.pad), [12, 9]);
    await first.up();
    await second.up();
  });

  testWidgets('numbers can be typed, and are not taken for pads', (
    tester,
  ) async {
    final engine = FakeEngine();
    final studio = createStudio(engine);
    await tester.pumpWidget(OpenBeatBoxApp(studio: studio));
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    expect(engine.played, hasLength(1));

    await tester.tap(find.text('92'));
    await tester.pumpAndSettle();
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.digit1), isFalse);
    expect(engine.played, hasLength(1));
    await tester.enterText(find.byType(TextField), '124');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(studio.state.project.bpm, 124);
  });

  testWidgets('a chapter of the guide opens', (tester) async {
    final studio = createStudio(FakeEngine());
    await tester.pumpWidget(OpenBeatBoxApp(studio: studio));
    studio.state.update(() => studio.state.language = 'en');
    studio.actions.showPage(AppPage.guide);
    await tester.pumpAndSettle();
    final title = find.text('The words of the app');
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.textContaining('One of the 16 rubber buttons'), findsOneWidget);
  });

  testWidgets('the language changes at once', (tester) async {
    final studio = createStudio(FakeEngine());
    await tester.pumpWidget(OpenBeatBoxApp(studio: studio));
    studio.state.update(() => studio.state.language = 'it');
    await tester.pump();
    expect(find.text('Progetti'), findsOneWidget);
    studio.state.update(() => studio.state.language = 'en');
    await tester.pump();
    expect(find.text('Projects'), findsOneWidget);
  });
}
