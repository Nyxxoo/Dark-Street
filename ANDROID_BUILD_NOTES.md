# DARK STREET — Android and Racing HUD update

- Added an Android Gradle configuration under `android/` (AGP 8.2.2, SDK 34, app id `com.darkstreet.v8.worldcars`).
- Updated `scripts/ui/hud_mobile.gd` with a mobile racing HUD: speed readout, gear indicator, RPM bar, driving status, steering, throttle, brake, handbrake, and camera toggle.
- Touch controls use button-down/button-up so inputs release when the player lifts a finger.

## Build status
The project was not compiled in this environment because a Godot 4.3 executable, Android SDK, JDK, and matching Godot Android export templates/AAR are not available here. Use Godot's Android export preset for the actual game APK. The Gradle folder is a configuration scaffold and is not independently sufficient to package a Godot game until the matching Godot engine library is supplied.
