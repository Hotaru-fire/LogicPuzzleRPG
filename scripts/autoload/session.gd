extends Node

signal stats_changed
## Emitted whenever the dungeon difficulty level changes (room cleared).
signal dungeon_level_changed(new_level: int)

## Level-up curve: deliberately slow so the player stays well below the
## level of dungeon enemies, which grow 2 levels per dungeon level.
## Level N costs EXP_BASE_REQUIREMENT + EXP_REQUIREMENT_PER_LEVEL * (N - 1)
## + EXP_REQUIREMENT_QUADRATIC * (N - 1)^2.
const EXP_BASE_REQUIREMENT := 150
const EXP_REQUIREMENT_PER_LEVEL := 100
const EXP_REQUIREMENT_QUADRATIC := 20
const MAX_SAVED_INT := 9223372036854775807
const MAX_COUNTER := 4294967295
const MAX_SIGNED_COUNTER := 2147483647
const MAX_DUNGEON_LEVEL := 10
## Hard level cap shared by the player, enemies and bosses.
const MAX_LEVEL := 15
## Every dungeon-level increase adds two levels to enemies/bosses.
const ENEMY_LEVELS_PER_DUNGEON_LEVEL := 2
const MAX_ENEMY_LEVEL := MAX_LEVEL
const DUNGEON_STAT_INCREASE_PER_LEVEL := 0.1
## cleared_spawns key prefixes for room/floor clear tracking.
const ROOM_CLEARED_PREFIX := "room_cleared:"
const FLOOR_CLEARED_PREFIX := "floor_cleared:"
const PLAYER_MAX_HP_PER_LEVEL := 20
const PLAYER_ATTACK_PER_LEVEL := 5
const PLAYER_DEFENSE_PER_LEVEL := 2

# Balance rewards here; level N requires 150 + 100 * (N - 1) + 20 * (N - 1)^2 EXP.
const NORMAL_MOB_EXP := 20
const NORMAL_MOB_GOLD := 6
const NORMAL_MOB_SCORE := 10
const DUNGEON_ENEMY_EXP := 35
const DUNGEON_ENEMY_GOLD := 10
const DUNGEON_ENEMY_SCORE := 15
## Regular enemies (normal mobs and dungeon enemies) award this many times
## their base EXP. Tuned so a full run through the dungeon reaches roughly
## level 10 by the time the hero meets Nick Beelzebub in the Sanctum.
## Bosses are not affected: they already use BOSS_EXP_MULTIPLIER below.
const ENEMY_EXP_MULTIPLIER := 7
const BOSS_EXP := 150
## Bosses are worth twice the normal boss EXP.
const BOSS_EXP_MULTIPLIER := 2
const BOSS_GOLD := 80
const BOSS_SCORE := 120
const PUZZLE_CLEAR_SCORE := 50
const PUZZLE_SCORE_REFERENCE_SECONDS := 10.0
const PUZZLE_SCORE_PER_SECOND := 5.0
# Puzzle state entries live in cleared_spawns so they persist through the
# existing save/load payload without needing a new database column.
const PUZZLE_STATE_PREFIX := "puzzle_state:"
## Per-area orc kill counters also live in cleared_spawns, e.g.
## "orc_kills:room_d:7".
const ORC_KILL_PREFIX := "orc_kills:"
const ORC_OBJECTIVE_TARGET := 10
# Puzzle score is 50 + 5 * max(10 - clear_seconds, 0), rounded down.
const DEATH_SCREEN_SCENE := preload("res://scenes/main/death_screen.tscn")

var user_id: int = -1
var username: String = ""
var auth_token: String = ""

var selected_character: String = ""
var level: int = 1
var dungeon_level: int = 1
var player_exp: int = 0
var gold: int = 0

var score: int = 0
var mobs_defeated: int = 0
var dungeon_enemies_defeated: int = 0
var bosses_killed: int = 0
var cleared_spawns: Array[String] = []
var floor1_trials_completed: Array[StringName] = []
var tutorial_done := false

var total_deaths: int = 0
var puzzle_clear_time: float = 0.0
var best_puzzle_clear_time: float = 0.0
var first_puzzle_clear_time: float = 0.0
var puzzle_time_improvement: float = 0.0
var puzzles_cleared: int = 0

var playtime_seconds: int = 0
var _unsaved_playtime_msec: int = 0
var _gameplay_time_active := false
var _last_playtime_tick_msec: int = 0
var _exit_save_pending := false
var _death_screen_active := false
var checkpoint_data: Dictionary = {}
var checkpoint_user_id: int = -1
var _last_displayed_playtime_seconds := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_playtime_tick_msec = Time.get_ticks_msec()
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(_on_window_close_requested)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var elapsed_msec := maxi(now - _last_playtime_tick_msec, 0)
	_last_playtime_tick_msec = now

	if (
		_gameplay_time_active
		and not get_tree().paused
		and elapsed_msec > 0
	):
		_add_unsaved_playtime(elapsed_msec)
		var display_seconds := playtime_seconds + int(
			floori(float(_unsaved_playtime_msec) / 1000.0)
		)
		if display_seconds != _last_displayed_playtime_seconds:
			_last_displayed_playtime_seconds = display_seconds
			stats_changed.emit()


func start_gameplay_time() -> void:
	_gameplay_time_active = true
	_last_playtime_tick_msec = Time.get_ticks_msec()


func stop_gameplay_time() -> void:
	_update_playtime_clock()
	_gameplay_time_active = false


func get_playtime_snapshot() -> Dictionary:
	_update_playtime_clock()
	var unsaved_seconds := floori(float(_unsaved_playtime_msec) / 1000.0)
	var additional_seconds := mini(
		unsaved_seconds,
		MAX_SAVED_INT - playtime_seconds
	)
	return {
		"playtime_seconds": playtime_seconds + additional_seconds,
		"unsaved_playtime_msec": _unsaved_playtime_msec
	}


func confirm_playtime_saved(saved_seconds: int, elapsed_snapshot_msec: int) -> void:
	if saved_seconds < playtime_seconds or elapsed_snapshot_msec < 0:
		return

	playtime_seconds = mini(saved_seconds, MAX_SAVED_INT)
	_unsaved_playtime_msec = maxi(
		_unsaved_playtime_msec - elapsed_snapshot_msec,
		0
	)
	stats_changed.emit()


func _update_playtime_clock() -> void:
	var now := Time.get_ticks_msec()
	var elapsed_msec := maxi(now - _last_playtime_tick_msec, 0)
	_last_playtime_tick_msec = now

	if _gameplay_time_active and not get_tree().paused:
		_add_unsaved_playtime(elapsed_msec)


func _on_window_close_requested() -> void:
	if _exit_save_pending:
		return

	if not _gameplay_time_active or not is_logged_in():
		get_tree().quit()
		return

	_exit_save_pending = true
	stop_gameplay_time()

	if not GameAPI.save_progress():
		push_error("Could not start the final save before exiting.")
		get_tree().quit()
		return

	var response: Array
	while true:
		response = await GameAPI.response_received
		if (
			str(response[2].get("action", "")) == "save_progress"
			and not GameAPI.request_pending
			and GameAPI.queued_payloads.is_empty()
		):
			break

	if not bool(response[0]):
		push_error("Final save failed before exiting: " + str(response[1]))

	get_tree().quit()


func begin_player_death() -> void:
	if _death_screen_active:
		return

	_death_screen_active = true
	stop_gameplay_time()
	record_death()

	if is_logged_in():
		GameAPI.record_death()

	# If a battle overlay is active, remove it before the death screen transition.
	var bm := get_node_or_null("/root/BattleManager")
	if bm != null and bm.has_method("end_battle") and bool(bm.get("is_battle_active")):
		bm.call("end_battle", "lose")

	get_tree().paused = true
	call_deferred("_change_to_death_screen")


func finish_player_respawn() -> void:
	_death_screen_active = false
	get_tree().paused = false
	start_gameplay_time()


func dismiss_death_screen() -> void:
	_death_screen_active = false
	get_tree().paused = false


func _change_to_death_screen() -> void:
	var tree := get_tree()
	tree.paused = false
	var error := tree.change_scene_to_packed(DEATH_SCREEN_SCENE)
	tree.paused = true

	if error != OK:
		push_error("Could not load the DeathScreen. Error: " + str(error))


func transition_from_death_screen(scene_path: String) -> Error:
	if not ResourceLoader.exists(scene_path):
		return ERR_FILE_NOT_FOUND

	var scene_to_load := scene_path
	if PlayerData.is_dungeon_floor_scene(scene_path):
		scene_to_load = PlayerData.DUNGEON_MAIN_SCENE

	var tree := get_tree()
	tree.paused = false
	var error := tree.change_scene_to_file(scene_to_load)
	tree.paused = true
	if error != OK:
		return error

	await tree.scene_changed
	finish_player_respawn()
	return OK


func return_to_main_menu_from_death_screen(scene_path: String) -> Error:
	if not ResourceLoader.exists(scene_path):
		return ERR_FILE_NOT_FOUND

	var tree := get_tree()
	tree.paused = false
	var error := tree.change_scene_to_file(scene_path)
	tree.paused = true
	if error != OK:
		return error

	dismiss_death_screen()
	return OK


func is_death_screen_active() -> bool:
	return _death_screen_active


func validate_checkpoint(data: Dictionary) -> bool:
	for field in [
		"character_class",
		"level",
		"exp",
		"gold",
		"score",
		"current_scene",
		"hp",
		"max_hp",
		"attack",
		"defense",
		"player_position_x",
		"player_position_y",
		"inventory",
		"equipment"
	]:
		if not data.has(field):
			return false

	var character_class := str(data.get("character_class", ""))
	if not ["Knight", "Mage", "Thief", "Archer"].has(character_class):
		return false

	var scene_path := PlayerData.normalize_scene_path(
		str(data.get("current_scene", ""))
	)
	if scene_path == "res://scenes/world.tscn":
		scene_path = "res://scenes/maps/world.tscn"
	if not scene_path.begins_with("res://") or not ResourceLoader.exists(scene_path):
		return false
	if scene_path.contains("/battle/"):
		return false

	var max_hp_value := int(data.get("max_hp", 0))
	if max_hp_value < 1:
		return false
	if int(data.get("hp", -1)) < 0 or int(data.get("hp", -1)) > max_hp_value:
		return false
	if int(data.get("level", 0)) < 1:
		return false
	for field in [
		"level",
		"hp",
		"max_hp",
		"attack",
		"defense"
	]:
		if not data[field] is int:
			return false
	for field in [
		"exp",
		"gold",
		"score",
		"attack",
		"defense",
		"player_position_x",
		"player_position_y"
	]:
		var value: Variant = data[field]
		if not (value is int or value is float):
			return false
		if not is_finite(float(value)) or float(value) < 0.0:
			if field != "player_position_x" and field != "player_position_y":
				return false
	if not (data["player_position_x"] is int or data["player_position_x"] is float):
		return false
	if not (data["player_position_y"] is int or data["player_position_y"] is float):
		return false
	if not is_finite(float(data["player_position_x"])) or not is_finite(
		float(data["player_position_y"])
	):
		return false
	if not (data.get("inventory") is String) or not (
		data.get("equipment") is String
	):
		return false
	var inventory_json := JSON.new()
	if inventory_json.parse(data["inventory"]) != OK:
		return false
	if not (
		inventory_json.data is Array
		or inventory_json.data is Dictionary
	):
		return false
	var equipment_json := JSON.new()
	if equipment_json.parse(data["equipment"]) != OK:
		return false
	if not (
		equipment_json.data is Array
		or equipment_json.data is Dictionary
	):
		return false

	return true


func accept_checkpoint(data: Dictionary, owner_user_id: int) -> bool:
	if owner_user_id != user_id or not validate_checkpoint(data):
		return false
	checkpoint_data = data.duplicate(true)
	checkpoint_user_id = owner_user_id
	return true


func cache_offline_checkpoint(data: Dictionary) -> bool:
	if is_logged_in() or not validate_checkpoint(data):
		return false
	checkpoint_data = data.duplicate(true)
	checkpoint_user_id = -1
	return true


func get_checkpoint_for_current_session() -> Dictionary:
	if checkpoint_data.is_empty() or checkpoint_user_id != user_id:
		return {}
	return checkpoint_data.duplicate(true)


func restore_checkpoint(data: Dictionary) -> bool:
	if not validate_checkpoint(data):
		return false

	var deaths_before_restore := total_deaths
	selected_character = str(data["character_class"])
	PlayerData.player_name = username
	match selected_character:
		"Knight":
			PlayerData.selected_character = 1
		"Mage":
			PlayerData.selected_character = 2
		"Thief":
			PlayerData.selected_character = 3
		"Archer":
			PlayerData.selected_character = 4
		_:
			PlayerData.selected_character = 0
	PlayerData.saved_current_scene = PlayerData.normalize_scene_path(
		str(data["current_scene"])
	)
	if PlayerData.saved_current_scene == "res://scenes/world.tscn":
		PlayerData.saved_current_scene = "res://scenes/maps/world.tscn"
	PlayerData.saved_position = Vector2(
		float(data["player_position_x"]),
		float(data["player_position_y"])
	)
	PlayerData.saved_max_hp = int(data["max_hp"])
	PlayerData.set_health(
		maxi(int(data["hp"]), 1),
		PlayerData.saved_max_hp
	)
	PlayerData.saved_attack = int(data["attack"])
	PlayerData.saved_defense = int(data["defense"])
	PlayerData.saved_inventory = str(data["inventory"])
	PlayerData.saved_equipment = str(data["equipment"])
	PlayerData.saved_boss_completed = bool(data.get("boss_completed", false))
	PlayerData.has_save_data = true

	level = clampi(int(data["level"]), 1, MAX_LEVEL)
	player_exp = clampi(int(data["exp"]), 0, MAX_SAVED_INT)
	gold = clampi(int(data["gold"]), 0, MAX_SAVED_INT)
	score = clampi(int(data["score"]), 0, MAX_SAVED_INT)
	mobs_defeated = clampi(int(data.get("mobs_defeated", 0)), 0, MAX_COUNTER)
	dungeon_enemies_defeated = clampi(
		int(data.get("dungeon_enemies_defeated", 0)),
		0,
		MAX_SIGNED_COUNTER
	)
	bosses_killed = clampi(
		int(data.get("bosses_killed", 0)),
		0,
		MAX_SIGNED_COUNTER
	)
	load_analytics(data)
	total_deaths = maxi(total_deaths, deaths_before_restore)
	stats_changed.emit()
	return true


func _add_unsaved_playtime(elapsed_msec: int) -> void:
	var additional_msec := mini(
		elapsed_msec,
		MAX_SAVED_INT - _unsaved_playtime_msec
	)
	_unsaved_playtime_msec += additional_msec


func exp_required_for_next_level(current_level: int = -1) -> int:
	var checked_level := level if current_level < 1 else current_level
	# Cap the step so the squared term can never overflow a 64-bit int.
	var step := clampi(checked_level - 1, 0, 1000000)
	var requirement := (
		EXP_BASE_REQUIREMENT
		+ step * EXP_REQUIREMENT_PER_LEVEL
		+ step * step * EXP_REQUIREMENT_QUADRATIC
	)
	return mini(requirement, MAX_SAVED_INT)


func award_exp(amount: int) -> int:
	var reward := clampi(amount, 0, 1000000)
	if reward == 0:
		return 0

	var gained := mini(reward, MAX_SAVED_INT - player_exp)
	player_exp += gained
	print("EXP gained: ", gained, " (", player_exp, " toward next level)")

	var levels_gained := 0
	while level < MAX_LEVEL:
		var requirement := exp_required_for_next_level(level)
		if player_exp < requirement:
			break
		player_exp -= requirement
		level += 1
		_apply_player_level_up_stats()
		levels_gained += 1
		AudioManager.play_sfx(&"level_up")
		print("LEVEL UP! Current level: ", level)

	if levels_gained > 0 and is_logged_in():
		var battle_active := BattleData.battle_overlay_active
		var battle_manager := get_node_or_null("/root/BattleManager")
		if battle_manager != null and bool(battle_manager.get("is_battle_active")):
			battle_active = true
		var current_scene := get_tree().current_scene
		if current_scene != null and str(current_scene.scene_file_path).contains("/battle/"):
			battle_active = true
		# During battle, map state is restored/saved by the battle flow.
		if not battle_active and not GameAPI.save_progress():
			push_error("Could not start saving player stats after leveling up.")

	stats_changed.emit()
	return gained


func _apply_player_level_up_stats() -> void:
	var previous_max_hp := PlayerData.current_max_hp
	var next_max_hp := mini(
		previous_max_hp + PLAYER_MAX_HP_PER_LEVEL,
		MAX_SIGNED_COUNTER
	)
	var max_hp_gain := next_max_hp - previous_max_hp
	PlayerData.set_health(
		mini(PlayerData.current_hp + max_hp_gain, next_max_hp),
		next_max_hp
	)
	PlayerData.saved_attack = mini(
		PlayerData.saved_attack + PLAYER_ATTACK_PER_LEVEL,
		MAX_SIGNED_COUNTER
	)
	PlayerData.saved_defense = mini(
		PlayerData.saved_defense + PLAYER_DEFENSE_PER_LEVEL,
		MAX_SIGNED_COUNTER
	)

	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		if "attack" in player:
			player.set("attack", PlayerData.saved_attack)
		if "defense" in player:
			player.set("defense", PlayerData.saved_defense)


func award_gold(amount: int) -> int:
	var reward := clampi(amount, 0, MAX_SAVED_INT)
	var gained := mini(reward, MAX_SAVED_INT - gold)
	gold += gained
	stats_changed.emit()
	return gained


func award_score(amount: int) -> int:
	var reward := clampi(amount, 0, MAX_SAVED_INT)
	var gained := mini(reward, MAX_SAVED_INT - score)
	score += gained
	stats_changed.emit()
	return gained


func record_normal_mob_kill(
	exp_reward: int = NORMAL_MOB_EXP,
	gold_reward: int = NORMAL_MOB_GOLD,
	score_reward: int = NORMAL_MOB_SCORE
) -> void:
	mobs_defeated = mini(mobs_defeated + 1, MAX_COUNTER)
	award_exp(exp_reward * ENEMY_EXP_MULTIPLIER)
	award_gold(gold_reward)
	award_score(score_reward)
	stats_changed.emit()
	print("Normal mobs defeated: ", mobs_defeated, " | score: ", score)


func record_cleared_spawn(spawn_id: String) -> bool:
	if spawn_id.is_empty():
		push_error("Cannot record a cleared spawn with an empty spawn_id.")
		return false
	if cleared_spawns.has(spawn_id):
		return false

	cleared_spawns.append(spawn_id)
	return true


## Stores lightweight puzzle state (for example crate positions) inside the
## existing cleared_spawns list so it is saved and loaded with the player data.
func set_puzzle_state(puzzle_id: String, state: Dictionary) -> void:
	if puzzle_id.is_empty():
		return

	var prefix := PUZZLE_STATE_PREFIX + puzzle_id + ":"
	for index in range(cleared_spawns.size() - 1, -1, -1):
		if cleared_spawns[index].begins_with(prefix):
			cleared_spawns.remove_at(index)

	if state.is_empty():
		return

	var entry := prefix + JSON.stringify(state)
	if entry.length() > 255:
		push_error("Puzzle state for '%s' is too large to save." % puzzle_id)
		return
	cleared_spawns.append(entry)


func get_puzzle_state(puzzle_id: String) -> Dictionary:
	if puzzle_id.is_empty():
		return {}

	var prefix := PUZZLE_STATE_PREFIX + puzzle_id + ":"
	for entry in cleared_spawns:
		if not entry.begins_with(prefix):
			continue
		var parsed: Variant = JSON.parse_string(entry.substr(prefix.length()))
		if parsed is Dictionary:
			return parsed
		push_error("Puzzle state for '%s' could not be parsed." % puzzle_id)
	return {}


## Orcs defeated in a named area (for example "floor1" or "room_d").
func get_orc_kills(area_id: String) -> int:
	if area_id.is_empty():
		return 0

	var prefix := ORC_KILL_PREFIX + area_id + ":"
	for entry in cleared_spawns:
		if entry.begins_with(prefix):
			return maxi(int(entry.substr(prefix.length())), 0)
	return 0


## Adds one orc kill to an area counter and persists it in cleared_spawns.
## Returns the new count.
func record_orc_kill(area_id: String) -> int:
	if area_id.is_empty():
		return 0

	var kills := get_orc_kills(area_id) + 1
	var prefix := ORC_KILL_PREFIX + area_id + ":"
	for index in range(cleared_spawns.size() - 1, -1, -1):
		if cleared_spawns[index].begins_with(prefix):
			cleared_spawns.remove_at(index)
	cleared_spawns.append(prefix + str(kills))
	stats_changed.emit()
	return kills


func is_orc_objective_complete(area_id: String) -> bool:
	return get_orc_kills(area_id) >= ORC_OBJECTIVE_TARGET


func scale_dungeon_stat(base_value: int, target_level: int, minimum: int = 0) -> int:
	var safe_level := clampi(target_level, 1, MAX_DUNGEON_LEVEL)
	var multiplier := 1.0 + DUNGEON_STAT_INCREASE_PER_LEVEL * float(safe_level - 1)
	return maxi(ceili(float(base_value) * multiplier), minimum)


## Enemies gain ENEMY_LEVELS_PER_DUNGEON_LEVEL levels for every dungeon
## level: dungeon level 1 -> enemy level 1, 2 -> 3, 3 -> 5, 4 -> 7, ...
## Pass a dungeon level, or omit it to use the current shared level.
func get_enemy_level(for_dungeon_level: int = -1) -> int:
	var source_level := dungeon_level if for_dungeon_level < 0 else for_dungeon_level
	var safe_level := clampi(source_level, 1, MAX_DUNGEON_LEVEL)
	return clampi(
		1 + (safe_level - 1) * ENEMY_LEVELS_PER_DUNGEON_LEVEL,
		1,
		MAX_ENEMY_LEVEL
	)


## Scales an enemy/boss stat from its base value using the enemy level
## derived from [param target_dungeon_level] (the shared level when omitted).
func scale_enemy_stat(
	base_value: int,
	target_dungeon_level: int = -1,
	minimum: int = 0
) -> int:
	var enemy_level := get_enemy_level(target_dungeon_level)
	var multiplier := 1.0 + DUNGEON_STAT_INCREASE_PER_LEVEL * float(enemy_level - 1)
	return maxi(roundi(float(base_value) * multiplier), minimum)


## Raises (or lowers) the shared dungeon difficulty level by [amount]. The
## level is global: it starts at 1 on floor 1 and CONTINUES across
## floors/rooms; it is never reset when changing floors. Clamped to
## [1, MAX_DUNGEON_LEVEL]. Returns the new level. Emits
## dungeon_level_changed only when the value actually changes.
func add_dungeon_level(amount: int = 1) -> int:
	return set_dungeon_level(dungeon_level + amount)


## Sets the shared dungeon difficulty level directly, clamped to
## [1, MAX_DUNGEON_LEVEL]. Same continuation rule as add_dungeon_level():
## the level carries across floors and is never reset by a floor change.
## Returns the new level. Emits dungeon_level_changed only on a real change.
func set_dungeon_level(new_level: int) -> int:
	var clamped := clampi(new_level, 1, MAX_DUNGEON_LEVEL)
	if clamped == dungeon_level:
		return dungeon_level
	dungeon_level = clamped
	dungeon_level_changed.emit(dungeon_level)
	stats_changed.emit()
	print("Dungeon level now ", dungeon_level, " / ", MAX_DUNGEON_LEVEL)
	return dungeon_level


## Records a room as cleared exactly once. Returns true on first clear.
func record_cleared_room(room_id: String) -> bool:
	if room_id.is_empty():
		push_error("Cannot record a cleared room with an empty room_id.")
		return false
	return record_cleared_spawn(ROOM_CLEARED_PREFIX + room_id)


func is_room_cleared(room_id: String) -> bool:
	return not room_id.is_empty() and cleared_spawns.has(
		ROOM_CLEARED_PREFIX + room_id
	)


## Records a floor as fully cleared exactly once. Returns true on first clear.
func record_cleared_floor(floor_id: String) -> bool:
	if floor_id.is_empty():
		push_error("Cannot record a cleared floor with an empty floor_id.")
		return false
	return record_cleared_spawn(FLOOR_CLEARED_PREFIX + floor_id)


func is_floor_cleared(floor_id: String) -> bool:
	return not floor_id.is_empty() and cleared_spawns.has(
		FLOOR_CLEARED_PREFIX + floor_id
	)


func record_dungeon_enemy_kill(
	exp_reward: int = DUNGEON_ENEMY_EXP,
	gold_reward: int = DUNGEON_ENEMY_GOLD,
	score_reward: int = DUNGEON_ENEMY_SCORE
) -> void:
	dungeon_enemies_defeated = mini(
		dungeon_enemies_defeated + 1,
		MAX_SIGNED_COUNTER
	)
	award_exp(exp_reward * ENEMY_EXP_MULTIPLIER)
	award_gold(gold_reward)
	award_score(score_reward)
	stats_changed.emit()
	print("Dungeon enemies defeated: ", dungeon_enemies_defeated)


func record_boss_kill(
	exp_reward: int = BOSS_EXP,
	gold_reward: int = BOSS_GOLD,
	score_reward: int = BOSS_SCORE
) -> void:
	bosses_killed = mini(bosses_killed + 1, MAX_SIGNED_COUNTER)
	award_exp(exp_reward * BOSS_EXP_MULTIPLIER)
	award_gold(gold_reward)
	award_score(score_reward)
	stats_changed.emit()
	print(
		"Bosses defeated: ",
		bosses_killed,
		" | boss EXP x",
		BOSS_EXP_MULTIPLIER,
		" | score: ",
		score
	)


func record_puzzle_clear(elapsed_seconds: float) -> bool:
	if (
		not is_finite(elapsed_seconds)
		or elapsed_seconds <= 0.0
		or elapsed_seconds > 86400.0
	):
		return false

	var previous_best := best_puzzle_clear_time
	puzzle_clear_time = elapsed_seconds
	puzzles_cleared = mini(puzzles_cleared + 1, MAX_COUNTER)

	if first_puzzle_clear_time <= 0.0:
		first_puzzle_clear_time = elapsed_seconds

	# Improvement is seconds faster than the previous best, or zero otherwise.
	puzzle_time_improvement = 0.0
	if previous_best > 0.0 and elapsed_seconds < previous_best:
		puzzle_time_improvement = previous_best - elapsed_seconds

	if previous_best <= 0.0 or elapsed_seconds < previous_best:
		best_puzzle_clear_time = elapsed_seconds

	var time_bonus := int(
		maxf(
			PUZZLE_SCORE_REFERENCE_SECONDS - elapsed_seconds,
			0.0
		) * PUZZLE_SCORE_PER_SECOND
	)
	award_score(PUZZLE_CLEAR_SCORE + time_bonus)
	stats_changed.emit()

	print("Puzzles cleared: ", puzzles_cleared)
	print("Latest puzzle time: ", puzzle_clear_time, " seconds")
	print("Best puzzle time: ", best_puzzle_clear_time, " seconds")
	print("Puzzle time improvement: ", puzzle_time_improvement, " seconds")
	return true


func record_death() -> void:
	total_deaths = mini(total_deaths + 1, MAX_COUNTER)
	stats_changed.emit()
	print("TOTAL PLAYER DEATHS: ", total_deaths)


func is_logged_in() -> bool:
	return user_id > 0 and not auth_token.is_empty()


func clear_session() -> void:
	stop_gameplay_time()
	user_id = -1
	username = ""
	auth_token = ""
	selected_character = ""
	checkpoint_data.clear()
	checkpoint_user_id = -1
	_death_screen_active = false
	reset_game_progress()


func load_analytics(data: Dictionary) -> void:
	dungeon_level = clampi(
		int(data.get("dungeon_level", 1)),
		1,
		MAX_DUNGEON_LEVEL
	)
	cleared_spawns.clear()
	floor1_trials_completed.clear()

	if data.has("tutorial_done"):
		tutorial_done = bool(data["tutorial_done"])

	if data.has("cleared_spawns"):
		var saved_spawns: Variant = data["cleared_spawns"]
		if not (saved_spawns is Array):
			push_error("Loaded cleared_spawns data is not an array.")
		else:
			for value in saved_spawns:
				if not (value is String) or value.is_empty():
					push_error(
						"Loaded cleared_spawns contains an invalid spawn_id."
					)
					continue
				if not cleared_spawns.has(value):
					cleared_spawns.append(value)

	# One-time migration: an earlier build granted +1 dungeon level for
	# clearing a floor itself (floor_1 on trial completion, floor_2 on the
	# boss kill) on top of the last room's +1. That pushed the end of
	# Floor 1 to level 5. Floor 1's last level is 4 and Floor 2 continues
	# from 4, so undo each such spurious bonus exactly once and drop its
	# marker (the marker is gone from the next save, so this never applies
	# twice). Saves from before that build have no markers and are untouched.
	for floor_id in ["floor_1", "floor_2"]:
		var spurious_bonus: String = FLOOR_CLEARED_PREFIX + floor_id
		if cleared_spawns.has(spurious_bonus):
			cleared_spawns.erase(spurious_bonus)
			dungeon_level = clampi(dungeon_level - 1, 1, MAX_DUNGEON_LEVEL)

	for trial_id in [&"room_a", &"room_b", &"room_c"]:
		if cleared_spawns.has("floor1_trial_" + str(trial_id)):
			floor1_trials_completed.append(trial_id)

	total_deaths = clampi(int(data.get("total_deaths", 0)), 0, MAX_COUNTER)
	puzzle_clear_time = maxf(float(data.get("puzzle_clear_time", 0.0)), 0.0)
	best_puzzle_clear_time = maxf(
		float(data.get("best_puzzle_clear_time", 0.0)),
		0.0
	)
	first_puzzle_clear_time = maxf(
		float(data.get("first_puzzle_clear_time", 0.0)),
		0.0
	)
	puzzle_time_improvement = maxf(
		float(data.get("puzzle_time_improvement", 0.0)),
		0.0
	)
	puzzles_cleared = clampi(int(data.get("puzzles_cleared", 0)), 0, MAX_COUNTER)
	playtime_seconds = clampi(int(data.get("playtime_seconds", 0)), 0, MAX_SAVED_INT)
	_unsaved_playtime_msec = 0
	_last_displayed_playtime_seconds = playtime_seconds
	stats_changed.emit()


func reset_game_progress() -> void:
	level = 1
	dungeon_level = 1
	player_exp = 0
	gold = 0
	score = 0
	mobs_defeated = 0
	dungeon_enemies_defeated = 0
	bosses_killed = 0
	cleared_spawns.clear()
	floor1_trials_completed.clear()
	tutorial_done = false
	total_deaths = 0
	puzzle_clear_time = 0.0
	best_puzzle_clear_time = 0.0
	first_puzzle_clear_time = 0.0
	puzzle_time_improvement = 0.0
	puzzles_cleared = 0
	playtime_seconds = 0
	_unsaved_playtime_msec = 0
	_gameplay_time_active = false
	_last_playtime_tick_msec = Time.get_ticks_msec()
	_death_screen_active = false
	checkpoint_data.clear()
	checkpoint_user_id = -1
	_last_displayed_playtime_seconds = -1
	_reset_runtime_state_for_new_game()
	stats_changed.emit()


func _reset_runtime_state_for_new_game() -> void:
	if is_instance_valid(BattleData):
		BattleData.reset_runtime_state()

	var enemy_spawn_script := load("res://scripts/combat/Enemy_spawn.gd")
	if enemy_spawn_script != null:
		enemy_spawn_script.defeated_spawns.clear()
		enemy_spawn_script.defeated_spawns_user_id = -1

	var tutorial_manager_script := load("res://scripts/NPC/Priestess/tutorial_manager.gd")
	if tutorial_manager_script != null:
		tutorial_manager_script.tutorial_completed = false
		tutorial_manager_script._completed_user_id = -1
