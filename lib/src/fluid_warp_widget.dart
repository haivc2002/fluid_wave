import 'dart:ui' as ui;
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_shaders/flutter_shaders.dart';

/// A widget that applies a real-time radial warp distortion to its [child].
///
/// Uses native shader image filters on Impeller, retaining live child content
/// without per-frame image captures. Other renderers use [AnimatedSampler].
///
/// Think of it as placing a distortion lens over a live widget — the widget
/// underneath keeps running, and you see it through the warped lens.
///
/// ```dart
/// FluidWarpWidget(
///   strength: 0.15,
///   radius: 0.5,
///   align: Alignment.center,
///   child: MyAnimatedWidget(),
/// )
/// ```
class FluidWarpWidget extends StatefulWidget {
  /// The widget to be distorted.
  final Widget child;

  /// Determines the normalized center of the distortion.
  final Alignment align;

  /// The strength of the radial warp effect.
  final double strength;

  /// The radius of the warp area, normally relative to child height.
  final double radius;

  /// When false, the child is rendered normally without distortion.
  final bool enabled;
  final double band;
  final bool outgoing;

  /// Creates a [FluidWarpWidget].
  const FluidWarpWidget({
    super.key,
    required this.child,
    this.align = Alignment.center,
    this.strength = 0.15,
    this.radius = 0.5,
    this.enabled = true,
    this.band = 0,
    this.outgoing = false,
  });

  @override
  State<FluidWarpWidget> createState() => _FluidWarpWidgetState();
}

class _FluidWarpWidgetState extends State<FluidWarpWidget> {
  static ui.FragmentProgram? _program;
  static Future<void>? _loading;
  static ui.Image? _sampler;
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    if (ui.ImageFilter.isShaderFilterSupported) {
      if (_program != null) {
        _createShader();
      } else {
        unawaited(_load());
      }
    }
  }

  static Future<void> _loadProgram() async {
    if (_sampler == null) {
      final ready = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        Uint8List(4),
        1,
        1,
        ui.PixelFormat.rgba8888,
        ready.complete,
      );
      _sampler = await ready.future;
    }
    try {
      _program = await ui.FragmentProgram.fromAsset(
        'packages/fluid_wave/shaders/radial_warp.frag',
      );
    } on Exception {
      _program = await ui.FragmentProgram.fromAsset('shaders/radial_warp.frag');
    }
  }

  Future<void> _load() async {
    try {
      await (_loading ??= _loadProgram());
      if (mounted) setState(_createShader);
    } catch (error, stack) {
      _loading = null;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'fluid_wave shader',
        ),
      );
    }
  }

  void _createShader() {
    _shader = _program!.fragmentShader()
      ..setImageSampler(0, _sampler!, filterQuality: ui.FilterQuality.low);
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled ||
        (widget.strength == 0 && !widget.outgoing) ||
        widget.radius <= 0) {
      return widget.child;
    }
    if (ui.ImageFilter.isShaderFilterSupported) {
      final shader = _shader;
      if (shader == null) return widget.child;
      shader
        ..setFloat(2, widget.strength)
        ..setFloat(3, widget.radius)
        ..setFloat(4, (widget.align.x + 1) / 2)
        ..setFloat(5, (widget.align.y + 1) / 2)
        ..setFloat(6, widget.band)
        ..setFloat(7, widget.outgoing ? 1 : 0);
      return ImageFiltered(
        imageFilter: ui.ImageFilter.shader(shader),
        child: widget.child,
      );
    }
    return ShaderBuilder(
      (context, shader, _) =>
          AnimatedSampler((ui.Image image, Size size, Canvas canvas) {
            shader
              ..setFloat(0, size.width)
              ..setFloat(1, size.height)
              ..setImageSampler(0, image)
              ..setFloat(2, widget.strength)
              ..setFloat(3, widget.radius)
              ..setFloat(4, (widget.align.x + 1) / 2)
              ..setFloat(5, (widget.align.y + 1) / 2)
              ..setFloat(6, widget.band)
              ..setFloat(7, widget.outgoing ? 1 : 0);
            canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
          }, child: widget.child),
      assetKey: 'packages/fluid_wave/shaders/radial_warp.frag',
    );
  }
}
