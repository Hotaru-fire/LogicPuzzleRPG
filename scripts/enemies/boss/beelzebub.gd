extends "res://scripts/enemies/boss/boss.gd"
## Nick Beelzebub: the trident-wielding demon prince.
## This one script drives BOTH encounters:
## - the Sanctum guard in Room H (Floor 2)
## - the final showdown in the Hellboss Layer (Floor 3), via hellboss.gd
## Approaching him walks the hero over, plays a dialogue then starts battle.

const DIALOGUE_BOX_SCENE = preload("res://scenes/dialogue/DialogueBox.tscn")
const FIRE_AURA_SCRIPT = preload("res://scripts/effects/fire_aura.gd")
const APPROACH_SPEED := 80.0
## How close the hero walks before the dialogue starts.
const APPROACH_DISTANCE := 70.0
const SHOWDOWN_SPEAKER := "Nick Beelzebub"

## Cleared-spawn key written by the battle when this encounter ends.
## Room H uses "beelzebub_retreated"; the Hell Layer uses "hellboss_defeated".
@export var defeated_spawn_id := "beelzebub_retreated"
## When true the intro is the three-way final-showdown conversation.
@export var showdown_intro := false

## Final-showdown dialogue: Nick opens, his wives chime in, the hero answers.
const CASIPHIA_INTRO_LINES := [
	"Nicky, darling, the little hero is here. He looks so... breakable.",
	"You will have to go through us first, sweetheart.",
]
const PORCILLION_INTRO_LINES := [
	"Mmm, I like this one. Can we keep him after you crush him?",
	"And I am SO looking forward to it.",
]
const HERO_INTRO_LINES := [
	"I am not here for your show. Release the Princess.",
	"Then this ends tonight.",
]

var _intro_started := false
var _intro_box: Control = null


func _ready() -> void:
	super._ready()
	if (
		not defeated_spawn_id.is_empty()
		and Session.cleared_spawns.has(defeated_spawn_id)
	):
		# This encounter is done for good in this save.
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


## Walks the hero toward Nick before the intro dialogue, stopping at a close
## distance so the two are face to face.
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

	var lines := _build_showdown_lines() if showdown_intro else _build_intro_lines()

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


## Room H intro: Nick speaks his exported intro lines.
func _build_intro_lines() -> Array:
	var lines: Array = []
	for line in intro_lines:
		lines.append({"speaker": boss_name, "text": line})
	return lines


## Hell Layer intro: Nick, his two wives and the hero trade words before the
## final battle. Nick's lines come from the exported intro_lines.
func _build_showdown_lines() -> Array:
	var lines: Array = []
	var nick_lines: Array = []
	for line in intro_lines:
		nick_lines.append(str(line))

	var hero_name := Session.username.strip_edges()
	if hero_name.is_empty():
		hero_name = "Hero"

	if nick_lines.size() > 0:
		lines.append({"speaker": SHOWDOWN_SPEAKER, "text": nick_lines[0]})
	lines.append({
		"speaker": "Casiphia",
		"text": _intro_line(CASIPHIA_INTRO_LINES, 0),
	})
	lines.append({
		"speaker": "Porcillion",
		"text": _intro_line(PORCILLION_INTRO_LINES, 0),
	})
	if nick_lines.size() > 1:
		lines.append({"speaker": SHOWDOWN_SPEAKER, "text": nick_lines[1]})
	lines.append({
		"speaker": hero_name,
		"text": _intro_line(HERO_INTRO_LINES, 0),
	})
	if nick_lines.size() > 2:
		lines.append({"speaker": SHOWDOWN_SPEAKER, "text": nick_lines[2]})
	lines.append({
		"speaker": "Casiphia",
		"text": _intro_line(CASIPHIA_INTRO_LINES, 1),
	})
	lines.append({
		"speaker": "Porcillion",
		"text": _intro_line(PORCILLION_INTRO_LINES, 1),
	})
	if nick_lines.size() > 3:
		lines.append({"speaker": SHOWDOWN_SPEAKER, "text": nick_lines[3]})
	lines.append({
		"speaker": hero_name,
		"text": _intro_line(HERO_INTRO_LINES, 1),
	})
	lines.append({
		"speaker": SHOWDOWN_SPEAKER,
		"text": "Yes... let the final act begin!",
	})
	return lines


func _intro_line(lines: Array, index: int) -> String:
	if index < 0 or index >= lines.size():
		return ""
	return str(lines[index])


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


## Permanent fire aura in the dungeon: a breathing glow with drifting embers.
func _setup_fire_aura() -> void:
	var aura := FIRE_AURA_SCRIPT.new()
	aura.name = "FireAura"
	aura.radius = 26.0
	aura.ember_amount = 26
	add_child(aura)
	move_child(aura, 0)
