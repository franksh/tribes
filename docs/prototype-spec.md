# Prototype technical spec

Implements the "First prototype" section of [design.md](design.md). Read that first for intent.
This file is the contract between the simulation (`sim/`) and the presentation (`scripts/`).

## Rules

- Godot 4.8, GDScript, static typing where practical. `preload` constants, no `class_name`.
- `sim/` never touches nodes, input or rendering. Everything gameplay-relevant lives there and is tested headless.
- `scripts/` reads sim state and calls sim methods. It never changes sim fields directly.
- Content (buildings, cards, threats, sites) is data in `sim/data.gd`, not code branches.
- `./tools/check.sh` must pass (`HOME=/tmp/godot-home-tribes ./tools/check.sh` inside the Xirp sandbox).
- The old starter files `sim/world.gd`, `sim/villager.gd`, `scripts/world_view.gd` and `tests/test_sim.gd` get replaced; delete them (and their `.uid` files) when their replacement lands.

## Files

```
sim/data.gd         constants: SITE_KINDS, BUILDINGS, CARDS, THREATS, tuning numbers
sim/region_map.gd   terrain grid, sites, capital cell
sim/game.gd         the whole run state and rules
tests/test_game.gd  headless tests (extends SceneTree), run by tools/check.sh
tests/test_autoplay.gd  bot plays full runs with simple strategies, prints outcomes (balance check)
scripts/main.gd     builds the scene tree, owns the Game, fixed-step loop
scripts/map_view.gd terrain, sites, settlements
scripts/swarm_view.gd  villager dots (visual only)
scripts/hud.gd      top bar, build panel, threat timeline
scripts/dialogs.gd  autumn choice, winter report, end screen
```

## Time

- `Game.phase`: `GROWTH`, `AUTUMN`, `WINTER`, `WON`, `LOST` (enum in game.gd).
- `step(dt)` only advances time in `GROWTH` and `WINTER`. `AUTUMN` waits for `choose_offer(i)`.
- GROWTH lasts `Data.GROWTH_SECONDS` (default 75). Resources accrue continuously, population grows.
- At the end of GROWTH: phase becomes AUTUMN, `offers` holds 3 card ids.
- `choose_offer(i)` applies the card, then resolves winter immediately (food check, then threat if one is scheduled this year) and stores the outcome in `winter_report`. Phase becomes WINTER (or LOST).
- WINTER lasts `Data.WINTER_SECONDS` (default 6) so the view can show it, then the next year starts in GROWTH. After winter of the final year (`Data.YEARS`, default 12) with the capital alive: WON.
- `skip_phase()` ends the current GROWTH or WINTER early (a "next" button and tests).

## State (read by views)

```
year: int                 1-based
phase: int
phase_progress: float     0..1 within GROWTH or WINTER
food: float, materials: float, faith: float (unused in prototype, keep 0)
population: float         display as int
housing: int              population cap
map: RegionMap
settlements: Array[Dictionary]  {kind: "capital"|"outpost", site: int (-1 for capital), cell: Vector2i, buildings: Array[String]}
tags: Dictionary          tag -> count, from built buildings and chosen cards
traditions: Dictionary    tradition -> count
chosen_cards: Array[String]
offers: Array[String]     only meaningful in AUTUMN
winter_report: Dictionary {year, food_needed, food_had, starved, threat_id ("" if none), enemy_strength, our_strength, won_fight, losses: Array[String], loot}
starved_total: int        people lost to famine this run
log: Array[String]        human-readable events, newest last
```

## Queries

```
production() -> Dictionary        {food: per second, materials: per second}
food_upkeep() -> float            food the population eats at winter
food_cap() -> float               max stored food, the rest spoils
might() -> float, defence() -> float
threat_for_year(y) -> String      "" if none
upcoming_threats() -> Array       [{year, id}] for the remaining years
can_build(building_id, settlement_idx) -> bool
buildable(settlement_idx) -> Array[String]
can_found_outpost(site_idx) -> bool
outpost_cost() -> float           in materials, rises with each outpost
people_name() -> String           e.g. "the Horse Lords of the Red Steppe", from dominant traditions and terrain
lifestyle() -> String             "nomadic" | "settled" | "foragers"
```

## Actions

```
build(building_id, settlement_idx) -> bool
found_outpost(site_idx) -> bool
choose_offer(i) -> void
skip_phase() -> void
step(dt) -> void
```

## Map

- Grid about 80 x 50 tiles. Terrain from noise: WATER, SAND, GRASS, FOREST, HILLS, STEPPE, MOUNTAIN.
- 8 to 12 **sites**, each `{kind, cell, richness: 1..3, claimed: bool}`. Kinds: `forest` (materials), `river` (food), `hills` (materials, stone), `steppe` (food via herds, mobility), `grove` (faith later, small food now).
- Capital starts on grassland near the centre, with a small free foraging yield.
- Outposts can only be founded on unclaimed sites within `Data.OUTPOST_RANGE` tiles of an existing settlement.

## Economy (first numbers, tune via autoplay)

- Each settlement yields from its site kind times richness, plus building bonuses, times modifiers.
- Population grows toward `housing`, but the growth rate is scaled by food cover: `clamp(food / food_upkeep, 0, 1)`. A tribe whose stores cannot cover next winter grows slowly or not at all.
- `food_upkeep() = pop * UPKEEP_PER_POP * (1 + pop / UPKEEP_CROWDING) * upkeep_mult`. Cost per head rises with size, so growth is never free.
- `food_cap() = FOOD_CAP_BASE + FOOD_CAP_PER_STORAGE * tags["storage"]`. Food above the cap spoils (production and loot are clamped). Storage-tagged buildings and cards (Granary, Grain Stores, Cisterns, Stone Hall, ...) are how a growing tribe keeps enough stock for winter. A tribe bigger than its cap can feed will starve.
- Winter food check: if `food < food_upkeep`, lose `shortfall_fraction * STARVE_FACTOR` of the population; food goes to max(0, food - upkeep). `starved_total` (public) sums famine deaths over the run.
- Military check: `our_strength = might + defence` weighted by the threat's profile (e.g. raiders are countered by defence, wolves by might).
  - Win: threat `loot` (`{food, materials}`) plus the `loot` stat added to each, food clamped to the cap.
  - Lose: `loss_pop` fraction of population dies, `loss_food` fraction of stored food is plundered, plus the threat's `on_loss` (lose an outpost or a building). Only the final threat ending in a loss, or population 0, ends the run.
- Autoplay (`tests/test_autoplay.gd`) is informational: 40 seeds per strategy, reports win rate, avg famine deaths and avg final population. Strategies ending in `-blind` ignore food.

## Content format (sim/data.gd)

Buildings: `{name, tradition, cost: {materials}, where: "capital"|"outpost"|"any", tags: [...], effects: [...], requires_tags: {}, desc}`
Cards: `{name, tradition, tags: [...], effects: [...], desc, rarity: "common"|"rare"|"doctrine"}`
Effects are data, applied through one modifier system:

```
{stat: "food_mult", add: 0.15}
{stat: "might", add: 3}
{stat: "might", per_tag: "mounted", add: 1}        # scales with tag count
{stat: "yield_steppe", add: 1}                     # per site kind
{stat: "housing", add: 5}
{stat: "upkeep_mult", add: -0.1}
{stat: "loot", add: 10}
{stat: "outpost_cost_mult", add: -0.2}
{stat: "unlock", building: "stables"}              # makes a building buildable
```

Game exposes `stat(name) -> float` summing all active effects. Unknown stats are a test failure.

Threats: `{name, desc, strength: float, counters: {might: w, defence: w}, on_loss: "outpost"|"building"|"population"}` and a schedule in Data mapping year -> threat id (wolves early, raiders mid, a final war band at the last year).

Offers: 3 distinct cards, weighted toward traditions the player already has (and site kinds they hold), with at least one card from a tradition they have none of. Doctrines appear rarely and only after year 4.

## Traditions in the prototype

Herders, Raiders, Farmers, Builders (Mystics and Tinkers later). Each needs about 3 buildings and 6 to 8 cards, with tags that cross traditions so hybrids work (for example `mounted` helps both Herders and Raiders, `storage` helps Farmers and Builders, `loot` rewards Raiders but a Builder card can tax it).
