extends Node2D

@export var boss_battle_scale := Vector2(6, 6)
@export var boss_battle_position := Vector2(924, 182)

var _base_enemy_scale := Vector2.ONE
const MEMORY_PUZZLE_SCENE = preload("res://scenes/battle/MemoryPuzzle.tscn")
const CHIMP_MEMORY_TEST_SCENE = preload("res://scenes/battle/ChimpMemoryTest.tscn")
const ENEMY_SPRITE_FRAMES: Dictionary[String, SpriteFrames] = {
	"goblin": preload("res://resources/mobs/Goblin.tres"),
	"orc": preload("res://resources/mobs/orc.tres"),
	"boss": preload("res://resources/mobs/Minotaur.tres")
}

const MELEE_CHARACTERS := [1]  # 1 = Knight
const DASH_SPEED := 600.0
const PROJECTILE_RELEASE_FRAME := {2: 3, 3: 3, 4: 3}
const PROJECTILE_SCENES := {
	2: preload("res://scenes/battle/MageProjectile.tscn"),
	3: preload("res://scenes/battle/MageProjectile.tscn"),  # Rogue placeholder
	4: preload("res://scenes/battle/ArrowProjectile.tscn"),
}

# How far left of the enemy sprite's center the Knight stops / projectiles land.
# Empty space left between the Knight and the enemy when he stops.
@export var melee_gap := 20.0
@export var projectile_hit_offset := 60.0

# true = enemy dashes to the player, false = enemy fires a projectile
const ENEMY_IS_MELEE := {
	"goblin": true,
	"orc": true,
	"boss": false,
}

const ENEMY_PROJECTILE_SCENE := preload("res://scenes/battle/MageProjectile.tscn")  # placeholder
const ENEMY_DASH_SPEED := 1000.0

# How far right of the player the enemy stops / projectiles land
@export var enemy_stop_offset := 200.0
@export var enemy_projectile_hit_offset := 40.0
# Where the projectile leaves the enemy, relative to its sprite
@export var enemy_projectile_origin := Vector2(-80, -20)

var enemy_attacking := false

@onready var player_node: Node2D = $player
@onready var projectile_spawn: Marker2D = $player/ProjectileSpawn

var current_puzzle = null
var current_chimp_test = null
var enemy_hp := 20
var enemy_damage := 10
var enemy_type := ""
var puzzle_turn := 0
var player_max_hp: int:
	get:
		return PlayerData.current_max_hp
	set(value):
		PlayerData.set_max_hp(value)
var player_hp: int:
	get:
		return PlayerData.current_hp
	set(value):
		PlayerData.set_current_hp(value)

var player_turn := true
var battle_ended := false
var player_hit_effect_running := false
var boss_hit_effect_running := false

@onready var boss_hp_bar: ProgressBar = \
	$CanvasLayer/MarginContainerBoss/BossUI/BossHPBar
@onready var player_hp_bar: ProgressBar = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/PlayerHPBar
@onready var turn_label: Label = $CanvasLayer/TurnLabel
@onready var attack_button: Button = \
	$CanvasLayer/Actions/HBoxContainer/AttackButton
@onready var heal_button: Button = \
	$CanvasLayer/Actions/HBoxContainer/HealButton
@onready var run_button: Button = \
	$CanvasLayer/Actions/HBoxContainer/RunButton
@onready var player_name_label: Label = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/PlayerNameLabel
@onready var player_hp_value_label: Label = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/InfoRow/HPValueLabel
@onready var player_def_label: Label = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/InfoRow/DefLabel
@onready var enemy_sprite: AnimatedSprite2D = $Enemy/AnimatedSprite2D
@onready var player_sprite: AnimatedSprite2D = $player/AnimatedSprite2D
@onready var enemy_name_label: Label = \
	$CanvasLayer/MarginContainerBoss/BossUI/BossNameLabel
@onready var boss_ui: Control = $CanvasLayer/MarginContainerBoss/BossUI
@onready var player_ui: Control = $CanvasLayer/MarginContainerPlayer
@onready var actions: Control = $CanvasLayer/Actions
@onready var dodge_popup: Control = $CanvasLayer/DodgePopup
@onready var dodge_battle: Control = $CanvasLayer/DodgePopup/DodgeBattle


func _ready() -> void:
	enemy_type = _resolve_enemy_type()
	if not _load_enemy_sprite_frames():
		attack_button.disabled = true
		return

	if not dodge_battle.player_hit.is_connected(_on_dodge_player_hit):
		dodge_battle.player_hit.connect(_on_dodge_player_hit)
	if not PlayerData.health_changed.is_connected(_on_player_health_changed):
		PlayerData.health_changed.connect(_on_player_health_changed)
	if not run_button.pressed.is_connected(_on_run_button_pressed):
		run_button.pressed.connect(_on_run_button_pressed)
	if not heal_button.pressed.is_connected(_on_heal_button_pressed):
		heal_button.pressed.connect(_on_heal_button_pressed)

	enemy_hp = maxi(BattleData.enemy_hp, 1)
	enemy_damage = maxi(BattleData.enemy_damage, 0)
	if (
		enemy_type == "boss"
		and BattleData.enemy == null
		and BattleData.enemy_name.is_empty()
	):
		enemy_hp = 500
	boss_hp_bar.max_value = enemy_hp
	boss_hp_bar.value = enemy_hp
	var display_enemy_name := BattleData.enemy_name.strip_edges()
	match enemy_type:
		"goblin":
			enemy_name_label.text = "GOBLIN"
		"orc":
			enemy_name_label.text = "ORC"
		_:
			enemy_name_label.text = (
				display_enemy_name
				if not display_enemy_name.is_empty()
				else enemy_type.to_upper()
			)
	enemy_name_label.text += "  LV. %d" % clampi(
		BattleData.enemy_level,
		1,
		Session.MAX_DUNGEON_LEVEL
	)

	_on_player_health_changed(player_hp, player_max_hp)
	player_name_label.text = Session.username
	player_def_label.text = "DEF %d" % maxi(PlayerData.saved_defense, 0)
	load_selected_character()

	enemy_sprite.stop()
	enemy_sprite.frame = 0
	enemy_sprite.frame_progress = 0.0
	if enemy_type in ["goblin", "orc"]:
		enemy_sprite.scale = Vector2(3, 3)
	_base_enemy_scale = enemy_sprite.scale
	if enemy_type == "boss":
		enemy_sprite.scale = (
			BattleData.boss_battle_scale
			if BattleData.boss_battle_scale != Vector2.ZERO
			else boss_battle_scale
		)
		enemy_sprite.position = (
			BattleData.boss_battle_position
			if BattleData.boss_battle_position != Vector2.ZERO
			else boss_battle_position
		)
	_play_enemy_idle()
	player_sprite.play("idle_right")
	dodge_popup.visible = false
	update_turn_ui()


func _resolve_enemy_type() -> String:
	var resolved_type := BattleData.enemy_type.strip_edges().to_lower()
	if not resolved_type.is_empty():
		return resolved_type

	var identity := BattleData.enemy_name.to_lower()
	if identity.contains("orc"):
		return "orc"
	if identity.contains("goblin") or identity.contains("dummy"):
		return "goblin"
	if identity.contains("boss") or identity.contains("minotaur"):
		return "boss"

	if is_instance_valid(BattleData.enemy):
		var scene_path: String = BattleData.enemy.scene_file_path.to_lower()
		if scene_path.contains("orc"):
			return "orc"
		if scene_path.contains("goblin"):
			return "goblin"

	return "boss"


func _load_enemy_sprite_frames() -> bool:
	var frames: SpriteFrames
	if BattleData.enemy_sprite_frames_type == enemy_type:
		frames = BattleData.enemy_sprite_frames
	if frames == null and ENEMY_SPRITE_FRAMES.has(enemy_type):
		frames = ENEMY_SPRITE_FRAMES[enemy_type]
	if frames == null:
		push_error(
			"No SpriteFrames were supplied for enemy type '%s'." % enemy_type
		)
		return false

	enemy_sprite.sprite_frames = frames
	return true


func _play_enemy_idle() -> void:
	if enemy_sprite.sprite_frames == null:
		return

	for animation in [
		&"idle",
		&"default_Idle",
		&"idle_left",
		&"idle_right",
		&"idle_down",
		&"idle_up"
	]:
		if enemy_sprite.sprite_frames.has_animation(animation):
			enemy_sprite.play(animation)
			return

	enemy_sprite.stop()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return

	# Instant-kill cheat (ignore key repeat)
	if event.keycode == KEY_F6 and not event.echo and not battle_ended:
		print("CHEAT ACTIVATED: INSTANT KILL!")
		await damage_boss(enemy_hp)
		return

func update_turn_ui() -> void:
	if battle_ended:
		attack_button.disabled = true
		heal_button.disabled = true
		run_button.disabled = true
		return

	if player_turn:
		turn_label.text = "PLAYER TURN"
		attack_button.disabled = false
		heal_button.disabled = false
		run_button.disabled = false
	else:
		turn_label.text = "ENEMY TURN" if enemy_type != "boss" else "BOSS TURN"
		attack_button.disabled = true
		heal_button.disabled = true
		run_button.disabled = true


func _on_run_button_pressed() -> void:
	if not player_turn or battle_ended:
		return

	battle_ended = true
	BattleData.enemy_defeated = false
	turn_label.text = "YOU ESCAPED!"
	attack_button.disabled = true
	heal_button.disabled = true
	run_button.disabled = true
	actions.hide()

	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return
	_end_battle("run")


func _on_attack_button_pressed() -> void:
	if not player_turn or battle_ended:
		return

	print("Opening Memory Puzzle")
	attack_button.disabled = true
	heal_button.disabled = true
	boss_ui.visible = false
	player_ui.visible = false
	turn_label.visible = false
	actions.visible = false
	puzzle_turn += 1
	
	current_puzzle = MEMORY_PUZZLE_SCENE.instantiate()
	current_puzzle.turn_number = puzzle_turn
	$CanvasLayer.add_child(current_puzzle)
	current_puzzle.puzzle_finished.connect(_on_puzzle_finished)


func _on_heal_button_pressed() -> void:
	if not player_turn or battle_ended:
		return

	print("Opening chimp memory test for healing")
	attack_button.disabled = true
	heal_button.disabled = true
	run_button.disabled = true
	boss_ui.visible = false
	player_ui.visible = false
	turn_label.visible = false
	actions.visible = false

	current_chimp_test = CHIMP_MEMORY_TEST_SCENE.instantiate()
	$CanvasLayer.add_child(current_chimp_test)
	current_chimp_test.test_finished.connect(_on_chimp_test_finished)


func _on_chimp_test_finished(success: bool) -> void:
	if battle_ended:
		return

	if is_instance_valid(current_chimp_test):
		current_chimp_test.queue_free()
		current_chimp_test = null

	boss_ui.visible = true
	player_ui.visible = true
	turn_label.visible = true
	actions.visible = true
	attack_button.disabled = true
	heal_button.disabled = true
	run_button.disabled = true

	if success:
		var heal_amount := _calculate_heal_amount()
		var previous_hp := player_hp
		player_hp = mini(player_hp + heal_amount, player_max_hp)
		var healed := player_hp - previous_hp
		turn_label.text = "HEALED +%d" % healed
		print("Chimp test passed! Healed ", healed, " HP.")
	else:
		turn_label.text = "MEMORY FAILED!"
		print("Chimp test failed. No healing.")

	await get_tree().create_timer(0.9).timeout
	if battle_ended or not is_inside_tree():
		return

	player_turn = false
	update_turn_ui()

	$BattleTimer.start()
	await $BattleTimer.timeout
	if not battle_ended:
		boss_turn()


func _calculate_heal_amount() -> int:
	var maximum_hp := maxi(player_max_hp, 1)
	var defense := maxi(PlayerData.saved_defense, 0)
	# 20% of max HP plus 0.2% of defense.
	return maxi(int(round(maximum_hp * 0.20 + defense * 0.002)), 1)


func _on_puzzle_finished(success: bool) -> void:
	if battle_ended:
		return

	print("Puzzle finished. Success: ", success)
	if is_instance_valid(current_puzzle):
		current_puzzle.queue_free()
		current_puzzle = null

	if success:
		await get_tree().create_timer(1.0).timeout
		if battle_ended:
			return

		await player_attack()
		if battle_ended:
			return
	else:
		print("Puzzle failed! ", enemy_type.capitalize(), " takes no damage.")

	if battle_ended:
		return

	boss_ui.visible = true
	player_ui.visible = true
	turn_label.visible = true
	actions.visible = true
	player_turn = false
	update_turn_ui()

	$BattleTimer.start()
	await $BattleTimer.timeout
	if not battle_ended:
		boss_turn()


func damage_boss(amount: int) -> void:
	if battle_ended:
		return

	enemy_hp = maxi(enemy_hp - amount, 0)
	boss_hp_bar.value = enemy_hp
	print(enemy_type.capitalize(), " took ", amount, " damage")
	print(enemy_type.capitalize(), " HP: ", enemy_hp)

	if enemy_hp <= 0:
		if enemy_type == "boss":
			await boss_defeated()
		else:
			await enemy_defeated()
	elif enemy_type == "boss":
		boss_hit_effect()
	else:
		await boss_hit_effect()


func boss_hit_effect() -> void:
	if boss_hit_effect_running or battle_ended:
		return

	boss_hit_effect_running = true
	enemy_sprite.modulate = Color(1.0, 0.2, 0.2)
	await get_tree().create_timer(0.15).timeout
	if is_instance_valid(enemy_sprite):
		enemy_sprite.modulate = Color.WHITE
	boss_hit_effect_running = false


func boss_turn() -> void:
	if battle_ended:
		return

	print(enemy_type.to_upper(), " TURN")
	start_dodge_phase()


func start_dodge_phase() -> void:
	if battle_ended:
		return

	attack_button.disabled = true
	heal_button.disabled = true
	actions.visible = false
	boss_ui.visible = true
	player_ui.visible = true
	turn_label.visible = true
	turn_label.text = "DODGE!"
	dodge_popup.visible = true

	match enemy_type:
		"goblin":
			dodge_battle.start_goblin_dodge()
		"orc":
			dodge_battle.start_orc_dodge()
		_:
			dodge_battle.start_boss_dodge()

	await dodge_battle.dodge_finished
	if battle_ended:
		return

	dodge_popup.visible = false
	turn_label.text = "PLAYER TURN"
	actions.visible = true
	player_turn = true
	update_turn_ui()


func _on_dodge_player_hit() -> void:
	print("1. hit received, attacking=", enemy_attacking, " ended=", battle_ended)
	if battle_ended or enemy_attacking:
		return
	enemy_attacking = true

	print(enemy_type.capitalize(), " attack hit the player!")
	await get_tree().create_timer(0.5).timeout
	print("2. starting enemy_attack")
	if battle_ended:
		enemy_attacking = false
		return

	print("3. enemy_attack finished")
	await enemy_attack()
	if battle_ended:
		enemy_attacking = false
		return

	player_hp = maxi(player_hp - enemy_damage, 0)
	print("Player HP: ", player_hp)
	if enemy_type == "boss":
		player_hit_effect()
	else:
		await player_hit_effect()

	enemy_attacking = false

	if player_hp <= 0:
		player_defeated()
	elif Session.is_logged_in() and not BattleData.battle_overlay_active and not GameAPI.save_progress():
		push_error("Could not start saving player HP after an enemy attack.")


func _on_player_health_changed(current_hp: int, maximum_hp: int) -> void:
	player_hp_bar.max_value = maximum_hp
	player_hp_bar.value = current_hp
	if is_instance_valid(player_hp_value_label):
		player_hp_value_label.text = "%d / %d" % [current_hp, maximum_hp]


func player_hit_effect() -> void:
	if player_hit_effect_running:
		return

	player_hit_effect_running = true
	player_sprite.modulate = Color(1.0, 0.15, 0.15)
	await get_tree().create_timer(0.2).timeout
	if is_instance_valid(player_sprite) and player_hp > 0:
		player_sprite.modulate = Color.WHITE
	player_hit_effect_running = false


func enemy_defeated() -> void:
	if battle_ended:
		return

	battle_ended = true
	BattleData.enemy_defeated = true
	print(enemy_type.to_upper(), " DEFEATED!")
	turn_label.visible = true
	turn_label.text = "ENEMY DEFEATED!"
	attack_button.disabled = true
	heal_button.disabled = true
	actions.visible = false
	enemy_sprite.modulate = Color.WHITE

	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return
	if is_instance_valid(enemy_sprite):
		if enemy_sprite.sprite_frames.has_animation("hurt"):
			enemy_sprite.play("hurt")
		else:
			enemy_sprite.stop()

	var should_save_progress := false
	var kill_recorded := false
	var spawn_id := str(BattleData.get_meta("enemy_spawn_id", ""))
	if not spawn_id.is_empty():
		should_save_progress = Session.record_cleared_spawn(spawn_id)

	if not BattleData.kill_counted:
		BattleData.kill_counted = true
		kill_recorded = true
		if BattleData.enemy_is_dungeon:
			Session.record_dungeon_enemy_kill(
				BattleData.enemy_exp_reward,
				BattleData.enemy_gold_reward,
				BattleData.enemy_score_reward
			)
			print(
				"DUNGEON KILLS: ",
				Session.dungeon_enemies_defeated,
				"/10"
			)
		else:
			Session.record_normal_mob_kill(
				BattleData.enemy_exp_reward,
				BattleData.enemy_gold_reward,
				BattleData.enemy_score_reward
			)
		should_save_progress = true

	if should_save_progress and not BattleData.battle_overlay_active:
		if Session.is_logged_in():
			print("Saving enemy kill and reward data to database...")
			if not GameAPI.save_progress():
				push_error("Could not start saving the enemy kill and cleared spawn.")
		elif kill_recorded:
			print("WARNING: Not logged in; kill count was not saved.")
		else:
			print("WARNING: Not logged in; cleared spawn was not saved.")

	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return

	_end_battle("win")


func boss_defeated() -> void:
	if battle_ended:
		return

	battle_ended = true
	BattleData.enemy_defeated = true
	BattleData.kill_counted = true
	print("BOSS DEFEATED!")
	turn_label.visible = true
	turn_label.text = "BOSS DEFEATED!"
	attack_button.disabled = true
	heal_button.disabled = true
	actions.visible = false

	if BattleData.boss_id == "minotaur":
		PlayerData.saved_boss_completed = true
	PlayerData.saved_hp = player_hp
	PlayerData.saved_current_scene = BattleData.return_scene
	PlayerData.saved_position = BattleData.return_position
	Session.record_boss_kill()

	print("TOTAL BOSSES KILLED: ", Session.bosses_killed)
	print("TOTAL MOBS DEFEATED: ", Session.mobs_defeated)
	print("BOSS COMPLETED: ", PlayerData.saved_boss_completed)
	if Session.is_logged_in() and not BattleData.battle_overlay_active:
		print("Saving boss progress to database...")
		if not GameAPI.save_progress():
			push_error("Could not start saving boss completion and rewards.")
	elif not Session.is_logged_in():
		print("WARNING: Not logged in. Boss progress was not saved.")

	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return
	if is_instance_valid(enemy_sprite):
		if enemy_sprite.sprite_frames.has_animation("hurt"):
			enemy_sprite.play("hurt")
		else:
			enemy_sprite.stop()

	# Let the death animation play, then return to the floor the fight started on.
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return

	_end_battle("win")


func player_defeated() -> void:
	if battle_ended:
		return

	battle_ended = true
	print("PLAYER DEFEATED!")
	turn_label.text = "YOU WERE DEFEATED!"
	attack_button.disabled = true
	heal_button.disabled = true
	actions.visible = false
	_end_battle("lose")
	Session.begin_player_death()


func _end_battle(result: String) -> void:
	var bm := get_node_or_null("/root/BattleManager")
	if BattleData.battle_overlay_active and bm != null and bm.has_method("end_battle"):
		bm.call("end_battle", result)
		return
	# Fallback for legacy scene-swap flow.
	if not BattleData.return_scene.is_empty():
		var error := get_tree().change_scene_to_file(BattleData.return_scene)
		if error != OK:
			push_error(
				"Could not return from battle to '%s'. Error: %s"
				% [BattleData.return_scene, error]
			)
	else:
		push_error("Cannot return to dungeon: BattleData.return_scene is empty!")


func load_selected_character() -> void:
	match PlayerData.selected_character:
		1:
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Knight.tres"
			)
		2:
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Mage.tres"
			)
		3:
			push_warning("Rogue SpriteFrames not created yet. Using Mage.")
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Mage.tres"
			)
		4:
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Archer.tres"
			)
		_:
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Mage.tres"
			)


func player_attack() -> void:
	if PlayerData.selected_character in MELEE_CHARACTERS:
		await _melee_attack()
	else:
		await _ranged_attack()


func _melee_attack() -> void:
	var start_pos := player_node.global_position

	var enemy_left_edge := (
		enemy_sprite.global_position.x - _sprite_half_width(enemy_sprite)
	)
	var player_half := _sprite_half_width(player_sprite)
	# The sprite may sit off-center from the player node, so account for that.
	var sprite_offset := player_sprite.global_position.x - player_node.global_position.x

	var target_pos := Vector2(
		enemy_left_edge - melee_gap - player_half - sprite_offset,
		start_pos.y
	)
	var travel_time := start_pos.distance_to(target_pos) / DASH_SPEED

	# Dash in
	player_sprite.flip_h = false
	player_sprite.play("walk_right")
	var dash := create_tween()
	dash.tween_property(player_node, "global_position", target_pos, travel_time)
	await dash.finished
	if not is_inside_tree():
		return

	# Strike
	player_sprite.play("attack_right")
	await player_sprite.animation_finished
	if not is_inside_tree() or battle_ended:
		return

	# Not awaited, so the return dash isn't delayed. Lethal hits set
	# battle_ended synchronously, which the caller checks afterwards.
	damage_boss(30)

	# Dash back (no walk_left, so flip walk_right)
	player_sprite.flip_h = true
	player_sprite.play("walk_right")
	var back := create_tween()
	back.tween_property(player_node, "global_position", start_pos, travel_time)
	await back.finished
	if not is_inside_tree():
		return

	player_sprite.flip_h = false
	player_sprite.play("idle_right")


func _ranged_attack() -> void:
	var char_id: int = PlayerData.selected_character
	var frames := player_sprite.sprite_frames
	var release_frame: int = mini(
		PROJECTILE_RELEASE_FRAME.get(char_id, 3),
		frames.get_frame_count("attack_right") - 1
	)

	player_sprite.play("attack_right")
	while (
		player_sprite.animation == "attack_right"
		and player_sprite.frame < release_frame
	):
		await player_sprite.frame_changed

	var projectile = PROJECTILE_SCENES.get(
		char_id, PROJECTILE_SCENES[2]
	).instantiate()
	add_child(projectile)
	projectile.z_index = 10
	projectile.global_position = projectile_spawn.global_position
	projectile.launch(
		enemy_sprite.global_position + Vector2(-projectile_hit_offset, 0)
	)

	await player_sprite.animation_finished
	if is_inside_tree():
		player_sprite.play("idle_right")

	if is_instance_valid(projectile) and not projectile.has_hit:
		await projectile.hit

	if not is_inside_tree() or battle_ended:
		return
	damage_boss(30)


func enemy_attack() -> void:
	if ENEMY_IS_MELEE.get(enemy_type, false):
		await _enemy_melee_attack()
	else:
		await _enemy_ranged_attack()


func _play_enemy_anim(anim: StringName) -> bool:
	var frames := enemy_sprite.sprite_frames
	if frames != null and frames.has_animation(anim):
		if anim == &"attack":
			frames.set_animation_loop(anim, false)
		enemy_sprite.play(anim)
		return true
	return false


func _enemy_melee_attack() -> void:
	var start_pos := enemy_sprite.global_position
	var target_pos := Vector2(
		player_node.global_position.x + enemy_stop_offset,
		start_pos.y
	)
	var travel_time := start_pos.distance_to(target_pos) / ENEMY_DASH_SPEED

	# Dash in
	_play_enemy_anim(&"walk")
	var dash := create_tween()
	dash.tween_property(enemy_sprite, "global_position", target_pos, travel_time)
	await dash.finished
	if not is_inside_tree() or battle_ended:
		return

	# Strike (returns at the end of the animation, which is the moment of impact)
	if _play_enemy_anim(&"attack"):
		await enemy_sprite.animation_finished
	if not is_inside_tree():
		return

	# Return dash runs in the background so damage isn't delayed
	_enemy_return(start_pos, travel_time)


func _enemy_return(start_pos: Vector2, travel_time: float) -> void:
	_play_enemy_anim(&"walk")
	var back := create_tween()
	back.tween_property(enemy_sprite, "global_position", start_pos, travel_time)
	await back.finished
	if is_inside_tree() and not battle_ended:
		_play_enemy_idle()


func _enemy_ranged_attack() -> void:
	var frames := enemy_sprite.sprite_frames
	var has_attack := frames != null and frames.has_animation("attack")

	if has_attack:
		enemy_sprite.play("attack")
		# Release the projectile halfway through the animation
		var release_frame: int = frames.get_frame_count("attack") / 2
		while enemy_sprite.animation == "attack" and enemy_sprite.frame < release_frame:
			await enemy_sprite.frame_changed

	var projectile = ENEMY_PROJECTILE_SCENE.instantiate()
	add_child(projectile)
	projectile.z_index = 10
	projectile.global_position = (
		enemy_sprite.global_position
		+ enemy_projectile_origin * _enemy_scale_ratio()
	)
	projectile.launch(
		player_sprite.global_position + Vector2(enemy_projectile_hit_offset, 0)
	)

	if has_attack:
		await enemy_sprite.animation_finished
	if is_inside_tree() and not battle_ended:
		_play_enemy_idle()

	if is_instance_valid(projectile) and not projectile.has_hit:
		await projectile.hit


func _sprite_half_width(sprite: AnimatedSprite2D) -> float:
	var frames := sprite.sprite_frames
	if frames == null or not frames.has_animation(sprite.animation):
		return 32.0
	var tex := frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return 32.0
	return tex.get_size().x * absf(sprite.global_scale.x) / 2.0


func _enemy_scale_ratio() -> Vector2:
	return enemy_sprite.scale / _base_enemy_scale
