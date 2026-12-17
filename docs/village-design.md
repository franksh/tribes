# Tribes: village mini-game design

Separate from the Cradle civilisation game in [design.md](design.md). This one returns to the spirit of the 2019 JS game: little humans walking around, collecting berries, fighting. Real time, small scale: **one village against one rival** in a valley. Cradle's "never command individuals" is kept; here, watching your people is part of the fun.

Tags: **Decided** (Frank's brief), **Proposal** (my suggestion, tune by playing).

## Pitch (decided)

You are a god guiding a tribe. You place buildings; your people walk, gather, build and fight on their own. A rival tribe settles the same valley. Where the two meet, people shoot at each other automatically. You grow your economy, grow your army, hold your border and creep towards the enemy by building forward. The army follows your buildings, not your finger.

What makes each run different is the **path** you choose: iron, horses, faith. The map offers only a few special **sites**, so you cannot have everything. Choosing which sites to claim and which to build up is the game.

## Pillars

1. **Direct the swarm, not the unit.** No selecting individuals, no unit types to manage. Your tools are buildings and upgrades.
2. **Few, chunky, exclusive choices.** Big buildings only go on a handful of map sites, cost a lot, and cost upkeep.
3. **Choices show on the units.** Horse archers, axemen, healers behind an iron line.
4. **Synergy is the reward.** Paths combine into something new.
5. **The land shapes the run.** Which sites exist (and where) decides which paths are available.
6. **Always something to do.** Cheap buildings are always affordable within seconds.
7. **Linear, readable economy.** Small whole numbers (1 wood, +1 food), no 100s, no runaway snowball.

## Core loop (decided)

1. Villagers gather berries and wood and build.
2. You place cheap **economy buildings** anywhere near resources. They produce income (food, wood).
3. You place **military buildings** (outposts, watchtowers, war camps). They claim territory and are guarded by garrisons.
4. You save tokens for **major buildings** on special sites, then upgrade them, which shapes your army.
5. You push forward with outposts and war camps. Garrisons fight on their own. Destroy the enemy Town Centre to win.

## Resource model (decided direction, numbers proposal)

Everything is a small whole number, shown as simple icons.

### Income and upkeep are discrete

- An **economy building** at 100% efficiency produces **+1** of its resource (a **Lumber Camp** makes +1 wood, a **Berry Hut** or **Farm** makes +1 food).
- **Major buildings** (and their upgrades) cost **upkeep**: e.g. a Mine level 1 costs 1 wood per tick, level 2 costs 2. So one extra Lumber Camp pays for one level. The player reads this directly: "upgrade the mine, I need one more lumber camp."
- **Net wood** (production minus upkeep) fills the **build meter**. Each full meter is one **token**. Net +1 gives about one token per 60 seconds (tunable). Net 0 or less means no tokens.
- **Net food** drives population: positive net food slowly adds people (up to housing); negative net food slowly removes them. Nobody queues units.
- If upkeep exceeds production, major buildings run at reduced efficiency (production/upkeep), so a starved Forge slows down. Shown clearly on the building.

### Efficiency (decided)

Each economy building has a **staffing capacity of 5** workers and shows an **efficiency %**:

- Full staffing and plenty of nearby resource: 100%.
- Fewer workers than 5: proportionally less.
- Nearby resource depleted (berry bushes) or crowded by other buildings sharing the same patch: less.

Low efficiency is the player's signal to relocate, replace or tear down. Berry patches deplete, so food has to move to **farms** (permanent). Wood is effectively permanent (trees plentiful and slowly regrow), so you never need to micromanage logging.

### Costs (decided)

| Cost | Examples |
|---|---|
| half token | Watchtower |
| 1 token | Lumber Camp, Berry Hut, Farm, House, Outpost, War Camp |
| 2 tokens | Major buildings (Mine, Stables, Shrine, ...) |
| upgrades | 1 to 2 tokens per level, plus higher upkeep |

Saving up for a major building means not expanding meanwhile. No cost creep for now: upkeep is the brake.

## People (decided)

Population is passive and tied to food and housing; you never queue units.

- **Villagers** gather and build. **Fighters** garrison military buildings.
- Fighters are **converted from the population**: more garrison slots mean fewer villagers for the economy. This is the limit on army size. Build too many garrisons and your economy starves.
- Every military building has a **garrison** that stands around it and defends it. Fighters nearby also attack enemy buildings and units by themselves.
- Garrison fighters **die and are replaced slowly**, on a timer, costing food (decided). A garrison under constant pressure cannot recover. When the defenders are dead, the building can be damaged and destroyed.

## Military buildings (decided)

| Building | Cost | Role | Garrison | Territory |
|---|---|---|---|---|
| **Watchtower** | 0.5 | Defensive: holds ground, shoots what comes near | 2 | small |
| **Outpost** | 1 | Extends territory, light defence | 2, defensive | large |
| **War Camp** | 1 | Aggressive: garrison swarms nearby enemies and buildings, harasses | 4, aggressive | medium |
| **Town Centre** | start | Home. Lose it and you lose. | 4, defensive | very large |

Typical play: outpost forward, watchtowers to hold it, war camp to push. A lone forward war camp is a harassment tool. You can only build inside your territory, and outposts extend it. Territory near the enemy is contested.

## Major sites and paths (decided structure, content proposal)

**Major buildings can only be placed on highlighted special sites on the map.** A map has only a few (say 4 to 6, split between you and the rival, some neutral and in the middle). Which sites exist depends on the terrain, so every map offers different paths.

| Site (terrain) | Major building | What it gives |
|---|---|---|
| **Iron deposit** (mountain) | **Mine** | Iron: garrisons gain axe warriors with armour |
| **Grassland** | **Stables** | Horses: fighters ride, mounted archers, fast |
| **Holy site** (ruin, grove, spring) | **Shrine** | Healers in every garrison |
| **Hunting ground** (start, forest edge) | **Archery Range** | Bows: stronger archers (everyone starts with basic bows) |
| **River or clay** (later) | **Kiln** | Walls, sturdier towers |
| **Rock and wood** (later) | **Workshop** | Siege machines (more wood upkeep) |

### Leaning in: upgrades and supporting industry

Choosing a site is the first decision; **how far you lean in** is the second:

- Each major building has **levels 1 to 3**. Higher levels strengthen that path's component and raise upkeep.
- A major building can unlock a **supporting building** next to it once at level 2 (a **Forge** beside the Mine, a **Paddock** beside the Stables, a **Temple** beside the Shrine). Supporting buildings cost a token, add upkeep, and add a second component or stronger effect.
- Opposing choices are real: a wood economy that supports a level 3 mine cannot also support a level 3 stable.

### Components become garrison makeup (decided)

Garrisons are made automatically from the components you own. Whenever a garrison slot is filled, the game rolls its makeup from your paths. The player never picks it.

| You own | Garrison fighter makes |
|---|---|
| nothing | bow skirmisher |
| Mine | some axe warriors (armour grows with level) |
| Stables | horse-mounted (archers) |
| Mine + Stables | knights (mounted axe warriors) share |
| Shrine | 1 healer per garrison (more with Temple) |
| Mine + Shrine | armoured line with healers behind |

Rule of thumb (proposal): each path owned gives a share of the garrison, proportional to level. Horses are a **modifier** that mounts whatever fighters you have. Healers fill one slot per garrison. Later: Workshop adds siege machines which can carry other components.

Combat stays simple: ranged and melee, hit points, damage, speed. No explicit counters; ranged versus melee has to cross a gap.

## Rival (decided direction)

- Plays the same rules: economy, outposts, garrisons, one or two major sites.
- **Dumb first**: a short scripted build order and periodic pushes with war camps. Smarter later. Variant to try later: four small dumb tribes surrounding you.

## Map (decided direction)

- Randomly generated per match; small (a valley). Size tuned by playing.
- Features: berry patches, forest, hills with iron, grassland, a holy site, clay or river. Each side starts with a Town Centre and a berry patch.
- The rival has a comparable but different set of sites.

## Look (decided)

Keep the **old Phaser look**: the Kenney "RTS medieval" tile sheet and unit/structure sprites in `legacy/assets`, top-down, little humans walking around. Placeholders (coloured shapes) where the pack has nothing suitable.

## Build order sketch (proposal)

| Time | What happens |
|---|---|
| 0:00 | Town Centre, 4 villagers, berries. First token in ~20s. |
| 1:00 | Berry Hut, Lumber Camp, House. |
| 3:00 | Outpost, watchtower. First major site claimed (2 tokens). |
| 6:00 | First contact. Mine level 2, Forge. |
| 10:00 | Second path or deep lean. War Camp push. |
| 15 to 25 min | Break their outposts, destroy Town Centre. |

## Out of scope for v1

Multiple rivals, naval, campaign, smart AI, unit commands, rally points, cost creep, multiplayer.

## Open questions

- Exact numbers: tick length, token pace, garrison refill time, upkeep per level.
- Tier 3 upgrades and which supporting buildings exist.
- Map size and generator tuning.
- Does Archery Range deserve a site, or is it free from the start?
- Rival AI build order and how it picks sites.
