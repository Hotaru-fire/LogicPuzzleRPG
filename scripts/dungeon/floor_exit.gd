extends Area2D

const DoorVisual := preload("res://scripts/dungeon/staircase_door_visual.gd")
const DoorPrompt := preload("res://scripts/dungeon/door_prompt.gd")

@export var open_prompt := "Press F: descend to Floor 2"
@export var locked_prompt := "Finish all three trials first."

var _used := false
var player_nearby := false
var _visual: Node2D
var _prompt: Label


func _ready() -> void:
	add_to_group("floor_exit")
	var offset := _collision_offset()
	var marker := get_node_or_null("DoorMarker") as Polygon2D
	if marker != null:
		marker.visible = false

	_prompt = DoorPrompt.make_label(open_prompt, Color(0.78, 0.62, 1.0, 1.0))
	_prompt.position = offset
	add_child(_prompt)
	_prompt.hide()

	_visual = DoorVisual.new()
	_visual.name = "StaircaseVisual"
	_visual.position = offset
	_visual.setup(Color(0.78, 0.62, 1.0, 1.0), false)
	add_child(_visual)
	_visual.set_hover(false)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = true
		_update_prompt()
		_prompt.show()
		if _visual != null:
			_visual.set_hover(true)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		_prompt.hide()
		if _visual != null:
			_visual.set_hover(false)


func _unhandled_input(event: InputEvent) -> void:
	if not player_nearby or _used or not event.is_action_pressed("interact"):
		return
	var manager := _manager()
	if not _can_enter(manager):
		AudioManager.play_sfx(&"locked_door")
		_update_prompt()
		return
	if manager == null:
		push_error("FloorExit: no dungeon_manager found.")
		return
	_used = true
	AudioManager.play_sfx(&"stairs")
	manager.call_deferred("go_to_boss_floor")


func _collision_offset() -> Vector2:
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		return shape.position
	return Vector2.ZERO


func _manager() -> Node:
	return get_tree().get_first_node_in_group("dungeon_manager")


func _can_enter(manager: Node) -> bool:
	if manager == null:
		return false
	if manager.has_method("can_enter_boss_floor"):
		return bool(manager.call("can_enter_boss_floor"))
	return true


func _update_prompt() -> void:
	var unlocked := _can_enter(_manager())
	_prompt.text = open_prompt if unlocked else locked_prompt
	DoorPrompt.set_locked(_prompt, not unlocked)
	if _visual != null:
		_visual.set_locked(not unlocked)
