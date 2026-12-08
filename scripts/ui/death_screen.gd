extends Control

const MAIN_MENU_SCENE := "res://scenes/main/MainMenu.tscn"

@onready var respawn_button: Button = $CenterContainer/ConfirmationPanel/VBoxContainer/RespawnButton
@onready var quit_button: Button = $CenterContainer/ConfirmationPanel/VBoxContainer/QuitButton
@onready var checkpoint_label: Label = $CenterContainer/ConfirmationPanel/VBoxContainer/CheckpointLabel

var _transition_in_progress := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	respawn_button.pressed.connect(_on_respawn_button_pressed)
	quit_button.pressed.connect(_on_quit_button_pressed)
	# Keyboard players should land on RESPAWN first.
	respawn_button.grab_focus()


func _on_respawn_button_pressed() -> void:
	if _transition_in_progress:
		return

	_transition_in_progress = true
	_set_buttons_disabled(true)
	checkpoint_label.text = "Loading latest checkpoint..."

	var checkpoint := await _load_checkpoint()
	if checkpoint.is_empty():
		checkpoint_label.text = (
			"No valid checkpoint is available. You can quit to the main menu."
		)
		_transition_in_progress = false
		_set_buttons_disabled(false)
		return

	if not Session.restore_checkpoint(checkpoint):
		push_error("The selected checkpoint failed local validation.")
		checkpoint_label.text = "The checkpoint data is invalid."
		_transition_in_progress = false
		_set_buttons_disabled(false)
		return

	BattleData.reset_runtime_state()

	var error: Error = await Session.transition_from_death_screen(
		PlayerData.saved_current_scene
	)
	if error != OK:
		push_error("Could not load the checkpoint scene. Error: " + str(error))
		get_tree().paused = true
		checkpoint_label.text = "Could not load the checkpoint scene."
		_transition_in_progress = false
		_set_buttons_disabled(false)


func _load_checkpoint() -> Dictionary:
	var cached_checkpoint := Session.get_checkpoint_for_current_session()
	var latest_save := _fallback_saved_checkpoint()

	if not Session.is_logged_in():
		return _prefer_most_recent(cached_checkpoint, latest_save)

	if not GameAPI.load_checkpoint():
		return _prefer_most_recent(cached_checkpoint, latest_save)

	var response: Array
	while true:
		response = await GameAPI.response_received
		if str(response[2].get("action", "")) == "load_checkpoint":
			break

	if bool(response[0]) and bool(response[2].get("has_checkpoint", false)):
		var server_checkpoint: Variant = response[2].get("checkpoint")
		if server_checkpoint is Dictionary:
			var normalized := _normalize_checkpoint(server_checkpoint)
			if Session.accept_checkpoint(normalized, Session.user_id):
				return _prefer_most_recent(normalized, latest_save)
			push_warning("Server checkpoint invalid; trying local fallback checkpoint.")

	return _prefer_most_recent(cached_checkpoint, latest_save)


## Uses the checkpoint unless it is clearly behind the latest save (for
## example a stale Floor 1 checkpoint while the save is deep in the dungeon).
## In the same room the checkpoint is preferred: it is the safer respawn.
func _prefer_most_recent(
	checkpoint: Dictionary,
	latest_save: Dictionary
) -> Dictionary:
	if checkpoint.is_empty():
		return latest_save
	if latest_save.is_empty():
		return checkpoint

	var checkpoint_scene := str(checkpoint.get("current_scene", ""))
	var save_scene := str(latest_save.get("current_scene", ""))
	if checkpoint_scene == save_scene:
		return checkpoint

	var checkpoint_is_room := PlayerData.is_dungeon_floor_scene(
		checkpoint_scene
	)
	var save_is_room := PlayerData.is_dungeon_floor_scene(save_scene)
	var stale := false
	if save_is_room and not checkpoint_is_room:
		stale = true
	elif _progress_value(latest_save) > _progress_value(checkpoint):
		stale = true

	if stale:
		print(
			"Checkpoint is behind the latest save (",
			checkpoint_scene,
			" -> ",
			save_scene,
			"); respawning from the latest save."
		)
		return latest_save
	return checkpoint


func _progress_value(data: Dictionary) -> float:
	return (
		float(data.get("score", 0))
		+ float(data.get("dungeon_level", 1)) * 100.0
		+ float(data.get("level", 1)) * 10.0
	)


func _normalize_checkpoint(source: Dictionary) -> Dictionary:
	var checkpoint := source.duplicate(true)

	# Accept common server/load field names and fill missing values from known save state.
	if not checkpoint.has("character_class"):
		if checkpoint.has("selected_character"):
			checkpoint["character_class"] = checkpoint["selected_character"]
		else:
			checkpoint["character_class"] = Session.selected_character
	var character_class := str(checkpoint.get("character_class", Session.selected_character)).strip_edges()
	if character_class.is_empty():
		character_class = "Knight"
	checkpoint["character_class"] = character_class

	if not checkpoint.has("current_scene"):
		checkpoint["current_scene"] = PlayerData.saved_current_scene
	checkpoint["current_scene"] = PlayerData.normalize_scene_path(str(checkpoint.get("current_scene", PlayerData.saved_current_scene)))

	if not checkpoint.has("player_position_x"):
		if checkpoint.has("pos_x"):
			checkpoint["player_position_x"] = checkpoint["pos_x"]
		else:
			checkpoint["player_position_x"] = PlayerData.saved_position.x
	if not checkpoint.has("player_position_y"):
		if checkpoint.has("pos_y"):
			checkpoint["player_position_y"] = checkpoint["pos_y"]
		else:
			checkpoint["player_position_y"] = PlayerData.saved_position.y

	if not checkpoint.has("max_hp"):
		if checkpoint.has("maximum_hp"):
			checkpoint["max_hp"] = checkpoint["maximum_hp"]
		elif checkpoint.has("saved_max_hp"):
			checkpoint["max_hp"] = checkpoint["saved_max_hp"]
		else:
			checkpoint["max_hp"] = maxi(PlayerData.current_max_hp, 1)
	if not checkpoint.has("hp"):
		if checkpoint.has("current_hp"):
			checkpoint["hp"] = checkpoint["current_hp"]
		elif checkpoint.has("saved_hp"):
			checkpoint["hp"] = checkpoint["saved_hp"]
		else:
			# Respawn should restore a living player.
			checkpoint["hp"] = maxi(int(checkpoint.get("max_hp", PlayerData.current_max_hp)), 1)

	# Coerce numeric fields (server JSON may decode numbers as floats/strings).
	for field in ["level", "dungeon_level", "max_hp", "hp", "attack", "defense", "mobs_defeated", "dungeon_enemies_defeated", "bosses_killed", "puzzles_cleared", "playtime_seconds", "total_deaths"]:
		if checkpoint.has(field):
			checkpoint[field] = int(checkpoint[field])
	for field in ["exp", "gold", "score", "player_position_x", "player_position_y", "puzzle_clear_time", "best_puzzle_clear_time", "first_puzzle_clear_time", "puzzle_time_improvement"]:
		if checkpoint.has(field):
			checkpoint[field] = float(checkpoint[field])

	# Validate/repair core values.
	checkpoint["level"] = maxi(int(checkpoint.get("level", Session.level)), 1)
	checkpoint["max_hp"] = maxi(int(checkpoint.get("max_hp", PlayerData.current_max_hp)), 1)
	# On respawn, never restore 0 HP.
	checkpoint["hp"] = clampi(int(checkpoint.get("hp", checkpoint["max_hp"])), 1, int(checkpoint["max_hp"]))
	checkpoint["attack"] = maxi(int(checkpoint.get("attack", PlayerData.saved_attack)), 0)
	checkpoint["defense"] = maxi(int(checkpoint.get("defense", PlayerData.saved_defense)), 0)
	checkpoint["exp"] = maxf(float(checkpoint.get("exp", Session.player_exp)), 0.0)
	checkpoint["gold"] = maxf(float(checkpoint.get("gold", Session.gold)), 0.0)
	checkpoint["score"] = maxf(float(checkpoint.get("score", Session.score)), 0.0)
	if not is_finite(float(checkpoint["player_position_x"])):
		checkpoint["player_position_x"] = PlayerData.saved_position.x
	if not is_finite(float(checkpoint["player_position_y"])):
		checkpoint["player_position_y"] = PlayerData.saved_position.y

	var inventory = checkpoint.get("inventory", PlayerData.saved_inventory)
	if not (inventory is String) or str(inventory).strip_edges().is_empty():
		inventory = "[]"
	checkpoint["inventory"] = str(inventory)
	var equipment = checkpoint.get("equipment", PlayerData.saved_equipment)
	if not (equipment is String) or str(equipment).strip_edges().is_empty():
		equipment = "{}"
	checkpoint["equipment"] = str(equipment)

	checkpoint["boss_completed"] = bool(checkpoint.get("boss_completed", PlayerData.saved_boss_completed))
	checkpoint["tutorial_done"] = bool(checkpoint.get("tutorial_done", Session.tutorial_done))
	checkpoint["dungeon_level"] = maxi(int(checkpoint.get("dungeon_level", Session.dungeon_level)), 1)

	# Ensure JSON payloads are parseable (Session.validate_checkpoint requires this).
	var inv_json := JSON.new()
	if inv_json.parse(checkpoint["inventory"]) != OK or not (inv_json.data is Array or inv_json.data is Dictionary):
		checkpoint["inventory"] = "[]"
	var eq_json := JSON.new()
	if eq_json.parse(checkpoint["equipment"]) != OK or not (eq_json.data is Array or eq_json.data is Dictionary):
		checkpoint["equipment"] = "{}"

	# Fill analytics defaults.
	checkpoint["mobs_defeated"] = int(checkpoint.get("mobs_defeated", Session.mobs_defeated))
	checkpoint["dungeon_enemies_defeated"] = int(checkpoint.get("dungeon_enemies_defeated", Session.dungeon_enemies_defeated))
	checkpoint["bosses_killed"] = int(checkpoint.get("bosses_killed", Session.bosses_killed))
	checkpoint["cleared_spawns"] = checkpoint.get("cleared_spawns", Session.cleared_spawns.duplicate())
	checkpoint["total_deaths"] = int(checkpoint.get("total_deaths", Session.total_deaths))
	checkpoint["puzzle_clear_time"] = float(checkpoint.get("puzzle_clear_time", Session.puzzle_clear_time))
	checkpoint["best_puzzle_clear_time"] = float(checkpoint.get("best_puzzle_clear_time", Session.best_puzzle_clear_time))
	checkpoint["first_puzzle_clear_time"] = float(checkpoint.get("first_puzzle_clear_time", Session.first_puzzle_clear_time))
	checkpoint["puzzle_time_improvement"] = float(checkpoint.get("puzzle_time_improvement", Session.puzzle_time_improvement))
	checkpoint["puzzles_cleared"] = int(checkpoint.get("puzzles_cleared", Session.puzzles_cleared))
	checkpoint["playtime_seconds"] = int(checkpoint.get("playtime_seconds", Session.playtime_seconds))

	return checkpoint


func _fallback_saved_checkpoint() -> Dictionary:
	if not PlayerData.has_save_data:
		return {}

	var character_class := Session.selected_character
	if character_class.is_empty():
		match PlayerData.selected_character:
			1:
				character_class = "Knight"
			2:
				character_class = "Mage"
			3:
				character_class = "Thief"
			4:
				character_class = "Archer"
			_:
				character_class = "Knight"

	var fallback := {
		"character_class": character_class,
		"level": Session.level,
		"dungeon_level": Session.dungeon_level,
		"exp": Session.player_exp,
		"gold": Session.gold,
		"score": Session.score,
		"mobs_defeated": Session.mobs_defeated,
		"dungeon_enemies_defeated": Session.dungeon_enemies_defeated,
		"bosses_killed": Session.bosses_killed,
		"cleared_spawns": Session.cleared_spawns.duplicate(),
		"tutorial_done": Session.tutorial_done,
		"total_deaths": Session.total_deaths,
		"puzzle_clear_time": Session.puzzle_clear_time,
		"best_puzzle_clear_time": Session.best_puzzle_clear_time,
		"first_puzzle_clear_time": Session.first_puzzle_clear_time,
		"puzzle_time_improvement": Session.puzzle_time_improvement,
		"puzzles_cleared": Session.puzzles_cleared,
		"playtime_seconds": Session.get_playtime_snapshot().get("playtime_seconds", Session.playtime_seconds),
		"current_scene": _resolve_latest_save_scene(),
		# Respawn at previous save point with full health.
		"hp": maxi(PlayerData.current_max_hp, 1),
		"max_hp": maxi(PlayerData.current_max_hp, 1),
		"attack": PlayerData.saved_attack,
		"defense": PlayerData.saved_defense,
		"player_position_x": PlayerData.saved_position.x,
		"player_position_y": PlayerData.saved_position.y,
		"inventory": PlayerData.saved_inventory,
		"equipment": PlayerData.saved_equipment,
		"boss_completed": PlayerData.saved_boss_completed,
	}
	var normalized := _normalize_checkpoint(fallback)
	if Session.accept_checkpoint(normalized, Session.user_id):
		return normalized
	return {}


## The latest saved scene. If the in-memory value was reset to the dungeon hub
## but the room the player was last in is still known, keep the room.
func _resolve_latest_save_scene() -> String:
	var saved_scene := PlayerData.normalize_scene_path(
		PlayerData.saved_current_scene
	)
	var active_room := PlayerData.normalize_scene_path(
		BattleData.current_floor_path
	)
	if (
		PlayerData.is_dungeon_floor_scene(active_room)
		and not PlayerData.is_dungeon_floor_scene(saved_scene)
	):
		return active_room
	return saved_scene


func _on_quit_button_pressed() -> void:
	if _transition_in_progress:
		return

	_transition_in_progress = true
	_set_buttons_disabled(true)
	var error := Session.return_to_main_menu_from_death_screen(
		MAIN_MENU_SCENE
	)
	if error != OK:
		push_error("Could not load the main menu. Error: " + str(error))
		checkpoint_label.text = "Could not return to the main menu."
		_transition_in_progress = false
		_set_buttons_disabled(false)
		return



func _set_buttons_disabled(disabled: bool) -> void:
	respawn_button.disabled = disabled
	quit_button.disabled = disabled
