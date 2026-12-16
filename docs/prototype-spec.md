# Prototype v2 technical spec

Implements [design.md](design.md) v2. Read it first for intent. This file is the contract between the simulation (`sim/`) and the presentation (`scripts/`).

## Rules

- Godot 4.8, GDScript, static typing where practical. `preload` constants, no `class_name`.
- `sim/` never touches nodes, input or rendering. All rules live there and are tested headless.
- `scripts/` reads sim state and calls sim actions. It never writes sim fields.
- Content (sites, buildings, cards, winters) is data in `sim/data.gd`.
- `./tools/check.sh` must pass (`HOME=/tmp/godot-home-tribes ./tools/check.sh` in the Xirp sandbox).
- No real-time simulation. The only time-based code is presentation (swarm animation, tweens).

## Files

```
sim/data.gd            PILLARS, SITE_KINDS, BUILDINGS, CARDS, WINTERS, schedule, tuning
sim/region_map.gd      terrain grid, ring sites, path graph
sim/game.gd            run state and rules
tests/test_game.gd     one test per behaviour
tests/test_autoplay.gd bot strategies over many seeds, informational
scripts/main.gd        scene setup, camera (sim step currently a placeholder that only creates a Game)
scripts/map_view.gd    terrain, rings, paths, sites, settlements, founding selection
scripts/swarm_view.gd  villager dots (visual only, reuse v1)
scripts/hud.gd         season bar, pillars, population, build panel, log
scripts/dialogs.gd     autumn cards, winter report, growth report, founding prompt, end screen
```

## Pillars

`Data.PILLARS = ["might", "plenty", "craft", "faith"]`. `Game.pillar(p) -> float` is the current rating, computed (not stored) from: capital base (1 each), held sites, buildings at their level, cards. Ratings never go down in normal play.

## Phases and flow

```
enum Phase { FOUNDING, SPRING, AUTUMN, WINTER, WON, LOST }
```

- Start of run: year 1, phase FOUNDING (the first outpost).
- FOUNDING: `foundable_sites()` lists claimable sites; `found(site_idx)` claims it, then phase SPRING. Foundings happen at year 1 and in the spring after each major winter (years 4, 7, 10), before the spring actions.
- SPRING: on entry, the growth step runs once and is stored in `growth_report`. `actions_left` starts at `Data.ACTIONS_PER_SPRING` (3). `build(building_id, settlement_idx)` and `upgrade(settlement_idx, slot_idx)` each cost 1 action. `end_spring()` moves to AUTUMN early; reaching 0 actions does NOT auto-advance (the player confirms with end_spring, so they can look first).
- AUTUMN: `offers` holds 3 card ids with `offer_reasons` (parallel array of strings). `choose_offer(i)` applies it and resolves winter into `winter_report`, phase WINTER. After a major winter, if won, the next AUTUMN-like bonus pick is offered: `bonus_offers` (3 rare+ cards) and `choose_bonus(i)`; while `bonus_offers` is non-empty, `continue_year()` is refused.
- WINTER: `continue_year()` advances to the next year: FOUNDING if a founding is due, else SPRING. After year 12's winter: WON if passed, LOST if failed. Population reaching 0 at any winter: LOST (reported by `continue_year`, so the winter report is shown first).

## State (read by views)

```
year: int (1..12)
phase: int
actions_left: int
population: int
settlements: Array[Dictionary]   {kind: "capital"|"outpost", site: int (-1 capital), cell: Vector2i, slots: Array[Dictionary]}  slot = {building: String, level: int}
cards: Array[String]             chosen cards
offers, offer_reasons: Array[String]
bonus_offers: Array[String]
growth_report: Dictionary        {total: int, parts: [{pillar, amount, text}]}
winter_report: Dictionary        {year, winter_id, name, score, needed, weights: {pillar: w}, contributions: {pillar: weighted value}, passed, pop_lost}
log: Array[String]
bad_stats: Array[String]         unknown stat names asked of stat(); must stay empty
bonus_offer_reasons: Array[String]
schedule: Dictionary             year -> winter id for this run (majors are shuffled per run, see Winters)
last_error: String               why the last refused action failed
map: RegionMap
```

All actions (`found`, `build`, `upgrade`, `end_spring`, `choose_offer`, `choose_bonus`, `continue_year`) return `bool` (false = refused, `last_error` says why). `Game.RegionMap` and `Game.Data` are reachable as script constants.

## Queries

```
pillar(p) -> float
pillar_breakdown(p) -> Array[{source: String, amount: float}]   for tooltips
dominant_pillars() -> Array[String]   top two
winter_for_year(y) -> String          winter id
winter_score(winter_id) -> float      your weighted score against it right now (for previews)
timeline() -> Array[{year, winter_id, major: bool, founding_after: bool}]
next_founding_year() -> int           0 if none left
capital_slots() -> int                Data.CAPITAL_SLOTS (6)
buildable(settlement_idx) -> Array[String]   respects site kind, slots, unlocks
can_upgrade(settlement_idx, slot_idx) -> bool
keyword_count(keyword) -> int         e.g. how many Stone buildings you own
keyword_members(keyword) -> Array[String]   names of owned buildings with that keyword
card_text(card_id) -> String          plain text with keywords wrapped as [kw]Stone[/kw] for the view to highlight
foundable_sites() -> Array[int]       site indices linked to the capital or a claimed site and unclaimed (graph query, ignores phase; found() enforces the phase)
slot_capacity(settlement_idx) -> int  6 for the capital, 1 for an outpost (slots only holds built buildings)
settlement_name(settlement_idx) -> String
keyword_levels(keyword) -> int        sum of levels of owned buildings with the keyword
site_count(kind) / wonder_count() -> int
winter_weights(winter_id) -> Dictionary   pillar -> weight including card modifiers
winter_needed(year) -> float
offer_reason(card_id) -> String
requirements_met(req: Dictionary) -> bool
people_name() -> String               from the two dominant pillars and held wonders/sites
```

## Map

- Grid about 80 x 50, noise terrain (reuse v1 region_map ideas). Capital near the centre.
- Rings by distance from the capital: ring 1 at ~8-12 tiles (4 sites), ring 2 at ~16-22 (6 sites), ring 3 at ~26+ (3 wonders).
- `sites: Array[{kind, ring, cell, neighbors: Array[int], claimed: bool}]`. Graph: capital (index -1, use `capital_links: Array[int]`) links to every ring-1 site; each ring-2 site links to 1-2 nearby ring-1 sites; each wonder links to 1-2 nearby ring-2 sites. Foundable = unclaimed and linked to the capital or a claimed site.
- Site kinds (`Data.SITE_KINDS`): ring 1 forest (craft), river (plenty), meadow (plenty+might small); ring 2 iron hills (craft), steppe (might), marsh (faith+plenty), ring 3 wonders: sacred grove (faith), gold seam (craft), giants' ruins (might+craft), mother river (plenty). Each kind: `{name, ring, pillars: {p: amount}, outpost_buildings: [...], desc}`. Wonders are each at most once per map.

## Buildings

`{name, keyword, where: Array of "capital" and/or site kind ids, levels: [{pillars: {...}}, ...3], requires: card id or "", desc}`. Keywords: Stone, Fields, Herds, Shrines, Warbands, Workshops. Capital buildings are the identity buildings; outpost buildings fit the site (quarry on iron hills, ford on river, horse yards on steppe, etc.). One of each building per settlement. Upgrades cost 1 action, max level 3.

## Cards

`{name, rarity: "common"|"rare"|"epic", keyword or pillar affinity, effects: [...], requires: {...}, text}`. Effects through one modifier system; `Game.stat(name)` sums them; unknown stats fail tests:

```
{stat: "might", add: 2}                              flat pillar
{stat: "craft", per_keyword: "Stone", add: 1}        scales with owned buildings of a keyword (levels count)
{stat: "craft", per_site: "iron_hills", add: 2}      scales with held sites of a kind
{stat: "site_mult_iron_hills", add: 1.0}             site pillar output multiplier
{stat: "weight_plenty_in_hungry", add: 1.0}          test weight changes
{stat: "growth_faith", add: 0.5}                     growth from a pillar
{stat: "weight_plenty", add: 0.5}                    test weight change in every winter
{stat: "mult_craft", add: 0.25}                      multiplies the whole pillar (valid, unused so far)
{stat: "craft", per_outposts: 1, add: 1.5}           scales with outposts held (also per_wonders)
{stat: "unlock", building: "bronze_foundry"}         building.requires must name the card
```

Text is written by hand per card, in plain language with keywords marked: "Each [kw]Stone[/kw] building gives +1 Craft." Requires for hybrid epics: `{"might": 8, "craft": 8}` (pillar thresholds), or `{"keyword": "Stone", "count": 2}`, or `{"site": "iron_hills"}`.

Offers: 3 distinct cards. Weighted toward the player's dominant pillars, owned keywords and held site kinds; eligible epics (requirements met) get a strong weight; always at least one card outside the top pillar. Each offer has a reason string: "Craft is your strongest pillar", "you own 2 Stone buildings", "you hold Iron Hills", "you hold Might and Craft", or "a new path" for the off-pillar card.

Content target: ~16 capital/outpost buildings across the six keywords, ~36 cards (about 22 common, 10 rare, 4-6 epic hybrids, including a myth one tied to Giants' Ruins).

## Growth

Spring growth = `round(sum over pillars of pillar(p) * Data.GROWTH_PER_POINT * (1 + growth_p))`; whole people are split over pillars by largest remainder so `parts` amounts (ints, zero parts omitted) add up to `total`, each listed with flavour text (Might: "x defeated clansfolk join you", Plenty: "x children are born", Craft: "x traders settle", Faith: "x pilgrims arrive"). Keep growth modest so population is a buffer, not a snowball.

## Winters

`Data.WINTERS`: `{name, desc, strength: float, weights: {pillar: 2|1|0.5}, major: bool}`. `Data.SCHEDULE`: year -> winter id. Minor winters scale with the year (`strength * (1 + MINOR_SCALE * (year - 1))`). **Deviation:** the four major winters (wolves: Might, famine: Plenty, tyrant: Craft, long night: Faith) are shuffled over years 3, 6, 9, 12 per run (seeded, so the whole timeline is known from year 1) so no pillar is always favoured at the final. Their strength belongs to the year slot (`Data.MAJOR_STRENGTH`), not the winter. Use `Game.winter_for_year`, not `Data.SCHEDULE`, for a run's real schedule. Majors have a favoured pillar (×2) and an opposed one (×0.5). Score = sum of pillar(p) × weight(p) (+ weight stats). Fail: `pop_lost = ceil((needed - score) * Data.LOSS_PER_POINT)`.

Balance targets (autoplay, 40+ seeds): do-nothing loses; random play ~20-40% wins; focused on one pillar ~40-60% (vulnerable to its opposed winter); focused on two pillars ~55-75%; evenly spread ~40-60%. Population should usually end between 30% and 150% of its starting value for winning runs.
