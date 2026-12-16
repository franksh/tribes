## All content and tuning for prototype v2. Pure data plus a few static helpers.
extends RefCounted

const MAP_W := 80
const MAP_H := 50

# --- Tuning ---
const YEARS := 12
const ACTIONS_PER_SPRING := 3
const CAPITAL_SLOTS := 6
const MAX_LEVEL := 3
const START_POP := 20
const GROWTH_PER_POINT := 0.012
const LOSS_PER_POINT := 0.25
const MINOR_SCALE := 1.2  # minor winters get this much harder each year
const FOUNDING_YEARS := [1, 4, 7, 10]
const OFFER_COUNT := 3
const EPIC_WEIGHT := 14.0

const PILLARS := ["might", "plenty", "craft", "faith"]
const PILLAR_NAMES := {"might": "Might", "plenty": "Plenty", "craft": "Craft", "faith": "Faith"}
const GROWTH_TEXT := {
	"might": "defeated clansfolk join you",
	"plenty": "children are born",
	"craft": "traders and craftsfolk settle",
	"faith": "pilgrims arrive",
}
const KEYWORDS := ["Stone", "Fields", "Herds", "Shrines", "Warbands", "Workshops"]

# --- Sites ---
const SITE_KINDS := {
	"forest": {"name": "Deep Forest", "place": "the Deep Forest", "ring": 1, "pillars": {"craft": 2},
		"outpost_buildings": ["woodworks", "hunting_lodge", "wayshrine"], "desc": "Timber and game. Craft +2."},
	"river": {"name": "Silver River", "place": "the Silver River", "ring": 1, "pillars": {"plenty": 2},
		"outpost_buildings": ["ford", "wayshrine"], "desc": "Fish and rich silt. Plenty +2."},
	"meadow": {"name": "Green Meadow", "place": "the Green Meadows", "ring": 1, "pillars": {"plenty": 1, "might": 1},
		"outpost_buildings": ["horse_yards", "hunting_lodge", "wayshrine"], "desc": "Grass for herds and hunters. Plenty +1, Might +1."},
	"iron_hills": {"name": "Iron Hills", "place": "the Iron Hills", "ring": 2, "pillars": {"craft": 3},
		"outpost_buildings": ["quarry", "wayshrine"], "desc": "Ore and stone. Craft +3."},
	"steppe": {"name": "Red Steppe", "place": "the Red Steppe", "ring": 2, "pillars": {"might": 3},
		"outpost_buildings": ["horse_yards", "hunting_lodge", "wayshrine"], "desc": "Wild horse herds. Might +3."},
	"marsh": {"name": "Misty Marsh", "place": "the Misty Marsh", "ring": 2, "pillars": {"faith": 2, "plenty": 1},
		"outpost_buildings": ["reed_weirs", "wayshrine"], "desc": "Omens in the fog. Faith +2, Plenty +1."},
	"sacred_grove": {"name": "Sacred Grove", "place": "the Sacred Grove", "ring": 3, "pillars": {"faith": 5}, "wonder": true,
		"outpost_buildings": ["grove_altar"], "desc": "Where the gods walk. Faith +5."},
	"gold_seam": {"name": "Gold Seam", "place": "the Gold Seam", "ring": 3, "pillars": {"craft": 5}, "wonder": true,
		"outpost_buildings": ["gold_mine"], "desc": "A vein of gold in the rock. Craft +5."},
	"giants_ruins": {"name": "Giants' Ruins", "place": "the Giants' Ruins", "ring": 3, "pillars": {"might": 3, "craft": 3}, "wonder": true,
		"outpost_buildings": ["giants_hall"], "desc": "Walls no human hand raised. Might +3, Craft +3."},
	"mother_river": {"name": "Mother River", "place": "the Mother River", "ring": 3, "pillars": {"plenty": 5}, "wonder": true,
		"outpost_buildings": ["floodplain_farms"], "desc": "The river that feeds the world. Plenty +5."},
}

# --- Buildings ---
# where: "capital" and/or site kind ids. levels[i].pillars is the total at level i+1.
# requires: card id that unlocks it ("" = always available).
const BUILDINGS := {
	"granary": {"name": "Granary", "keyword": "Fields", "where": ["capital"], "requires": "",
		"levels": [{"pillars": {"plenty": 2}}, {"pillars": {"plenty": 3}}, {"pillars": {"plenty": 5}}],
		"desc": "Stores the harvest."},
	"herd_pens": {"name": "Herd Pens", "keyword": "Herds", "where": ["capital"], "requires": "",
		"levels": [{"pillars": {"plenty": 1, "might": 2}}, {"pillars": {"plenty": 2, "might": 3}}, {"pillars": {"plenty": 3, "might": 4}}],
		"desc": "Cattle for milk and war."},
	"barracks": {"name": "Barracks", "keyword": "Warbands", "where": ["capital"], "requires": "",
		"levels": [{"pillars": {"might": 3}}, {"pillars": {"might": 6}}, {"pillars": {"might": 9}}],
		"desc": "Where the warbands train."},
	"temple": {"name": "Temple", "keyword": "Shrines", "where": ["capital"], "requires": "",
		"levels": [{"pillars": {"faith": 2}}, {"pillars": {"faith": 3}}, {"pillars": {"faith": 5}}],
		"desc": "A house for the patron."},
	"smithy": {"name": "Smithy", "keyword": "Workshops", "where": ["capital"], "requires": "",
		"levels": [{"pillars": {"craft": 2}}, {"pillars": {"craft": 4}}, {"pillars": {"craft": 6}}],
		"desc": "Copper, tools, trinkets."},
	"stonecutters": {"name": "Stonecutters' Yard", "keyword": "Stone", "where": ["capital"], "requires": "",
		"levels": [{"pillars": {"craft": 2}}, {"pillars": {"craft": 3}}, {"pillars": {"craft": 5}}],
		"desc": "Dressed stone for walls and altars."},
	"market": {"name": "Market Square", "keyword": "Workshops", "where": ["capital"], "requires": "",
		"levels": [{"pillars": {"craft": 1, "plenty": 1}}, {"pillars": {"craft": 2, "plenty": 2}}, {"pillars": {"craft": 3, "plenty": 3}}],
		"desc": "Goods and gossip change hands."},
	"bronze_foundry": {"name": "Bronze Foundry", "keyword": "Workshops", "where": ["capital"], "requires": "bronze_working",
		"levels": [{"pillars": {"craft": 3, "might": 1}}, {"pillars": {"craft": 5, "might": 2}}, {"pillars": {"craft": 8, "might": 3}}],
		"desc": "Tin and copper become bronze."},
	"oracle": {"name": "Oracle Cave", "keyword": "Shrines", "where": ["capital"], "requires": "cave_oracle",
		"levels": [{"pillars": {"faith": 3}}, {"pillars": {"faith": 5}}, {"pillars": {"faith": 8}}],
		"desc": "A voice answers from the dark."},
	"megalith": {"name": "Great Megalith", "keyword": "Stone", "where": ["capital"], "requires": "megalith_builders",
		"levels": [{"pillars": {"faith": 2, "craft": 1}}, {"pillars": {"faith": 3, "craft": 2}}, {"pillars": {"faith": 4, "craft": 4}}],
		"desc": "A ring of standing stones."},
	"chariot_works": {"name": "Chariot Works", "keyword": "Warbands", "where": ["capital"], "requires": "chariot_makers",
		"levels": [{"pillars": {"might": 3}}, {"pillars": {"might": 6}}, {"pillars": {"might": 10}}],
		"desc": "Fast war chariots."},
	"quarry": {"name": "Quarry", "keyword": "Stone", "where": ["iron_hills"], "requires": "",
		"levels": [{"pillars": {"craft": 2}}, {"pillars": {"craft": 4}}, {"pillars": {"craft": 6}}],
		"desc": "Stone cut straight from the hills."},
	"woodworks": {"name": "Woodworks", "keyword": "Workshops", "where": ["forest"], "requires": "",
		"levels": [{"pillars": {"craft": 2}}, {"pillars": {"craft": 3}}, {"pillars": {"craft": 5}}],
		"desc": "Carts, bows and beams."},
	"ford": {"name": "Ford and Fish Weirs", "keyword": "Fields", "where": ["river"], "requires": "",
		"levels": [{"pillars": {"plenty": 2}}, {"pillars": {"plenty": 3}}, {"pillars": {"plenty": 5}}],
		"desc": "Fish traps and irrigated plots."},
	"reed_weirs": {"name": "Reed Gardens", "keyword": "Fields", "where": ["marsh"], "requires": "",
		"levels": [{"pillars": {"plenty": 2}}, {"pillars": {"plenty": 3, "faith": 1}}, {"pillars": {"plenty": 4, "faith": 2}}],
		"desc": "Rice-like reeds grown in the fog."},
	"horse_yards": {"name": "Horse Yards", "keyword": "Herds", "where": ["steppe", "meadow"], "requires": "",
		"levels": [{"pillars": {"might": 3}}, {"pillars": {"might": 5}}, {"pillars": {"might": 7}}],
		"desc": "Breaking and breeding horses."},
	"hunting_lodge": {"name": "Hunting Lodge", "keyword": "Warbands", "where": ["forest", "meadow", "steppe"], "requires": "",
		"levels": [{"pillars": {"might": 2}}, {"pillars": {"might": 4}}, {"pillars": {"might": 6}}],
		"desc": "Hunters who also fight."},
	"wayshrine": {"name": "Wayshrine", "keyword": "Shrines", "where": ["forest", "river", "meadow", "iron_hills", "steppe", "marsh"], "requires": "",
		"levels": [{"pillars": {"faith": 1}}, {"pillars": {"faith": 2}}, {"pillars": {"faith": 3}}],
		"desc": "A small shrine on the road."},
	"grove_altar": {"name": "Grove Altar", "keyword": "Shrines", "where": ["sacred_grove"], "requires": "",
		"levels": [{"pillars": {"faith": 3}}, {"pillars": {"faith": 5}}, {"pillars": {"faith": 8}}],
		"desc": "An altar under the oldest oak."},
	"gold_mine": {"name": "Gold Mine", "keyword": "Workshops", "where": ["gold_seam"], "requires": "",
		"levels": [{"pillars": {"craft": 4}}, {"pillars": {"craft": 7}}, {"pillars": {"craft": 10}}],
		"desc": "Gold for jewellers and kings."},
	"giants_hall": {"name": "Giants' Hall", "keyword": "Stone", "where": ["giants_ruins"], "requires": "",
		"levels": [{"pillars": {"might": 2, "craft": 2}}, {"pillars": {"might": 3, "craft": 3}}, {"pillars": {"might": 5, "craft": 5}}],
		"desc": "Your warriors feast in a giant's hall."},
	"floodplain_farms": {"name": "Floodplain Farms", "keyword": "Fields", "where": ["mother_river"], "requires": "",
		"levels": [{"pillars": {"plenty": 4}}, {"pillars": {"plenty": 6}}, {"pillars": {"plenty": 9}}],
		"desc": "The river renews the soil every spring."},
}

# --- Cards ---
# pillar: affinity ("" none). keyword / site: optional affinity. requires: see Game.requirements_met.
const CARDS := {
	# Keyword synergy (commons)
	"flint_knappers": {"name": "Flint Knappers", "rarity": "common", "pillar": "craft", "keyword": "Stone",
		"effects": [{"stat": "craft", "per_keyword": "Stone", "add": 1}],
		"text": "Each level of every [kw]Stone[/kw] building gives +1 Craft."},
	"good_soil": {"name": "Good Soil", "rarity": "common", "pillar": "plenty", "keyword": "Fields",
		"effects": [{"stat": "plenty", "per_keyword": "Fields", "add": 1}],
		"text": "Each level of every [kw]Fields[/kw] building gives +1 Plenty."},
	"horse_whisperers": {"name": "Horse Whisperers", "rarity": "common", "pillar": "might", "keyword": "Herds",
		"effects": [{"stat": "might", "per_keyword": "Herds", "add": 1}],
		"text": "Each level of every [kw]Herds[/kw] building gives +1 Might."},
	"votive_offerings": {"name": "Votive Offerings", "rarity": "common", "pillar": "faith", "keyword": "Shrines",
		"effects": [{"stat": "faith", "per_keyword": "Shrines", "add": 1}],
		"text": "Each level of every [kw]Shrines[/kw] building gives +1 Faith."},
	"drilled_spears": {"name": "Drilled Spears", "rarity": "common", "pillar": "might", "keyword": "Warbands",
		"effects": [{"stat": "might", "per_keyword": "Warbands", "add": 1}],
		"text": "Each level of every [kw]Warbands[/kw] building gives +1 Might."},
	"potters_wheel": {"name": "Potter's Wheel", "rarity": "common", "pillar": "craft", "keyword": "Workshops",
		"effects": [{"stat": "craft", "per_keyword": "Workshops", "add": 1}],
		"text": "Each level of every [kw]Workshops[/kw] building gives +1 Craft."},
	# Site synergy (commons)
	"river_blessing": {"name": "River Blessing", "rarity": "common", "pillar": "plenty", "site": "river",
		"effects": [{"stat": "plenty", "per_site": "river", "add": 2}],
		"text": "Each Silver River outpost gives +2 Plenty."},
	"hill_prospectors": {"name": "Hill Prospectors", "rarity": "common", "pillar": "craft", "site": "iron_hills",
		"effects": [{"stat": "site_mult_iron_hills", "add": 1.0}],
		"text": "Iron Hills outposts give double."},
	"horse_clans": {"name": "Horse Clans", "rarity": "common", "pillar": "might", "site": "steppe",
		"effects": [{"stat": "site_mult_steppe", "add": 1.0}],
		"text": "Red Steppe outposts give double."},
	"woodland_lore": {"name": "Woodland Lore", "rarity": "common", "pillar": "craft", "site": "forest",
		"effects": [{"stat": "site_mult_forest", "add": 1.0}],
		"text": "Deep Forest outposts give double."},
	"fen_wisdom": {"name": "Fen Wisdom", "rarity": "common", "pillar": "faith", "site": "marsh",
		"effects": [{"stat": "site_mult_marsh", "add": 1.0}],
		"text": "Misty Marsh outposts give double."},
	# Winter weights (commons)
	"stored_grain": {"name": "Stored Grain", "rarity": "common", "pillar": "plenty",
		"effects": [{"stat": "plenty", "add": 1}, {"stat": "weight_plenty_in_hungry", "add": 1.0}],
		"text": "+1 Plenty. In hungry winters, Plenty counts one more time."},
	"warding_fires": {"name": "Warding Fires", "rarity": "common", "pillar": "faith",
		"effects": [{"stat": "faith", "add": 1}, {"stat": "weight_faith_in_plague", "add": 1.0}],
		"text": "+1 Faith. In plague winters, Faith counts one more time."},
	"gift_baskets": {"name": "Gift Baskets", "rarity": "common", "pillar": "craft",
		"effects": [{"stat": "craft", "add": 1}, {"stat": "weight_craft_in_tribute", "add": 1.0}],
		"text": "+1 Craft. When tribute is demanded, Craft counts one more time."},
	"war_dances": {"name": "War Dances", "rarity": "common", "pillar": "might",
		"effects": [{"stat": "might", "add": 1}, {"stat": "weight_might_in_raiding", "add": 1.0}],
		"text": "+1 Might. Against raiding parties, Might counts one more time."},
	# Growth (commons)
	"captive_clans": {"name": "Captive Clans", "rarity": "common", "pillar": "might",
		"effects": [{"stat": "growth_might", "add": 1.0}],
		"text": "Conquest brings twice as many clansfolk into your tribe each spring."},
	"midwives": {"name": "Wise Midwives", "rarity": "common", "pillar": "plenty",
		"effects": [{"stat": "growth_plenty", "add": 1.0}],
		"text": "Twice as many children are born each spring."},
	"caravan_roads": {"name": "Caravan Roads", "rarity": "common", "pillar": "craft",
		"effects": [{"stat": "growth_craft", "add": 1.0}],
		"text": "Twice as many traders settle each spring."},
	"pilgrim_roads": {"name": "Pilgrim Roads", "rarity": "common", "pillar": "faith",
		"effects": [{"stat": "growth_faith", "add": 1.0}],
		"text": "Twice as many pilgrims arrive each spring."},
	# Flat (commons)
	"ancestral_oaths": {"name": "Ancestral Oaths", "rarity": "common", "pillar": "",
		"effects": [{"stat": "might", "add": 1}, {"stat": "faith", "add": 1}],
		"text": "+1 Might and +1 Faith."},
	"first_tools": {"name": "Sharper Tools", "rarity": "common", "pillar": "",
		"effects": [{"stat": "craft", "add": 1}, {"stat": "plenty", "add": 1}],
		"text": "+1 Craft and +1 Plenty."},
	# Rares
	"quarry_masters": {"name": "Quarry Masters", "rarity": "rare", "pillar": "craft", "keyword": "Stone", "site": "iron_hills",
		"effects": [{"stat": "craft", "per_keyword": "Stone", "add": 2}, {"stat": "site_mult_iron_hills", "add": 1.0}],
		"text": "Each level of every [kw]Stone[/kw] building gives +2 Craft. Iron Hills outposts give double."},
	"cattle_kings": {"name": "Cattle Kings", "rarity": "rare", "pillar": "plenty", "keyword": "Herds",
		"effects": [{"stat": "might", "per_keyword": "Herds", "add": 1}, {"stat": "plenty", "per_keyword": "Herds", "add": 1}],
		"text": "Each level of every [kw]Herds[/kw] building gives +1 Might and +1 Plenty."},
	"great_festival": {"name": "The Great Festival", "rarity": "rare", "pillar": "faith", "keyword": "Shrines",
		"effects": [{"stat": "plenty", "per_keyword": "Shrines", "add": 1}, {"stat": "growth_faith", "add": 0.5}],
		"text": "Each level of every [kw]Shrines[/kw] building gives +1 Plenty. Pilgrims come in 50% greater numbers."},
	"bronze_working": {"name": "Secret of Bronze", "rarity": "rare", "pillar": "craft", "keyword": "Workshops",
		"effects": [{"stat": "unlock", "building": "bronze_foundry"}, {"stat": "craft", "add": 2}],
		"text": "Unlocks the Bronze Foundry ([kw]Workshops[/kw]). +2 Craft."},
	"cave_oracle": {"name": "The Cave Oracle", "rarity": "rare", "pillar": "faith", "keyword": "Shrines",
		"effects": [{"stat": "unlock", "building": "oracle"}, {"stat": "faith", "add": 2}],
		"text": "Unlocks the Oracle Cave ([kw]Shrines[/kw]). +2 Faith."},
	"megalith_builders": {"name": "Megalith Builders", "rarity": "rare", "pillar": "faith", "keyword": "Stone",
		"effects": [{"stat": "unlock", "building": "megalith"}, {"stat": "faith", "per_keyword": "Stone", "add": 1}],
		"text": "Unlocks the Great Megalith ([kw]Stone[/kw]). Each level of every [kw]Stone[/kw] building gives +1 Faith."},
	"chariot_makers": {"name": "Chariot Makers", "rarity": "rare", "pillar": "might", "keyword": "Warbands",
		"effects": [{"stat": "unlock", "building": "chariot_works"}, {"stat": "might", "add": 2}],
		"text": "Unlocks the Chariot Works ([kw]Warbands[/kw]). +2 Might."},
	"far_traders": {"name": "Far Traders", "rarity": "rare", "pillar": "craft",
		"effects": [{"stat": "craft", "per_outposts": 1, "add": 1.5}],
		"text": "Each outpost you hold gives +1.5 Craft."},
	"warlords_oath": {"name": "Warlord's Oath", "rarity": "rare", "pillar": "might",
		"effects": [{"stat": "might", "per_outposts": 1, "add": 2}, {"stat": "weight_might_in_raiding", "add": 1.0}],
		"text": "Each outpost you hold gives +2 Might. Against raiding parties, Might counts one more time."},
	"far_pilgrims": {"name": "Pilgrims of Far Places", "rarity": "rare", "pillar": "faith",
		"effects": [{"stat": "faith", "per_wonders": 1, "add": 3}, {"stat": "craft", "per_wonders": 1, "add": 2}],
		"text": "Each wonder you hold gives +3 Faith and +2 Craft."},
	"elders_counsel": {"name": "Elders' Counsel", "rarity": "rare", "pillar": "plenty",
		"effects": [{"stat": "weight_plenty", "add": 0.5}, {"stat": "weight_faith", "add": 0.5}, {"stat": "plenty", "add": 1}],
		"text": "+1 Plenty. In every winter, Plenty and Faith each count half a time more."},
	# Epics
	"jewelled_warbands": {"name": "Jewelled Warbands", "rarity": "epic", "pillar": "might", "keyword": "Warbands",
		"requires": {"might": 8, "craft": 8},
		"effects": [{"stat": "craft", "per_keyword": "Warbands", "add": 2}, {"stat": "might", "per_keyword": "Workshops", "add": 2}],
		"text": "Warriors in gold and bronze. Each level of every [kw]Warbands[/kw] building gives +2 Craft, and each level of every [kw]Workshops[/kw] building gives +2 Might."},
	"harvest_gods": {"name": "Gods of the Harvest", "rarity": "epic", "pillar": "plenty", "keyword": "Fields",
		"requires": {"plenty": 8, "faith": 8},
		"effects": [{"stat": "faith", "per_keyword": "Fields", "add": 2}, {"stat": "plenty", "per_keyword": "Shrines", "add": 2}],
		"text": "The fields are holy. Each level of every [kw]Fields[/kw] building gives +2 Faith, and each level of every [kw]Shrines[/kw] building gives +2 Plenty."},
	"sword_of_the_sun": {"name": "Sword of the Sun", "rarity": "epic", "pillar": "might", "keyword": "Shrines",
		"requires": {"might": 8, "faith": 8},
		"effects": [{"stat": "might", "per_keyword": "Shrines", "add": 2}, {"stat": "weight_faith_in_raiding", "add": 1.0}, {"stat": "growth_might", "add": 0.5}],
		"text": "Holy warriors. Each level of every [kw]Shrines[/kw] building gives +2 Might. Against raiding parties, Faith counts one more time."},
	"temple_of_gold": {"name": "Temple of Gold", "rarity": "epic", "pillar": "faith", "keyword": "Workshops",
		"requires": {"craft": 8, "faith": 8},
		"effects": [{"stat": "faith", "per_keyword": "Workshops", "add": 1}, {"stat": "craft", "per_keyword": "Shrines", "add": 2}, {"stat": "craft", "add": 4}],
		"text": "Jewelled idols. +4 Craft. Each level of every [kw]Workshops[/kw] building gives +1 Faith, and each level of every [kw]Shrines[/kw] building gives +2 Craft."},
	"merchant_princes": {"name": "Merchant Princes", "rarity": "epic", "pillar": "craft", "keyword": "Fields",
		"requires": {"plenty": 8, "craft": 8},
		"effects": [{"stat": "craft", "per_keyword": "Fields", "add": 2}, {"stat": "plenty", "per_keyword": "Workshops", "add": 2}, {"stat": "weight_craft_in_tribute", "add": 1.0}],
		"text": "Grain for gold. Each level of every [kw]Fields[/kw] building gives +2 Craft, and each level of every [kw]Workshops[/kw] building gives +2 Plenty. When tribute is demanded, Craft counts one more time."},
	"giants_foundations": {"name": "Giants' Foundations", "rarity": "epic", "pillar": "might", "keyword": "Stone", "site": "giants_ruins",
		"requires": {"site": "giants_ruins"},
		"effects": [{"stat": "might", "per_keyword": "Stone", "add": 2}, {"stat": "craft", "per_keyword": "Stone", "add": 2}, {"stat": "site_mult_giants_ruins", "add": 1.0}],
		"text": "Build on what the giants left. Each level of every [kw]Stone[/kw] building gives +2 Might and +2 Craft. The Giants' Ruins give double."},
}

# --- Winters ---
# weights: pillar -> 2 (favoured) | 1 | 0.5 (opposed). Minor strength grows by MINOR_SCALE per year.
const WINTERS := {
	"mild": {"name": "A Mild Winter", "desc": "A quiet season. Everything counts a little.", "strength": 8.0, "major": false,
		"weights": {"might": 1.0, "plenty": 1.0, "craft": 1.0, "faith": 1.0}},
	"hungry": {"name": "A Hungry Winter", "desc": "Stores run low. Plenty counts double.", "strength": 8.0, "major": false,
		"weights": {"might": 1.0, "plenty": 2.0, "craft": 1.0, "faith": 1.0}},
	"raiding": {"name": "A Raiding Party", "desc": "Raiders probe your borders. Might counts double.", "strength": 8.0, "major": false,
		"weights": {"might": 2.0, "plenty": 1.0, "craft": 1.0, "faith": 1.0}},
	"tribute": {"name": "A Demand for Tribute", "desc": "A rich neighbour wants gifts. Craft counts double.", "strength": 8.0, "major": false,
		"weights": {"might": 1.0, "plenty": 1.0, "craft": 2.0, "faith": 1.0}},
	"plague": {"name": "A Winter Sickness", "desc": "Fever in the huts. Faith counts double.", "strength": 8.0, "major": false,
		"weights": {"might": 1.0, "plenty": 1.0, "craft": 1.0, "faith": 2.0}},
	"wolves": {"name": "The Winter Wolves", "desc": "Great packs howl at the gates. Might counts double, Craft half.", "major": true,
		"weights": {"might": 2.0, "plenty": 1.0, "craft": 0.5, "faith": 1.0}},
	"famine": {"name": "The Great Famine", "desc": "The harvest failed. Plenty counts double, Might half.",  "major": true,
		"weights": {"might": 0.5, "plenty": 2.0, "craft": 1.0, "faith": 1.0}},
	"tyrant": {"name": "The Bronze Tyrant", "desc": "A tyrant demands tribute in bronze. Craft counts double, Faith half.",  "major": true,
		"weights": {"might": 1.0, "plenty": 1.0, "craft": 2.0, "faith": 0.5}},
	"long_night": {"name": "The Long Night", "desc": "The sun does not return. Faith counts double, Plenty half.",  "major": true,
		"weights": {"might": 1.0, "plenty": 0.5, "craft": 1.0, "faith": 2.0}},
}
# Major winters are shuffled between years 3/6/9/12 per run (see Game.schedule); strength belongs to the slot.
const MAJOR_STRENGTH := {3: 35.0, 6: 95.0, 9: 205.0, 12: 240.0}
const SCHEDULE := {1: "mild", 2: "hungry", 3: "wolves", 4: "raiding", 5: "tribute", 6: "famine",
	7: "plague", 8: "hungry", 9: "tyrant", 10: "raiding", 11: "tribute", 12: "long_night"}

# Key: the two dominant pillars sorted alphabetically, joined by "|".
const PEOPLE_PAIR := {
	"craft|might": "Bronze Smiths", "faith|might": "Sun Warriors", "might|plenty": "Horse Lords",
	"craft|plenty": "Granary Traders", "craft|faith": "Jewel Priests", "faith|plenty": "Harvest Priests",
}


## True when `stat_name` is something Game.stat() understands.
static func stat_valid(stat_name: String) -> bool:
	if stat_name == "unlock" or stat_name in PILLARS:
		return true
	if stat_name.begins_with("site_mult_"):
		return SITE_KINDS.has(stat_name.trim_prefix("site_mult_"))
	if stat_name.begins_with("growth_"):
		return stat_name.trim_prefix("growth_") in PILLARS
	if stat_name.begins_with("weight_"):
		var rest := stat_name.trim_prefix("weight_")
		var parts := rest.split("_in_")
		if parts.size() == 1:
			return rest in PILLARS
		return parts.size() == 2 and parts[0] in PILLARS and WINTERS.has(parts[1])
	return false
