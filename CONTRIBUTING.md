# Contributing to Shelf Life

Thank you for helping build **Shelf Life**!

## Local Setup
```bash
git clone https://github.com/roryjmahoney/Shelf-Life.git
cd Shelf-Life
./tools/setup_env.sh
```

## Running Tests
```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/run_all_tests.gd
```

## Regenerating Original Assets
- Brand identity (logo, adaptive icons, splash, banner): `python3 tools/generate_brand_assets.py`
- Isometric world sprites, UI icons & 34 achievement badges: `python3 tools/generate_world_assets.py`
- Synthesized music, ambience & SFX: `python3 tools/generate_audio_assets.py`

## Coding & Art Guidelines
- Keep simulation logic strictly decoupled in `src/simulation/` (no Node/Control coupling).
- Always use explicit static types in GDScript when reading from Dictionaries/JSON.
- Do not commit `.keystore`, `.apk`, `.aab`, `android/`, `.godot/`, or `config/gpgs_config.json`.
- All contributions must maintain the cohesive *Sunlit Bodega* visual palette (`docs/ARCHITECTURE.md`) and MIT/OFL-compatible licensing.
- Avoid emojis in UI or world art; use crisp custom vector assets from `assets/icons/`.

## Submitting Changes
1. Branch off `main` (`feat/...` or `fix/...`).
2. Ensure `tests/run_all_tests.gd` passes with zero failures or parser errors.
3. Open a pull request describing gameplay, balance, or visual changes.
