# Shelf Life — Architecture Overview

## Core Principle
**Single-Property Continuous Simulation.** Every game state lives on one unified `56x56` isometric property grid where a `6x6` corner store with a `3x3` backroom organically expands outward into a massive supercenter without ever switching maps or replacing the building shell.

## Engine & Rendering Choices
- **Engine:** Godot 4.6.3-stable (GDScript, strict static typing)
- **Renderer:** `gl_compatibility` (fast startup, wide midrange Android GPU support, deterministic OpenGL rendering for headless CI visual inspection)
- **Viewport:** Portrait-first `1080x1920`, `canvas_items` stretch mode, `expand` aspect, `SafeAreaContainer` insets for Android cutouts and gesture bars
- **Simulation Tick:** Decoupled fixed `10 Hz` logic step inside `src/simulation/` separated cleanly from frame-interpolated rendering in `src/world/`

## Directory Layout
```
Shelf-Life/
├── addons/GodotPlayGameServices/   # Official GPGS v2 Godot 4 plugin (v3.4.0, MIT)
├── assets/
│   ├── audio/                      # Synthesized music loops, ambience & SFX (.ogg/.wav)
│   ├── branding/                   # Logo wordmark, adaptive icons, splash, GH banner
│   ├── fonts/                      # Fredoka & Plus Jakarta Sans (SIL OFL)
│   ├── icons/                      # Custom UI icons & 34 achievement badges
│   └── world/                      # Isometric terrain, floors, walls, fixtures, agents
├── config/                         # GPGS config template (real config gitignored)
├── data/                           # Data-driven JSON catalogs (15 depts, 45 products, etc.)
├── docs/                           # Architecture, roadmap, GPGS setup, trademark notes, screenshots
├── scenes/                         # LoadingScene.tscn & MainGameScene.tscn
├── src/
│   ├── autoload/                   # DataRegistry, GameManager, SaveManager, AudioManager, PlayGamesService
│   ├── simulation/                 # Pure decoupled GDScript sim systems (10 Hz)
│   ├── world/                      # Isometric 2.5D renderer, pooled agents, TouchCamera2D
│   └── ui/                         # ThemeBuilder, HUD, drawers, modals, tutorial, debug overlay
├── tests/                          # Headless automated test suite & economy stress simulator
└── tools/                          # Setup, build, asset generators, screenshot capture
```

## Simulation Modules (`src/simulation/`)
- `StoreState.gd`: Single source of truth holding cash, grid, owned parcels, fixtures, inventory, staff, customers, finances, events, and progression stats.
- `GridSystem.gd`: Land parcel purchases, building shell expansion, wall/door placement, auto-cutaway detection, backroom zone, loading docks, parking bays, and connectivity validation (prevents blocking all entrances).
- `NavigationSystem.gd`: `AStarGrid2D` pathfinding with staff-only backroom routing and live per-tile congestion penalty tracking.
- `InventorySystem.gd`: Fixture-level stock, backroom crate storage caps, wholesale delivery queues, freshness/spoilage decay, and cold-storage mitigation.
- `DepartmentSystem.gd`: Evaluates active status and unique mechanics for all 15 departments (Bakery aroma impulse aura, Deli service boost, Electronics/Clothing shrinkage, Furniture parking requirement, Food Court patience restoration) plus the 7 continuous evolution stages.
- `CustomerSystem.gd`: Pooled shopper agents with parking/sidewalk spawning, baskets vs. rolling carts, shopping lists, browsing, queue waiting/abandonment, shoplifting behavior, and satisfaction scoring.
- `EmployeeSystem.gd`: Physical job dispatcher for all 8 roles (Cashier, Stocker, Cleaner, Inventory Manager, Security, Department Manager, Delivery Personnel, Store Manager).
- `EconomySystem.gd`: Pricing elasticity tiers, rolling 7-day ledger, utilities, wages, CapEx, 5-star reputation calculation, and profit tracking.
- `DynamicEventSystem.gd`: Weekend rushes, holiday demand, supplier discounts, shortages, featured trends, and seasonal merchandise.
- `OfflineCalculator.gd`: Tamper-safe 5-minute discrete simulation slices (capped at 24h) modeling real stock, staffing, and automation.
- `AchievementSystem.gd`: Local tracking for 34 achievements (standard, incremental, hidden) + 4 leaderboard metrics + GPGS sync queue.
- `TutorialSystem.gd`: Context-driven, non-intrusive onboarding pointers.

## Save Reliability & Security
- Schema v2 JSON with SHA-256 checksum, atomic `.tmp` -> `.json` swap, and `.bak` fallback on corruption across 3 save slots.
- Explicit `migrate_v1_to_v2()` migration path covered by automated unit tests.
- Autosave every 30s and immediately on Android pause/focus-out/close notifications.

## Google Play Games Services v2
- Optional runtime bridge via `PlayGamesService.gd` wrapping `addons/GodotPlayGameServices` v3.4.0.
- Gracefully degrades to full offline local achievements, local best scores, and local saves when unconfigured (`000000000000`), offline, or running on desktop.
