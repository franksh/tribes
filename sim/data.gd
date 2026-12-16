## Tuning numbers and content. Content is data, rules live in game.gd.
## Effect format: {stat, add, per_tag?, building?}, see docs/prototype-spec.md.
extends RefCounted

# --- Tuning ---
const GROWTH_SECONDS := 75.0
const WINTER_SECONDS := 6.0
const YEARS := 12
const MAP_W := 80
const MAP_H := 50

const START_POP := 8.0
const START_FOOD := 12.0
const START_MATERIALS := 25.0
const HOUSING_BASE := 12
const POP_GROWTH := 0.035
const WORKER_BASE := 0.7
const WORKER_PER_POP := 0.03
const FORAGE_FOOD := 0.14
const FORAGE_MATERIALS := 0.3
const UPKEEP_PER_POP := 2.5
const UPKEEP_CROWDING := 16.0  # each mouth costs (1 + pop / this) food, so big tribes eat disproportionately
const FOOD_CAP_BASE := 40.0  # stored food above the cap spoils
const FOOD_CAP_PER_STORAGE := 22.0  # per storage-tagged building or card
const GROWTH_FOOD_COVER := 1.0  # growth runs at full speed once stores cover this multiple of winter upkeep
const STARVE_FACTOR := 1.2
const MIGHT_PER_POP := 0.25
const DEFENCE_BASE := 2.0
const LOSS_POP_FRACTION := 0.2
const OUTPOST_RANGE := 14.0
const OUTPOST_BASE_COST := 25.0
const OUTPOST_COST_STEP := 0.35
const CAPITAL_SLOTS := 6
const OUTPOST_SLOTS := 2
const OFFER_COUNT := 3
const DOCTRINE_MIN_YEAR := 5

const TRADITIONS := ["Herders", "Raiders", "Farmers", "Builders"]

# Stats that effects may use. yield_<site kind> stats are added implicitly.
const STATS := [
	"food_flat", "materials_flat", "food_mult", "materials_mult", "might", "defence",
	"housing", "upkeep_mult", "loot", "outpost_cost_mult", "build_cost_mult",
	"growth_mult", "unlock",
]

# Per second per richness point.
const SITE_KINDS := {
	"forest": {"name": "Forest", "food": 0.03, "materials": 0.3},
	"river": {"name": "River", "food": 0.24, "materials": 0.0},
	"hills": {"name": "Hills", "food": 0.0, "materials": 0.28},
	"steppe": {"name": "Steppe", "food": 0.16, "materials": 0.0},
	"grove": {"name": "Sacred grove", "food": 0.12, "materials": 0.04},
}

# --- People names ---
const PEOPLE_SOLO := {
	"Herders": "Horse Lords", "Raiders": "Reavers",
	"Farmers": "Grain Keepers", "Builders": "Stone Kings",
}
# Keys are the two traditions sorted alphabetically, joined by "|".
const PEOPLE_PAIR := {
	"Herders|Raiders": "Wolf Riders", "Builders|Herders": "Wall Shepherds",
	"Farmers|Herders": "Shepherd Kings", "Builders|Raiders": "Iron Wardens",
	"Farmers|Raiders": "Harvest Reavers", "Builders|Farmers": "Granary Kings",
}
const REGION_NAMES := {
	"steppe": "Red Steppe", "forest": "Deep Forest", "hills": "Iron Hills",
	"river": "Silver River", "grove": "Whispering Grove", "grass": "Green Vale",
	"mountain": "High Peaks", "sand": "Golden Shore",
}

# --- Threats ---
const THREATS := {
	"wolves": {
		"name": "The Winter Wolves", "desc": "Hungry packs. Beaten by might, walls matter less.",
		"strength": 7.0, "counters": {"might": 1.0, "defence": 0.5}, "on_loss": "population",
		"loss_pop": 0.25, "loss_food": 0.3, "loot": {"food": 20.0, "materials": 10.0},
	},
	"raiders": {
		"name": "The Ash Riders", "desc": "Mounted raiders. Strong against walls, weak against cavalry.",
		"strength": 18.0, "counters": {"might": 0.7, "defence": 0.9}, "on_loss": "outpost",
		"loss_pop": 0.25, "loss_food": 0.4, "loot": {"food": 30.0, "materials": 30.0},
	},
	"ash_chief": {
		"name": "The Ash Chief's Host", "desc": "A united horde. Needs both spears and walls.",
		"strength": 30.0, "counters": {"might": 0.8, "defence": 0.8}, "on_loss": "building",
		"loss_pop": 0.3, "loss_food": 0.4, "loot": {"food": 40.0, "materials": 45.0},
	},
	"warband": {
		"name": "The Bronze King's War Band", "desc": "The final war. Everything you built is tested.",
		"strength": 52.0, "counters": {"might": 0.8, "defence": 0.8}, "on_loss": "population",
		"loss_pop": 0.3, "loss_food": 0.5, "loot": {"food": 0.0, "materials": 0.0},
	},
}
const THREAT_SCHEDULE := {3: "wolves", 6: "raiders", 9: "ash_chief", 12: "warband"}

# --- Buildings ---
# locked: true needs a card with {stat: "unlock", building: id}.
const BUILDINGS := {
	"pasture": {
		"name": "Pasture", "tradition": "Herders", "cost": {"materials": 20}, "where": "any",
		"tags": ["herd"],
		"effects": [{"stat": "food_flat", "add": 0.12}, {"stat": "yield_steppe", "add": 0.5}],
		"desc": "+0.12 food/s, steppe sites +50%",
	},
	"horse_corral": {
		"name": "Horse Corral", "tradition": "Herders", "cost": {"materials": 30}, "where": "any",
		"tags": ["mounted", "herd"], "locked": true, "requires_tags": {"herd": 1},
		"effects": [{"stat": "might", "add": 2}, {"stat": "might", "per_tag": "mounted", "add": 1}],
		"desc": "+2 might, +1 might per mounted",
	},
	"archery_butts": {
		"name": "Archery Butts", "tradition": "Herders", "cost": {"materials": 25}, "where": "capital",
		"tags": ["ranged"], "locked": true,
		"effects": [{"stat": "defence", "add": 3}, {"stat": "might", "add": 1}],
		"desc": "+3 defence, +1 might",
	},
	"war_camp": {
		"name": "War Camp", "tradition": "Raiders", "cost": {"materials": 25}, "where": "capital",
		"tags": ["war"],
		"effects": [{"stat": "might", "add": 6}, {"stat": "housing", "add": 2}, {"stat": "defence", "add": 1}],
		"desc": "+6 might, +1 defence, +2 housing",
	},
	"plunder_hall": {
		"name": "Plunder Hall", "tradition": "Raiders", "cost": {"materials": 30}, "where": "capital",
		"tags": ["loot", "war"], "requires_tags": {"war": 1},
		"effects": [{"stat": "loot", "add": 12}, {"stat": "might", "add": 3}],
		"desc": "+12 loot per won fight, +3 might",
	},
	"trophy_hall": {
		"name": "Trophy Hall", "tradition": "Raiders", "cost": {"materials": 35}, "where": "capital",
		"tags": ["loot", "myth"], "locked": true,
		"effects": [{"stat": "might", "per_tag": "loot", "add": 2}, {"stat": "loot", "add": 6}],
		"desc": "+2 might per loot, +6 loot",
	},
	"fields": {
		"name": "Fields", "tradition": "Farmers", "cost": {"materials": 15}, "where": "any",
		"tags": ["fields"],
		"effects": [{"stat": "food_flat", "add": 0.18}, {"stat": "food_mult", "add": 0.05}, {"stat": "might", "add": 2}],
		"desc": "+0.18 food/s, +5% food, +2 might",
	},
	"granary": {
		"name": "Granary", "tradition": "Farmers", "cost": {"materials": 25}, "where": "any",
		"tags": ["storage"], "requires_tags": {"fields": 1},
		"effects": [{"stat": "upkeep_mult", "add": -0.1}, {"stat": "housing", "add": 3}, {"stat": "defence", "add": 3}],
		"desc": "-10% upkeep, +3 housing, +3 defence",
	},
	"irrigation_works": {
		"name": "Irrigation Works", "tradition": "Farmers", "cost": {"materials": 30}, "where": "any",
		"tags": ["fields", "water"], "locked": true,
		"effects": [{"stat": "yield_river", "add": 0.6}, {"stat": "food_flat", "add": 0.1}, {"stat": "defence", "add": 2}],
		"desc": "River sites +60%, +0.1 food/s, +2 defence",
	},
	"palisade": {
		"name": "Palisade", "tradition": "Builders", "cost": {"materials": 25}, "where": "any",
		"tags": ["walls"],
		"effects": [{"stat": "defence", "add": 4}],
		"desc": "+4 defence",
	},
	"quarry": {
		"name": "Quarry", "tradition": "Builders", "cost": {"materials": 25}, "where": "any",
		"tags": ["stone"],
		"effects": [{"stat": "materials_flat", "add": 0.15}, {"stat": "yield_hills", "add": 0.5}],
		"desc": "+0.15 materials/s, hills sites +50%",
	},
	"stone_hall": {
		"name": "Stone Hall", "tradition": "Builders", "cost": {"materials": 40}, "where": "capital",
		"tags": ["storage", "walls"], "locked": true,
		"effects": [{"stat": "housing", "add": 6}, {"stat": "defence", "add": 3}],
		"desc": "+6 housing, +3 defence",
	},
}

# --- Cards ---
const CARDS := {
	# Herders
	"tamed_mares": {
		"name": "Tamed Mares", "tradition": "Herders", "tags": ["herd"], "rarity": "common",
		"effects": [{"stat": "food_flat", "add": 0.10}], "desc": "+0.10 food/s",
	},
	"horse_breaking": {
		"name": "Horse Breaking", "tradition": "Herders", "tags": ["mounted"], "rarity": "common",
		"effects": [{"stat": "unlock", "building": "horse_corral"}, {"stat": "might", "add": 1}],
		"desc": "Unlocks Horse Corral, +1 might",
	},
	"horse_archers": {
		"name": "Bowmen of the Grass", "tradition": "Herders", "tags": ["ranged", "mounted"], "rarity": "common",
		"effects": [{"stat": "unlock", "building": "archery_butts"}, {"stat": "might", "add": 2}, {"stat": "defence", "add": 1}],
		"desc": "Unlocks Archery Butts, +2 might, +1 defence",
	},
	"summer_pastures": {
		"name": "Summer Pastures", "tradition": "Herders", "tags": ["herd"], "rarity": "common",
		"effects": [{"stat": "yield_steppe", "add": 0.6}], "desc": "Steppe sites +60%",
	},
	"milk_and_blood": {
		"name": "Milk and Blood", "tradition": "Herders", "tags": ["herd"], "rarity": "common",
		"effects": [{"stat": "upkeep_mult", "add": -0.12}], "desc": "-12% winter food upkeep",
	},
	"pack_beasts": {
		"name": "Pack Beasts", "tradition": "Herders", "tags": ["mounted", "storage"], "rarity": "common",
		"effects": [{"stat": "outpost_cost_mult", "add": -0.25}, {"stat": "housing", "add": 2}],
		"desc": "Outposts -25% cost, +2 housing",
	},
	"sky_fathers_herd": {
		"name": "The Sky Father's Herd", "tradition": "Herders", "tags": ["herd", "myth"], "rarity": "rare",
		"effects": [{"stat": "food_mult", "add": 0.15}, {"stat": "might", "per_tag": "herd", "add": 1}],
		"desc": "+15% food, +1 might per herd",
	},
	# Raiders
	"skull_cairns": {
		"name": "Skull Cairns", "tradition": "Raiders", "tags": ["war", "loot"], "rarity": "common",
		"effects": [{"stat": "unlock", "building": "trophy_hall"}, {"stat": "loot", "add": 6}],
		"desc": "Unlocks Trophy Hall, +6 loot",
	},
	"fast_raids": {
		"name": "Fast Raids", "tradition": "Raiders", "tags": ["mounted", "war"], "rarity": "common",
		"effects": [{"stat": "might", "add": 3}, {"stat": "loot", "add": 4}], "desc": "+3 might, +4 loot",
	},
	"plunder_rights": {
		"name": "Plunder Rights", "tradition": "Raiders", "tags": ["loot"], "rarity": "common",
		"effects": [{"stat": "loot", "add": 12}], "desc": "+12 loot per won fight",
	},
	"feast_of_spoils": {
		"name": "Feast of Spoils", "tradition": "Raiders", "tags": ["loot"], "rarity": "common",
		"effects": [{"stat": "food_flat", "per_tag": "loot", "add": 0.06}, {"stat": "loot", "add": 4}],
		"desc": "+0.06 food/s per loot, +4 loot",
	},
	"war_drums": {
		"name": "War Drums", "tradition": "Raiders", "tags": ["war"], "rarity": "common",
		"effects": [{"stat": "might", "add": 2}, {"stat": "might", "per_tag": "war", "add": 1}, {"stat": "defence", "add": 1}],
		"desc": "+2 might, +1 might per war, +1 defence",
	},
	"hit_and_run": {
		"name": "Hit and Run", "tradition": "Raiders", "tags": ["mounted"], "rarity": "common",
		"effects": [{"stat": "might", "per_tag": "mounted", "add": 2}], "desc": "+2 might per mounted",
	},
	"captive_labour": {
		"name": "Captive Labour", "tradition": "Raiders", "tags": ["loot", "war"], "rarity": "rare",
		"effects": [{"stat": "materials_flat", "add": 0.18}, {"stat": "housing", "add": 3}, {"stat": "loot", "add": 5}],
		"desc": "+0.18 materials/s, +3 housing, +5 loot",
	},
	# Farmers
	"seed_corn": {
		"name": "Seed Corn", "tradition": "Farmers", "tags": ["fields"], "rarity": "common",
		"effects": [{"stat": "food_flat", "add": 0.12}], "desc": "+0.12 food/s",
	},
	"ploughs": {
		"name": "Ox Ploughs", "tradition": "Farmers", "tags": ["fields", "herd"], "rarity": "common",
		"effects": [{"stat": "food_mult", "add": 0.12}, {"stat": "might", "add": 3}], "desc": "+12% food, +3 might",
	},
	"grain_stores": {
		"name": "Grain Stores", "tradition": "Farmers", "tags": ["storage"], "rarity": "common",
		"effects": [{"stat": "upkeep_mult", "add": -0.1}, {"stat": "housing", "add": 2}, {"stat": "defence", "add": 3}],
		"desc": "-10% upkeep, +2 housing, +3 defence",
	},
	"canal_lore": {
		"name": "Canal Lore", "tradition": "Farmers", "tags": ["fields", "water"], "rarity": "common",
		"effects": [{"stat": "unlock", "building": "irrigation_works"}, {"stat": "yield_river", "add": 0.4}],
		"desc": "Unlocks Irrigation Works, river sites +40%",
	},
	"crop_rotation": {
		"name": "Crop Rotation", "tradition": "Farmers", "tags": ["fields"], "rarity": "common",
		"effects": [{"stat": "food_mult", "add": 0.06}, {"stat": "food_flat", "per_tag": "fields", "add": 0.04}],
		"desc": "+6% food, +0.04 food/s per fields",
	},
	"village_elders": {
		"name": "Village Elders", "tradition": "Farmers", "tags": ["storage"], "rarity": "common",
		"effects": [{"stat": "growth_mult", "add": 0.3}, {"stat": "housing", "add": 3}, {"stat": "might", "add": 3}],
		"desc": "+30% growth, +3 housing, +3 might",
	},
	"harvest_festival": {
		"name": "Harvest Festival", "tradition": "Farmers", "tags": ["myth", "storage"], "rarity": "rare",
		"effects": [{"stat": "food_mult", "add": 0.1}, {"stat": "upkeep_mult", "add": -0.1}, {"stat": "growth_mult", "add": 0.2}, {"stat": "might", "add": 4}],
		"desc": "+10% food, -10% upkeep, +20% growth, +4 might",
	},
	# Builders
	"masons_guild": {
		"name": "Masons' Guild", "tradition": "Builders", "tags": ["stone"], "rarity": "common",
		"effects": [{"stat": "unlock", "building": "stone_hall"}, {"stat": "build_cost_mult", "add": -0.1}],
		"desc": "Unlocks Stone Hall, buildings -10% cost",
	},
	"stone_walls": {
		"name": "Stone Walls", "tradition": "Builders", "tags": ["walls", "stone"], "rarity": "common",
		"effects": [{"stat": "defence", "add": 3}], "desc": "+3 defence",
	},
	"carpenters": {
		"name": "Carpenters", "tradition": "Builders", "tags": ["wood"], "rarity": "common",
		"effects": [{"stat": "materials_mult", "add": 0.15}, {"stat": "build_cost_mult", "add": -0.1}],
		"desc": "+15% materials, buildings -10% cost",
	},
	"watchtowers": {
		"name": "Watchtowers", "tradition": "Builders", "tags": ["walls"], "rarity": "common",
		"effects": [{"stat": "defence", "add": 1}, {"stat": "defence", "per_tag": "walls", "add": 1}],
		"desc": "+1 defence, +1 defence per walls",
	},
	"tax_collectors": {
		"name": "Tax Collectors", "tradition": "Builders", "tags": ["storage"], "rarity": "common",
		"effects": [{"stat": "materials_flat", "add": 0.15}, {"stat": "loot", "add": -5}],
		"desc": "+0.15 materials/s, -5 loot",
	},
	"cisterns": {
		"name": "Cisterns", "tradition": "Builders", "tags": ["storage", "water"], "rarity": "common",
		"effects": [{"stat": "upkeep_mult", "add": -0.06}, {"stat": "housing", "add": 4}],
		"desc": "-6% upkeep, +4 housing",
	},
	"deep_quarries": {
		"name": "Deep Quarries", "tradition": "Builders", "tags": ["stone"], "rarity": "common",
		"effects": [{"stat": "materials_flat", "add": 0.12}, {"stat": "yield_hills", "add": 0.5}],
		"desc": "+0.12 materials/s, hills sites +50%",
	},
	"giants_foundations": {
		"name": "The Giants' Foundations", "tradition": "Builders", "tags": ["walls", "myth"], "rarity": "rare",
		"effects": [{"stat": "defence", "add": 4}, {"stat": "defence", "per_tag": "walls", "add": 1}],
		"desc": "+4 defence, +1 defence per walls",
	},
	# Doctrines
	"open_sky": {
		"name": "Doctrine of the Open Sky", "tradition": "Herders", "tags": ["mounted", "herd"], "rarity": "doctrine",
		"effects": [{"stat": "food_mult", "add": 0.1}, {"stat": "might", "per_tag": "mounted", "add": 2}, {"stat": "outpost_cost_mult", "add": -0.3}],
		"desc": "+10% food, +2 might per mounted, outposts -30%",
	},
	"way_of_the_wolf": {
		"name": "The Way of the Wolf", "tradition": "Raiders", "tags": ["war", "loot"], "rarity": "doctrine",
		"effects": [{"stat": "might", "per_tag": "war", "add": 2}, {"stat": "might", "per_tag": "loot", "add": 1}, {"stat": "loot", "add": 10}, {"stat": "defence", "add": -2}],
		"desc": "+2 might per war, +1 per loot, +10 loot, -2 defence",
	},
	"granary_fortress": {
		"name": "The Granary-Fortress", "tradition": "Builders", "tags": ["storage", "walls"], "rarity": "doctrine",
		"effects": [{"stat": "defence", "add": 4}, {"stat": "housing", "add": 6}, {"stat": "upkeep_mult", "add": -0.1}],
		"desc": "+4 defence, +6 housing, -10% upkeep",
	},
}


static func is_known_stat(stat_name: String) -> bool:
	if stat_name in STATS:
		return true
	return stat_name.begins_with("yield_") and SITE_KINDS.has(stat_name.substr(6))
