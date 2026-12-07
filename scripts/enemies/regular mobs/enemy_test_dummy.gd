extends CharacterBody2D

@export var hp := 60

@export var speed := 50.0
@export var damage := 12
@export var exp_reward := 20
@export var gold_reward := 6
@export var score_reward := 10
@export var attack_cooldown := 1.0
@export var attack_range := 45.0

# BATTLE SCENE
@export var battle_scene: PackedScene
@export var battle_enemy_type := "goblin"
var battle_started := false
var death_processed := false

@onready var detection_area = $DetectionArea
@onready var attack_area = $AttackArea
@onready var animated_sprite = $EnemySprite

var player = null
var attack_timer := 0.0
var dungeon_level := 1
var _base_hp := -1
var _base_damage := -1

var wander_direction := Vector2.ZERO
var wander_timer := 0.0

var facing_direction := Vector2.DOWN


func set_dungeon_level(level: int) -> void:
	dungeon_level = clampi(level, 1, Session.MAX_DUNGEON_LEVEL)
	if _base_hp < 0:
		_base_hp = hp
	if _base_damage < 0:
		_base_damage = damage
	hp = Session.scale_enemy_stat(_base_hp, level, 1)
	damage = Session.scale_enemy_stat(_base_damage, level)


func _physics_process(delta):

	attack_timer -= delta
	wander_timer -= delta

	# Don't continue enemy behavior after battle starts
	if battle_started:
		return

	# Find the player
	var detected_bodies = detection_area.get_overlapping_bodies()

	player = null

	for body in detected_bodies:
		if body.is_in_group("player"):
			player = body
			break


	# =========================
	# CHASE PLAYER
	# =========================

	if player != null:

		var direction = player.global_position - global_position
		var distance = direction.length()

		if distance > 0:
			direction = direction.normalized()

		# Determine which direction the enemy is facing
		facing_direction = get_4_direction(direction)

		# Move attack area in front of enemy
		update_attack_area()

		if distance > attack_range:

			velocity = direction * speed

			play_walk_animation()

			move_and_slide()

		else:

			velocity = Vector2.ZERO

			play_idle_animation()

			attack_player()


	# =========================
	# WANDER
	# =========================

	else:

		wander()


# =========================
# WANDER
# =========================

func wander():

	if wander_timer <= 0.0:

		wander_direction = Vector2(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)
		).normalized()

		wander_timer = randf_range(1.0, 3.0)


	velocity = wander_direction * speed * 0.5

	if wander_direction != Vector2.ZERO:
		facing_direction = get_4_direction(wander_direction)

	update_attack_area()

	play_walk_animation()

	move_and_slide()


# =========================
# GET 4-DIRECTION FACING
# =========================

func get_4_direction(direction: Vector2) -> Vector2:

	if abs(direction.x) > abs(direction.y):

		if direction.x > 0:
			return Vector2.RIGHT
		else:
			return Vector2.LEFT

	else:

		if direction.y > 0:
			return Vector2.DOWN
		else:
			return Vector2.UP


# =========================
# ATTACK AREA POSITION
# =========================

func update_attack_area():

	attack_area.position = facing_direction * 30


# =========================
# WALK ANIMATION
# =========================

func play_walk_animation():

	if facing_direction == Vector2.RIGHT:

		animated_sprite.play("walk_right")

	elif facing_direction == Vector2.LEFT:

		animated_sprite.play("walk_left")

	elif facing_direction == Vector2.UP:

		animated_sprite.play("walk_up")

	elif facing_direction == Vector2.DOWN:

		animated_sprite.play("walk_down")


# =========================
# IDLE ANIMATION
# =========================

func play_idle_animation():

	if facing_direction == Vector2.RIGHT:

		animated_sprite.play("idle_right")

	elif facing_direction == Vector2.LEFT:

		animated_sprite.play("idle_left")

	elif facing_direction == Vector2.UP:

		animated_sprite.play("idle_up")

	elif facing_direction == Vector2.DOWN:

		animated_sprite.play("idle_down")


# =========================
# ATTACK PLAYER
# =========================

func attack_player():

	if attack_timer > 0.0:
		return

	attack_timer = attack_cooldown

	var nearby_bodies = attack_area.get_overlapping_bodies()

	for body in nearby_bodies:

		if body.is_in_group("player"):

			print("Enemy detected player!")
			print("Player: ", body.name)

			# Start battle
			start_battle()

			break


# =========================
# START BATTLE
# =========================


func start_battle():

	if battle_started:
		return
	if Time.get_ticks_msec() < BattleData.battle_return_grace_until_msec:
		return

	battle_started = true
	BattleData.enemy_defeated = false
	BattleData.kill_counted = false
	BattleData.enemy_type = battle_enemy_type.strip_edges().to_lower()
	BattleData.enemy_sprite_frames = animated_sprite.sprite_frames
	BattleData.enemy_sprite_frames_type = BattleData.enemy_type
	BattleData.boss_id = ""
	BattleData.boss_battle_scale = Vector2.ZERO
	BattleData.boss_battle_position = Vector2.ZERO
	BattleData.enemy_is_dungeon = (
		get_tree().get_first_node_in_group("dungeon_manager") != null
		or bool(get_meta("counts_as_dungeon_enemy", false))
	)
	BattleData.returning_from_battle = BattleData.enemy_is_dungeon
	if BattleData.enemy_is_dungeon:
		var dungeon_manager := get_tree().get_first_node_in_group("dungeon_manager")
		dungeon_manager.call("capture_room_enemies_for_battle", self)

	print("Starting battle with ", name)

	velocity = Vector2.ZERO

	# Save this Goblin's information
	BattleData.enemy = self
	BattleData.enemy_name = name
	BattleData.enemy_level = Session.get_enemy_level(dungeon_level)
	BattleData.enemy_hp = hp
	BattleData.enemy_damage = damage
	BattleData.enemy_exp_reward = exp_reward
	BattleData.enemy_gold_reward = gold_reward
	BattleData.enemy_score_reward = score_reward

	# Save the player's position
	if player:
		BattleData.return_position = player.global_position

	# Save the current dungeon scene
	BattleData.return_scene = get_tree().current_scene.scene_file_path

	# Open the battle as an overlay so the map keeps its state.
	var bm := get_node_or_null("/root/BattleManager")
	if bm != null and bm.has_method("start_battle"):
		if not bm.call("start_battle"):
			battle_started = false
			print("ERROR: BattleManager could not start battle.")
		return

	# Fallback: legacy scene swap.
	if battle_scene:
		get_tree().change_scene_to_packed(battle_scene)
	else:
		print("ERROR: Battle Scene has not been assigned!")


# =========================
# TAKE DAMAGE
# =========================

func flash_red():

	$EnemySprite.modulate = Color.RED

	await get_tree().create_timer(0.15).timeout

	$EnemySprite.modulate = Color.WHITE


func take_damage(_amount):

	if battle_started:
		return

	print("Enemy was hit by player!")

	# Start battle instead of dealing normal damage
	start_battle()


# =========================
# DIE
# =========================


func die():
	if death_processed:
		return

	death_processed = true
	print("ENEMY DEFEATED!")

	var dungeon_manager = get_tree().get_first_node_in_group("dungeon_manager")

	if dungeon_manager != null:
		print("DungeonManager found!")
		dungeon_manager.enemy_defeated(
			exp_reward,
			gold_reward,
			score_reward
		)
	else:
		Session.record_normal_mob_kill(
			exp_reward,
			gold_reward,
			score_reward
		)
		if Session.is_logged_in():
			GameAPI.save_progress()

	queue_free()
