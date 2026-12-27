import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../application/state.dart';
import '../application/studio.dart';
import 'header.dart';
import 'keyboard.dart';
import 'pages/guide_page.dart';
import 'pages/mixer_page.dart';
import 'pages/perform_page.dart';
import 'pages/projects_page.dart';
import 'pages/sample_page.dart';
import 'pages/sequence_page.dart';
import 'pages/settings_page.dart';
import 'pages/song_page.dart';
import 'scope.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets/box_panel.dart';

class OpenBeatBoxApp extends StatefulWidget {
  const OpenBeatBoxApp({required this.studio, super.key});
  final Studio studio;

  @override
  State<OpenBeatBoxApp> createState() => _OpenBeatBoxAppState();
}

class _OpenBeatBoxAppState extends State<OpenBeatBoxApp> {
  late final AppLifecycleListener _lifecycle;

  bool _onKey(KeyEvent event) => handleKey(widget.studio, event);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    _lifecycle = AppLifecycleListener(
      onHide: () => widget.studio.projects.flush(),
    );
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StudioScope(
    studio: widget.studio,
    child: Watch((state) => state.language, (context, studio, language) {
      useLanguage(language);
      // Another key: every text is written again in the new language.
      return MaterialApp(
        key: ValueKey(language),
        title: 'Open BeatBox',
        theme: boardTheme,
        debugShowCheckedModeBanner: false,
        home: const _Shell(),
      );
    }),
  );
}

/// Places the front panel and the page side by side, or one above the other.
class _Shell extends StatefulWidget {
  const _Shell();

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  bool _panel = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    // Typing happens in dialogs: the pads must not be squeezed by the keyboard.
    resizeToAvoidBottomInset: false,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, size) {
          final wide = size.maxWidth > size.maxHeight;
          return Column(
            children: [
              const Header(),
              const _NoticeBar(),
              const _PlacingBar(),
              Expanded(child: wide ? _sideBySide(size) : _stacked(size)),
              _Navigation(
                panel: _panel,
                onPanel: () => setState(() => _panel = !_panel),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _sideBySide(BoxConstraints size) {
    final low = size.maxHeight < 560;
    final width = low ? size.maxHeight * 1.05 : size.maxHeight * 0.72;
    return Row(
      children: [
        if (_panel)
          SizedBox(
            width: width.clamp(0, size.maxWidth * 0.5),
            child: BoxPanel(controls: !low),
          ),
        Expanded(child: _Page(controls: low || !_panel)),
      ],
    );
  }

  Widget _stacked(BoxConstraints size) => Column(
    children: [
      Expanded(child: _Page(controls: !_panel)),
      if (_panel)
        SizedBox(
          width: size.maxWidth.clamp(0, 640),
          height: (size.maxHeight * 0.56).clamp(0, size.maxWidth * 1.2),
          child: const BoxPanel(controls: true),
        ),
    ],
  );
}

class _Page extends StatelessWidget {
  const _Page({required this.controls});
  final bool controls;

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.page,
    (context, studio, page) => ListView(
      key: PageStorageKey(page),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      children: [
        if (controls)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: BoxControls(),
          ),
        switch (page) {
          AppPage.perform => const PerformPage(),
          AppPage.sequence => const SequencePage(),
          AppPage.song => const SongPage(),
          AppPage.mixer => const MixerPage(),
          AppPage.projects => const ProjectsPage(),
          AppPage.sample => const SamplePage(),
          AppPage.settings => const SettingsPage(),
          AppPage.guide => const GuidePage(),
        },
      ],
    ),
  );
}

class _NoticeBar extends StatelessWidget {
  const _NoticeBar();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.notice,
    (context, studio, notice) => notice == null
        ? const SizedBox.shrink()
        : MaterialBanner(
            content: Text(Strings.notice(notice)),
            actions: [
              TextButton(
                onPressed: () =>
                    studio.state.update(() => studio.state.notice = null),
                child: Text(Strings.close),
              ),
            ],
          ),
  );
}

/// A new sound waits for the pad it will live on, whatever the page.
class _PlacingBar extends StatelessWidget {
  const _PlacingBar();

  @override
  Widget build(BuildContext context) => Watch(
    (state) => state.placing,
    (context, studio, id) => id == null
        ? const SizedBox.shrink()
        : MaterialBanner(
            backgroundColor: BoxColors.yellow,
            content: Text(Strings.placing(studio.state.soundName(id) ?? '')),
            actions: [
              TextButton(
                onPressed: () =>
                    studio.state.update(() => studio.state.placing = null),
                child: Text(Strings.later),
              ),
            ],
          ),
  );
}

const _icons = {
  AppPage.perform: Icons.grid_view,
  AppPage.sequence: Icons.view_timeline,
  AppPage.song: Icons.queue_music,
  AppPage.mixer: Icons.tune,
  AppPage.projects: Icons.folder,
  AppPage.sample: Icons.mic,
  AppPage.settings: Icons.settings,
  AppPage.guide: Icons.help_outline,
};

class _Navigation extends StatelessWidget {
  const _Navigation({required this.panel, required this.onPanel});
  final bool panel;
  final VoidCallback onPanel;

  @override
  Widget build(BuildContext context) => Container(
    height: 54,
    color: BoxColors.ink,
    child: Watch(
      (state) => state.page,
      (context, studio, current) => Row(
        children: [
          for (final page in AppPage.values)
            // The guide opens from the top, to leave room for the others.
            if (page != AppPage.guide)
              Expanded(
                child: _Tab(
                  icon: _icons[page]!,
                  label: Strings.page(page),
                  on: page == current,
                  onPressed: () => studio.actions.showPage(page),
                ),
              ),
          IconButton(
            onPressed: onPanel,
            color: BoxColors.paper,
            tooltip: panel ? Strings.hidePanel : Strings.showPanel,
            icon: Icon(panel ? Icons.unfold_less : Icons.unfold_more),
          ),
        ],
      ),
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.on,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = on ? BoxColors.yellow : BoxColors.paper;
    return Semantics(
      selected: on,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: printed.copyWith(color: color, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
