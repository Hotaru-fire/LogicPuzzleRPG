extends Area2D

const DoorVisual := preload("res://scripts/dungeon/staircase_door_visual.gd")
const DoorPrompt := preload("res://scripts/dungeon/door_prompt.gd")

@export_file("*.tscn") var target_room_path: String
@export var target_spawn_marker: NodePath = ^"RoomEntry"
## Optional cleared_spawns id that must be completed before this door opens.
@export var required_puzzle_id: String = ""
## Prompt shown while the required puzzle is still unsolved.
@export var locked_prompt: String = "Solve the puzzle first."

var player_nearby := false
var _open_prompt := ""
var _accent := Color(1.0, 0.82, 0.42, 1.0)
var _visual: Node2D

@onready var prompt: Label = $Label


func _ready() -> void:
	add_to_group("room_door")
	_open_prompt = prompt.text
	_accent = _read_accent()
	DoorPrompt.style(prompt, _accent)
	DoorPrompt.set_locked(prompt, _is_locked())
	prompt.hide()

	# The old flat door pad is replaced by the staircase + torch lighting.
	var marker := get_node_or_null("DoorMarker") as Polygon2D
	if marker != null:
		marker.visible = false

	var offset := _collision_offset()
	_visual = DoorVisual.new()
	_visual.name = "StaircaseVisual"
	_visual.position = offset
	_visual.setup(_accent, _is_locked())
	add_child(_visual)
	_visual.set_hover(false)
	prompt.position = offset

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = true
		_update_prompt()
		prompt.show()
		if _visual != null:
			_visual.set_hover(true)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		prompt.hide()
		if _visual != null:
			_visual.set_hover(false)


func _unhandled_input(event: InputEvent) -> void:
	if player_nearby and event.is_action_pressed("interact"):
		_update_prompt()
		_travel()


func _travel() -> void:
	if _is_locked():
		AudioManager.play_sfx(&"locked_door")
		return

	if target_room_path.is_empty():
		push_error("Room door has no target room scene assigned!")
		return

	AudioManager.play_sfx(&"stairs")
	var dungeon_manager := get_tree().get_first_node_in_group("dungeon_manager")
	if dungeon_manager == null or not dungeon_manager.has_method("load_floor"):
		push_error("Room door could not find a dungeon manager!")
		return

	dungeon_manager.call(
		"load_floor",
		target_room_path,
		true,
		target_spawn_marker
	)


func _is_locked() -> bool:
	return (
		not required_puzzle_id.is_empty()
		and not Session.cleared_spawns.has(required_puzzle_id)
	)


func _update_prompt() -> void:
	var locked := _is_locked()
	prompt.text = locked_prompt if locked else _open_prompt
	DoorPrompt.set_locked(prompt, locked)
	if _visual != null:
		_visual.set_locked(locked)


func _collision_offset() -> Vector2:
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		return shape.position
	return Vector2.ZERO


func _read_accent() -> Color:
	var marker := get_node_or_null("DoorMarker") as Polygon2D
	if marker != null and marker.color.a > 0.01:
		return Color(marker.color.r, marker.color.g, marker.color.b, 1.0)
	return Color(1.0, 0.82, 0.42, 1.0)
