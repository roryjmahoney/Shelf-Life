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
