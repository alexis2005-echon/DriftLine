# Graphics Features & Underglow Report

## 1. Display Settings: Depth of Field & Draw Distance

Added to `data/settings.json`, `scripts/logic/settings.gd`, `scripts/prefs.gd`, `scripts/ui/settings_screen.gd`, `scripts/camera_rig.gd`, `scripts/maps/view_ranges.gd`, `scripts/race/step_effects.gd`, `scripts/race/road_traffic.gd`, `scripts/race/lane_traffic.gd`, `scripts/car_controller.gd`, and `scripts/race/race_director.gd`.

### Settings & Defaults by Graphics Preset

| Graphics Preset | Draw Distance Default | Camera Far | Scenery / Props | Parked Cars | Traffic Draw Distance | Depth of Field Default | DoF Available? |
|---|---|---|---|---|---|---|---|
| **Low** | `short` | 260 m | 200 m | 200 m | 190 m | `off` | No (greyed out, `"Requires High graphics."`) |
| **Medium** | `normal` | 390 m | 350 m | 350 m | 330 m | `off` | No (greyed out, `"Requires High graphics."`) |
| **High** | `far` | 540 m | 500 m | 500 m | 480 m | `off` | Yes (`off`, `low`, `high`) |

- **Fade behaviour**: `EnvPreset.for_quality()` pulls depth fog end to `<= scenery_m` (with fog start `<= scenery_m * 0.6`), and `traffic_m <= scenery_m < camera_far` with a 20 m visibility range margin so map props and traffic dissolve into fog instead of popping in.
- **Live updates**: Changing Draw Distance or Depth of Field in Settings applies immediately to the camera far plane, `CameraAttributesPractical` DoF, fog range, `ViewRanges`, and active traffic cars.

### Effects Off Below High Graphics

| Effect | Low | Medium | High |
|---|---|---|---|
| Depth of Field (`fx_dof`) | Off (locked) | Off (locked) | Available (`off` / `low` / `high`) |
| Underglow `OmniLight3D` | Off (emissive strip only) | Off (emissive strip only) | On (player car only; AI & traffic never get a light) |
| Underglow night/fog brightness boost | Off (`1.0x`) | On (up to `1.45x`) | On (up to `1.45x`) |
| Existing High-only FX (`fx_volumetric`, `fx_anime`, `fx_motion_blur`, `fx_color_grade`, `fx_exp_fog`) | Off (locked) | Off (locked) | Available |
| Real-time shadows | Off (blob shadow) | Off (blob shadow) | On |

---

## 2. Purchasable Underglow Neon (`data/underglow.json`)

> **Note:** All prices (`price_dd`, `price_gold`) and `unlock_level` values below are **placeholders** to tune during the economy pass (`"placeholder_pricing": true` in `data/underglow.json`).

| ID | Name | Pattern | Primary | Secondary | Intensity | Placeholder DD | Placeholder Gold | Placeholder Unlock Lv |
|---|---|---|---|---|---|---|---|---|
| `turbo_cyan` | Turbo Cyan | `steady` | `#18d4e8` | — | 1.60 | 2,500 | 15 | 1 |
| `neon_magenta` | Neon Magenta | `steady` | `#ee4fa6` | — | 1.60 | 3,000 | 18 | 2 |
| `drift_orange` | Drift Orange | `steady` | `#ff7a1a` | — | 1.65 | 3,500 | 20 | 3 |
| `street_green` | Street Green | `steady` | `#3ae87a` | — | 1.60 | 3,500 | 20 | 4 |
| `gold_pulse` | Gold Pulse | `pulse` | `#ffc60b` | `#fff0a6` | 1.80 | 6,000 | 35 | 6 |
| `penalty_pulse` | Red Alert Pulse | `pulse` | `#e02424` | `#ff7a1a` | 1.85 | 7,500 | 45 | 8 |
| `turbo_chase` | Turbo Chase | `chase` | `#18d4e8` | `#ffffff` | 1.85 | 9,000 | 55 | 10 |
| `cyan_orange_split` | Turbo / Drift Split | `split` | `#18d4e8` | `#ff7a1a` | 1.80 | 11,000 | 65 | 12 |
| `prism_rainbow` | Rainbow Cycle | `rainbow` | `#18d4e8` | `#ee4fa6` | 1.90 | 15,000 | 90 | 15 |

- **Shop**: Added `"Underglow"` tab under Workshop → Looks (`scripts/ui/shop_screen.gd`), with live turntable preview, unlock state, DD/Gold purchase confirmation (`GameDialog.buy`), and insufficient-funds handling (`GameDialog.funds`).
- **Profile & Save**: Owned IDs stored in `Profile.owned_underglows`; per-car equipped ID stored in `Profile.paint[car_id]["underglow"]`, validated in `Profile.from_dict()` and `SaveSystem.clean()` with full save-seal compatibility.
- **Garage**: Added underglow equip rows in both `scripts/ui/car_select.gd` (Car Details) and `scripts/ui/room_garage.gd` (Garage hub room).

## 3. Verification & Unfinished / Follow-Up Notes

- **Tests run**:
  - `tests/test_graphics_settings.gd`: **6/6 passed** (43 asserts).
  - `tests/test_underglow.gd`: **3/3 passed** (107 asserts).
  - `tests/test_save_seal.gd`: **5/6 passed** — all 5 save-seal, backup, tamper, sanitization, and clock-guard tests pass. The 6th test (`test_the_standalone_scripts_do_not_reach_an_autoload`) fails on a pre-existing dependency chain (`profile.gd` → `decal_set.gd` → `unlocks.gd` → autoloads); `scripts/logic/underglow.gd` and `scripts/logic/settings.gd` do not reference any autoloads.
- Underglow prices and unlock levels in `data/underglow.json` are marked as placeholders and should be tuned during the next economy balancing pass.
- No gameplay, physics, handling, lap logic, AI, collisions, or existing item pricing/unlocks were modified.
