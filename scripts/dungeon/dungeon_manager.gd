extends Node

@export var enemy_scene: PackedScene


const MINOTAUR_SCENE = preload("res://scenes/enemies/minotaur.tscn")
const MERCHANT_SCENE = preload("res://scenes/NPC/WanderingMerchant.tscn")
const GOLD_COIN_SCENE = preload("res://scenes/effects/GoldCoin.tscn")
const PLAYER_SPAWN_GUARD = preload("res://scripts/dungeon/player_spawn_guard.gd")
const DIALOGUE_BOX_SCENE = preload("res://scenes/dialogue/DialogueBox.tscn")
const FIRST_FLOOR := "res://scenes/maps/levels/Floor 1/dungeon_1_floor.tscn"
const BOSS_FLOOR := "res://scenes/maps/levels/Floor 2/dungeon_2_floor.tscn"
const FLOOR2_DIR := "res://scenes/maps/levels/Floor 2/"
## Dungeon level progression is ONE continuous level across floors:
## it starts at 1 on Floor 1 and is never reset by a floor change.
## Floor 1 has 3 trial rooms (A/B/C): 1 start, A -> 2, B -> 3, C -> 4
## (FLOOR1_LAST_LEVEL). Entering Floor 2 grants the floor step (+1 -> 5),
## defeating the Minotaur grants +1 (-> 6), then each Floor 2 room clear
## grants +1: D -> 7, E -> 8, F -> 9, G -> 10. The shared level cap is
## Session.MAX_DUNGEON_LEVEL (10).
## Enemies and bosses gain 2 levels per dungeon level.
const FLOOR1_LAST_LEVEL := 4
const FLOOR2_FIRST_LEVEL := FLOOR1_LAST_LEVEL + 1
const INTRO_WALK_SPEED := 80.0
const PRIESTESS_APPROACH_SPEED := 40.0

const MINOTAUR_TRIAL_IDS: Array[StringName] = [
	&"room_a",
	&"room_b",
	&"room_c"
]
const TRIAL_GOLD_REWARD := 50

var enemies_defeated := 0

var active_enemies := 0
var max_active_enemies := 5

var minotaur_spawned := false
var minotaur_instance: CharacterBody2D = null

var current_floor: Node2D
var boss_spawn_point: Marker2D
var enemy_spawn_points: Node
var _loading_floor := false
var _boss_intro_running := false

@onready var floor_holder: Node2D = $"../CurrentFloor"
@onready var dungeon_level_label: Label = (
	$"../MinotaurTrialsLayer/MarginContainer/MinotaurTrialsPanel/VBoxContainer/DungeonLevelLabel"
)
@onready var trial_objective_panel: PanelContainer = get_parent().get_node_or_null(
	"MinotaurTrialsLayer/MarginContainer/MinotaurTrialsPanel"
)


func _ready() -> void:
	print("DungeonManager is ready!")
	add_to_group("dungeon_manager")
	if not Session.dungeon_level_changed.is_connected(_on_dungeon_level_changed):
		Session.dungeon_level_changed.connect(_on_dungeon_level_changed)
	_update_dungeon_level_label()

	var returning_from_battle := BattleData.returning_from_battle
	var floor_to_load := FIRST_FLOOR
	var loading_saved_floor := (
		not returning_from_battle
		and PlayerData.has_save_data
		and PlayerData.is_dungeon_floor_scene(PlayerData.saved_current_scene)
	)
	if returning_from_battle:
		if (
			BattleData.current_floor_path.is_empty()
			or not ResourceLoader.exists(BattleData.current_floor_path)
		):
			push_error(
				"Battle return floor is missing or invalid: "
				+ BattleData.current_floor_path
			)
		else:
			floor_to_load = BattleData.current_floor_path
	elif loading_saved_floor:
		floor_to_load = PlayerData.saved_current_scene

	var spawn_player_at_dungeon_entry := (
		not returning_from_battle and not loading_saved_floor
	)
	await load_floor(floor_to_load, spawn_player_at_dungeon_entry)
	if loading_saved_floor and BattleData.current_floor_path == floor_to_load:
		PlayerData.saved_current_scene = PlayerData.DUNGEON_MAIN_SCENE
	if returning_from_battle:
		_restore_room_enemies_from_battle()
	BattleData.returning_from_battle = false

	enemies_defeated = Session.dungeon_enemies_defeated

	await get_tree().process_frame

	var player = get_parent().get_node_or_null("player")

	if player != null:
		print("Saved return position: ", BattleData.return_position)

		# On a database load, player.gd restores PlayerData.saved_position.
		# Only use BattleData.return_position when actually returning from a battle.
		if returning_from_battle and BattleData.return_position != Vector2.ZERO:
			player.global_position = BattleData.return_position

			print("Restored battle return position: ", player.global_position)

		_sync_priestess_companion(player)
		BattleData.return_scene = ""
		BattleData.return_position = Vector2.ZERO
		if returning_from_battle:
			call_deferred("_autosave_area_entry")
	else:
		push_error("DungeonManager could not find the player!")

	# Do not spawn the Minotaur again after its defeat has been saved.
	if PlayerData.saved_boss_completed:
		print("Boss already completed. No Minotaur will be spawned.")
		return

	_update_trial_objective()
	if returning_from_battle:
		print("Returned from battle; keeping room encounters cleared until room re-entry.")
	else:
		_spawn_room_encounters()


func _ensure_floor_starting_level(path: String) -> void:
	# Floor 2 starts one level above Floor 1's final level, and a completed
	# Minotaur adds its own level on top. This is idempotent (it only raises
	# the shared level), so it also upgrades old Floor 2 saves that still
	# start at the carried Floor 1 level, without stacking on later loads.
	if not path.begins_with(FLOOR2_DIR):
		return
	var minimum_level := FLOOR2_FIRST_LEVEL
	if PlayerData.saved_boss_completed:
		minimum_level += 1
	if Session.dungeon_level >= minimum_level:
		return
	Session.set_dungeon_level(minimum_level)
	_update_dungeon_level_label()
	print(
		"Floor 2 starts at dungeon level %d (+1 over Floor 1's %d%s)."
		% [
			minimum_level,
			FLOOR1_LAST_LEVEL,
			", +1 for the Minotaur" if PlayerData.saved_boss_completed else ""
		]
	)


## Drops coins earned while the dungeon was stashed for a battle.
func _process(_delta: float) -> void:
	if BattleData.pending_gold_drop <= 0 or not is_instance_valid(current_floor):
		return
	var amount := BattleData.pending_gold_drop
	var at := BattleData.pending_gold_drop_position
	BattleData.pending_gold_drop = 0
	drop_gold(amount, at)


func load_floor(
	path: String,
	move_player := true,
	spawn_marker: NodePath = ^"DungeonSpawn"
) -> void:
	if _loading_floor:
		return

	_loading_floor = true
	_ensure_floor_starting_level(path)
	var floor_scene := load(path) as PackedScene
	if floor_scene == null:
		push_error("Could not load dungeon room scene: " + path)
		_loading_floor = false
		return

	var next_floor := floor_scene.instantiate() as Node2D
	if next_floor == null:
		push_error("Dungeon room scene root must be a Node2D: " + path)
		_loading_floor = false
		return

	if current_floor:
		var previous_floor := current_floor
		previous_floor.queue_free()
		await previous_floor.tree_exited

	current_floor = next_floor
	AudioManager.play_music(&"boss" if path == BOSS_FLOOR else &"dungeon")
	floor_holder.add_child(current_floor)
	BattleData.current_floor_path = path

	boss_spawn_point = current_floor.get_node_or_null("BossSpawnPoints/BossSpawnPoint")
	enemy_spawn_points = current_floor.get_node_or_null("EnemySpawnPoints")
	_register_trial_npcs()
	_register_room_puzzles()
	_refresh_floor_gate()
	_update_trial_objective()

	# Per-floor state resets (enemies were freed with the old floor)
	active_enemies = 0
	minotaur_spawned = false
	minotaur_instance = null

	var spawn_node := current_floor.get_node_or_null(spawn_marker)
	print(
		"DungeonManager.load_floor path='%s' spawn_marker='%s' found=%s class='%s'."
		% [
			path,
			spawn_marker,
			spawn_node != null,
			spawn_node.get_class() if spawn_node != null else "<none>"
		]
	)
	if move_player:
		var spawn := spawn_node as Node2D
		var player = get_parent().get_node_or_null("player")
		if spawn == null:
			push_error(
				"Dungeon room '%s' has no spawn marker '%s'."
				% [path, spawn_marker]
			)
		elif player == null:
			push_error("DungeonManager could not find the player!")
		else:
			var spawn_guard = PLAYER_SPAWN_GUARD.new()
			await spawn_guard.ensure_player_at_spawn(
				player,
				spawn.global_position
			)
			_sync_priestess_companion(player)
	else:
		var player = get_parent().get_node_or_null("player")
		if player != null:
			_sync_priestess_companion(player)

	_loading_floor = false
	if move_player:
		_spawn_room_encounters()
		_spawn_wandering_merchant()
		if _is_boss_floor() and minotaur_spawned:
			_play_boss_intro()
		# Autosave on every dungeon/room entry, not only on the first load.
		if not BattleData.returning_from_battle:
			call_deferred("_autosave_area_entry")


func _sync_priestess_companion(player: Node2D) -> void:
	var companion := get_tree().get_first_node_in_group("priestess_companion")
	var scene_priestess := get_parent().get_node_or_null("Priestess")
	if (
		companion != null
		and scene_priestess != null
		and scene_priestess != companion
	):
		scene_priestess.queue_free()

	if companion == null:
		companion = scene_priestess
		if companion == null:
			push_error(
				"Dungeon scene is missing its Priestess node. "
				+ "Add the Priestess scene instance to current_level.tscn."
			)
			return
		if not companion.has_method("become_companion"):
			push_error("Dungeon Priestess does not expose become_companion().")
			return

		var dialogue_box := companion.get("dialogue_box") as Control
		if dialogue_box == null:
			dialogue_box = DIALOGUE_BOX_SCENE.instantiate() as Control
			if dialogue_box == null:
				push_error("Could not instantiate the Priestess DialogueBox.")
				return
			companion.set("dialogue_box", dialogue_box)
			companion.add_child(dialogue_box)
		companion.call("become_companion", player, dialogue_box)
		return

	if companion.has_method("become_companion"):
		var dialogue_box := companion.get("dialogue_box") as Control
		if not is_instance_valid(dialogue_box):
			dialogue_box = DIALOGUE_BOX_SCENE.instantiate() as Control
			if dialogue_box == null:
				push_error("Could not instantiate the Priestess DialogueBox.")
				return
			companion.set("dialogue_box", dialogue_box)
			companion.add_child(dialogue_box)
		companion.call("become_companion", player, dialogue_box)
	elif companion.has_method("sync_with_player"):
		companion.call("sync_with_player", player)


func _spawn_room_encounters() -> void:
	if PlayerData.saved_boss_completed:
		print("Boss already completed. No Minotaur will be spawned.")
		return

	if _is_boss_floor():
		if _all_trials_completed():
			spawn_minotaur()
		return

	if enemy_spawn_points == null:
		push_warning("No enemy spawn points found!")
		return

	var spawn_points := enemy_spawn_points.get_children()
	spawn_points.shuffle()
	var spawn_count := mini(spawn_points.size(), max_active_enemies)
	for spawn_index in range(spawn_count):
		var spawn_point := spawn_points[spawn_index] as Node2D
		if spawn_point != null:
			spawn_enemy(spawn_point)


## Autosaves when the player enters a dungeon or a new room: writes the full
## progress save and refreshes the respawn checkpoint used by the death screen.
func _autosave_area_entry() -> void:
	if not is_inside_tree():
		return

	if Session.is_logged_in():
		if not GameAPI.save_progress():
			push_error("Could not start the area-entry autosave.")

	if not GameAPI.save_checkpoint():
		if Session.is_logged_in():
			push_error("Could not start the area-entry checkpoint save.")
		return

	if not Session.is_logged_in():
		print("Area-entry checkpoint cached for this offline session.")


## Spends the dropped gold as coin pickups around [param at] (world space).
func drop_gold(amount: int, at: Vector2) -> void:
	if amount <= 0 or not is_instance_valid(current_floor):
		return
	var coin_count := clampi(int(ceil(float(amount) / 25.0)), 1, 6)
	var remaining := amount
	for index in coin_count:
		var coin := GOLD_COIN_SCENE.instantiate()
		var share := int(
			ceil(float(remaining) / float(coin_count - index))
		)
		remaining -= share
		coin.amount = share
		coin.position = (
			current_floor.to_local(at)
			+ Vector2(randf_range(-28.0, 28.0), randf_range(-18.0, 18.0))
		)
		current_floor.add_child(coin)


## Places the Wandering Merchant at a random spot on Floor 1 and Floor 2
## (including their rooms).
func _spawn_wandering_merchant() -> void:
	if not is_instance_valid(current_floor):
		return
	var path := current_floor.scene_file_path
	if not (
		path.begins_with("res://scenes/maps/levels/Floor 1/")
		or path.begins_with("res://scenes/maps/levels/Floor 2/")
	):
		return
	if current_floor.get_node_or_null("WanderingMerchant") != null:
		return

	var merchant := MERCHANT_SCENE.instantiate() as Node2D
	if merchant == null:
		return

	# Candidate spots, preferred in this order: enemy spawn markers, then the
	# room's entry markers. Every spot is checked against the walls.
	var candidates: Array[Vector2] = []
	var spawn_points := current_floor.get_node_or_null("EnemySpawnPoints")
	if spawn_points != null:
		var points := spawn_points.get_children()
		points.shuffle()
		for point in points:
			if point is Node2D:
				candidates.append((point as Node2D).position)
	for marker_name in [
		"RoomEntry", "DungeonSpawn", "HellGateReturn", "RoomEntry2"
	]:
		var marker := current_floor.get_node_or_null(marker_name) as Node2D
		if marker != null:
			candidates.append(marker.position)

	for candidate in candidates:
		for attempt in 4:
			var offset := Vector2.ZERO
			if attempt > 0:
				offset = Vector2(
					randf_range(-24.0, 24.0), randf_range(-20.0, 20.0)
				)
			var spot: Vector2 = candidate + offset
			if not _is_merchant_spot_clear(spot):
				continue
			merchant.name = "WanderingMerchant"
			merchant.position = spot
			current_floor.add_child(merchant)
			print("Wandering Merchant spawned at: ", merchant.global_position)
			return

	merchant.queue_free()
	push_warning("No clear spot found for the Wandering Merchant.")


## True when a merchant-sized circle at [param local_position] is free of
## walls (characters and areas are ignored).
func _is_merchant_spot_clear(local_position: Vector2) -> bool:
	if not is_instance_valid(current_floor):
		return false
	var space := current_floor.get_world_2d().direct_space_state
	if space == null:
		return false

	var shape := CircleShape2D.new()
	shape.radius = 12.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(
		0.0, current_floor.to_global(local_position)
	)
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false

	for hit in space.intersect_shape(query, 8):
		var collider: Object = hit.get("collider")
		if collider == null:
			continue
		if collider is CharacterBody2D or collider is Area2D:
			continue
		return false
	return true


func spawn_minotaur() -> void:
	if minotaur_spawned or PlayerData.saved_boss_completed:
		return

	if not _is_boss_floor():
		return

	if not _all_trials_completed():
		return

	if boss_spawn_point == null:
		push_error("BossSpawnPoints/BossSpawnPoint was not found!")
		return

	minotaur_instance = MINOTAUR_SCENE.instantiate()
	_apply_dungeon_level(minotaur_instance)
	minotaur_instance.position = current_floor.to_local(
		boss_spawn_point.global_position
	)
	current_floor.add_child(minotaur_instance)
	minotaur_spawned = true

	print("Minotaur spawned at: ", minotaur_instance.global_position)


func spawn_enemy(spawn_point: Node2D) -> void:
	if active_enemies >= max_active_enemies:
		return

	if enemy_scene == null:
		push_error("DungeonManager enemy_scene has not been assigned!")
		return

	if enemy_spawn_points == null:
		push_warning("No enemy spawn points found!")
		return

	var enemy := enemy_scene.instantiate() as Node2D
	if enemy == null:
		push_error("DungeonManager could not instantiate enemy_scene as a Node2D.")
		return
	_apply_dungeon_level(enemy)
	enemy.position = current_floor.to_local(spawn_point.global_position)
	current_floor.add_child(enemy)

	active_enemies += 1

	print("Enemy spawned!")
	print("Active enemies: ", active_enemies)


func _apply_dungeon_level(enemy: Node) -> void:
	if enemy.has_method("set_dungeon_level"):
		enemy.call("set_dungeon_level", Session.dungeon_level)


## Applies the current (continuous, floor-1-carried) dungeon level to an enemy.
func apply_dungeon_level_to(enemy: Node) -> void:
	_apply_dungeon_level(enemy)


func _update_dungeon_level_label() -> void:
	dungeon_level_label.text = "Dungeon Level: %d / %d" % [
		Session.dungeon_level,
		Session.MAX_DUNGEON_LEVEL
	]


## Keeps the HUD footer current when the level changes outside this scene
## (e.g. a boss battle raises it while the dungeon scene is in an overlay).
func _on_dungeon_level_changed(_new_level: int) -> void:
	if is_instance_valid(dungeon_level_label):
		_update_dungeon_level_label()


func _rescale_current_floor_enemies() -> void:
	if not is_instance_valid(current_floor):
		return

	for enemy in current_floor.find_children("*", "", true, false):
		_apply_dungeon_level(enemy)


func capture_room_enemies_for_battle(engaged_enemy: Node) -> void:
	BattleData.room_enemy_snapshot.clear()
	BattleData.enemy_instance_id = (
		engaged_enemy.get_instance_id()
		if is_instance_valid(engaged_enemy)
		else 0
	)

	for child in current_floor.get_children():
		if not child.is_in_group("enemies"):
			continue

		if child.scene_file_path.is_empty():
			push_error(
				"Cannot preserve battle enemy '%s': it has no source scene."
				% child.name
			)
			continue

		BattleData.room_enemy_snapshot.append(
			{
				"scene_path": child.scene_file_path,
				"global_position": child.global_position,
				"instance_id": child.get_instance_id(),
				"spawn_id": str(child.get_meta("spawn_id", ""))
			}
		)


func _restore_room_enemies_from_battle() -> void:
	for enemy_state in BattleData.room_enemy_snapshot:
		var instance_id := int(enemy_state.get("instance_id", 0))
		if BattleData.enemy_defeated and instance_id == BattleData.enemy_instance_id:
			continue

		var scene_path := str(enemy_state.get("scene_path", ""))
		var enemy_scene_resource := load(scene_path) as PackedScene
		if enemy_scene_resource == null:
			push_error("Could not reload battle room enemy scene: " + scene_path)
			continue

		var enemy := enemy_scene_resource.instantiate() as Node2D
		if enemy == null:
			push_error("Battle room enemy scene root must be a Node2D: " + scene_path)
			continue
		_apply_dungeon_level(enemy)

		var spawn_id := str(enemy_state.get("spawn_id", ""))
		if not spawn_id.is_empty():
			enemy.set_meta("spawn_id", spawn_id)
		var saved_global_position: Vector2 = enemy_state.get(
			"global_position",
			Vector2.ZERO
		)
		enemy.position = current_floor.to_local(saved_global_position)
		current_floor.add_child(enemy)
		active_enemies += 1

	BattleData.battle_return_grace_until_msec = Time.get_ticks_msec() + 2000
	BattleData.room_enemy_snapshot.clear()
	BattleData.enemy_instance_id = 0
	BattleData.enemy = null
	# A room with no objective that ends up empty counts as cleared.
	call_deferred("_evaluate_room_clear")


func enemy_defeated(
	exp_reward: int,
	gold_reward: int,
	score_reward: int
) -> void:
	print("DEBUG: enemy_defeated called")
	Session.record_dungeon_enemy_kill(
		exp_reward,
		gold_reward,
		score_reward
	)
	enemies_defeated = Session.dungeon_enemies_defeated
	print("DUNGEON COUNT: ", enemies_defeated)
	print("SESSION DUNGEON COUNT: ", Session.dungeon_enemies_defeated)
	print("LOGGED IN: ", Session.is_logged_in())
	active_enemies = max(active_enemies - 1, 0)

	print("Dungeon kills: ", enemies_defeated)
	print("Active enemies: ", active_enemies)
	print("Global score: ", Session.score)

	if Session.is_logged_in() and not BattleData.battle_overlay_active:
		GameAPI.save_progress()

	# A room with no objective that ends up empty counts as cleared.
	call_deferred("_evaluate_room_clear")


func mark_enemy_removed_for_battle_win() -> void:
	# Kill/rewards are handled by the battle scene; this only syncs room bookkeeping.
	active_enemies = max(active_enemies - 1, 0)
	# A room with no objective that ends up empty counts as cleared.
	call_deferred("_evaluate_room_clear")


func _register_trial_npcs() -> void:
	for node in current_floor.find_children("*", "", true, false):
		if not node.is_in_group("minotaur_trial"):
			continue

		var trial_id := StringName(str(node.get("trial_id")))
		if not MINOTAUR_TRIAL_IDS.has(trial_id):
			push_error("Unknown Minotaur trial id '%s' on %s." % [trial_id, node.name])
			continue
		if not node.has_signal("trial_completed"):
			push_error("Minotaur trial '%s' has no trial_completed signal." % trial_id)
			continue

		var callback := Callable(self, "_on_trial_completed")
		if not node.is_connected("trial_completed", callback):
			node.connect("trial_completed", callback)
		if node.has_method("set_trial_completed"):
			node.call(
				"set_trial_completed",
				Session.floor1_trials_completed.has(trial_id)
			)


func _on_trial_completed(trial_id: StringName) -> void:
	if not MINOTAUR_TRIAL_IDS.has(trial_id):
		push_error("Cannot count unknown Minotaur trial '%s'." % trial_id)
		return
	if Session.floor1_trials_completed.has(trial_id):
		return

	Session.floor1_trials_completed.append(trial_id)
	Session.record_cleared_spawn("floor1_trial_" + str(trial_id))
	# Clearing a room raises boss + enemy levels; scaling CONTINUES.
	_record_room_cleared(_room_key())
	Session.award_gold(TRIAL_GOLD_REWARD)
	print(
		"Minotaur trials completed: ",
		Session.floor1_trials_completed.size(),
		"/",
		MINOTAUR_TRIAL_IDS.size()
	)
	print("Awarded ", TRIAL_GOLD_REWARD, " gold for trial ", trial_id)

	if Session.is_logged_in() and not GameAPI.save_progress():
		push_error("Could not start saving progress after completing a Minotaur trial.")

	_update_trial_objective()
	_refresh_floor_gate()
	if _all_trials_completed():
		# Floor 1's last dungeon level is 4: clearing the 3rd trial room
		# above already granted it (1 start + 3 rooms). Pin it exactly so
		# Floor 2 can start one level higher (5), and already-corrected/
		# healed saves stay at 4 here.
		Session.set_dungeon_level(FLOOR1_LAST_LEVEL)
		_update_dungeon_level_label()
		_rescale_current_floor_enemies()
		print(
			"Floor 1 complete: last dungeon level is %d; "
			% FLOOR1_LAST_LEVEL
			+ "Floor 2 will start at level %d." % FLOOR2_FIRST_LEVEL
		)
		spawn_minotaur()


func _all_trials_completed() -> bool:
	for trial_id in MINOTAUR_TRIAL_IDS:
		if not Session.floor1_trials_completed.has(trial_id):
			return false
	return true


## ============================================================
## Dungeon level scaling: +1 level every time a room is cleared.
## The shared Session.dungeon_level STARTS at 1 on floor 1 and
## CONTINUES across floors/rooms; it is never reset when changing
## floors. Floor 1's last level is 4 (see FLOOR1_LAST_LEVEL). Floor 2
## starts at 5 (+1 on entry), defeating the Minotaur adds +1 (-> 6),
## then each room clear adds +1: D -> 7, E -> 8, F -> 9, G -> 10.
## The shared cap is Session.MAX_DUNGEON_LEVEL (10). Enemies and bosses
## gain 2 levels for each dungeon level (Session.scale_enemy_stat /
## Session.get_enemy_level).
## ============================================================


func _room_key() -> String:
	if not is_instance_valid(current_floor):
		return ""
	return current_floor.scene_file_path


func _increase_dungeon_level(reason: String) -> void:
	var before := Session.dungeon_level
	Session.add_dungeon_level(1)
	_update_dungeon_level_label()
	_rescale_current_floor_enemies()
	print(
		"Dungeon level %d -> %d (%s); boss + enemies re-scaled."
		% [before, Session.dungeon_level, reason]
	)
	if Session.is_logged_in() and not GameAPI.save_progress():
		push_error("Could not start saving progress after dungeon level increase.")


## A room was newly cleared: raise level once, re-scale current room.
func _record_room_cleared(room_key: String) -> bool:
	if room_key.is_empty():
		return false
	if not Session.record_cleared_room(room_key):
		return false
	_increase_dungeon_level("room cleared: " + room_key)
	return true


## Floor-1 + Floor-2 room puzzles (PuzzleBase) count as clearing the room.
func _register_room_puzzles() -> void:
	if not is_instance_valid(current_floor):
		return
	for node in current_floor.find_children("*", "", true, false):
		if not (node is PuzzleBase):
			continue
		if not node.has_signal("puzzle_solved"):
			continue
		var callback := Callable(self, "_on_room_puzzle_solved")
		if not node.is_connected("puzzle_solved", callback):
			# Deferred: let PuzzleBase finish recording its own solved state first.
			node.connect("puzzle_solved", callback, CONNECT_DEFERRED)


func _on_room_puzzle_solved(_puzzle_id: String, _clear_time: float) -> void:
	_record_room_cleared(_room_key())


## Rooms WITHOUT their own objective (no puzzle, no trial): clearing the
## room = every enemy in it defeated. Used for e.g. Floor 2 room G.
func _evaluate_room_clear() -> void:
	if not is_instance_valid(current_floor):
		return
	var room_key := _room_key()
	if room_key.is_empty():
		return
	# Only rooms (not floor hubs) can be "cleared" this way.
	if not room_key.contains("/rooms/"):
		return
	if Session.is_room_cleared(room_key):
		return
	if _room_has_objective_node(current_floor):
		return  # counted via its own trial/puzzle signal
	if _room_has_live_enemies(current_floor):
		return
	_record_room_cleared(room_key)


func _room_has_objective_node(room: Node) -> bool:
	for node in room.find_children("*", "", true, false):
		if node is PuzzleBase:
			return true
		if node.is_in_group("minotaur_trial"):
			return true
	return false


func _room_has_live_enemies(room: Node) -> bool:
	for node in room.find_children("*", "", true, false):
		if not node.is_in_group("enemies"):
			continue
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		if node.is_queued_for_deletion():
			continue
		return true
	return false


func _update_trial_objective() -> void:
	if trial_objective_panel == null:
		push_error("Minotaur trial objective panel was not found.")
		return

	var completed_count := 0
	for trial_index in range(MINOTAUR_TRIAL_IDS.size()):
		var trial_id: StringName = MINOTAUR_TRIAL_IDS[trial_index]
		var completed := Session.floor1_trials_completed.has(trial_id)
		if completed:
			completed_count += 1

		var label := trial_objective_panel.get_node_or_null(
			"VBoxContainer/Trial%dLabel" % (trial_index + 1)
		) as Label
		if label == null:
			push_error("Minotaur objective panel is missing Trial%dLabel." % (trial_index + 1))
			continue

		var room_name := String(trial_id).replace("_", " ").capitalize()
		label.text = "%s Trial %d: %s" % [
			"[x]" if completed else "[ ]",
			trial_index + 1,
			room_name
		]

	var count_label := trial_objective_panel.get_node_or_null(
		"VBoxContainer/ProgressLabel"
	) as Label
	if count_label != null:
		count_label.text = "Progress: %d / %d" % [
			completed_count,
			MINOTAUR_TRIAL_IDS.size()
		]

	trial_objective_panel.show()


func _refresh_floor_gate() -> void:
	if not _all_trials_completed():
		return

	var gate := current_floor.get_node_or_null("Decors/Floor1Gate") as StaticBody2D
	if gate == null:
		return

	gate.hide()
	gate.collision_layer = 0
	gate.collision_mask = 0
	for collision_shape in gate.find_children("*", "CollisionShape2D", true, false):
		collision_shape.set_deferred("disabled", true)


func _is_boss_floor() -> bool:
	return BattleData.current_floor_path == BOSS_FLOOR


func _start_boss_battle(minotaur: Node) -> void:
	var player := get_parent().get_node_or_null("player") as Node2D
	if player == null or not is_instance_valid(minotaur):
		return
	_set_minotaur_passive(minotaur, false)
	minotaur.call("start_battle", player)


func _play_boss_intro() -> void:
	if _boss_intro_running or not is_instance_valid(minotaur_instance):
		return
	var player := get_parent().get_node_or_null("player") as Node2D
	if player == null:
		push_error("Boss intro: player not found.")
		return

	_boss_intro_running = true
	_set_player_controllable(player, false)
	_set_minotaur_passive(minotaur_instance, true)

	var sprite := player.get_node_or_null("Knight") as AnimatedSprite2D
	var stop_pos := minotaur_instance.global_position + Vector2(-128, 0)
	var direction := stop_pos - player.global_position
	var facing := _direction_name(direction)

	if sprite != null:
		_play_player_anim(sprite, "walk_" + facing)

	var walk_time := player.global_position.distance_to(stop_pos) / INTRO_WALK_SPEED

	# Priestess: match the player's pace, then ease down to a slow walk
	var priestess := get_tree().get_first_node_in_group("priestess_companion")
	var priestess_speed := 0.0
	var priestess_follow_distance := 0.0
	if priestess != null:
		priestess_speed = priestess.follow_speed
		priestess_follow_distance = priestess.follow_distance
		priestess.follow_speed = INTRO_WALK_SPEED
		# Stops her from teleporting to the player when she lags behind
		priestess.follow_distance = 600.0
		var slow_tween := create_tween()
		slow_tween.tween_property(
			priestess, "follow_speed", PRIESTESS_APPROACH_SPEED, walk_time
		)

	var tween := create_tween()
	tween.tween_property(player, "global_position", stop_pos, walk_time)
	await tween.finished

	# Player stops: face the Minotaur and idle immediately
	var face_boss := _direction_name(
		minotaur_instance.global_position - player.global_position
	)
	if player.has_method("face_toward"):
		player.call("face_toward", minotaur_instance.global_position)
	elif sprite != null:
		_play_player_anim(sprite, "idle_" + face_boss)

	# Let the Priestess catch up, then restore her values and face the boss
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(priestess):
		priestess.follow_speed = priestess_speed
		priestess.follow_distance = priestess_follow_distance
		if priestess.has_method("face_toward"):
			priestess.call("face_toward", minotaur_instance.global_position)

	await _run_boss_dialogue()

	_boss_intro_running = false
	_set_player_controllable(player, true)
	_start_boss_battle(minotaur_instance)


func _direction_name(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x > 0.0 else "left"
	return "down" if direction.y > 0.0 else "up"


func _play_player_anim(sprite: AnimatedSprite2D, anim: String) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)
	else:
		push_warning("Boss intro: player has no animation '%s'." % anim)


func _set_player_controllable(player: Node, enabled: bool) -> void:
	player.set_physics_process(enabled)
	player.set_process_unhandled_input(enabled)


func _set_minotaur_passive(minotaur: Node, passive: bool) -> void:
	if is_instance_valid(minotaur) and minotaur.has_method("set_passive"):
		minotaur.call("set_passive", passive)


func _run_boss_dialogue() -> void:
	var box := _get_boss_dialogue_box()
	if (
		box == null
		or not box.has_method("start")
		or not box.has_signal("dialogue_finished")
	):
		push_error("Boss intro: no usable DialogueBox found.")
		await get_tree().create_timer(1.0).timeout
		return

	# This declaration was missing in the previous version.
	var name_label := box.get_node_or_null("%NameLabel") as Label

	var speaker := "Boss"
	var lines: Array = []
	if is_instance_valid(minotaur_instance):
		speaker = str(minotaur_instance.get("boss_name"))
		if minotaur_instance.has_method("get_intro_lines"):
			for line in minotaur_instance.call("get_intro_lines"):
				lines.append({"speaker": speaker, "text": line})

	if lines.is_empty():
		push_warning("Boss intro: no intro lines found; skipping dialogue.")
		return

	if name_label != null:
		name_label.text = speaker

	box.call("start", lines)
	await Signal(box, "dialogue_finished")


func _get_boss_dialogue_box() -> Control:
	var companion := get_tree().get_first_node_in_group("priestess_companion")
	if companion != null:
		var box = companion.get("dialogue_box")
		if is_instance_valid(box):
			return box as Control
	return null


func can_enter_boss_floor() -> bool:
	return _all_trials_completed()


func go_to_boss_floor() -> void:
	if _loading_floor:
		return
	if not _all_trials_completed():
		print("Boss floor locked: finish all trials first.")
		return
	if not ResourceLoader.exists(BOSS_FLOOR):
		push_error("Boss floor scene not found: " + BOSS_FLOOR)
		return
	# Floor 2 continues the level Floor 1 ended on, plus one step for the
	# new floor (4 -> 5). The Minotaur spawns at that level.
	_ensure_floor_starting_level(BOSS_FLOOR)
	print(
		"Entering Floor 2 at dungeon level %d "
		% Session.dungeon_level
		+ "(Floor 1 ended at %d; Floor 2 starts one level higher)."
		% FLOOR1_LAST_LEVEL
	)
	load_floor(BOSS_FLOOR)
