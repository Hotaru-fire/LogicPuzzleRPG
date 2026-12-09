extends Node

signal health_changed(current_hp: int, maximum_hp: int)

const DEFAULT_MAX_HP := 200
const LEGACY_DUNGEON_MAIN_SCENE := "res://scenes/maps/levels/dungeon_1.tscn"
const DUNGEON_MAIN_SCENE := "res://scenes/maps/levels/Floor 1/current_level.tscn"
const DUNGEON_FLOOR_SCENE := "res://scenes/maps/levels/Floor 1/dungeon_1_floor.tscn"
const DUNGEON_ROOM_DIRECTORY := "res://scenes/maps/levels/Floor 1/rooms/"
const DUNGEON_FLOOR2_ROOM_DIRECTORY := "res://scenes/maps/levels/Floor 2/rooms/"
const DUNGEON_FLOOR3_ROOM_DIRECTORY := "res://scenes/maps/levels/Floor 3/"

var player_name: String = ""
var selected_character: int = 0

var has_save_data: bool = false
var saved_position: Vector2 = Vector2.ZERO
var saved_hp: int = 0
var saved_mana: int = 0

var saved_max_hp: int = 200
var current_hp: int = DEFAULT_MAX_HP
var current_max_hp: int = DEFAULT_MAX_HP
var saved_attack: int = 30
var saved_defense: int = 10

var saved_current_scene: String = "res://scenes/maps/world.tscn"
var saved_boss_completed: bool = false

var saved_inventory: String = "[]"
var saved_equipment: String = "{}"


func normalize_scene_path(scene_path: String) -> String:
	if scene_path == LEGACY_DUNGEON_MAIN_SCENE:
		return DUNGEON_MAIN_SCENE
	return scene_path


func is_dungeon_floor_scene(scene_path: String) -> bool:
	var normalized_path := normalize_scene_path(scene_path)
	if normalized_path == DUNGEON_FLOOR_SCENE:
		return true
	var is_room := (
		normalized_path.begins_with(DUNGEON_ROOM_DIRECTORY)
		or normalized_path.begins_with(DUNGEON_FLOOR2_ROOM_DIRECTORY)
		or normalized_path.begins_with(DUNGEON_FLOOR3_ROOM_DIRECTORY)
	)
	return (
		is_room
		and normalized_path.ends_with(".tscn")
		and not normalized_path.contains("..")
		and ResourceLoader.exists(normalized_path)
	)


func set_health(value: int, maximum: int) -> void:
	var next_maximum := maxi(maximum, 1)
	var next_hp := clampi(value, 0, next_maximum)
	var changed := (
		next_hp != current_hp
		or next_maximum != current_max_hp
	)

	current_max_hp = next_maximum
	current_hp = next_hp
	saved_max_hp = next_maximum
	saved_hp = next_hp

	if changed:
		health_changed.emit(current_hp, current_max_hp)


func set_current_hp(value: int) -> void:
	set_health(value, current_max_hp)


func set_max_hp(value: int) -> void:
	set_health(current_hp, value)


func reset_health() -> void:
	set_health(DEFAULT_MAX_HP, DEFAULT_MAX_HP)


# ---------------------------------------------------------------------------
# EQUIPMENT & INVENTORY
# The API already persists both JSON strings (player_equipment / player_inventory).
# ---------------------------------------------------------------------------
const EQUIPMENT_CATALOG = preload("res://scripts/equipment/equipment_catalog.gd")
const ACCESSORY_SLOTS: Array[String] = [
	"accessory_1", "accessory_2", "accessory_3", "accessory_4"
]

## Bonuses already folded into saved_attack / saved_defense / max HP.
var _applied_equipment_bonus := {"attack": 0, "defense": 0, "max_hp": 0}


func get_equipment() -> Dictionary:
	var parsed: Variant = JSON.parse_string(saved_equipment)
	return parsed if parsed is Dictionary else {}


func set_equipment(value: Dictionary) -> void:
	saved_equipment = JSON.stringify(value)


func get_inventory() -> Array:
	var parsed: Variant = JSON.parse_string(saved_inventory)
	return parsed if parsed is Array else []


func set_inventory(value: Array) -> void:
	saved_inventory = JSON.stringify(value)


func _item_id_of(entry: Variant) -> String:
	if entry is Dictionary:
		return str(entry.get("item_id", ""))
	return str(entry)


## Total stat bonus of the equipped accessories.
func equipment_bonus(equipment: Dictionary) -> Dictionary:
	var total := {"attack": 0, "defense": 0, "max_hp": 0}
	for slot in equipment:
		var item := EQUIPMENT_CATALOG.get_item(_item_id_of(equipment[slot]))
		if item.is_empty():
			continue
		var bonus: Dictionary = item.get("bonus", {})
		for key in total:
			total[key] += int(bonus.get(key, 0))
	return total


## Aggregated passive effects of the equipped accessories. Recomputed from the
## equipment data, so unequipping an item removes its passive automatically.
func get_passive_totals() -> Dictionary:
	var totals := {
		"first_hit_reduction": 0.0,
		"timer_bonus": 0.0,
		"dodge_chance": 0.0,
		"never_cools_bonus": 0.0,
		"never_cools_min_time": 2.0,
		"wounded_heal": 0.0,
		"wounded_threshold": 0.3,
		"lifesteal": 0.0,
		"sanctum_flame": 0.0,
		"sanctum_flame_turns": 0,
	}

	var equipment := get_equipment()
	for slot in equipment:
		var item := EQUIPMENT_CATALOG.get_item(_item_id_of(equipment[slot]))
		var passive_id := str(item.get("passive", ""))
		if passive_id.is_empty():
			continue
		var passive := EQUIPMENT_CATALOG.get_passive(passive_id)
		if passive.is_empty():
			continue
		var value := float(passive.get("value", 0.0))
		match passive_id:
			"careless_blows":
				totals["first_hit_reduction"] += value
			"steady_heart":
				totals["timer_bonus"] += value
			"between_torchlight":
				totals["dodge_chance"] += value
			"never_cools":
				totals["never_cools_bonus"] += value
				totals["never_cools_min_time"] = float(
					passive.get("min_time_left", 2.0)
				)
			"beats_when_wounded":
				totals["wounded_heal"] += value
				totals["wounded_threshold"] = float(
					passive.get("threshold", 0.3)
				)
			"hungry_edge":
				totals["lifesteal"] += value
				totals["timer_bonus"] -= float(
					passive.get("timer_penalty", 1.0)
				)
			"sanctum_flame":
				totals["sanctum_flame"] += value
				totals["sanctum_flame_turns"] = int(
					passive.get("turns", 3)
				)

	# Same-type passives stack, but total dodge is capped at 25%.
	totals["dodge_chance"] = minf(float(totals["dodge_chance"]), 0.25)
	totals["first_hit_reduction"] = clampf(
		float(totals["first_hit_reduction"]), 0.0, 0.9
	)
	return totals


## Applies the difference between the equipped set and what the saved stats
## already include. Called after every equip / unequip.
func refresh_equipment_stats() -> void:
	var total := equipment_bonus(get_equipment())
	var attack_diff := int(total["attack"]) - int(_applied_equipment_bonus["attack"])
	var defense_diff := int(total["defense"]) - int(_applied_equipment_bonus["defense"])
	var hp_diff := int(total["max_hp"]) - int(_applied_equipment_bonus["max_hp"])
	if attack_diff == 0 and defense_diff == 0 and hp_diff == 0:
		return

	saved_attack = maxi(saved_attack + attack_diff, 0)
	saved_defense = maxi(saved_defense + defense_diff, 0)
	var next_max := maxi(current_max_hp + hp_diff, 1)
	set_health(mini(current_hp + maxi(hp_diff, 0), next_max), next_max)
	_applied_equipment_bonus = total


## After loading a save the stats already include equipment bonuses: remember
## them without adding them a second time.
func prime_equipment_bonus() -> void:
	_applied_equipment_bonus = equipment_bonus(get_equipment())


func add_to_inventory(item_id: String) -> void:
	var inventory := get_inventory()
	inventory.append({"item_id": item_id})
	set_inventory(inventory)


func owns_item(item_id: String) -> bool:
	for entry in get_inventory():
		if _item_id_of(entry) == item_id:
			return true
	return false


## Equips an owned accessory into a free slot (or the given slot index).
func equip_accessory(item_id: String, slot_index := -1) -> bool:
	var inventory := get_inventory()
	var inventory_index := -1
	for index in inventory.size():
		if _item_id_of(inventory[index]) == item_id:
			inventory_index = index
			break
	if inventory_index < 0:
		return false

	var equipment := get_equipment()
	var slot := ""
	if slot_index >= 0 and slot_index < ACCESSORY_SLOTS.size():
		slot = ACCESSORY_SLOTS[slot_index]
	else:
		for candidate in ACCESSORY_SLOTS:
			if not equipment.has(candidate):
				slot = candidate
				break
	if slot.is_empty():
		return false

	# Swap out whatever was there.
	if equipment.has(slot):
		inventory.append(equipment[slot])
	equipment[slot] = inventory[inventory_index]
	inventory.remove_at(inventory_index)
	set_equipment(equipment)
	set_inventory(inventory)
	refresh_equipment_stats()
	return true


func unequip_accessory(slot: String) -> bool:
	var equipment := get_equipment()
	if not equipment.has(slot):
		return false
	var inventory := get_inventory()
	inventory.append(equipment[slot])
	equipment.erase(slot)
	set_equipment(equipment)
	set_inventory(inventory)
	refresh_equipment_stats()
	return true
