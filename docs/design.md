# Tribes: design doc

Living document. **Decided** sections are settled unless we deliberately revisit them. **Open** items are listed at the end.

## Pitch

You guide one people from a foraging band to an early kingdom in a slightly mythic ancient world. You never command villagers. You shape the tribe's way of life through buildings, traditions and doctrines, and watch the swarm grow and change as a result. Each run is a 20 to 40 minute roguelike: every year brings choices, every winter tests whether your choices hold up. The end screen tells the story of the people you made: "The Horse Lords of the Red Steppe."

Inspirations: Civilization and Black & White (steering a civilisation), Slay the Spire (discovering synergies, predictable threats, unlocks), Nine Kings (building up from nothing in a short run), Heroes of Might and Magic (city building screen).

## Pillars (decided)

1. **Steer, don't micromanage.** Every input is a meaningful decision: a building, a tradition, a doctrine, where to found a settlement. No unit orders.
2. **The environment shapes the civilisation.** Terrain and map pressures push you towards ways of life. A river invites farming, a steppe invites herding, a recurring storm forbids settling.
3. **Synergy is the fun.** Runs are won by discovering combinations that reinforce each other. Players should end runs with a combination that feels uniquely theirs.
4. **Threats you can see coming.** Challenges are telegraphed ahead of time so you can plan, not react.
5. **A visible result.** The map and the swarm show your civilisation growing because of your choices.

## Setting and tone (decided)

- Ancient world with a good dash of myth. Recognisably our world (berries, herds, fields, bronze, horses), with river gods, spirits and omens being real.
- Not Earth history, and not loose fantasy like Nine Kings.
- One run spans first camp to early kingdom, a few centuries. No jumping through ages, so early choices keep their meaning until the end.

## The player (decided)

The player is the tribe's patron: the god, ancestor or guiding spirit the people look to. There are no temporary miracles; everything you do shapes the civilisation permanently. How much the tribe *relies* on you is itself a choice (see the Mystics tradition).

## Time structure (decided)

A run is about 15 to 25 years. Each year has three phases:

1. **Spring and summer (growth).** Real time. The swarm gathers, settlements produce, population grows. You place buildings and found settlements.
2. **Autumn (choice).** The game pauses. Pick one of three offers: a tradition card, a doctrine, a trade or an event choice.
3. **Winter (the test).** Two checks, resolved automatically while you watch:
   - **Economy:** stored food must cover the population. A shortfall costs population (and possibly morale or buildings).
   - **Military:** this year's threat attacks (wolves, raiders, a neighbouring kingdom). Your defence and might are compared against its strength. Losing costs population, buildings or a settlement.

**The threat timeline** is always visible: "Year 6: the Ash Riders (strong against walls, weak against cavalry)." The final threat is the boss. Surviving it wins the run. The run is lost if the capital falls or the population hits zero.

Maps vary the pressure: some lean on harsh winters (economy), some on wild beasts, some on an aggressive neighbour. Some threats can be mitigated through choices (drive off the wolves, pay tribute or make peace with the neighbour).

## Resources (first proposal, to be tested in the prototype)

Keep it to a handful, each with a clear job:

| Resource | Comes from | Used for |
|---|---|---|
| **Food** | foraging, herds, fields, raids | stored for winter, population growth |
| **Materials** (wood, stone, later ore) | forest, hills, mountains | buildings, settlements, defences |
| **Faith** | shrines, rituals, the Mystics tradition | mystic buildings and traditions |
| **Population** | grows with food surplus and housing | workers and warriors, but also mouths to feed |
| **Might** and **Defence** | derived from population, buildings and traditions | the winter military check |

Growth versus food is the central tension: more people make you stronger, but every person must be fed through winter.

## Map and settlements (decided direction)

- A zoomed-out region map with distinct sites: a rich river, iron hills, deep forest, open steppe, a sacred grove.
- You start with one **capital**. Over the run you found **outposts** on resource sites and grow some into **towns**. The capital and towns have building slots (a light version of the HoMM city screen). Outposts are simple markers that harvest the site.
- Building choices include *where*: strengthen the capital or invest in the new town?
- Settlement form follows lifestyle: nomadic peoples have **camps** (mobile, can relocate, raiders swarming out), settled peoples have **towns and fortresses**.
- Neighbour buffs between adjacent buildings are **not** a core mechanic. Synergy lives at the level of civilisational decisions.
- The villager swarm is how you see the economy: villagers walk to sites and carry goods home, gather at the walls in winter, fight raiders.

## Villagers (decided)

Villagers are population, not simulated individuals. Production is computed simply from settlements, buildings, sites and worker counts, so it is readable and balanceable. The swarm shows that production but does not decide it. Population matters as a number: workers, warriors, mouths to feed.

## Traditions: ways of life (decided direction)

Every run starts as **Foragers**. Over the run you pick up **traditions**. Each tradition comes with buildings, cards and doctrines, and strengthens certain aspects of your civilisation. Traditions are **combinable**, not exclusive branches: picking Raiders does not lock you out of Mystics.

| Tradition | Strengthens | Flavour |
|---|---|---|
| **Herders** | food from animals, mobility, ranged combat | horses, archery, pasture |
| **Raiders** | food and loot from enemies, mobile offence (weak defence) | war bands, plunder |
| **Farmers** | stable food, storage, population | fields, granaries, administration |
| **Builders** | defence, materials, durable settlements | stone, walls, fortresses |
| **Mystics** | faith, magic, relying on the patron | shrines, rites, the river god answers |
| **Tinkers** | efficiency multipliers on other traditions | mythic machines, clever devices |

**Lifestyle** is one axis across traditions: Nomadic or Settled. Herders and Raiders lean nomadic, Farmers and Builders lean settled; Mystics and Tinkers fit either. Your lifestyle is set by your choices (and sometimes forced by the map, for example a recurring storm) and decides whether you have camps or towns. Crossing lifestyles is possible but has friction.

Natural tensions to design around: Mystics and Tinkers compete (faith in the patron versus faith in machines). Raiders are strong and hungry but fragile.

### How synergy works

- Cards and buildings carry **tags** (for example `herd`, `mounted`, `ranged`, `stone`, `storage`, `faith`, `machine`, `loot`). Many effects scale with tags you already have, like Slay the Spire keywords. This is how cross-tradition combinations emerge: Mystic Raiders (blessed plunder), Tinker Farmers (mill-driven abundance).
- **Offers are not fully under your control.** Autumn offers are weighted by your current traditions and your terrain, with randomness mixed in. You lean into a plan but stay nimble.
- **Doctrines** are rarer, bigger picks that bend the rules for the rest of the run (for example "Always on the Move": camps relocate for free, but you cannot build walls).

## Meta progression (decided direction)

- Unlock **content, not power**. No permanent stat buffs.
- Unlockable **origins** (starting factions), for example River People (settled, fish) and Steppe Clan (nomadic, horses). Origins can also start you partly specialised.
- New cards, buildings and traditions join the pool.
- Difficulty levels for replay (like Slay the Spire's Ascension). A campaign of regions is a later possibility.

## Combat (decided)

Fully automatic. You prepare during the year; in winter you watch and hope it holds. No direct input for now.

## First prototype

Goal: find out whether "pick traditions and place buildings, then watch the tribe survive winter" is fun.

Scope:
- One map, one origin (Foragers), the year loop with spring, autumn and winter.
- Capital plus outposts on three or four site types (forest, river, hills, steppe).
- Resources: food, materials, population, might and defence. Faith only if Mystics makes it in.
- Four traditions to start: Herders, Raiders, Farmers, Builders.
- About 12 years, winters every year, three telegraphed threats (wolves, raiders, a final war band).
- About 15 buildings and 30 cards, with tags.
- An end screen naming your people.
- Placeholder art. The swarm is visual only.

Build order:
1. Simulation core: year clock, resources, winter food check, headless tests.
2. Region map with sites, capital and outposts. The swarm walks to outposts.
3. Buildings and building slots in the capital.
4. Autumn card choice with tags and weighted offers.
5. Threat timeline and the winter military check.
6. Win, lose and the end screen.
7. Playtest, then tune.

## Open questions

- **Lifestyle switching:** can a run change from nomadic to settled midway (and back), and what does it cost?
- **Card economy:** do cards cost resources, or is picking one of three the whole cost?
- **Population control:** does growth happen automatically from surplus food, or can the player limit it?
- **Neighbours:** are other kingdoms only threats, or also partners you can trade or make peace with?
- **Run length:** the right number of years, and the length of a year in real time.
- **Names:** generating the end-screen title from your traditions and terrain.
