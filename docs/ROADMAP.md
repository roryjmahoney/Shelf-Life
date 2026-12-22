# Shelf Life — Development Roadmap

Persistent status tracker across cloud sessions.

## Phases
- [x] Phase 0: Environment inspection & architecture selection (Godot 4.6.3-stable, GDScript, `gl_compatibility`, GPGS v3.4.0)
- [x] Phase 1: Cloud build environment (JDK 17, Godot 4.6.3 + templates, Android SDK 36, GPGS plugin, build scripts)
- [x] Phase 2: Repository bootstrap (`.gitignore`, `LICENSE`, `THIRD_PARTY_NOTICES.md`, docs, initial GitHub push)
- [x] Phase 3: Original brand identity, OFL typography, world sprites, UI icons & 34 achievement badges
- [x] Phase 4: Data-driven JSON catalogs (15 departments, 45 products, 26 fixtures, 8 employees, 34 achievements = 1,000 XP, 25 land parcels)
- [x] Phase 5: Core simulation engine (single-property grid, expansion, `AStar2D` edge-wall & congestion nav, customers, employees, economy, events, tutorial)
- [x] Phase 6: 2.5D isometric world renderer, `TouchCamera2D`, tactile mobile HUD, drawers, modals & synthesized audio
- [x] Phase 7: Versioned SHA-256 saves (v1->v2 migration + `.bak` fallback), offline slice simulator & optional GPGS v2 bridge
- [x] Phase 8: Automated unit tests (66 passed, 0 failed) & Stage 7 Supercenter benchmark (5.71 ms / 10Hz tick)
- [x] Phase 9: Live OpenGL visual screenshot inspection (`xvfb-run`) & art/UI refinement loop
- [x] Phase 10: Android APK/AAB compilation, verification (`apksigner` / `aapt2`), GitHub Actions CI verification & `v1.0.0` release
