# Google Play Games Services Setup Guide

Shelf Life integrates the official **`godot-sdk-integrations/godot-play-game-services` (v3.4.0)** plugin wrapping **Google Play Games Services v2**.

The game is **100% playable offline and without Google Play Console setup** — all 34 achievements, personal-best leaderboards, and 3-slot local saves run locally. Follow these steps when you are ready to connect your Google Play Console account:

## 1. Create the App & Play Games Services Project
1. Sign in to [Google Play Console](https://play.google.com/console) ($25 one-time developer registration).
2. Create an app of type **Game** with package name `com.roryjmahoney.shelflife`.
3. Under **Grow -> Play Games Services -> Setup and management -> Configuration**, create a new Play Games Services project.
4. Copy your numeric **Project ID (Game ID)**.

## 2. Configure Android OAuth Credential
1. Upload your release keystore's **SHA-1 fingerprint** (and optionally your debug keystore SHA-1 for local test builds) in Google Cloud Console under your Android OAuth 2.0 Client ID.
2. Link that credential inside Play Console -> Play Games Services -> Configuration.
3. Add test accounts under **Testers** while in draft/internal testing.

## 3. Create Achievements & Leaderboards
- Create the **34 achievements** defined in `data/achievements.json` (total XP sums to **exactly 1,000 XP**).
  - Use the matching custom octagon badge PNGs in `assets/icons/achievements/<id>.png`.
  - Mark `night_owl_return` and `secret_bargain` as **Hidden**.
- Create the **4 leaderboards** (`lifetime_revenue`, `store_size`, `total_customers_served`, `daily_profit`).
- Enable **Saved Games** in Play Games Services Properties to activate cloud snapshots.

## 4. Populate Local Config (NEVER Commit Private Credentials)
1. Copy `config/gpgs_config.example.json` to `config/gpgs_config.json` (already `.gitignore`d).
2. Set `"enabled": true`, paste your numeric `"game_id"`, and fill in the generated achievement/leaderboard IDs.
3. Update `godot_play_game_services/game_id` in `export_presets.cfg` (or export `GPGS_GAME_ID=<your-id>` when running `./tools/build_android.sh`).
4. Sign production AAB uploads using your private upload keystore via environment variables:
   ```bash
   export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/path/to/upload.keystore
   export GODOT_ANDROID_KEYSTORE_RELEASE_USER=upload
   export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...
   ./tools/build_android.sh all
   ```
