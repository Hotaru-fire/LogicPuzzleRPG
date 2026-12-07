extends Area2D

@export_file("*.tscn") var target_room_path: String
@export var target_spawn_marker: NodePath = ^"RoomEntry"
## Optional cleared_spawns id that must be completed before this door opens.
@export var required_puzzle_id: String = ""
## Prompt shown while the required puzzle is still unsolved.
@export var locked_prompt: String = "Solve the puzzle first."

var player_nearby := false
var _open_prompt := ""

@onready var prompt: Label = $Label


func _ready() -> void:
	add_to_group("room_door")
	_open_prompt = prompt.text
	prompt.hide()
	_pulse_marker()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = true
		_update_prompt()
		prompt.show()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		prompt.hide()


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
	prompt.text = locked_prompt if _is_locked() else _open_prompt


func _pulse_marker() -> void:
	var marker := get_node_or_null("DoorMarker") as CanvasItem
	if marker == null or not marker.visible:
		return
	var tween := create_tween().set_loops()
	tween.tween_property(marker, "modulate:a", 0.45, 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_property(marker, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
