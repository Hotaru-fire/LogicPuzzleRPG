class_name PuzzleHintNPC
extends StaticBody2D
## Reusable hint NPC for Floor 2 puzzle rooms. Shows hint_lines until the
## matching puzzle is solved, then shows after_lines. Uses "interact".

@export var puzzle_id: String = ""
@export var speaker_name: String = "Rune Keeper"
@export var hint_lines: Array = []
@export var after_lines: Array = []
@export var player_path: NodePath = ^"../player"

var player: Node2D
var player_nearby := false
var interaction_active := false
var _solved := false
var _puzzle_connected := false

@onready var interaction_area: Area2D = $InteractionArea
@onready var interaction_button: Button = $InteractionButton
@onready var dialogue_box: Control = $CanvasLayer/DialogueBox


func _ready() -> void:
	if puzzle_id.is_empty():
		push_error("PuzzleHintNPC needs a puzzle_id on " + str(get_path()))
	player = get_node_or_null(player_path) as Node2D
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node2D
	interaction_area.body_entered.connect(_on_body_entered)
	interaction_area.body_exited.connect(_on_body_exited)
	interaction_button.pressed.connect(_begin_interaction)
	interaction_button.hide()
	_solved = Session.cleared_spawns.has(puzzle_id)
	_connect_puzzle()


func _process(_delta: float) -> void:
	if not _solved and Session.cleared_spawns.has(puzzle_id):
		_solved = true


func _connect_puzzle() -> void:
	if _puzzle_connected or puzzle_id.is_empty() or get_parent() == null:
		return
	for node in get_parent().find_children("*", "", true, false):
		if not node.has_signal("puzzle_solved"):
			continue
		if str(node.get("puzzle_id")) != puzzle_id:
			continue
		if not node.is_connected("puzzle_solved", _on_puzzle_solved):
			node.connect("puzzle_solved", _on_puzzle_solved)
		_puzzle_connected = true
		return


func _on_puzzle_solved(solved_id: String, _clear_time: float) -> void:
	if solved_id == puzzle_id:
		_solved = true


func _on_body_entered(body: Node2D) -> void:
	if body == player:
		player_nearby = true
		_update_button()


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player_nearby = false
		_update_button()


func _update_button() -> void:
	interaction_button.visible = player_nearby and not interaction_active


func _unhandled_input(event: InputEvent) -> void:
	if (
		event.is_action_pressed("interact")
		and player_nearby
		and not interaction_active
		and not _player_at_door()
	):
		_begin_interaction()


func _player_at_door() -> bool:
	for door in get_tree().get_nodes_in_group("room_door"):
		if door.get("player_nearby"):
			return true
	return false


func _begin_interaction() -> void:
	if interaction_active or not player_nearby or _player_at_door():
		return
	var lines: Array = after_lines if _solved else hint_lines
	if lines.is_empty():
		return
	if (
		not dialogue_box.has_method("start")
		or not dialogue_box.has_signal("dialogue_finished")
	):
		push_error("PuzzleHintNPC DialogueBox does not expose the dialogue API.")
		return

	interaction_active = true
	interaction_button.hide()
	dialogue_box.call("start", _make_lines(lines))
	await Signal(dialogue_box, "dialogue_finished")
	if is_inside_tree():
		interaction_active = false
		_update_button()


func _make_lines(texts: Array) -> Array:
	var lines: Array = []
	for text in texts:
		lines.append({"speaker": speaker_name, "text": text})
	return lines
