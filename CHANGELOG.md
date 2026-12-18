## 2.0.0

- Support Impeller. Android no longer needs `EnableImpeller=false`.
- Keep both views and their animations running throughout the transition.
- Add `FluidWaveType.softEdge` for a softer boundary with effects on both sides.
- Add `FluidWaveAlign.touch` to start the wave at the touch position.
- Match reveal duration to the view size and wave origin across screen sizes.
- Improve rendering and fix layout errors during animation and resizing.
- **Breaking:** move `duration`, `warpStrength`, `align` and `curve` from `FluidWaveController` to `FluidWaveView`. Remove `bindBoundary`.
- Require Flutter 3.47.1 or newer.

## 1.0.1
- **Impeller Safety Check:** Added an automated runtime check for the Android rendering engine. If Impeller is enabled, it now throws a descriptive Exception with instructions to disable it in `AndroidManifest.xml` for maximum shader stability.
- **Refactored Alignment:** Deprecated `FluidWaveStartAlign` in favor of standard Flutter `Alignment` to provide more flexibility in defining the wave origin.
