<p align="center">
  <img src="assets/branding/github_banner.png" alt="Shelf Life — Corner Store to Supercenter" width="100%" />
</p>

<h1 align="center">Shelf Life</h1>

<p align="center">
  <strong>An original, offline-first Android idle supermarket management & expansion simulator built with Godot 4.6.</strong><br/>
  Start with a tiny corner store and organically expand one continuous property into a bustling shopping supercenter.
</p>

<p align="center">
  <a href="https://github.com/roryjmahoney/Shelf-Life/releases"><img src="https://img.shields.io/github/v/release/roryjmahoney/Shelf-Life?style=flat-square&color=D95338" alt="Latest Release" /></a>
  <a href="https://github.com/roryjmahoney/Shelf-Life/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/roryjmahoney/Shelf-Life/ci.yml?style=flat-square&label=CI" alt="CI Status" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-3B8C52?style=flat-square" alt="MIT License" /></a>
  <img src="https://img.shields.io/badge/Godot-4.6.3-2E6F9E?style=flat-square" alt="Godot 4.6.3" />
  <img src="https://img.shields.io/badge/Android-API%2024--36-E8A825?style=flat-square" alt="Android API 24-36" />
</p>

---

## Screenshots

<p align="center">
  <img src="docs/screenshots/01_loading_brand.png" width="19%" alt="Loading Screen" />
  <img src="docs/screenshots/02_corner_store_fresh.png" width="19%" alt="Tiny Corner Store" />
  <img src="docs/screenshots/03_neighborhood_market_build.png" width="19%" alt="Neighborhood Market Build Mode" />
  <img src="docs/screenshots/05_supercenter_overview.png" width="19%" alt="Hypermarket & Supercenter" />
  <img src="docs/screenshots/07_offline_receipt.png" width="19%" alt="Welcome Back Offline Receipt" />
</p>

<p align="center">
  <img src="docs/screenshots/06_finance_ledger.png" width="32%" alt="Financial Ledger" />
  <img src="docs/screenshots/08_achievements_drawer.png" width="32%" alt="34 Achievements & Badges" />
</p>

---

## Key Features

- **Single-Property Continuous Growth:** Own one `56×56` isometric plot. Purchase adjacent land parcels, expand your building shell, upgrade interior floors (*Scuffed Pine* through *Market Marble*), add doors, loading docks, and customer parking bays—transforming your original corner store seamlessly without ever switching maps.
- **15 Distinct Store Departments (45 Products):** *Snacks & Drinks*, *Basic Groceries*, *Fresh Produce*, *Dairy*, *Frozen Foods*, *Bakery* (aroma impulse aura!), *Household*, *Deli*, *Meat & Seafood*, *Clothing*, *Pharmacy*, *Garden Center*, *Electronics* (theft risk!), *Furniture* (parking requirement!), and *Food Court* (customer patience recovery!).
- **Visibly Simulated Customers:** Shoppers arrive on foot or park cars in your lot, carry baskets or rolling carts, route around walls through real doorways using `AStar2D` with live aisle congestion penalties, browse shelves, join checkout queues, visit the Food Court to rest, and react to cleanliness, stockouts, and pricing strategy.
- **8 Autonomous Employee Roles:** Hire and upgrade **Cashiers**, **Stockers**, **Cleaners**, **Inventory Managers**, **Security**, **Delivery Crew**, **Department Managers**, and **Store Managers** to smoothly automate your growing empire.
- **Dynamic Economy & Events:** Rotate through *Weekend Rushes*, *Wholesale Flash Sales*, *Harvest Spotlights*, *Morning Bake Rushes*, *Holiday Waves*, and *Regional Shortages*, tracked in a live Financial Ledger with a 7-day Revenue vs. Profit chart.
- **Offline Progression & Atomic Saves:** Step away and return to a simulation-based **Welcome Back Receipt** (5-minute discrete slices, 24h cap, negative clock-tamper protection). Multi-slot schema-v2 JSON saves feature SHA-256 verification and automatic `.bak` corruption recovery.
- **34 Local Achievements (1,000 XP) & Optional Google Play Games Services v2:** Fully playable offline with custom octagonal enamel badges; seamlessly syncs achievements, 4 leaderboards, and cloud snapshots when Play Console IDs are configured.
- **Density-Independent Responsive Android UI:** Dynamic `dp`/`sp` scaling across compact phones, tall smartphones, QHD+ flagships, and tablets (`window/stretch/mode="disabled"`), guaranteed `≥48dp` interactive targets (`60dp` primary nav bar), crisp `192×192` vector icons, Android display cutout/gesture bar insets, an optional **85%–150% UI Scale** setting with adaptive reflow, and world camera zoom decoupled from UI scale.
- **Zero Predatory Monetization:** No forced ads, no energy timers, no artificial waiting walls.

---

## Download & Install on Android

1. Download the latest **`ShelfLife-v1.1.0.apk`** from [GitHub Releases](https://github.com/roryjmahoney/Shelf-Life/releases).
2. Transfer or open the APK on your Android device (Android 7.0 / API 24 or newer).
3. Allow installation from your browser/files app when prompted, install, and play!

> Verify file integrity anytime using `SHA256SUMS.txt` attached to each release.

---

## Building Locally

### Prerequisites
- Linux (or macOS/WSL2) with JDK 17, Android SDK (API 36, Build Tools 36.1.0), Godot **4.6.3-stable** + export templates, and Python 3 (`pycairo`, `pillow`, `numpy`, `ffmpeg`).

### One-Command Setup & Build
```bash
git clone https://github.com/roryjmahoney/Shelf-Life.git
cd Shelf-Life

# Install Godot 4.6.3, export templates, Android SDK 36 & debug keystore
./tools/setup_env.sh

# Import assets & run automated test suite (106 checks across 4 device profiles)
godot --headless --path . --import
xvfb-run -a godot --path . -s res://tests/run_all_tests.gd

# Run accelerated 21-day economy & progression simulation
godot --headless --path . -s res://tools/simulate_economy.gd

# Build signed Android APK & App Bundle (AAB)
./tools/build_android.sh all
```
Outputs are generated in `build/android/`:
- `ShelfLife-v1.1.0-debug.apk`
- `ShelfLife-v1.1.0.apk`
- `ShelfLife-v1.1.0.aab`

### Regenerating Original Art & Audio
- Brand identity & icons: `python3 tools/generate_brand_assets.py`
- Isometric tiles, walls, fixtures, characters & 34 badges: `python3 tools/generate_world_assets.py`
- Music loop, store ambience & SFX: `python3 tools/generate_audio_assets.py`

---

## Documentation
- [Architecture Overview](docs/ARCHITECTURE.md)
- [Economy & Balancing Design](docs/ECONOMY_DESIGN.md)
- [Google Play Games Setup Guide](docs/GOOGLE_PLAY_SETUP.md)
- [Trademark & Pre-Release Naming Notes](docs/TRADEMARK_AND_RELEASE_NOTES.md)
- [Project Roadmap](docs/ROADMAP.md)
- [Contributing Guidelines](CONTRIBUTING.md)
- [Third-Party Notices](THIRD_PARTY_NOTICES.md)

---

## License
Released under the [MIT License](LICENSE). Original procedural art, icons, badges, and synthesized audio in this repository are freely redistributable under the same license.
