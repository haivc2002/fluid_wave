import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'fluid_warp_widget.dart';
import 'warp_anim_values.dart';

part 'fluid_wave_view.dart';

/// Coordinates one live reveal at a time.
class FluidWaveController {
  _FluidWaveViewState? _view;
  bool _disposed = false;

  final warpValues = ValueNotifier(WarpAnimValues.none);

  /// Change the child synchronously, for example with setState.
  void forward(VoidCallback changeView) {
    if (!_disposed) _view?._start(changeView);
  }

  /// Finish the current reveal immediately.
  void removeOverlay() => _view?._finish();

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _view = null;
    warpValues.dispose();
  }
}
