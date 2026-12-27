# Riverborn — Balancing Formulas & Tuning Guide

All live formulas live in [`scripts/autoload/economy.gd`](../scripts/autoload/economy.gd) and are mirrored in [`tools/verify_project.py`](../tools/verify_project.py).

## 1. Upgrade Costs (Flow)

Let `W = widen_level`, `D = deepen_level`, `L = lengthen_level` (all start at `1`):

| Upgrade | Formula | Lv 1 | Lv 2 | Lv 5 | Lv 10 | Lv 15 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: |
| **Widen** | `round(12 × 1.55^(W - 1))` | 12 | 19 | 69 | 621 | 5,544 |
| **Deepen** | `round(15 × 1.62^(D - 1))` | 15 | 24 | 103 | 1,148 | 12,862 |
| **Lengthen** | `round(25 × 1.72^(L - 1))` | 25 | 43 | 219 | 3,309 | 49,584 |

## 2. Physical River Scaling

- **Width (px)**: `26 + 9 × (W - 1)^0.82`
- **Depth (m)**: `1.0 + 0.45 × (D - 1)`
- **Length (km)**: `1.0 + 0.85 × (L - 1)`
- **Sea Reach Threshold (Prototype)**: `SEA_LENGTH_LEVEL = 15`
- **Village Unlock Levels**: `[1, 2, 4, 6, 8, 10, 12]` (up to 7 settlements in Highland Valley)

## 3. River Shape → Mills vs. Farms

Each control point bends the river via Catmull-Rom spline sampling. At every village position `t`, local curvature `κ ∈ [0, 1]` is calculated from the turning angle of neighboring tangents (normalized by `0.55 rad`):

| Segment Shape | Curvature `κ` | Settlement | Flow Factor | Silt Factor | Speed Factor |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Fast Straight** | `κ < 0.24` | **Watermill** | `1.00 – 1.55` | `0.75` | `1.35 – 1.60` |
| **Gentle Bend** | `0.24 ≤ κ ≤ 0.42` | **Hamlet** | `1.10` | `1.15` | `1.00` |
| **Slow Curve** | `κ > 0.42` | **Terraced Farm** | `0.85` | `1.00 – 1.80` | `0.58 – 0.72` |

Players actively shape the river with one finger to pivot between **Flow growth** (straight mills) and **Silt harvest** (curved farms).

## 4. Flow Rate & Silt Rate

### Cycle & Permanent Multipliers
- `prestige_mult = 1.0 + 0.60 × C` (`C` = Rain Cycles completed)
- `riverbed_mult = 1.0 + 0.15 × R` (`R` = old riverbeds etched on map)
- `cycle_mult = prestige_mult × riverbed_mult`

### Flow / sec
- `F_base = 1.4 × (1 + 0.48 × (W - 1)) × (1 + 0.58 × (D - 1)) × (1 + 0.34 × (L - 1))`
- `shape_flow_mult = clamp(avg(village.flow_factor), 0.85, 1.55)`
- `fert_flow_mult = 1.0 + 0.04 × sum(village.fertile_stacks)`
- `mood_mult = 0.65` when **Calm Water** is toggled on, else `1.0`
- `ad_mult = 2.0` during optional rewarded **Rain Blessing**, else `1.0`

`flow_per_sec = F_base × shape_flow_mult × fert_flow_mult × cycle_mult × ad_mult × mood_mult`

### Silt / sec
For each unlocked village `v`:
`v_silt = 0.35 × (1 + 0.25 × (L - 1)) × (1 + 0.14 × (D - 1)) × v.silt_factor × (1 + 0.15 × v.fertile_stacks) × (0.35 + 0.65 × v.health)`

`silt_per_sec = sum(v_silt) × cycle_mult`

### Silt Sink (Mend / Terrace)
- If any village is damaged: `cost = round(5 + 4 × damaged_count)` → instantly restores all villages to `health = 1.0`.
- Otherwise: `cost = round(10 × 1.48^(total_fertile))` → adds `+1` **Fertile Soil** stack to the least-fertile village (cap `5` per village).

## 5. Flood Risk vs. Safety

Let `w = W - 1`, `d = D - 1`:

- `safe_capacity = 4.2 × (1 + 0.65 × w + 0.06 × w²) × (1 + 0.70 × d + 0.06 × d²)`
- `pressure_flow = F_base × shape_flow_mult × mood_mult`
- `flood_ratio = pressure_flow / safe_capacity`

Balanced play (`W` and `D` keeping pace with `L`) stays calm (`flood_ratio ≈ 0.55–0.65`), while rushing **Lengthen** or straightening the whole river into fast Mills pushes `flood_ratio > 0.90–1.05` and triggers floods.

**Flood Meter** (`0.0 → 1.0`):
- When `flood_ratio > 0.85`: fills at `+0.045 × (flood_ratio - 0.80) / sec`.
- When `flood_ratio ≤ 0.85`: drains at `-0.06 × (0.95 - flood_ratio) / sec`.

**On Flood (`meter ≥ 1.0`)**:
- Meter resets to `0.15`.
- Unlocked villages drop in health: `health = max(0.35, health - 0.45)`, recovering at `+1.8% / sec`.
- Up to 2 random villages gain `+1` **Fertile Soil** stack (cap `5`).
- Player immediately receives bonus Silt: `max(4.0, silt_per_sec × 18.0)`.

## 6. Offline Progression (8-Hour Cap)

- `elapsed = clamp(now_unix - last_save_unix, 0, 28800)` (8h cap)
- Stories trigger when `elapsed ≥ 60s`.
- `OFFLINE_EFFICIENCY = 0.85`
- Remaining rewarded-ad boost time overlaps fairly: only `min(elapsed, ad_boost_remaining)` gets `2.0×`.
- If `flood_ratio > 0.90`, estimated offline floods = `clamp(floor(elapsed / (0.85 / fill_rate)), 0, 4)`, adding fertile stacks and bonus Silt.

## 7. Prestige ("Become Rain")

- Unlocked when `lengthen_level >= 15`.
- Saves current control points into `old_riverbeds`.
- Increments `prestige_count += 1`.
- Resets `W=1, D=1, L=1`, `flood_meter=0`, starting Flow = `50 × prestige_count`, starting Silt = `10 × prestige_count`.
