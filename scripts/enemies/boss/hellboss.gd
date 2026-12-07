extends "res://scripts/enemies/boss/boss.gd"
## Nick Bielzabub, Lord of the Catwalk: the final boss of the Hellboss Layer.
## He holds the Princess captive and fights with his two Pokemon girlfriends.
## Casiphia brings him back once in battle; Porcillion's heat empowers him.

const DIALOGUE_BOX_SCENE = preload("res://scenes/dialogue/DialogueBox.tscn")

var _intro_started := false
var _intro_box: Control = null


func _ready() -> void:
	super._ready()
	if Session.cleared_spawns.has("hellboss_defeated"):
		# The final boss stays dead once the ending has been earned.
		passive = true
		battle_started = true
		queue_free()
		return
	set_dungeon_level(Session.dungeon_level)


func _try_start_battle(body: Node2D) -> void:
	if _intro_started or battle_started or passive:
		return
	if not body.is_in_group("player"):
		return
	if Time.get_ticks_msec() < BattleData.battle_return_grace_until_msec:
		return
	_intro_started = true
	call_deferred("_play_intro_then_battle", body)


func _play_intro_then_battle(body: Node2D) -> void:
	if not is_instance_valid(body) or battle_started:
		return

	passive = true
	var was_physics := body.is_physics_processing()
	var was_input := body.is_processing_unhandled_input()
	body.set_physics_process(false)
	body.set_process_unhandled_input(false)
	if body.has_method("face_toward"):
		body.call("face_toward", global_position)

	await _run_intro_dialogue()

	if is_instance_valid(body):
		body.set_physics_process(was_physics)
		body.set_process_unhandled_input(was_input)

	if not battle_started and is_instance_valid(body):
		start_battle(body)


func _run_intro_dialogue() -> void:
	var box := _get_dialogue_box()
	if (
		box == null
		or not box.has_method("start")
		or not box.has_signal("dialogue_finished")
	):
		push_warning("Hellboss intro: no usable DialogueBox found.")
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

	host.add_child(_intro_box)
	return _intro_box
