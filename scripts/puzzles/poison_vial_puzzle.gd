class_name PoisonVialPuzzle
extends PuzzleBase
## Room E: deduce the safe vial order from clues, then press F at the vials in that order.

@export var lever_order: Array[String] = ["Green", "Blue", "Purple", "Yellow", "Red"]
@export var vials: Array[Area2D] = []

var _input_index: int = 0
var _mistakes: int = 0
var _player_near: Dictionary = {}
var _near_bodies: Dictionary = {}
var _labels: Dictionary = {}
var _poisoned_player: Node = null
var _poison_base_speed := 0.0

@onready var feedback_label: Label = $FeedbackLabel
@onready var clue_label: Label = $ClueBoard/ClueLabel

func _setup_puzzle() -> void:
	_input_index = 0
	_mistakes = 0
	_player_near.clear()
	_near_bodies.clear()
	_labels.clear()
	_discover_vials()
	for vial in vials:
		var vial_name := vial.name
		_player_near[vial_name] = false
		var label := vial.get_node_or_null("Label") as Label
		if label:
			_labels[vial_name] = label
			label.text = "Press F: " + vial_name
			label.visible = false
		if not vial.body_entered.is_connected(_on_body_entered.bind(vial_name)):
			vial.body_entered.connect(_on_body_entered.bind(vial_name))
		if not vial.body_exited.is_connected(_on_body_exited.bind(vial_name)):
			vial.body_exited.connect(_on_body_exited.bind(vial_name))
		_set_vial_state(vial_name, false)
	_start_vial_idle()
	_update_feedback("Read the clues, then pull the vials in the safe order.")
	_set_clues()


func _start_vial_idle() -> void:
	for vial in vials:
		var visual := vial.get_node_or_null("Visual") as Node2D
		if visual == null:
			continue
		var tween := create_tween().set_loops()
		tween.tween_interval(randf_range(0.0, 0.6))
		tween.tween_property(
			visual, "scale", Vector2(1.05, 1.05), 0.9
		).set_trans(Tween.TRANS_SINE)
		tween.tween_property(
			visual, "scale", Vector2.ONE, 0.9
		).set_trans(Tween.TRANS_SINE)

func _discover_vials() -> void:
	if not vials.is_empty():
		return
	var holder := get_node_or_null("Vials")
	if holder == null:
		return
	for child in holder.get_children():
		if child is Area2D:
			vials.append(child as Area2D)


func _set_clues() -> void:
	if clue_label == null:
		return
	clue_label.text = "VENOM VIAL LOGIC\n- Green is not last.\n- Green is somewhere before Blue.\n- Blue is somewhere before Red.\n- Blue is not next to Yellow.\n- Yellow is immediately before Red."

func _unhandled_input(event: InputEvent) -> void:
	if solved or not event.is_action_pressed("interact"):
		return
	for vial in vials:
		if _player_near.get(vial.name, false):
			_select_vial(vial.name)
			get_viewport().set_input_as_handled()
			return

func _select_vial(vial_name: String) -> void:
	var expected := str(lever_order[_input_index])
	if vial_name != expected:
		_mistakes += 1
		AudioManager.play_sfx(&"puzzle_wrong")
		_poison_nearby(vial_name)
		_update_feedback(
			"Poison! Wrong vial. Start over. (Mistakes: %d)" % _mistakes
		)
		_flash_vial(vial_name, Color(1.4, 0.35, 0.35))
		_reset_progress()
		return

	AudioManager.play_sfx(&"lever", -6.0)
	_input_index += 1
	_set_vial_state(vial_name, true)
	_flash_vial(vial_name, Color(0.6, 1.6, 0.7))
	_update_feedback("Correct: %d / %d" % [_input_index, lever_order.size()])

	if _input_index >= lever_order.size():
		AudioManager.play_sfx(&"puzzle_correct")
		_update_feedback("The venom lock clicks open!")
		complete_puzzle()

func _reset_progress() -> void:
	_input_index = 0
	for vial in vials:
		_set_vial_state(vial.name, false)


func _poison_nearby(vial_name: String) -> void:
	var body := _near_bodies.get(vial_name) as Node
	if body == null:
		body = get_tree().get_first_node_in_group("player")
	if body == null or body.get("speed") == null:
		return
	if body.has_method("flash_green"):
		body.call("flash_green")
	if _poisoned_player != null and is_instance_valid(_poisoned_player):
		return
	_poisoned_player = body
	_poison_base_speed = float(body.get("speed"))
	body.set("speed", _poison_base_speed * 0.5)
	get_tree().create_timer(2.5).timeout.connect(_clear_poison)


func _clear_poison() -> void:
	if _poisoned_player != null and is_instance_valid(_poisoned_player):
		_poisoned_player.set("speed", _poison_base_speed)
	_poisoned_player = null

func _set_vial_state(vial_name: String, active: bool) -> void:
	for vial in vials:
		if vial.name != vial_name:
			continue
		var visual := vial.get_node_or_null("Visual") as CanvasItem
		if visual:
			visual.modulate = Color(0.6, 1.6, 0.7) if active else Color(0.85, 0.95, 0.85)
		var label := _labels.get(vial_name) as Label
		if label:
			label.text = ("Done: " + vial_name) if active else ("Press F: " + vial_name)
			label.visible = active or bool(_player_near.get(vial_name, false))

func _flash_vial(vial_name: String, color: Color) -> void:
	for vial in vials:
		if vial.name != vial_name:
			continue
		var visual := vial.get_node_or_null("Visual") as CanvasItem
		if visual == null:
			return
		var base := visual.modulate
		var tween := create_tween()
		tween.tween_property(visual, "modulate", color, 0.08)
		tween.tween_property(visual, "modulate", base, 0.2)

func _update_feedback(text: String) -> void:
	if feedback_label:
		feedback_label.text = text

func _on_body_entered(body: Node2D, vial_name: String) -> void:
	if body.is_in_group("player"):
		_player_near[vial_name] = true
		_near_bodies[vial_name] = body
		var label := _labels.get(vial_name) as Label
		if label != null and not solved:
			label.visible = true

func _on_body_exited(body: Node2D, vial_name: String) -> void:
	if body.is_in_group("player"):
		_player_near[vial_name] = false
		if _near_bodies.get(vial_name) == body:
			_near_bodies.erase(vial_name)
		var label := _labels.get(vial_name) as Label
		if label != null and not _is_done(vial_name):
			label.visible = false

func _is_done(vial_name: String) -> bool:
	var index := lever_order.find(vial_name)
	return index >= 0 and index < _input_index

func _apply_solved_state() -> void:
	super._apply_solved_state()
	_clear_poison()
	_discover_vials()
	_update_feedback("Solved. The path to the Ember Forge is open.")
	if clue_label != null:
		clue_label.text = "VENOM LOCK BROKEN\nThe path to the Ember Forge is open."
		clue_label.add_theme_color_override("font_color", Color(0.62, 1.0, 0.7))
	for vial in vials:
		var label := vial.get_node_or_null("Label") as Label
		if label != null:
			label.visible = false
		var visual := vial.get_node_or_null("Visual") as CanvasItem
		if visual != null:
			visual.modulate = Color(0.6, 1.6, 0.7)
