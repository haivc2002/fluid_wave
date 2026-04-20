## 1.0.1
- **Impeller Safety Check:** Added an automated runtime check for the Android rendering engine. If Impeller is enabled, it now throws a descriptive Exception with instructions to disable it in `AndroidManifest.xml` for maximum shader stability.
- **Refactored Alignment:** Deprecated `FluidWaveStartAlign` in favor of standard Flutter `Alignment` to provide more flexibility in defining the wave origin.
