extends RefCounted
## Static definitions of every accessory the player can equip.
## Accessories give flat stat bonuses while equipped (4 slots).

const SLOT_COUNT := 4

## Every passive in one place so the values can be tweaked here.
## Items reference a passive by id; the numbers live only in this table.
const PASSIVES := {
	"careless_blows": {
		"name": "Careless Blows",
		"description": "The first hit each battle deals 50% less damage.",
		"value": 0.5,
	},
	"steady_heart": {
		"name": "Steady Heart",
		"description": "+1.5 seconds on the rune combo timer.",
		"value": 1.5,
	},
	"between_torchlight": {
		"name": "Between Torchlight",
		"description": "10% chance to completely dodge an enemy attack.",
		"value": 0.10,
	},
	"never_cools": {
		"name": "Never Cools",
		"description": "Rune combo finished with 2+ seconds left deals +20% damage.",
		"value": 0.20,
		"min_time_left": 2.0,
	},
	"beats_when_wounded": {
		"name": "Beats When Wounded",
		"description": "Once per battle: below 30% HP, heal 15% of max HP.",
		"value": 0.15,
		"threshold": 0.30,
	},
	"hungry_edge": {
		"name": "Hungry Edge",
		"description": "Heal 15% of damage dealt, but rune timers are 1s shorter.",
		"value": 0.15,
		"timer_penalty": 1.0,
	},
	"sanctum_flame": {
		"name": "Sanctum Flame",
		"description": "Attacks burn the enemy for 40% ATK for 3 turns.",
		"value": 0.40,
		"turns": 3,
	},
}

const ITEMS := {
	"iron_ring": {
		"name": "Iron Ring",
		"description": "A plain band of cold iron.",
		"price": 80,
		"bonus": {"attack": 3},
		"icon": "ring",
		"color": Color(0.65, 0.7, 0.8),
	},
	"guard_charm": {
		"name": "Guard Charm",
		"description": "A ward against careless blows.",
		"price": 90,
		"bonus": {"defense": 3},
		"passive": "careless_blows",
		"icon": "charm",
		"color": Color(0.35, 0.75, 0.7),
	},
	"vitality_pendant": {
		"name": "Vitality Pendant",
		"description": "Warm to the touch. It steadies the heart.",
		"price": 120,
		"bonus": {"max_hp": 25},
		"passive": "steady_heart",
		"icon": "amulet",
		"color": Color(0.4, 0.85, 0.45),
	},
	"ember_ring": {
		"name": "Ember Ring",
		"description": "A coal that never cools.",
		"price": 180,
		"bonus": {"attack": 5},
		"passive": "never_cools",
		"icon": "ring",
		"color": Color(1.0, 0.45, 0.12),
	},
	"shadow_cloak": {
		"name": "Shadow Cloak",
		"description": "Stitched from the dark between torchlight.",
		"price": 170,
		"bonus": {"defense": 5},
		"passive": "between_torchlight",
		"icon": "cloak",
		"color": Color(0.55, 0.35, 0.8),
	},
	"heart_locket": {
		"name": "Heart Locket",
		"description": "It beats softly when the hero is wounded.",
		"price": 200,
		"bonus": {"max_hp": 40},
		"passive": "beats_when_wounded",
		"icon": "locket",
		"color": Color(0.95, 0.4, 0.6),
	},
	"demon_ring": {
		"name": "Demon Ring",
		"description": "Crimson stone, hungry edge.",
		"price": 260,
		"bonus": {"attack": 4, "defense": 2},
		"passive": "hungry_edge",
		"icon": "ring",
		"color": Color(0.85, 0.15, 0.2),
	},
	"hellforged_amulet": {
		"name": "Hellforged Amulet",
		"description": "Forged where the Sanctum's fire never dies.",
		"price": 350,
		"bonus": {"attack": 6, "max_hp": 30},
		"passive": "sanctum_flame",
		"icon": "amulet",
		"color": Color(1.0, 0.65, 0.15),
	},
}


static func get_item(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})


static func get_passive(passive_id: String) -> Dictionary:
	return PASSIVES.get(passive_id, {})


## "Careless Blows: the first hit..." for the UI, or "" when there is none.
static func passive_text(item_id: String) -> String:
	var passive_id := str(get_item(item_id).get("passive", ""))
	if passive_id.is_empty():
		return ""
	var passive := get_passive(passive_id)
	if passive.is_empty():
		return ""
	return "%s: %s" % [
		str(passive.get("name", "")),
		str(passive.get("description", "")),
	]


static func has_item(item_id: String) -> bool:
	return ITEMS.has(item_id)


static func all_items() -> Array:
	var ids: Array = ITEMS.keys()
	ids.sort()
	return ids


## Everything the merchant sells.
static func shop_stock() -> Array:
	return all_items()


## Human-readable bonus text, e.g. "+4 ATK  +2 DEF".
static func describe_bonus(bonus: Dictionary) -> String:
	var parts: PackedStringArray = []
	if int(bonus.get("attack", 0)) != 0:
		parts.append("+%d ATK" % int(bonus["attack"]))
	if int(bonus.get("defense", 0)) != 0:
		parts.append("+%d DEF" % int(bonus["defense"]))
	if int(bonus.get("max_hp", 0)) != 0:
		parts.append("+%d HP" % int(bonus["max_hp"]))
	return "  ".join(parts)
