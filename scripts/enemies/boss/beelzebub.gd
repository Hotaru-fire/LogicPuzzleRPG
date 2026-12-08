extends "res://scripts/enemies/boss/boss.gd"
## Nick Beelzebub: the trident-wielding demon prince who guards the Sanctum
## of the Stolen Princess in Room H. Approaching him forces a taunting
## dialogue and then a boss battle. He burns with a permanent fire aura.

const DIALOGUE_BOX_SCENE = preload("res://scenes/dialogue/DialogueBox.tscn")
const FIRE_AURA_SCRIPT = preload("res://scripts/effects/fire_aura.gd")
## Cleared-spawn key written by the battle when he retreats to Hell.
const DEFEATED_SPAWN_ID = "beelzebub_retreated"
const APPROACH_SPEED := 80.0
## How close the hero walks before the dialogue starts.
const APPROACH_DISTANCE := 110.0

var _intro_started := false
var _intro_box: Control = null


func _ready() -> void:
	super._ready()
	if Session.cleared_spawns.has(DEFEATED_SPAWN_ID):
		# He stays dead once the hero has beaten him in this save.
		passive = true
		battle_started = true
		queue_free()
		return
	set_dungeon_level(Session.dungeon_level)
	_setup_fire_aura()


func _try_start_battle(body: Node2D) -> void:
	if _intro_started or battle_started or passive:
		return
	if not body.is_in_group("player"):
		return
	if Time.get_ticks_msec() < BattleData.battle_return_grace_until_msec:
		return
	_intro_started = true
	call_deferred("_play_forced_intro", body)


## Turns to look at the hero while he waits in the Sanctum.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if battle_started or passive:
		return
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player_node):
		return
	var sprite := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite != null:
		sprite.flip_h = player_node.global_position.x < global_position.x


func _play_forced_intro(body: Node2D) -> void:
	if not is_instance_valid(body) or battle_started:
		return

	passive = true
	var was_physics := body.is_physics_processing()
	var was_input := body.is_processing_unhandled_input()
	body.set_physics_process(false)
	body.set_process_unhandled_input(false)

	# Walk up to the demon first, then let him speak.
	await _walk_player_to_boss(body)

	await _run_intro_dialogue()

	if is_instance_valid(body):
		body.set_physics_process(was_physics)
		body.set_process_unhandled_input(was_input)

	if not battle_started and is_instance_valid(body):
		start_battle(body)


## Walks the hero toward Beelzebub before the intro dialogue, keeping the
## distance he stops at so the two are face to face.
func _walk_player_to_boss(body: Node2D) -> void:
	if not is_instance_valid(body):
		return

	var direction := body.global_position - global_position
	if direction.length() <= APPROACH_DISTANCE + 8.0:
		if body.has_method("face_toward"):
			body.call("face_toward", global_position)
		return

	var stop_position := (
		global_position + direction.normalized() * APPROACH_DISTANCE
	)
	var walk_direction := stop_position - body.global_position
	var facing := _direction_name(walk_direction)
	var sprite := body.get_node_or_null("Knight") as AnimatedSprite2D
	if (
		sprite != null
		and sprite.sprite_frames != null
		and sprite.sprite_frames.has_animation("walk_" + facing)
	):
		sprite.play("walk_" + facing)

	var walk_time := walk_direction.length() / APPROACH_SPEED
	var tween := create_tween()
	tween.tween_property(body, "global_position", stop_position, walk_time)
	await tween.finished

	if not is_instance_valid(body):
		return
	if body.has_method("face_toward"):
		body.call("face_toward", global_position)
	if (
		sprite != null
		and sprite.sprite_frames != null
		and sprite.sprite_frames.has_animation("idle_" + facing)
	):
		sprite.play("idle_" + facing)


func _direction_name(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x > 0.0 else "left"
	return "down" if direction.y > 0.0 else "up"


func _run_intro_dialogue() -> void:
	var box := _get_dialogue_box()
	if (
		box == null
		or not box.has_method("start")
		or not box.has_signal("dialogue_finished")
	):
		push_warning("Beelzebub intro: no usable DialogueBox found.")
		await get_tree().create_timer(1.0).timeout
		return

	var lines: Array = []
	for line in intro_lines:
		lines.append({"speaker": boss_name, "text": line})

	if lines.is_empty():
		if is_instance_valid(_intro_box):
			_intro_box.queue_free()
			_intro_box = null
		return

	box.call("start", lines)
	await Signal(box, "dialogue_finished")

	if is_instance_valid(_intro_box):
		_intro_box.queue_free()
		_intro_box = null


func _get_dialogue_box() -> Control:
	var companion := get_tree().get_first_node_in_group("priestess_companion")
	if companion != null:
		var existing := companion.get("dialogue_box") as Control
		if is_instance_valid(existing):
			return existing

	_intro_box = DIALOGUE_BOX_SCENE.instantiate() as Control
	if _intro_box == null:
		return null

	var host := get_tree().current_scene
	if host == null:
		_intro_box.queue_free()
		_intro_box = null
		return null

	var layer := host.get_node_or_null("MinotaurTrialsLayer") as CanvasLayer
	if layer != null:
		layer.add_child(_intro_box)
	else:
		host.add_child(_intro_box)
	return _intro_box


## Permanent fire aura in the dungeon: animated flame tongues, a breathing
## core glow, rising embers and a pulsing ring at his feet.
func _setup_fire_aura() -> void:
	var aura := FIRE_AURA_SCRIPT.new()
	aura.name = "FireAura"
	aura.radius = 26.0
	aura.ember_amount = 26
	add_child(aura)
	move_child(aura, 0)
