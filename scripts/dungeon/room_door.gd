extends Area2D

@export_file("*.tscn") var target_room_path: String
@export var target_spawn_marker: NodePath = ^"RoomEntry"

var player_nearby := false

@onready var prompt: Label = $Label


func _ready() -> void:
	add_to_group("room_door")
	prompt.hide()
	_pulse_marker()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = true
		prompt.show()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		prompt.hide()


func _unhandled_input(event: InputEvent) -> void:
	if player_nearby and event.is_action_pressed("interact"):
		_travel()


func _travel() -> void:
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


func _pulse_marker() -> void:
	var marker := get_node_or_null("DoorMarker") as CanvasItem
	if marker == null or not marker.visible:
		return
	var tween := create_tween().set_loops()
	tween.tween_property(marker, "modulate:a", 0.45, 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_property(marker, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
