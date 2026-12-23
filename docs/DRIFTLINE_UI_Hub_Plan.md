# DriftLine UI hub plan

Version 1.0, 23 December 2026. Look: `DRIFTLINE_UI_Hub_Mockup.html` (open in a browser, tap the dock) or `DRIFTLINE_UI_Hub_Mockup.png`.

**Goal.** Replace the single main menu with five rooms behind a bottom dock, using bright picture cards like Hot Slide, while staying recognisably DriftLine. Only the menus change. Race HUD, pause, results, prices, odds and rewards stay as they are.

## 1. What we take and what we change

| Hot Slide pattern | DriftLine version |
|---|---|
| Five-tab bottom bar, orange line icons, name only on the open tab | Five-tab dock, always labelled, Race in the centre and wider, open tab is a raised orange lip button, red and white kerb strip on top |
| Same blue background everywhere | One colour per room: teal Garage, violet Shop, red Events, green Driver, live road scene for Race |
| Hexagon map window in the middle of the home screen | Full-width 3D scene with the player's own car mid-drift |
| Two side rails of small icons | None. Counts sit on the dock |
| League card with points | Next tier card: what opens and at which level |
| Slanted ribbons, title bar on top of each card | Straight cards, title inside the art, dark footer with the reward |
| Garage: favourites grid, then roster grid | One active-car card with its five part slots, then a two-column roster |
| Shop: paid pass and timed skin deals | Roulette, parts packages, next car to save for, upgrades, kits. No timers and no real-money offers |
| Weekly ranking tab | Driver tab: level, tiers, Kings and totals now; Boards and Trophies later |

Do not copy: its names, logo, icons, number plates, gem and coin art, card layouts or backgrounds. All art here comes from DriftLine models, Lilita One, Rubik and icons drawn for the game.

## 2. Structure

```
main.gd
  HubScreen (one CanvasLayer)
    room background, top bar, room content, dock
    rooms: shop | garage | race | events | driver
  Existing screens open on top of the flow and return to the room they came from:
    EventSelect  CarSelect  ShopScreen  QuestBoard  SettingsScreen
```

The existing screens keep their logic. The hub is a new front door to them, not a rewrite.

### Rules for every room
1. The app opens on Race. The dock is always visible in the hub and hidden in every other screen.
2. Build a room when it is opened and free the previous one. Remember each room's scroll position for the session.
3. Only the Race room has a continuously updating 3D viewport. It is freed when the player leaves Race.
4. Room change: 0.18 s horizontal slide toward the tapped side. Reduced motion: the existing 0.1 s fade.
5. Android back: detail screen to its room, any other room to Race, Race quits.
6. Top bar: level ring with XP, Drift Dollars, Gold, settings gear. Tapping the ring opens Driver.
7. Badges show only actions the player can take now. Shop = parts packages + kit tokens + roulette tickets that can be used. Events = quests that can start (`Quests.availability` and `vehicle_ok`). Hide at 0, show 9+ above 9.
8. Keep all UI-01 and UI-08 rules: theme tokens only, type scale 12/16/22/32/48/96, 48 dp targets, 4.5:1 contrast, safe area.
9. A card for an unfinished feature is not shown at all. No "coming soon" cards.

### New tokens (`ui_theme.gd`, existing values unchanged)

| Token | Value | White or ink text contrast |
|---|---|---|
| `ROOM_GARAGE` | `#127079` to `#0A3340` | white 5.4 at the lightest point |
| `ROOM_SHOP` | `#5B3FA6` to `#281A52` | white 7.2 |
| `ROOM_EVENTS` | `#B8432B` to `#4A1824` | white 5.0 |
| `ROOM_DRIVER` | `#1C7550` to `#0B322D` | white 5.3 |
| `KERB_LIGHT` | `#F4F1EA` | decoration only |
| `CARD_BLUE` | `#1B3B8C` | white 9.5 |
| `CARD_RUST` | `#E8622C` | ink 4.9 |
| `CARD_AMBER` | `#9A5A0C` | white 5.1 |
| `RADIUS_CARD` | 28 px | |
| `DOCK_H` | 192 px plus the bottom safe inset | |

On a room background use `TEXT`, not `MUTED` or the tinted text colours. Those stay on ink and panel surfaces.

New icons, one style, 48 grid, flat, at most two opacities: `shop_tab`, `garage_tab`, `race_tab`, `events_tab`, `driver_tab`, `engine`, `drivetrain`, `suspension`, `tire`, `package`, `road`, `muscle`, `crown`. Their paths are in the `I` object in the mockup. Add them to `UiTheme.ICON_NAMES`.

## 3. Rooms

### Race
- Hero: `HubStage`, a small 3D scene with a kerbed bend, tyre marks, smoke puffs and the active car in its own paint. Low-poly, one shadow light, camera still. Smoke drifts slowly; it stops with Reduced motion.
- Use only props the Android export includes. `assets/driftline_pack1` and several `driftline_pack2` folders are excluded in `export_presets.cfg`, so use `PropKits` and `MeshBuilder`.
- Daily reward pill from `GameState.daily_msg`. It shows once per claim, then goes away.
- Car name, tier, PR, Turbo state, and Change (opens `CarSelect`).
- Next tier card: next locked tier, its unlock level, and XP progress **toward the next level**. If the tier is more than one level away, the text reads "Tier C opens at level 12. Next: level 8."
- Race: largest button. Opens `EventSelect` on the last map and route, shown as name and route shape. New player default: Suburban, Hilltop Loop.
- At 1080 x 1920 the hero shrinks first. The car name, tier card and Race button never scroll and never shrink.

### Garage
- Active car card: art, name, PR, five part slots with tier names, red "Turbo slot empty" when it applies. Opens `CarSelect` for that car.
- Fit parts opens `ShopScreen` on Upgrades. Kits and paint opens it on Customize.
- Filters: All, Owned, four categories, Tier. The row scrolls sideways. Category icons need a tooltip and a name in the header when active.
- Roster: two columns. Each card has a car thumbnail, tier badge, name, and one state: owned with PR, price, or lock with level. Order: owned, can buy, locked; then by tier.
- 69 cards: create them in batches of 8 per frame so the room opens without a hitch.

### Shop
- Roulette card: tickets or spin cost, pity bar (`pity_spin` minus `pity`). Opens the Roulette tab, where the odds stay published.
- Parts package: count and Open. Hidden at 0 and replaced by a wide next-car card.
- Next car: cheapest car the player does not own and has the level for, with progress in Drift Dollars. When affordable the footer reads "Ready to buy".
- Upgrades: five slots with the next shop tier's price, or its level lock, from the existing `Parts` helpers. Opens Upgrades.
- Body kits and livery: opens Customize. Kit token count shows here.

### Events
- Police Pursuit: opens `EventSelect` with a pursuit route selected. Reward from the same payout code `EventSelect` uses.
- Tier Kings: the lowest unbeaten King. Opens `QuestBoard` filtered to Tier Kings.
- Side jobs: the first three quests that are not Kings, available first, with Go or the level lock. Header opens the full board.
- Test drive and Tutorial as two smaller buttons.

### Driver
- Level ring, XP left, next level's rewards from `data/economy.json`.
- Tier ladder with unlock levels. Kings beaten out of 6.
- Totals already in the save: cars owned, routes won (`first_wins`), quests cleared, parts fitted on the active car.
- Settings.

## 4. Changes to existing code

Found by reading the project on 23 December 2026. If the code has moved on, trust the code.

| File | Change |
|---|---|
| `scripts/main.gd` | `_show_menu()` becomes `_show_hub(tab)`. Keep a `_return_tab`. Update back handling and `_after_drive()` |
| `scripts/ui/event_select.gd` | Optional start map, route and tier, set before `add_child` |
| `scripts/ui/shop_screen.gd` | Optional start tab. The segmented control currently always starts at index 0 |
| `scripts/ui/car_select.gd` | Optional start car |
| `scripts/ui/quest_board.gd` | Optional start filter |
| `scripts/logic/profile.gd` | New field `last_event` (map, route, tier), default empty. Do not put it in settings: `Settings.sanitize` drops unknown keys |
| `scripts/logic/ftue.gd` | `menu_target` returns a room and a button: tutorial = events, upgrade = shop, earn = race, buy_car = garage. The dock tab pulses until opened, then the button |
| `data/feedback.json` | Add a `hub` entry to `screen_anim` |
| `tests/test_ui_audit.gd`, `tests/test_onboarding.gd`, `tests/smoke/screen_smoke.gd` | Replace `ModeMenu` with the five rooms |
| `scripts/ui/mode_menu.gd` | Delete in package 4, once nothing refers to it |

New files: `scripts/ui/hub_screen.gd`, `hub_dock.gd`, `hub_background.gd`, `hub_stage.gd`, `art_card.gd`, `room_race.gd`, `room_garage.gd`, `room_shop.gd`, `room_events.gd`, `room_driver.gd`, and `scripts/logic/hub_info.gd` for the pure rules (badges, next tier, next car, sort order).

### Car thumbnails
`tools/bake_car_thumbs.tscn` renders each roster car once to `assets/ui/cars/<id>.webp`, 480 x 300, transparent, yaw 0.65 rad, camera about 16 degrees above, default paint. It needs a real renderer, so it cannot run with `--headless`. Until a thumbnail exists the card falls back to `UiTheme.car_top()`. The active car card renders the real model once in a viewport, so it shows the player's paint.

## 5. Work packages

One Claude Code session each. The game stays playable after every package.

| # | Build | Spec | Done when |
|---|---|---|---|
| 1 | Tokens, icons, dock, top bar, `HubScreen`, Race room, `HubStage`, `last_event`, back handling. Dock tabs without a room yet open today's screen | UI-13 | App opens on Race; every current screen is reachable; back works as in section 2 |
| 2 | Thumbnail tool, `ArtCard`, Garage room, start car | UI-14 | 69 cars listed; filters and all three card states work |
| 3 | Shop and Events rooms, start tab, filter and route | UI-15 | Every card opens the right place; badges match `HubInfo` |
| 4 | Driver room, new-player guide, remove `ModeMenu`, update tests and specs | UI-16 | No reference to `ModeMenu`; UI audit passes for all five rooms |

UI-09 to UI-12 are already reserved by the modes plan, so numbering starts at UI-13.

### Acceptance
- GIVEN any room WHEN another dock tab is tapped THEN that room shows and its tab is raised.
- GIVEN a detail screen opened from Shop WHEN back is pressed THEN the Shop room shows.
- GIVEN Garage is open THEN no 3D viewport is updating.
- GIVEN two packages and one ticket THEN the Shop badge shows 3.
- GIVEN 1080 x 1920 and 1080 x 2400 THEN Race is fully visible above the dock with no scrolling.
- GIVEN `test_ui_audit.gd` THEN it passes on all five rooms at the largest text size.
- GIVEN the reference phone THEN each room holds 60 fps and opens in under 300 ms.

### Prompt to paste
Change the package number and nothing else.

```
Read docs/DRIFTLINE_UI_Hub_Plan.md. Look at docs/DRIFTLINE_UI_Hub_Mockup.png for the
look; open docs/DRIFTLINE_UI_Hub_Mockup.html only when you need a size, colour or icon path,
and search in it, do not read it whole (it holds embedded images).

Implement work package 1 and nothing beyond it. Write its spec file in specs/UI first, then
the code, then one small GUT test file for the pure rules. Use UiTheme tokens and
UiWidgets; do not change prices, odds, rewards or race code. If the code disagrees with
the plan, trust the code, take the smallest change that keeps the rule, and note it in the spec.

Verify with the headless GUT run and one headless bot=1 race. Do not use Playwright or
browser automation, and do not run review agents.

Finish with: files changed, test result, anything that did not match the plan, what I
should check on my phone, and the next package number. If the session budget runs low, stop
at a passing state and list what is left.
```

## 6. Fit with the modes and progression plan

The hub replaces the main-menu layout in that plan (UI-09 rules 1 to 3, the tile grid). Its rules and screens stay. Build the hub first, so those features get a home instead of extra menu tiles.

| Feature | Where it goes |
|---|---|
| Campaign | Race room: Story becomes the main button and names the next event; Quick race sits under it |
| Time trial | Events room, first card |
| WLAN race | Events room, second card |
| Boards | Driver room, second tab |
| Trophies and Driver Rank | Driver room, third tab; tapping the level ring still opens Driver |

When licences ship (GDM-15), the next tier card names the King to beat as well as the level.

## 7. Open choices

Defaults are set, so work can start.

1. **Upgrade prices on the Shop room.** Default: shown. Remove them if the card feels crowded on the phone.
2. **Gold price on the next-car card.** Default: Drift Dollars only, because the Gold route skips the level gate and needs more explanation than a card has room for.
3. **Hero scene per map.** Default: one scene. Extra idea for later: match it to the last map raced.
