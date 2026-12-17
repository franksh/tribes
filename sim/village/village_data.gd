## Constants and data tables for the village mini-game. See docs/village-spec.md.
## Distances are world pixels (TILE = 64), times are seconds, costs are tokens.
extends RefCounted

const TILE := 64
const MAP_W := 48
const MAP_H := 32

enum Terrain { GRASS, FOREST, WATER, MOUNTAIN }

## Site type -> major building that goes on it.
const SITE_BUILDING := {
	"iron": "mine",
	"grassland": "stables",
	"holy": "shrine",
	"hunting": "archery_range",
}
const SITE_LABEL := {
	"iron": "an iron",
	"grassland": "a grassland",
	"holy": "a holy",
	"hunting": "a hunting ground",
}

## cls: home | econ | mil | major | support
## cost: tokens. upkeep: wood per level (support buildings: flat). garrison: fighter slots.
## radius: territory radius in px (0 = none). stance: defensive | aggressive | none.
## site: required site type for majors. produces: resource -> base rate at 100% efficiency.
## res: resource -> what limits it ("trees" or "berries"; absent = unlimited).
## housing: people housed. support buildings need `parent` at `parent_level`, within SUPPORT_RANGE.
const BUILDINGS := {
	"town_centre": {"name": "Town Centre", "cls": "home", "cost": 0.0, "upkeep": 0, "garrison": 6,
		"radius": 512.0, "stance": "defensive", "site": "", "hp": 500.0, "build_time": 1.0,
		"produces": {"wood": 1.0, "food": 1.0}, "res": {"wood": "trees", "food": "berries"}, "housing": 15},
	"lumber_camp": {"name": "Lumber Camp", "cls": "econ", "cost": 1.0, "upkeep": 0, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "", "hp": 100.0, "build_time": 10.0,
		"produces": {"wood": 1.5}, "res": {"wood": "trees"}, "housing": 0},
	"berry_hut": {"name": "Berry Hut", "cls": "econ", "cost": 1.0, "upkeep": 0, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "", "hp": 100.0, "build_time": 10.0,
		"produces": {"food": 1.5}, "res": {"food": "berries"}, "housing": 0},
	"farm": {"name": "Farm", "cls": "econ", "cost": 1.0, "upkeep": 0, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "", "hp": 100.0, "build_time": 12.0,
		"produces": {"food": 1.5}, "res": {}, "housing": 0},
	"house": {"name": "House", "cls": "home", "cost": 1.0, "upkeep": 0, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "", "hp": 100.0, "build_time": 10.0,
		"produces": {}, "res": {}, "housing": 8},
	"watchtower": {"name": "Watchtower", "cls": "mil", "cost": 0.5, "upkeep": 0, "garrison": 3,
		"radius": 192.0, "stance": "defensive", "site": "", "hp": 150.0, "build_time": 8.0,
		"produces": {}, "res": {}, "housing": 0},
	"outpost": {"name": "Outpost", "cls": "mil", "cost": 1.0, "upkeep": 0, "garrison": 3,
		"radius": 448.0, "stance": "defensive", "site": "", "hp": 250.0, "build_time": 12.0,
		"produces": {}, "res": {}, "housing": 0},
	"war_camp": {"name": "War Camp", "cls": "mil", "cost": 1.0, "upkeep": 0, "garrison": 6,
		"radius": 320.0, "stance": "aggressive", "site": "", "hp": 250.0, "build_time": 12.0,
		"produces": {}, "res": {}, "housing": 0},
	"mine": {"name": "Mine", "cls": "major", "cost": 2.0, "upkeep": 1, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "iron", "hp": 200.0, "build_time": 16.0,
		"produces": {}, "res": {}, "housing": 0},
	"stables": {"name": "Stables", "cls": "major", "cost": 2.0, "upkeep": 1, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "grassland", "hp": 200.0, "build_time": 16.0,
		"produces": {}, "res": {}, "housing": 0},
	"shrine": {"name": "Shrine", "cls": "major", "cost": 2.0, "upkeep": 1, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "holy", "hp": 200.0, "build_time": 16.0,
		"produces": {}, "res": {}, "housing": 0},
	"archery_range": {"name": "Archery Range", "cls": "major", "cost": 2.0, "upkeep": 1, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "hunting", "hp": 200.0, "build_time": 16.0,
		"produces": {}, "res": {}, "housing": 0},
	"forge": {"name": "Forge", "cls": "support", "cost": 1.0, "upkeep": 1, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "", "hp": 120.0, "build_time": 12.0,
		"produces": {}, "res": {}, "housing": 0, "parent": "mine", "parent_level": 2},
	"paddock": {"name": "Paddock", "cls": "support", "cost": 1.0, "upkeep": 1, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "", "hp": 120.0, "build_time": 12.0,
		"produces": {}, "res": {}, "housing": 0, "parent": "stables", "parent_level": 2},
	"temple": {"name": "Temple", "cls": "support", "cost": 1.0, "upkeep": 1, "garrison": 0,
		"radius": 0.0, "stance": "none", "site": "", "hp": 120.0, "build_time": 12.0,
		"produces": {}, "res": {}, "housing": 0, "parent": "shrine", "parent_level": 2},
}

## Token cost to upgrade a major building TO this level (index = target level).
const UPGRADE_COST := [0.0, 0.0, 1.0, 2.0]
const MAX_LEVEL := 3
## Economy buildings that can be upgraded: +50% output (houses: +50% housing) per level.
const UPGRADABLE_ECON := ["lumber_camp", "berry_hut", "farm", "house"]
const LEVEL_BONUS := 0.5
## Wood income never drops below this, so the player can always afford to dig out of a hole.
const BASE_WOOD_INCOME := 0.3
## Garrisons stop recruiting once fighters are this share of the population.
const MAX_FIGHTER_SHARE := 0.4
const REGEN_DELAY := 5.0
const REGEN_RATE := 0.04       # of max hp per second out of combat

## Unit stats. hp, damage per hit, range (px), speed (px/s), cooldown (s between attacks).
## Armour / bow level modify these in village_game.gd (see ARMOR_HP, BOW_DMG, ...).
const UNITS := {
	"villager": {"hp": 20.0, "damage": 0.0, "range": 0.0, "speed": 70.0, "cooldown": 1.0},
	"bow": {"hp": 30.0, "damage": 5.0, "range": 260.0, "speed": 75.0, "cooldown": 1.2},
	"axe": {"hp": 55.0, "damage": 9.0, "range": 34.0, "speed": 80.0, "cooldown": 1.0},
	"mounted_archer": {"hp": 38.0, "damage": 5.0, "range": 260.0, "speed": 130.0, "cooldown": 1.2},
	"knight": {"hp": 80.0, "damage": 12.0, "range": 36.0, "speed": 125.0, "cooldown": 1.0},
	"healer": {"hp": 28.0, "damage": 0.0, "range": 0.0, "speed": 70.0, "cooldown": 2.0},
}

# --- Economy ---
const START_VILLAGERS := 9
const START_TOKENS := 2.0     # enough to place the first two economy buildings right away
const WORKERS_PER_BUILDING := 8
const BUILDERS_MAX := 3
const ECON_DT := 0.5
## Seconds of net +1 wood needed per token.
const TOKEN_SECONDS := 45.0
## The very first token needs only this fraction of a meter (~20s at net +1).
const FIRST_TOKEN_FRACTION := 0.34
const POP_PER_FOOD := 30.0     # people eaten per 1 food/min-unit
const POP_PERIOD := 8.0        # seconds per person at net food +1
const WORK_RADIUS := 288.0     # resource search radius of a camp/hut
const FOREST_FULL := 3         # forest tiles in radius for 100% wood
const BERRY_FULL := 60.0       # berries in radius for 100% food
const BERRY_PER_SEC := 0.4     # berries eaten per second by a 100% hut
const CROWD_PENALTY := 0.1     # efficiency divisor term per other camp on the same patch
const BERRY_START := 30.0      # berries per bush

# --- Placement ---
const BUILD_SPACING := 72.0
const SITE_SNAP := 80.0        # a major building can be placed this near a site
const SITE_CLEARANCE := 80.0   # ordinary buildings keep this far from sites
const SUPPORT_RANGE := 190.0

# --- Military ---
const LEASH_DEFENSIVE := 256.0
const LEASH_AGGRESSIVE := 640.0
const SIGHT := 320.0
const GARRISON_RING := 72.0
const FIRST_FILL_TIME := 8.0
const REFILL_TIME := 20.0
const MIN_VILLAGERS_TC := 21   # the Town Centre garrison only fills once the village is bigger
const MIN_VILLAGERS := 12       # garrisons only convert villagers above this count
const BUILDING_DMG_RANGED := 0.5
const ARMOR_HP := 0.25         # hp bonus per armour level
const ARMOR_DR := 0.2          # damage taken divided by (1 + this * armour level)
const MAX_ARMOR := 3
const BOW_DMG := 0.2           # per archery range level
const BOW_RANGE := 0.1
const FLEE_DIST := 200.0
const HEAL_RANGE := 170.0
const HEAL_BASE := 4.0
const BUILD_REACH := 90.0
