import 'dart:async';

import '../domain/project.dart';
import 'ports.dart';
import 'state.dart';

const _projects = 'projects';
const _kits = 'kits';
const _autosaveDelay = Duration(milliseconds: 800);

/// Opening and saving projects and kits. Changes to the project are saved by themselves.
class Projects {
  Projects(
    this._state,
    this._store, {
    required this.createId,
    required this.factoryKits,
    required this.onSwitch,
  });

  final AppState _state;
  final DocumentStore _store;
  final String Function() createId;

  /// Ids of the starting sounds, one list for each group.
  final List<List<String>> factoryKits;

  /// Another project must not start in the middle of a loop.
  final void Function() onSwitch;
  Timer? _saving;
  late Project _saved = _state.project;

  /// Opens the most recent project and starts saving changes.
  Future<void> start() async {
    final kits = await _store.list(_kits);
    _state.update(() {
      _state.kits = [
        ..._state.kits,
        for (final json in kits) ?attempt(() => Kit.fromJson(json)),
      ];
    });
    await _refresh();
    final latest = _state.projects.firstOrNull;
    if (latest != null) await open(latest.id);
    _saved = _state.project;
    _state.addListener(() {
      if (identical(_state.project, _saved)) return;
      _saved = _state.project;
      _saving?.cancel();
      _saving = Timer(_autosaveDelay, _save);
    });
  }

  Future<void> create(String name) async {
    await flush();
    _show(Project.create(id: createId(), name: name, kits: factoryKits));
    await _save();
  }

  Future<void> open(String id) async {
    await flush();
    try {
      final json = await _store.read(_projects, id);
      if (json == null) throw const FormatException('Missing project');
      _show(Project.fromJson(json));
    } on Object {
      _state.update(() => _state.notice = Notice.openFailed);
    }
  }

  Future<void> remove(String id) async {
    if (id == _state.project.id) return;
    await _store.remove(_projects, id);
    await _refresh();
  }

  /// Writes pending changes now, for example before the app goes away.
  Future<void> flush() async {
    if (!(_saving?.isActive ?? false)) return;
    _saving?.cancel();
    await _save();
  }

  /// Every project that can be read.
  Future<List<Project>> all() async => [
    for (final json in await _store.list(_projects))
      ?attempt(() => Project.fromJson(json)),
  ];

  /// Puts a project beside the others, without opening it.
  Future<void> add(Project project) async {
    await _store.write(_projects, project.id, project.toJson());
    await _refresh();
  }

  Future<void> saveKit(String name) =>
      addKit(Kit(id: createId(), name: name, pads: _state.group.pads));

  Future<void> addKit(Kit kit) async {
    await _guard(() => _store.write(_kits, kit.id, kit.toJson()));
    _state.update(() => _state.kits = [..._state.kits, kit]);
  }

  void loadKit(Kit kit) => _state.edit(
    (project) => project.editGroup(
      _state.selected.group,
      (group) => group.copyWith(
        pads: List.generate(
          padsPerGroup,
          (index) => kit.pads.elementAtOrNull(index) ?? const PadSettings(),
        ),
      ),
    ),
  );

  Future<void> removeKit(Kit kit) async {
    await _store.remove(_kits, kit.id);
    _state.update(
      () => _state.kits = _state.kits.where((k) => k.id != kit.id).toList(),
    );
  }

  void _show(Project project) {
    onSwitch();
    _saved = project;
    _state.update(() {
      _state
        ..project = project
        ..selected = (group: 0, pad: 0)
        ..bar = 0;
    });
  }

  Future<void> _save() async {
    final project = _state.project.copyWith(
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _guard(() => _store.write(_projects, project.id, project.toJson()));
    await _refresh();
  }

  Future<void> _guard(Future<void> Function() write) async {
    try {
      await write();
    } on Object {
      _state.update(() => _state.notice = Notice.saveFailed);
    }
  }

  Future<void> _refresh() async {
    final list = [
      for (final json in await _store.list(_projects))
        ?attempt(
          () => (
            id: json['id'] as String,
            name: json['name'] as String,
            updatedAt: (json['updatedAt'] as num).toInt(),
          ),
        ),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _state.update(() => _state.projects = list);
  }
}

/// Files can be damaged: one that cannot be read must not hide the others.
T? attempt<T>(T Function() read) {
  try {
    return read();
  } on Object {
    return null;
  }
}
