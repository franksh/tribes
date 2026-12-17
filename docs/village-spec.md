# Village sim: spec

Sim layer of the village mini-game ([village-design.md](village-design.md) is the design). No nodes, rendering or input. Classes are plain `RefCounted`, referenced through `preload` constants.

## Files

| File | What |
|---|---|
| `sim/village/village_data.gd` | Constants and tables: `BUILDINGS`, `UNITS`, `SITE_BUILDING`, economy/combat constants |
| `sim/village/village_map.gd` | Seeded map: `tiles`, `berries`, `trees`, `sites`, `starts` |
| `sim/village/village_game.gd` | State and rules, `Building` and `Unit` inner classes, command API |
| `sim/village/village_ai.gd` | Scripted rival; same command API as the player |
| `tests/test_village.gd` | Headless tests plus a 25-minute autoplay |

Run: `HOME=/tmp/godot-home-tribes godot --headless --path . --debug --script res://tests/test_village.gd < /dev/null` (must end with `no errors or warnings`).

Units: world pixels (`TILE` = 64, map 48x32 tiles), seconds, tokens (float).

## Usage

```gdscript
var game := VillageGame.new(seed, true)   # true = rival AI (player 1) plays itself
game.step(delta)                           # every frame
for e in game.drain_events(): ...          # effects since last call
```

Owner 0 is the human, 1 the rival. Per-owner values are arrays or take `owner`.

## Read API

- `map`: `width`, `height`, `tiles` (PackedByteArray, `Data.Terrain`: GRASS, FOREST, WATER, MOUNTAIN; use `terrain_at_tile(Vector2i)`), `berries` (`{id,pos,amount,max}`), `trees` (positions), `sites` (`{id,type,pos,tile,building}`; `building` = id or -1), `starts[owner]`. Helpers: `tile_center`, `tile_of`, `walkable`, `count_trees`, `berries_near`, `sites_of(type)`.
- `buildings: Dictionary[int, Building]`: `id, owner, type, pos, hp, max_hp, level, constructing, progress (0..1), efficiency, line_eff, workers (at work), assigned, builders, exhausted, garrison (slot -> unit id or -1), garrison_alive(), refill_timer, site_id, parent_id`.
- `units: Dictionary[int, Unit]`: `id, owner, kind, pos, target_pos, hp, max_hp, state (idle|walk|work|build|flee|fight)`, makeup flags `bow, axe, horse, healer, armor_level, bow_level`, `home` (garrison building id, -1 = villager), `slot`, `job` (villager's building id). `kind` is one of villager, bow, axe, mounted_archer, knight, healer.
- `tokens[owner]`, `build_meter(owner)` 0..1, `wood_prod/wood_upkeep/wood_net(owner)`, `food_prod/food_cons/food_net(owner)`, `population(owner)`, `housing(owner)`, `villager_count(owner)`, `in_territory(owner, pos)`, `town_centre(owner)`, `buildings_of(owner, type="")`, `winner` (-1 while running), `time`.
- `drain_events()`: dictionaries with `type`: `shot {from,to,owner,ranged,kind}`, `heal {from,to}`, `unit_died {id,pos,owner,kind}`, `building_done {id,pos,owner,btype}`, `building_destroyed {id,pos,owner,btype}`, `token {owner}`, `game_over {winner}`. Capped at 3000; drain every frame.

## Commands

- `can_place(owner, type, pos) -> String`: `""` = ok, else a reason (`not enough tokens`, `outside territory`, `needs an iron site`, `site already taken`, `needs open ground`, `too close to another building`, `too close to a site`, `needs a Mine at level 2 nearby`, ...). Majors snap to a matching site within `SITE_SNAP` px of `pos`.
- `place(owner, type, pos) -> id | -1`; `can_upgrade(owner, id) -> String`; `upgrade(owner, id) -> bool` (instant); `demolish(owner, id) -> bool` (no refund, not the Town Centre).
- `spawn_building(owner, type, pos, complete)` and `spawn_unit(owner, kind, pos)`: unchecked, for tests and scenarios.

## Rules in short

- **Economy.** Villagers are assigned automatically: builders first (max 3 per site), then econ buildings (capacity 5, fullest first, wood preferred unless food is short). Efficiency = staffing/5 x resource availability (forest tiles / berries in `WORK_RADIUS`) x crowding by other camps on the patch. The Town Centre works wood +1.0 and food +1.0 itself. Berry bushes deplete (huts eat `BERRY_PER_SEC`); farms never do. Exhausted huts release their workers.
- **Tokens.** Net wood (production minus upkeep) fills the meter, net +1 gives a token per `TOKEN_SECONDS` (60). The first token needs only `FIRST_TOKEN_FRACTION` of a meter (about 20s). Major upkeep = level wood, support buildings 1. In deficit, major/support efficiency = production/upkeep, and path strength is scaled by it.
- **Population.** Everyone counts (villagers and fighters). Net food (production minus people/`POP_PER_FOOD`) adds or removes a person per `POP_PERIOD` seconds at +/-1, up to housing (Town Centre 8, house 4).
- **Territory.** Union of circles of completed Town Centre / Outpost / War Camp / Watchtower. Building and upgrading need own territory. Stranded buildings stand but cannot be upgraded.
- **Garrisons.** Slots fill one at a time (first fill every 8s, replacements 20s) by converting a villager. Needs net food > 0 and villagers above `MIN_VILLAGERS` (8; Town Centre 14). Defensive garrisons engage within 256px of their building, aggressive ones chase within 640px. Buildings are attackable only when no armed defender is alive. Ranged hits deal half damage to buildings. Losing the Town Centre ends the game.
- **Paths** (rolled per fighter, recomputed in place whenever buildings change): Mine gives axe share and armour (level + Forge), Stables mounts fighters (+Paddock), both give knights, Shrine adds one healer per garrison (+Temple a second in garrisons of 4, stronger heals), Archery Range adds damage and range to archers.

## Tuned vs placeholder

Tuned by playing the autoplay only, so treat all numbers as placeholders: unit stats, building hp, costs follow the design table. Roughly tuned: first token time, token pace, tree/berry availability near starts. Placeholders: `POP_*`, `MIN_VILLAGERS*`, path shares (0.3 axe per mine level, 0.35 horse per stables level), armour, heal amounts, territory radii.

## Known gaps

- Economy income grows only about 1.5x over 25 min in autoplay; the AI worker/building mix is the limit, not the sim rules. Needs tuning (wood-heavy build, more forest near the start).
- No pathfinding: units slide around water and mountains and fall back to walking straight through when stuck.
- AI is dumb: no scouting, no response to attacks, may stall without tokens.
- Upgrades are instant; refilled fighters pay a villager plus half a population step, not a separate food stock.
