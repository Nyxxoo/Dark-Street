# DARK STREET V10 – EXR environment integration

- Source: `nowhere_road_4k.exr` supplied by the user.
- Source image: OpenEXR, 4096 x 2048, RGBA float32.
- Converted to Radiance HDR (`assets/env/nowhere_road_4k.hdr`) for a compact Godot panorama asset.
- Updated `scripts/environment/dusk_environment.gd` to load the new HDR panorama.
- Daytime panorama energy multiplier set to 0.85; nighttime remains 0.28.
- Existing road geometry, car model, vehicle logic, UI, and other assets were preserved.

Validation: source EXR decoded successfully; converted HDR was reopened successfully at 4096 x 2048. Godot is not installed in this environment, so the project was not launched and no Android APK was built. Visual orientation/brightness and runtime import still need an in-engine check.
