import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluid_wave/fluid_wave.dart';
import 'package:fluid_wave/src/fluid_warp_widget.dart';

void main() {
  testWidgets('Impeller runs repeated reveal transitions and restores idle', (
    t,
  ) async {
    expect(ui.ImageFilter.isShaderFilterSupported, isTrue);
    final controller = FluidWaveController();
    var blue = false;
    var soft = false;
    late StateSetter update;
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('scene'),
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Scaffold(
                body: FluidWaveView(
                  controller: controller,
                  type: soft ? FluidWaveType.softEdge : FluidWaveType.radial,
                  duration: const Duration(milliseconds: 500),
                  child: ColoredBox(
                    color: blue ? Colors.blue : Colors.red,
                    child: const SizedBox.expand(),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
    for (var turn = 0; turn < 2; turn++) {
      soft = turn == 1;
      controller.forward(() => update(() => blue = !blue));
      for (var i = 0; i < 10; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(controller.warpValues.value.animating, isTrue);
      expect(find.byType(ImageFiltered), findsNWidgets(soft ? 2 : 1));
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('scene')),
      );
      final image = (await t.runAsync(() => boundary.toImage()))!;
      final rgba = (await t.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      final bytes = rgba.buffer.asUint8List();
      final center = ((image.height ~/ 2) * image.width + image.width ~/ 2) * 4;
      final corner = (10 * image.width + 10) * 4;
      expect(bytes[center + (blue ? 2 : 0)], greaterThan(200));
      expect(bytes[corner + (blue ? 0 : 2)], greaterThan(200));
      if (soft) {
        final r = (controller.warpValues.value.radius * image.height).round();
        for (final dx in [-6, 6]) {
          final pixel = center + (r + dx) * 4;
          expect(bytes[pixel], inInclusiveRange(65, 200));
          expect(bytes[pixel + 2], inInclusiveRange(65, 200));
        }
      }
      image.dispose();

      await t.pumpAndSettle();
      expect(controller.warpValues.value.animating, isFalse);

      expect(find.byType(ImageFiltered), findsNothing);
      expect(t.takeException(), isNull);
    }
    expect(blue, isFalse);
    await t.pumpWidget(const SizedBox());
    controller.dispose();
    await t.pump();
  });

  testWidgets('wave survives pending layout and resize between ticks', (
    t,
  ) async {
    final controller = FluidWaveController();
    Widget scene(double width) => MaterialApp(
      home: Center(
        child: SizedBox(
          width: width,
          height: 400,
          child: FluidWaveView(
            controller: controller,
            warpStrength: 0,
            type: FluidWaveType.softEdge,
            duration: const Duration(seconds: 1),
            curve: Curves.linear,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await t.pumpWidget(scene(200));
    controller.forward(() {});
    await t.pump();
    t.renderObject<RenderBox>(find.byType(FluidWaveView)).markNeedsLayout();
    await t.pump(const Duration(milliseconds: 100));
    expect(t.takeException(), isNull);
    await t.pumpWidget(scene(300));
    await t.pump(const Duration(milliseconds: 400));
    expect(controller.warpValues.value.radius, closeTo(125 / 400, .001));
    await t.pumpAndSettle();
    expect(controller.warpValues.value.animating, isFalse);
    await t.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('touch alignment maps sibling taps into local coordinates', (
    t,
  ) async {
    final controller = FluidWaveController();
    await t.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FluidWaveView(
                  controller: controller,
                  align: FluidWaveAlign.touch,
                  warpStrength: 0,
                  child: const ColoredBox(color: Colors.red),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => controller.forward(() {}),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final origin = t.getTopLeft(find.byType(FluidWaveView));
    await t.tapAt(origin + const Offset(300, 50));
    await t.pump();
    Alignment alignment() =>
        t.widget<FluidWarpWidget>(find.byType(FluidWarpWidget)).align;
    expect(alignment(), const Alignment(.5, -.5));
    await t.pumpAndSettle();
    controller.forward(() {});
    await t.pump();
    expect(alignment(), Alignment.center);
    await t.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('five seconds covers the far corner on phones and tablets', (
    t,
  ) async {
    final controller = FluidWaveController();
    for (final (size, align, radius) in [
      (const Size(300, 400), Alignment.center, 250.0),
      (const Size(600, 400), Alignment.topCenter, 500.0),
      (const Size(400, 300), Alignment.bottomRight, 500.0),
    ]) {
      await t.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.fromSize(
              size: size,
              child: FluidWaveView(
                controller: controller,
                align: align,
                duration: const Duration(seconds: 5),
                curve: Curves.linear,
                warpStrength: 0,
                child: const ColoredBox(color: Colors.red),
              ),
            ),
          ),
        ),
      );
      controller.forward(() {});
      await t.pump();
      await t.pump(const Duration(seconds: 3));
      expect(
        controller.warpValues.value.radius * size.height,
        closeTo(radius * .6, .001),
      );
      await t.pump(const Duration(milliseconds: 1999));
      expect(
        controller.warpValues.value.radius * size.height,
        closeTo(radius * .9998, .001),
      );
      await t.pump(const Duration(milliseconds: 1));
      expect(controller.warpValues.value.animating, isFalse);
    }
    await t.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets(
    'same type without keys keeps both tickers and retains incoming state',
    (t) async {
      final controller = FluidWaveController();
      var version = 0;
      late StateSetter update;
      await t.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return FluidWaveView(
                controller: controller,
                child: _Live(version),
              );
            },
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 30));
      final old = t.state<_LiveState>(find.byType(_Live));
      controller.forward(() => update(() => version++));
      await t.pump();
      final next = t.state<_LiveState>(
        find.byWidgetPredicate((w) => w is _Live && w.version == 1),
      );
      expect(next, isNot(same(old)));
      await t.pump(const Duration(milliseconds: 80));
      final oldTime = old.clock.value;
      final nextTime = next.clock.value;
      await t.pump(const Duration(milliseconds: 80));
      expect(old.clock.value, greaterThan(oldTime));
      expect(next.clock.value, greaterThan(nextTime));
      await t.pump(const Duration(seconds: 1));
      expect(old.mounted, isFalse);
      expect(t.state(find.byType(_Live)), same(next));
      update(() => version++);
      await t.pump();
      expect(t.state(find.byType(_Live)), same(next));
      await t.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
}

class _Live extends StatefulWidget {
  const _Live(this.version);
  final int version;
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();
  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: clock, child: const FlutterLogo());
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }
}
