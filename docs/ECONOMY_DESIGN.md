# Shelf Life — Economy & Balancing Design

## Core Economic Loop
1. **Early Corner Store (Stage 1, $380 start)**: Buy wholesale Snacks & Drinks ($1.50–$2.40) and Basic Groceries ($2.20–$5.50), stock shelves, ring up opening customers manually ($3.50–$11.50 retail). Margins ~55% ensure rapid satisfaction and first expansion/hire within 4–5 minutes.
2. **Small Shop & Neighborhood Market (Stages 2–3)**: Unlock Fresh Produce, Dairy, Frozen Foods, Bakery, and Household. Refrigeration raises utility bills while Bakery emits a 4-tile aroma aura triggering +30% impulse picks. Hiring Cashier + Stocker + Cleaner + Inventory Manager unlocks smooth hands-free automation.
3. **Full Supermarket & Large Supermarket (Stages 4–5)**: Deli, Meat & Seafood, Clothing, Pharmacy, Garden Center, and Electronics introduce distinct operational trade-offs: cold-chain spoilage mitigation (Walk-In Cooler `-55%`), Department Manager margin boost (`+20%`), Security theft interception, and seasonal surges.
4. **Hypermarket & Massive Supercenter (Stages 6–7)**: Furniture requires Parking Bays to unlock big-ticket sales ($58–$590). Food Court cafe tables restore shopper patience during long multi-department trips across the expanded store.

## Pricing Elasticity Tiers
| Strategy | Multiplier | Demand Factor | Reputation Offset |
|---|---|---|---|
| Value | 0.85x (-15%) | +28% traffic | +0.35 |
| Standard | 1.00x | 100% baseline | 0.00 |
| Premium | 1.15x (+15%) | -22% traffic | -0.35 |
| High Margin | 1.30x (+30%) | -44% traffic + skip risk | -0.85 |

## Land & Construction Scaling
- **25 contiguous parcels** (`5×5` grid of `10×10` plots) expanding outward from road-adjacent starter parcel `(2,4)`.
- Gentle geometric growth: `round(450 * 1.28^owned_extra / 10) * 10` (frontage plots receive a 10% convenience discount).
- Interior shell expansion: `$35/tile`; Backroom storage: `$25/tile`; Parking bay: `$140/bay`; Loading dock: `$480` (cuts wholesale delivery time & fees up to 35% combined with Delivery Crew).

## Offline Progression Efficiency
- Simulated in **5-minute discrete slices**, capped at **24 hours (`86,400s`)**, with negative clock-delta tamper protection.
- Efficiency scales naturally with actual store capability:
  - Unstaffed till: `45%`
  - Cashier/Self-Checkout staffed: `78%`
  - Store Manager hired: `95%`

## Verified 21-Day Accelerated Simulation Benchmark
Executed via `godot --headless --path . -s res://tools/simulate_economy.gd` (`50,400+` ticks at `10 Hz`, ~25s wall time on cloud VM):

| Milestone / Metric | Verified Result |
|---|---|
| Total simulated time | 21 in-game days (`84` active minutes) |
| Customers served | `2,262` (peak single day: `156`) |
| Abandonment rate | **`0.00%`** (reduced from `56.23%` after fixing cashier/stocker lane ping-pong) |
| Negative cash ticks | **`0`** across all `50,400+` ticks |
| Stage 1 daily operating profit | `+$182` (Day 1) → `+$400–$558` (Days 2–14) |
| Stage 2 daily operating profit | `+$591–$881` (Days 15–21) |
| Lifetime revenue (21 days) | `$20,387.44` (`3/15` departments, `167` interior tiles) |
| Long-term progression | All 15 departments (`$185,550` unlock capex) & Stage 7 (`760+` tiles) span multiple sessions and offline earnings rather than ending in a single hour |

> Also verified: `tests/run_all_tests.gd` Stage 7 Massive Supercenter stress benchmark (`888` tiles, `76` customers, `24` staff) completes in **`5.81 ms` / `10 Hz` simulation tick** (`< 6%` of the `100 ms` budget).

