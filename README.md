# Riverborn (Godot 4 Portrait Idle Prototype)

**Riverborn** is a calm, one-handed 2D idle game where you are a young river carving through a hand-painted valley. Bend your path with one finger, balance Flow against flood crests, nurture riverside villages for Silt, and eventually reach the sea to become rain.

## Prototype Features Implemented

- **One Active Land:** *Highland Valley* (Mountain), with `LandDefs` structured for future unlocks (*Cedar Woods*, *Golden Plains*, *Whispering Delta*).
- **Three Primary Upgrades (Flow):** **Widen**, **Deepen**, and **Lengthen** in large thumb-friendly buttons at the bottom of the screen.
- **Interactive River Bending:** Drag control points along the river spine with one finger:
  - Straight, fast water spawns **Watermills** (+Flow).
  - Slow, curved bends nurture **Terraced Farms** (+Silt).
  - Gentle curves support **Hamlets** (balanced).
- **Floods & Fertile Soil:** Excess Flow relative to channel capacity (`Width × Depth`) fills the Flood gauge. Crests temporarily damage villages (reducing Silt rate while they rebuild) but leave **fertile soil patches** that boost yields. Use **Calm Water** or spend Silt on **Mend / Terrace** to balance growth against safety.
- **Prestige ("Become Rain"):** Once `Lengthen` reaches Lv. 15, reach the sea to preserve your river path as a shimmering **old riverbed** etched onto the map (+15% each) and begin a new Rain Cycle (+60% per cycle).
- **Offline Idle Earnings + Story (8-hour cap):** Progress continues offline using Unix timestamps. On return (≥ 60s away, or via **••• → Test Offline Story (+2h Away)**), a warm chronicle card summarizes what happened on the banks.
- **Auto-Save:** Atomic JSON saves with backup recovery to `user://riverborn_save.json` every 10s, on upgrades/bending, and on pause/close.
- **Soft Hand-Painted Placeholder Art & Procedural Water Audio:** Zero external binary assets required (`CanvasItem._draw()` art + `AudioStreamGenerator` gentle brook sound & droplet chimes).
- **Optional Rewarded Ad Stub:** `AdService` provides an opt-in **2x Rain (Ad)** button (`+30m` double Flow) with zero forced ads.

## Folder Structure

```text
riverborn/
├── project.godot
├── export_presets.cfg
├── icon.svg
├── README.md
├── docs/
│   ├── BALANCING.md
│   └── ANDROID_EXPORT.md
├── scenes/
│   ├── main.tscn
│   └── ui/
│       └── offline_story_modal.tscn
├── scripts/
│   ├── autoload/
│   │   ├── economy.gd          # Pure balancing formulas
│   │   ├── game_state.gd       # Core simulation, upgrades, floods, prestige, offline calc
│   │   ├── save_manager.gd     # Atomic JSON save/load with backup
│   │   ├── ad_service.gd       # Optional rewarded-ad interface & offline stub
│   │   └── audio_manager.gd    # Procedural calm water ambience & chimes
│   ├── data/
│   │   └── land_defs.gd        # Highland Valley + roadmap stubs (Forest, Plains, Delta)
│   ├── world/
│   │   ├── river_geometry.gd   # Catmull-Rom spline, arc sampling, curvature math
│   │   └── river_world.gd      # Hand-painted canvas, drag-to-bend, villages, floods, old beds
│   ├── ui/
│   │   ├── icon_badge.gd       # Simple procedural vector icons
│   │   ├── main_controller.gd  # One-handed portrait HUD, thumb dock, menu drawer
│   │   └── offline_story_modal.gd # Offline return story card
│   └── utils/
│       ├── number_format.gd    # Compact idle numbers & durations
│       └── story_generator.gd  # Poetic offline chronicle builder
└── tools/
    └── verify_project.py       # Static integrity check + economy curve simulator
```

## Documentation

- Balancing formulas & flood math: [`docs/BALANCING.md`](docs/BALANCING.md)
- Android APK export instructions: [`docs/ANDROID_EXPORT.md`](docs/ANDROID_EXPORT.md)
