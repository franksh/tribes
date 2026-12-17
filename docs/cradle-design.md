# Tribes: design doc

Living document. **Decided** sections are settled unless we deliberately revisit them. **Open** items are listed at the end. Playtest feedback lives in [playtest-notes.md](playtest-notes.md).

## Pitch

You guide one people from a foraging band to an early kingdom in a slightly mythic ancient world. You never command villagers. You shape the tribe's way of life through a few decisions each year, and watch the swarm grow and change as a result. Each run is a short roguelike: every year brings choices, every winter tests whether your choices hold up. The end screen tells the story of the people you made: "The Bronze Smiths of the Iron Hills."

Inspirations: Civilization and Black & White (steering a civilisation), Slay the Spire (discovering synergies, telegraphed threats, unlocks), Nine Kings (building up from nothing in a short run), Heroes of Might and Magic (city building screen).

## Design principles (decided)

1. **Steer, don't micromanage.** Every input is a meaningful decision. No unit orders, no waiting for resources to tick up.
2. **The environment shapes the civilisation.** Sites and threats push you towards a way of life.
3. **Synergy is the fun.** Runs are won by discovering combinations that reinforce each other, ending with a civilisation that feels uniquely yours.
4. **Threats you can see coming.** Tests are telegraphed so you can plan.
5. **A visible result.** The map and the swarm show your civilisation growing because of your choices.
6. **Focus versus breadth.** Focusing makes you strong through synergy; breadth protects you against tests aimed at your weak side. Both are valid; neither is safe.

## Setting and tone (decided)

- Ancient world with a good dash of myth. Recognisably our world (fields, herds, bronze, horses), with river gods, giants' ruins and omens being real.
- One run spans first camp to early kingdom, a few centuries. No jumping through ages.

## The player (decided)

The player is the tribe's patron: the god, ancestor or guiding spirit the people look to. Everything you do shapes the civilisation permanently; no temporary miracles.

## The four pillars (decided)

Every civilisation is measured on four **pillars**:

| Pillar | Means | Grows the people through |
|---|---|---|
| **Might** | warriors, horses, conquest | conquest: defeated clans join you |
| **Plenty** | fields, herds, rivers, feasts | births: well-fed families |
| **Craft** | stone, bronze, trade, jewellery | trade: merchants and migrants settle |
| **Faith** | shrines, rites, the patron's favour | pilgrims: believers flock to you |

- Pillars are ratings that **only grow**. They come from sites, buildings (and their levels) and cards.
- All four are equal. None is mandatory; a civilisation of jewel makers needs no farms.
- Your **two strongest** define your identity and your end-screen name ("Mighty Crafters" become "the Bronze Smiths of the Iron Hills").

## Population (decided for now, revisit after playtest)

Population is the tribe's **health**. It grows each spring from your total pillar strength, with the cause shown ("+4 pilgrims come to the Sacred Grove, +3 traders settle"). Failing a winter test costs population. At zero the run is lost. Population does not gate anything else. If it feels like a meaningless number in playtests, we rethink or remove it.

## Time structure (decided)

Turn-based. A run is **12 years**. Each year:

1. **Spring.** Growth step (population rises, cause shown). Then **3 actions**: raise a building, or upgrade one. Actions are shown as three dots on the season bar, not as a resource.
2. **Autumn.** Pick one of three cards.
3. **Winter.** This year's test resolves. A results popup stays until you dismiss it.

**Foundings are fixed**: you found your first outpost at the start and one more after each major threat (years 3, 6 and 9), so four outposts per run. Founding is a free, special choice, not an action. You know when the next one comes, and plan where to expand.

**After each major threat** you also get a special reward (a rare card choice).

## Winter tests (decided)

Every winter has a **type**, all telegraphed from the start on the timeline:

- Minor winters: mild (no favourite), hungry (Plenty), plague (Faith), tribute demand (Craft), raiding party (Might).
- Major threats in years 3, 6, 9 and the final threat in year 12, each with a strong favourite and a weak spot.

Scoring: sum of your pillars, weighted per test: **favoured ×2, neutral ×1, opposed ×0.5**. Compare against the test's strength. Fail: lose population equal to the shortfall (scaled). Failing the final threat loses the run; otherwise only population zero does.

## Map (decided)

- A region map with sites in **three rings** around the capital, connected by **visible paths** as a tree. You can found an outpost only on a site connected to one you already hold.
- **Ring 1:** plain sites (forest, river, meadow). **Ring 2:** rich sites (iron hills, steppe herds, marsh). **Ring 3:** **wonders**, unique and powerful (Sacred Grove, gold seam, giants' ruins). Reaching one takes planning.
- Each site gives a fixed pillar bonus right away (hills: Craft; river: Plenty; steppe: Might; grove: Faith).

## Settlements (decided)

- **Outposts** take their site's pillar bonus immediately and have **one building slot** suited to the site (quarry on hills, ford on a river).
- **The capital** has limited slots for buildings that define the civilisation (temple, smithy, barracks, granary).
- Buildings can be **upgraded** (levels I to III) with an action. Choose first, deepen later.
- Settlement form may follow lifestyle later (camps versus towns); not in v2.

## Cards and synergy (decided)

- Cards state their effect in plain text. **Keywords** are building categories (Stone, Fields, Herds, Shrines, Warbands, Workshops), highlighted; hovering one lists what it covers and how many you own.
- Effects refer to what you own: "Each **Stone** building gives +2 Craft", "Hills outposts give double".
- Every card shows **why it was offered**: "Craft is your strongest", "you built a Quarry", "you hold Might and Craft".
- **Rarity** is visually distinct (common plain, rare silver, epic gold).
- **Hybrid cards** appear only when two pillars are both high ("Jewelled Warbands" for Might and Craft). These are the epic moments.

## Villagers (decided)

The swarm is visual only: villagers walk to outposts, carry goods home and gather at the walls in winter. Count follows population.

## Meta progression (decided direction)

- Unlock **content, not power**. No permanent stat buffs.
- Unlockable **origins** (starting factions) that can start you partly specialised. New cards, buildings and wonders join the pool.
- Difficulty levels for replay. A campaign of regions is a later possibility.

## Combat (decided)

Fully automatic. You prepare; winter resolves.

## History

- **v1 prototype** (real time, food and materials, traditions): playtest showed waiting for income was not fun, choices were generic and every civilisation did everything. See playtest notes.
- **v2** (this document): turn-based actions, four pillars, fixed foundings, ring map.

## Open questions

- Is population meaningful, or should it become something else?
- Lifestyle (nomadic versus settled) and traditions as flavour on top of strengths: do we bring them back?
- Number of actions per spring, capital slots, upgrade costs: tune in playtests.
- Should there be trade or other ways to turn one pillar into another?
