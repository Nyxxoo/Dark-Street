# DARK STREET V8 — WORLD CAR COLLECTION (Test & Verification Report)

## Scope & Honesty
- Built on DARK STREET V7 modular architecture with a **multi-brand** priority roster (Phase 1/2):
  1. `toyota_shas_70` (Toyota Land Cruiser 70 Shas — `PICKUP_TRUCK`, 4x4)
  2. `bmw_m4_g82` (BMW M4 Competition G82 — `SPORTS_CAR`, RWD)
  3. `mercedes_g63` (Mercedes-AMG G63 — `SUV`, 4x4)
  4. `nissan_patrol_y62` (Nissan Patrol Y62 — `OFFROAD_4X4`, 4x4)
  5. `lamborghini_huracan` (Huracan EVO Spec — `SUPERCAR`, AWD)
- **No official OEM licenses are claimed.** All `.glb` files in this archive are procedural glTF 2.0 shell meshes for immediate import and verification; replace them with licensed/original high-poly models for release.
- Remaining target models (M5 F90, C63, RS7, 911 GT3 RS, GT-R R35, Mustang Shelby, LC 300, Patrol Y63, Hilux, Prado, LX600, Wrangler, Raptor, Sierra, 488, 720S, C8, Bentley, Range Rover) are documented in `vehicles/ASSET_MANIFEST.json` as planned expansion entries rather than fabricated assets.

## Checks Performed in Sandbox
- Archive structure, JSON manifest validity, `.tscn`/`.tres`/`.gd` resource paths, WAV audio headers, and glTF 2.0 binary headers verified.
- No live Godot 4.3 runtime or Android SDK `.apk` export ran inside this sandbox.
