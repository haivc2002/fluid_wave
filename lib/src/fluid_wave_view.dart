import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'fluid_wave_controller.dart';
import 'warp_anim_values.dart';
import 'fluid_warp_widget.dart';

/// A widget that captures its child into an image and enables
/// a fluid wave transition effect when switching views.
///
/// [FluidWaveView] wraps the given [child] with a [RepaintBoundary]
/// so that the widget can be rendered into an image for transition
/// animations controlled by [FluidWaveController].
///
/// During the wave transition, a [FluidWarpWidget] shader distortion
/// is animated in sync:
/// - **strength**: decreases from [FluidWaveController.warpStrength] → 0
/// - **radius**: increases from 0 → [FluidWaveController.warpRadiusEnd]
///
/// Typical usage:
/// ```dart
/// final controller = FluidWaveController();
///
/// FluidWaveView(
///   controller: controller,
///   child: YourWidget(),
/// );
/// ```
///
/// Call `controller.forward()` to trigger the wave transition.
class FluidWaveView extends StatefulWidget {
  /// The controller that coordinates the transition.
  final FluidWaveController controller;

  /// The child widget to be transitions.
  final Widget child;

  /// Creates a [FluidWaveView] with the required [controller] and [child].
  const FluidWaveView({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<FluidWaveView> createState() => _FluidWaveViewState();
}

class _FluidWaveViewState extends State<FluidWaveView> {
  final GlobalKey _repaintKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _checkImpellerStatus();
    widget.controller.bindBoundary(_repaintKey);
  }

  void _checkImpellerStatus() {
    /// fluid_wave is currently optimized for the Skia renderer on Android.
    /// Impeller (default on Android 10+ with Vulkan) can lead to unexpected
    /// behavior with the specific shader effects used in this library.
    if (Platform.isAndroid && ui.ImageFilter.isShaderFilterSupported) {
      throw Exception(
        '[fluid_wave] Impeller rendering is currently enabled on Android. '
        'This engine is not yet fully compatible with fluid_wave transitions. '
        'Please disable it in your AndroidManifest.xml within the <application> tag:\n\n'
        '<meta-data\n'
        '    android:name="io.flutter.embedding.android.EnableImpeller"\n'
        '    android:value="false" />'
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<WarpAnimValues>(
      valueListenable: widget.controller.warpValues,
      builder: (context, warp, _) {
        return FluidWarpWidget(
          align: widget.controller.align,
          strength: warp.strength,
          radius: warp.radius,
          enabled: warp.animating,
          child: RepaintBoundary(
            key: _repaintKey,
            child: widget.child,
          ),
        );
      },
    );
  }
}
