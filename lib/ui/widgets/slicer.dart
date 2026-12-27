import 'package:material_ui/material_ui.dart';

import '../../application/state.dart';
import '../../domain/project.dart';
import '../../domain/slicing.dart';
import '../../domain/sound.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import 'fields.dart';
import 'waveform.dart';

/// Seconds on screen, at the most zoom and when looking at an edge.
const _closest = 0.01;
const _edgeView = 0.2;

const _parts = [2, 4, 8, 16];

/// Trims a sound and spreads it over the pads.
class Slicer extends StatefulWidget {
  const Slicer({
    required this.soundId,
    required this.sound,
    required this.region,
    super.key,
  });
  final String soundId;
  final Sound sound;
  final Region region;

  @override
  State<Slicer> createState() => _SlicerState();
}

class _SlicerState extends State<Slicer> {
  CutMode _mode = CutMode.even;
  int _count = 4;
  double _sensitivity = 0.5;
  List<double> _cuts = const [];
  Region _view = (start: 0, end: 1);

  double _spanOf(double seconds) => seconds / widget.sound.duration;

  void _show(Region view) => setState(() => _view = view);

  void _zoomBy(double factor) => _show(
    zoomed(
      _view,
      factor,
      (_view.start + _view.end) / 2,
      smallest: _spanOf(_closest),
    ),
  );

  /// An edge in the middle, near enough to place it on the first moment of a hit.
  void _showEdge(double place) => _show(centredOn(place, _spanOf(_edgeView)));

  List<Region> _slices(LiveCut? live) => switch (_mode) {
    CutMode.even => sliceEvenly(widget.region, _count),
    CutMode.attacks => sliceByAttacks(
      widget.sound,
      widget.region,
      sensitivity: _sensitivity,
      maxSlices: padsPerGroup,
    ),
    CutMode.manual => sliceAt(widget.region, _cuts),
    CutMode.live => sliceAt(widget.region, live?.marks.values ?? const []),
  };

  void _toggleCut(double place, double reach) {
    final others = _cuts.where((cut) => (cut - place).abs() > reach).toList();
    setState(
      () => _cuts = others.length < _cuts.length ? others : [..._cuts, place],
    );
  }

  @override
  Widget build(BuildContext context) => Watch((state) => state.liveCut, (
    context,
    studio,
    live,
  ) {
    final slices = _slices(live);
    final region = widget.region;
    void apply() => studio.sounds.assignSlices(
      studio.state.selected.group,
      widget.soundId,
      {
        // From the pad numbered 1, in the order printed on the box.
        for (final (index, slice) in slices.take(padsPerGroup).indexed)
          flipRows(index): slice,
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Waveform(
          sound: widget.sound,
          view: _view,
          smallestView: _spanOf(_closest),
          onView: _show,
          region: widget.region,
          slices: slices,
          onTrim: (region) => studio.actions.editSelectedPad(
            (pad) => pad.copyWith(start: region.start, end: region.end),
          ),
          onCut: _mode == CutMode.manual ? _toggleCut : null,
        ),
        WaveformOverview(
          sound: widget.sound,
          view: _view,
          region: region,
          onView: _show,
        ),
        ControlRow(
          children: [
            PressButton(
              label: Strings.zoomOut,
              icon: Icons.zoom_out,
              onPressed: _view.end - _view.start >= 1
                  ? null
                  : () => _zoomBy(0.5),
            ),
            Text('${(1 / (_view.end - _view.start)).round()}×'),
            PressButton(
              label: Strings.zoomIn,
              icon: Icons.zoom_in,
              onPressed: () => _zoomBy(2),
            ),
            PressButton(
              label: Strings.showStart,
              onPressed: () => _showEdge(region.start),
            ),
            PressButton(
              label: Strings.showEnd,
              onPressed: () => _showEdge(region.end),
            ),
            PressButton(
              label: Strings.showAll,
              onPressed: () => _show((start: 0, end: 1)),
            ),
          ],
        ),
        Text(_mode == CutMode.manual ? Strings.manualHint : Strings.trimHint),
        Text(Strings.zoomHint),
        ControlRow(
          children: [
            Choice(
              label: Strings.slice,
              value: _mode,
              options: CutMode.values,
              nameOf: Strings.cutMode,
              width: 170,
              onChanged: (mode) {
                studio.liveSlicer.cancel();
                setState(() => _mode = mode);
              },
            ),
            ...switch (_mode) {
              CutMode.even => [
                Choice(
                  label: Strings.parts,
                  value: _count,
                  options: _parts,
                  nameOf: (count) => '$count',
                  width: 90,
                  onChanged: (count) => setState(() => _count = count),
                ),
              ],
              CutMode.attacks => [
                LabelledSlider(
                  label: Strings.sensitivity,
                  value: _sensitivity,
                  width: 180,
                  onChanged: (value) => setState(() => _sensitivity = value),
                ),
              ],
              CutMode.manual => [
                PressButton(
                  label: Strings.clearCuts,
                  onPressed: () => setState(() => _cuts = const []),
                ),
              ],
              CutMode.live => [
                PressButton(
                  label: live == null
                      ? Strings.liveCutStart
                      : Strings.liveCutStop,
                  on: live != null,
                  color: BoxColors.red,
                  onPressed: () => live == null
                      ? studio.liveSlicer.arm(widget.soundId, widget.region)
                      : studio.liveSlicer.finish(),
                ),
              ],
            },
            if (_mode != CutMode.live)
              PressButton(
                label: Strings.applySlices(
                  slices.length.clamp(0, padsPerGroup),
                ),
                onPressed: slices.length < 2 ? null : apply,
              ),
          ],
        ),
        if (_mode == CutMode.live)
          Text(switch (live) {
            null => Strings.liveCutHint,
            LiveCut(startedAt: null) => Strings.liveCutReady,
            LiveCut(:final marks) => Strings.liveCutRunning(marks.length),
          }),
      ],
    );
  });
}
