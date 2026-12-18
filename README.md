# fluid_wave 🌊

Fluid reveal transitions with radial distortion, soft edges and touch-based origins.

## Features

- Keep animations running in both views during transitions.
- Choose a radial reveal or a soft boundary with effects on both sides.
- Start from an alignment or the touch position.
- Control duration, strength and animation curve from the widget.
- Adapt the reveal radius to the view size and origin.
- Support Impeller without disabling it on Android.

## Demo

<p align="center">
  <img src="https://raw.githubusercontent.com/haivc2002/fluid_wave/main/demo/demo.gif" width="300" />
</p>

## Installation

Requires Flutter 3.47.1 or newer.

```yaml
dependencies:
  fluid_wave: ^2.0.0
```

Keep Impeller enabled. No Android manifest changes are needed.

## Usage

```dart
import 'package:flutter/material.dart';
import 'package:fluid_wave/fluid_wave.dart';

class WaveExample extends StatefulWidget {
  const WaveExample({super.key});

  @override
  State<WaveExample> createState() => _WaveExampleState();
}

class _WaveExampleState extends State<WaveExample> {
  final controller = FluidWaveController();
  bool dark = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FluidWaveView(
        controller: controller,
        type: FluidWaveType.softEdge,
        align: FluidWaveAlign.touch,
        duration: const Duration(seconds: 1),
        curve: Curves.linear,
        warpStrength: 0.6,
        edgeWidth: 64,
        child: ColoredBox(
          color: dark ? Colors.black : Colors.white,
          child: Center(
            child: Text(
              dark ? 'Dark view' : 'Light view',
              style: TextStyle(color: dark ? Colors.white : Colors.black),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          controller.forward(() => setState(() => dark = !dark));
        },
        child: const Icon(Icons.change_circle),
      ),
    );
  }
}
```

Call `forward` with a synchronous state update. No child keys are required.

## Options

| Property | Description | Default |
| --- | --- | --- |
| `type` | `radial` affects the incoming view. `softEdge` blends the boundary and applies effects to both sides. | `FluidWaveType.radial` |
| `align` | A Flutter `Alignment` or `FluidWaveAlign.touch`. | `Alignment.center` |
| `duration` | Time for the wave to reach the farthest corner of the view. | 800 ms |
| `curve` | Animation timing. Use `Curves.linear` for constant radial speed. | `Curves.ease` |
| `warpStrength` | Distortion strength. Negative values reverse the distortion. | `0.6` |
| `edgeWidth` | Affected distance on each side of the soft boundary, in logical pixels. | `64` |

For touch origins, call `forward` directly from `onTap` or `onPressed`.
Without an active touch, the origin falls back to the center. Touches outside
the view are clamped to its bounds.

Both views stay active until the reveal completes. The incoming view gets its
own State, including when both children have the same widget type. Give the
two views separate GlobalKeys and controllers for resources that cannot be shared.
Place view-specific themes inside the child.

The `softEdge` type processes both views and can cost more to render than `radial`.
Curves that reach 1 early can cover the view before the duration ends.

## License

MIT. See [LICENSE](LICENSE).
