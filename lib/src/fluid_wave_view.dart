part of 'fluid_wave_controller.dart';

/// Additional origins for [FluidWaveView.align].
abstract final class FluidWaveAlign {
  /// Start at the active pointer, falling back to the center.
  static const Alignment touch = _TouchAlignment();
}

class _TouchAlignment extends Alignment {
  const _TouchAlignment() : super(0, 0);
}

enum FluidWaveType {
  /// Distort the incoming view inside the reveal circle.
  radial,

  /// Warp both views and feather their shared edge.
  softEdge,
}

/// Keeps the outgoing subtree alive until the incoming view is revealed.
class FluidWaveView extends StatefulWidget {
  final FluidWaveController controller;

  /// Time for the reveal to reach the farthest corner of this view.
  final Duration duration;
  final FluidWaveType type;

  /// Distance in logical pixels affected on each side of the wave.
  final double edgeWidth;
  final double warpStrength;
  final Alignment align;
  final Curve curve;
  final Widget child;

  const FluidWaveView({
    super.key,
    required this.controller,
    required this.child,
    this.type = FluidWaveType.radial,
    this.edgeWidth = 64,
    this.duration = const Duration(milliseconds: 800),
    this.warpStrength = 0.6,
    this.align = Alignment.center,
    this.curve = Curves.ease,
  }) : assert(edgeWidth > 0);

  @override
  State<FluidWaveView> createState() => _FluidWaveViewState();
}

class _FluidWaveViewState extends State<FluidWaveView>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(vsync: this)..addListener(_tick);
  GlobalKey _current = GlobalKey();
  GlobalKey? _previous;
  Widget? _outgoing;
  late Alignment _align;
  late Curve _curve;
  double _radius = 0;
  double _band = 0;
  bool _starting = false;
  PointerDownEvent? _touch;

  bool get _tracksTouch => widget.align is _TouchAlignment;

  void _trackTouch(bool enabled) {
    // A trigger such as a Scaffold floating button can be a sibling of the view.
    final router = WidgetsBinding.instance.pointerRouter;
    if (enabled) {
      router.addGlobalRoute(_onPointer);
    } else {
      router.removeGlobalRoute(_onPointer);
      _touch = null;
    }
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent && event.viewId == View.of(context).viewId) {
      _touch ??= event;
    } else if (event.pointer == _touch?.pointer &&
        (event is PointerUpEvent || event is PointerCancelEvent)) {
      final down = _touch;
      // Let tap recognizers finish dispatching onPressed for this event.
      Future.microtask(() {
        if (identical(_touch, down)) _touch = null;
      });
    }
  }

  Alignment _resolveAlignment(Size size) {
    if (!_tracksTouch) return widget.align;
    final touch = _touch;
    if (touch == null || size.isEmpty) return Alignment.center;
    final box = context.findRenderObject()! as RenderBox;
    final point = box.globalToLocal(touch.position);
    return Alignment(
      (2 * point.dx / size.width - 1).clamp(-1.0, 1.0),
      (2 * point.dy / size.height - 1).clamp(-1.0, 1.0),
    );
  }

  @override
  void initState() {
    super.initState();
    if (_tracksTouch) _trackTouch(true);
    _attach();
  }

  void _attach() {
    assert(
      widget.controller._view == null,
      'Use one controller per FluidWaveView.',
    );
    widget.controller._view = this;
  }

  void _detach(FluidWaveController controller) {
    if (controller._view != this) return;
    controller._view = null;
    controller.warpValues.value = WarpAnimValues.none;
  }

  @override
  void didUpdateWidget(FluidWaveView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.align is _TouchAlignment) != _tracksTouch) {
      _trackTouch(_tracksTouch);
    }
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      _animation.stop();
      _previous = null;
      _outgoing = null;
      _attach();
    }
  }

  // Tickers run before layout. Only consume the last completed layout.
  Size _layoutSize = Size.zero;

  void _recordSize(Size size) => _layoutSize = size;

  void _start(VoidCallback changeView) {
    if (_starting || _previous != null) return;
    final controller = widget.controller;
    final size = _layoutSize;
    _align = _resolveAlignment(size);
    _curve = widget.curve;
    final old = widget.child;
    _starting = true;
    try {
      changeView();
    } finally {
      _starting = false;
    }
    if (!mounted ||
        controller._disposed ||
        size.isEmpty ||
        widget.duration == Duration.zero ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    setState(() {
      _previous = _current;
      _current = GlobalKey();
      _outgoing = old;
    });
    _animation.duration = widget.duration;
    _animation.forward(from: 0);
  }

  void _tick() {
    final controller = widget.controller;
    if (_animation.value == 1 || controller._disposed) {
      _finish();
      return;
    }
    final size = _layoutSize;
    // The farthest corner lies opposite the origin on both axes.
    final far = Offset(
      size.width * (1 + _align.x.abs()) / 2,
      size.height * (1 + _align.y.abs()) / 2,
    );
    final progress = _curve.transform(_animation.value).clamp(0.0, 1.0);
    _radius = far.distance * progress;
    // Taper at both endpoints so no mixed pixels pop in or out.
    final remaining = far.distance - _radius;
    final limit = _radius < remaining ? _radius : remaining;
    setState(() {
      _band = widget.type == FluidWaveType.softEdge && size.height > 0
          ? widget.edgeWidth.clamp(0.0, limit) / size.height
          : 0;
    });
    controller.warpValues.value = WarpAnimValues(
      strength: widget.warpStrength * (1 - progress),
      radius: size.height > 0 ? _radius / size.height : 0,
      animating: true,
    );
  }

  void _finish() {
    if (_previous == null) return;
    _animation.stop();
    setState(() {
      _previous = null;
      _outgoing = null;
    });
    if (!widget.controller._disposed) {
      widget.controller.warpValues.value = WarpAnimValues.none;
    }
  }

  @override
  void dispose() {
    if (_tracksTouch) _trackTouch(false);
    _detach(widget.controller);
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warp = widget.controller.warpValues.value;
    return _WaveLayout(
      onLayout: _recordSize,
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          FluidWarpWidget(
            align: _previous == null ? widget.align : _align,
            strength: warp.strength,
            radius: warp.radius,
            enabled: warp.animating,
            band: _band,
            child: RepaintBoundary(key: _current, child: widget.child),
          ),
          if (_previous != null)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: ExcludeFocus(
                    child: ClipRect(child: _buildOutgoing(warp)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOutgoing(WarpAnimValues warp) {
    final child = RepaintBoundary(key: _previous, child: _outgoing);
    if (widget.type == FluidWaveType.softEdge && (_radius == 0 || _band > 0)) {
      return FluidWarpWidget(
        align: _align,
        strength: warp.strength,
        radius: warp.radius,
        band: _band,
        outgoing: true,
        child: child,
      );
    }
    return ClipPath(clipper: _WaveCutout(_align, _radius), child: child);
  }
}

class _WaveCutout extends CustomClipper<Path> {
  const _WaveCutout(this.align, this.radius);
  final Alignment align;
  final double radius;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addOval(
      Rect.fromCircle(
        center: align.withinRect(Offset.zero & size),
        radius: radius,
      ),
    );

  @override
  bool shouldReclip(_WaveCutout old) =>
      old.radius != radius || old.align != align;
}

class _WaveLayout extends SingleChildRenderObjectWidget {
  const _WaveLayout({required this.onLayout, required super.child});
  final ValueChanged<Size> onLayout;

  @override
  _RenderWaveLayout createRenderObject(BuildContext context) =>
      _RenderWaveLayout(onLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderWaveLayout renderObject,
  ) {
    renderObject.onLayout = onLayout;
  }
}

class _RenderWaveLayout extends RenderProxyBox {
  _RenderWaveLayout(this.onLayout);
  ValueChanged<Size> onLayout;

  @override
  void performLayout() {
    super.performLayout();
    onLayout(size);
  }
}
