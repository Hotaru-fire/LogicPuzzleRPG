extends CharacterBody2D

const HEAL_FONT = preload("res://assets/fonts/upheaval/upheavtt.ttf")
const GRASS_FOOTSTEP = preload("res://assets/SFx/grass walking.mp3")
const DUNGEON_FOOTSTEP = preload("res://assets/SFx/dungeon walking v2.mp3")

@export var speed := 200.0

@onready var knight = $Knight
@onready var attack_area = $AttackArea

var last_direction := Vector2.DOWN
var is_attacking := false
var restoring_battle_position := false
var can_move := true
var _camera_bounds_key := ""

# FOOTSTEPS
@onready var footstep_sound = $FootstepSound

var footstep_timer := 0.0
var _footstep_zone := ""
@export var footstep_interval := 0.35

# CHARACTER STATS
var max_hp: int:
	get:
		return PlayerData.current_max_hp
	set(value):
		PlayerData.set_max_hp(value)
@export var max_mana := 100

var hp: int:
	get:
		return PlayerData.current_hp
	set(value):
		PlayerData.set_current_hp(value)
var mana := 100

@export var attack := 30
@export var defense := 10
@export var strength := 20

var base_attack := 30
var base_defense := 10
var death_processed := false

@onready var hit_sound = $HitSound
@onready var hurt_sound = $HurtSound

# A KNIGHT'S OATH
var honor := 0
var max_honor := 6
var honor_cooldown := 0.0
var honor_max_timer := 0.0

var _heal_spark_texture: GradientTexture2D = null

# SKILL COOLDOWNS
var skill_1_cooldown := 0.0
var skill_2_cooldown := 0.0
var skill_3_cooldown := 0.0

var skill_1_max_cooldown := 3.0
var skill_2_max_cooldown := 15.0
var skill_3_max_cooldown := 30.0

@export var skill_3_bonus_per_honor := 5.0

var skill_3_active := false
var skill_3_duration := 0.0

# SKILL 2
var skill_2_active := false
var skill_2_duration := 0.0
var skill_2_heal_timer := 0.0


func _ready() -> void:
	print("PLAYER SELECTED CHARACTER: ", PlayerData.selected_character)

	match PlayerData.selected_character:
		1:
			knight.sprite_frames = preload("res://resources/player characters/Knight.tres")
		2:
			knight.sprite_frames = preload("res://resources/player characters/Mage.tres")
		3:
			knight.sprite_frames = preload("res://resources/player characters/Mage.tres")
		4:
			knight.sprite_frames = preload("res://resources/player characters/Archer.tres")

	print("SpriteFrames currently loaded: ", knight.sprite_frames.resource_path)
	print("Current animation: ", knight.animation)
	print("Current frame: ", knight.frame)

	if PlayerData.has_save_data:
		if PlayerData.saved_max_hp > 0:
			max_hp = PlayerData.saved_max_hp

		hp = PlayerData.saved_hp
		attack = PlayerData.saved_attack
		defense = PlayerData.saved_defense

		# Mana is not loaded from the database.
		mana = max_mana

		if not restoring_battle_position:
			print("HAS SAVE DATA: ", PlayerData.has_save_data)
			print("SAVED POSITION FROM DATABASE: ", PlayerData.saved_position)
			print("PLAYER POSITION BEFORE RESTORE: ", global_position)
			global_position = PlayerData.saved_position
			print("PLAYER POSITION AFTER RESTORE: ", global_position)

	else:
		if PlayerData.current_max_hp < 1:
			PlayerData.reset_health()
		mana = max_mana

	update_attack_area()
	_update_footstep_stream()


func _physics_process(delta: float) -> void:
	if death_processed:
		return

	_sync_camera_limits()

	if not can_move:
		velocity = Vector2.ZERO
		is_attacking = false
		move_and_slide()
		_play_idle_animation()
		return

	var direction = Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	velocity = direction * speed
	move_and_slide()

	# FOOTSTEPS
	if direction != Vector2.ZERO and not is_attacking:
		footstep_timer -= delta

		if footstep_timer <= 0:
			_update_footstep_stream()
			footstep_sound.play()
			footstep_timer = footstep_interval
	else:
		footstep_timer = 0.0

	# CANCEL ATTACK IF PLAYER MOVES
	if is_attacking and direction != Vector2.ZERO:
		is_attacking = false
		last_direction = direction
		update_attack_area()

	if is_attacking:
		return

	# NORMAL MOVEMENT
	if direction != Vector2.ZERO:
		last_direction = direction
		update_attack_area()

		if abs(direction.x) > abs(direction.y):
			if direction.x > 0:
				knight.play("walk_right")
			else:
				knight.play("walk_left")
		else:
			if direction.y > 0:
				knight.play("walk_down")
			else:
				knight.play("walk_up")
	else:
		# IDLE
		_play_idle_animation()


func face_toward(pos: Vector2) -> void:
	var direction := pos - global_position
	if direction == Vector2.ZERO:
		return

	if abs(direction.x) > abs(direction.y):
		last_direction = Vector2.RIGHT if direction.x > 0.0 else Vector2.LEFT
	else:
		last_direction = Vector2.DOWN if direction.y > 0.0 else Vector2.UP

	update_attack_area()
	if not is_attacking:
		_play_idle_animation()


func _play_idle_animation() -> void:
	if last_direction.x > 0:
		knight.play("idle_right")
	elif last_direction.x < 0:
		knight.play("idle_left")
	elif last_direction.y > 0:
		knight.play("idle_down")
	else:
		knight.play("idle_up")


func update_attack_area() -> void:
	if last_direction.x > 0:
		attack_area.position = Vector2(40, 0)
	elif last_direction.x < 0:
		attack_area.position = Vector2(-40, 0)
	elif last_direction.y > 0:
		attack_area.position = Vector2(0, 40)
	elif last_direction.y < 0:
		attack_area.position = Vector2(0, -40)


func take_damage(amount: int) -> void:
	if death_processed:
		return

	var actual_damage = max(amount - defense, 1)
	hp = maxi(hp - actual_damage, 0)

	flash_red()
	hurt_sound.play()
	_shake_camera(3.0 + minf(actual_damage * 0.15, 4.0), 0.22)

	print("Player HP: ", hp, "/", max_hp)

	if hp <= 0:
		die()
	else:
		_persist_health()


func _update_footstep_stream() -> void:
	var zone := "dungeon" if _is_in_dungeon() else "grass"
	if zone == _footstep_zone:
		return
	_footstep_zone = zone
	footstep_sound.stream = (
		DUNGEON_FOOTSTEP if zone == "dungeon" else GRASS_FOOTSTEP
	)


## Dungeon = any floor scene or room under scenes/maps/levels. The overworld
## (world.tscn) and everything else count as outside.
func _is_in_dungeon() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	return str(scene.scene_file_path).begins_with("res://scenes/maps/levels/")


## Keeps the camera inside the current level's tile bounds so the empty
## space around the map is never visible. Recomputes only when the scene
## or the loaded dungeon floor changes.
func _sync_camera_limits() -> void:
	var camera := get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return

	var scene := get_tree().current_scene
	var floor_node: Node = null
	var manager := get_tree().get_first_node_in_group("dungeon_manager")
	if manager != null:
		floor_node = manager.get("current_floor") as Node
	var key := "%s|%s" % [
		str(scene.get_instance_id()) if scene != null else "0",
		str(floor_node.get_instance_id()) if floor_node != null else "0",
	]
	if key == _camera_bounds_key:
		return

	var bounds := _get_level_bounds()
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return  # Tilemaps not ready yet; try again next frame.

	_camera_bounds_key = key
	camera.limit_left = int(floor(bounds.position.x))
	camera.limit_top = int(floor(bounds.position.y))
	camera.limit_right = int(ceil(bounds.end.x))
	camera.limit_bottom = int(ceil(bounds.end.y))


## Union of every used TileMapLayer cell in the current level, in world
## coordinates.
func _get_level_bounds() -> Rect2:
	var bounds := Rect2()
	var found := false
	var stack: Array[Node] = []
	var scene := get_tree().current_scene
	if scene != null:
		stack.append(scene)

	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is TileMapLayer:
			var layer := node as TileMapLayer
			var used := layer.get_used_rect()
			if used.size.x > 0 and used.size.y > 0 and layer.tile_set != null:
				var tile_size := Vector2(layer.tile_set.tile_size)
				var local_rect := Rect2(
					Vector2(used.position) * tile_size,
					Vector2(used.size) * tile_size
				)
				var world_rect := Rect2(
					layer.to_global(local_rect.position), Vector2.ZERO
				).expand(layer.to_global(local_rect.end))
				bounds = world_rect if not found else bounds.merge(world_rect)
				found = true
		for child in node.get_children():
			stack.append(child)

	return bounds if found else Rect2()


func _shake_camera(strength: float, duration: float) -> void:
	var camera := get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	var tween := create_tween()
	var steps := 6
	for i in steps:
		var falloff := 1.0 - float(i) / float(steps)
		var offset := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * falloff
		tween.tween_property(camera, "offset", offset, duration / steps)
	tween.tween_property(camera, "offset", Vector2.ZERO, 0.04)


func flash_red() -> void:
	knight.modulate = Color.RED
	await get_tree().create_timer(0.15).timeout

	if is_instance_valid(knight):
		knight.modulate = Color.WHITE


func heal(amount: int) -> void:
	if death_processed:
		return

	hp += amount
	hp = mini(hp, max_hp)

	flash_green()
	_play_heal_effect(amount)
	print("Player HP: ", hp, "/", max_hp)
	_persist_health()


func _persist_health() -> void:
	if Session.is_logged_in():
		GameAPI.save_progress()


func flash_green() -> void:
	knight.modulate = Color.GREEN
	await get_tree().create_timer(0.15).timeout

	if is_instance_valid(knight):
		knight.modulate = Color.WHITE


func _play_heal_effect(amount: int) -> void:
	if not is_inside_tree():
		return

	var center: Vector2 = (
		knight.global_position if is_instance_valid(knight) else global_position
	)
	AudioManager.play_sfx(&"heal")
	var glow := Sprite2D.new()
	glow.texture = _get_heal_spark_texture()
	glow.process_mode = Node.PROCESS_MODE_ALWAYS
	glow.z_index = 30
	glow.modulate = Color(0.55, 1.0, 0.62, 0.85)
	var glow_material := CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = glow_material
	add_child(glow)
	glow.global_position = center
	glow.scale = Vector2(1.5, 1.5)
	var glow_tween := glow.create_tween().set_parallel(true)
	glow_tween.tween_property(
		glow, "scale", Vector2(7.0, 7.0), 0.5
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	glow_tween.tween_property(glow, "modulate:a", 0.0, 0.5)
	glow_tween.finished.connect(glow.queue_free)

	var ring := Line2D.new()
	ring.width = 4.0
	ring.default_color = Color(0.55, 1.0, 0.6)
	ring.closed = true
	ring.points = _make_heal_ring_points(20.0, 40)
	ring.process_mode = Node.PROCESS_MODE_ALWAYS
	ring.z_index = 29
	var ring_material := CanvasItemMaterial.new()
	ring_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = ring_material
	add_child(ring)
	ring.global_position = center
	var ring_tween := ring.create_tween().set_parallel(true)
	ring_tween.tween_property(
		ring, "scale", Vector2(4.5, 4.5), 0.55
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ring_tween.tween_property(ring, "modulate:a", 0.0, 0.55)
	ring_tween.finished.connect(ring.queue_free)

	_spawn_heal_sparks(center)
	_spawn_heal_popup(amount, center)


func _spawn_heal_sparks(center: Vector2) -> void:
	var sparks := CPUParticles2D.new()
	sparks.amount = 30
	sparks.lifetime = 0.9
	sparks.one_shot = true
	sparks.explosiveness = 0.55
	sparks.direction = Vector2.UP
	sparks.spread = 55.0
	sparks.gravity = Vector2(0.0, -80.0)
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 150.0
	sparks.scale_amount_min = 0.2
	sparks.scale_amount_max = 0.65
	sparks.color = Color(0.6, 1.0, 0.65)
	sparks.texture = _get_heal_spark_texture()
	sparks.process_mode = Node.PROCESS_MODE_ALWAYS
	sparks.z_index = 30
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sparks.material = material
	add_child(sparks)
	sparks.global_position = center
	sparks.emitting = true

	await get_tree().create_timer(sparks.lifetime + 0.2).timeout
	if is_instance_valid(sparks):
		sparks.queue_free()


func _spawn_heal_popup(amount: int, center: Vector2) -> void:
	var popup := Label.new()
	popup.text = "+%d" % amount
	popup.add_theme_font_override("font", HEAL_FONT)
	# Outside of combat the heal number is kept small so it does not cover
	# the dungeon around the player.
	popup.add_theme_font_size_override("font_size", 20)
	popup.add_theme_color_override("font_color", Color(0.65, 1.0, 0.7))
	popup.add_theme_color_override("font_outline_color", Color(0.03, 0.18, 0.08))
	popup.add_theme_constant_override("outline_size", 4)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.process_mode = Node.PROCESS_MODE_ALWAYS
	popup.z_index = 31
	add_child(popup)
	popup.global_position = center + Vector2(-30.0, -90.0)

	var start_position := popup.global_position
	var tween := popup.create_tween().set_parallel(true)
	tween.tween_property(
		popup, "global_position",
		start_position + Vector2(0.0, -90.0),
		0.9
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.tween_property(
		popup, "scale", Vector2(1.25, 1.25), 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.finished.connect(popup.queue_free)


func _make_heal_ring_points(radius: float, count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(count):
		var angle := TAU * float(index) / float(count)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _get_heal_spark_texture() -> GradientTexture2D:
	if _heal_spark_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		gradient.set_color(1, Color(0.25, 0.9, 0.4, 0.0))
		gradient.add_point(0.35, Color(0.7, 1.0, 0.75, 0.9))
		_heal_spark_texture = GradientTexture2D.new()
		_heal_spark_texture.gradient = gradient
		_heal_spark_texture.width = 64
		_heal_spark_texture.height = 64
		_heal_spark_texture.fill = GradientTexture2D.FILL_RADIAL
		_heal_spark_texture.fill_from = Vector2(0.5, 0.5)
		_heal_spark_texture.fill_to = Vector2(1.0, 0.5)
	return _heal_spark_texture


func gain_honor() -> void:
	if honor_cooldown > 0:
		return

	if honor >= max_honor:
		return

	honor += 1
	honor_cooldown = 1.0

	print("Honor: ", honor, "/", max_honor)


func use_mana(amount: int) -> bool:
	if mana < amount:
		print("Not enough mana!")
		return false

	mana -= amount
	print("Player Mana: ", mana, "/", max_mana)
	return true


func die() -> void:
	if death_processed:
		return

	death_processed = true
	print("Player died!")
	hp = 0
	velocity = Vector2.ZERO
	is_attacking = false
	set_physics_process(false)
	set_process_input(false)
	Session.begin_player_death()


@onready var stats_panel: Control = get_node_or_null(
	"../CanvasLayer/StatsPanel"
)


func _refresh_equipment_panel() -> void:
	if not is_instance_valid(stats_panel):
		return
	var section := stats_panel.find_child("EquipmentSection", true, false)
	if section != null and section.has_method("refresh"):
		section.call("refresh")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("basic_attack"):
		basic_attack()

	if event.is_action_pressed("open_stats"):
		if is_instance_valid(stats_panel):
			stats_panel.visible = not stats_panel.visible
			if stats_panel.visible:
				_refresh_equipment_panel()

	# Debug cheats (Ctrl+Shift): G = gold, A = gold + every accessory.
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.ctrl_pressed
		and event.shift_pressed
	):
		match event.keycode:
			KEY_G:
				Session.award_gold(1000)
				print("DEBUG: +1000 gold (total ", Session.gold, ").")
			KEY_A:
				Session.award_gold(1000)
				for item_id in PlayerData.EQUIPMENT_CATALOG.all_items():
					PlayerData.add_to_inventory(str(item_id))
				print("DEBUG: +1000 gold and one of every accessory.")


func basic_attack() -> void:
	if is_attacking or not can_move:
		return

	is_attacking = true

	print("Basic attack!")

	if last_direction.x > 0:
		knight.play("attack_right")
	elif last_direction.x < 0:
		knight.play("attack_left")
	elif last_direction.y > 0:
		knight.play("attack_down")
	else:
		knight.play("attack_up")

	var enemies = attack_area.get_overlapping_bodies()

	for enemy in enemies:
		if enemy.is_in_group("enemies"):
			print("Enemy hit!")
			print("Enemy: ", enemy.name)

			# Existing behavior: enemy collision starts its battle.

	var animation_speed = knight.sprite_frames.get_animation_speed(knight.animation)
	var animation_length := 0.1

	if animation_speed > 0:
		animation_length = float(
			knight.sprite_frames.get_frame_count(knight.animation)
		) / animation_speed

	await get_tree().create_timer(animation_length).timeout

	is_attacking = false

	if last_direction.x > 0:
		knight.play("idle_right")
	elif last_direction.x < 0:
		knight.play("idle_left")
	elif last_direction.y > 0:
		knight.play("idle_down")
	else:
		knight.play("idle_up")
