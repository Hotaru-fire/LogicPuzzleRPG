class_name PuzzleSequence
extends PuzzleBase
## Room E example: braziers flash in a pattern, the player repeats it
## by interacting with the levers in the same order.
## Works for every class because levers use "interact", not an attack.

@export var braziers: Array[Node2D] = []   # visual flashers, in index order
@export var levers: Array[Area2D] = []     # one lever per brazier, same order
@export var sequence_length: int = 4

var _pattern: Array[int] = []
var _input_index: int = 0
var _showing: bool = false


func _setup_puzzle() -> void:
	for i in levers.size():
		levers[i].input_event.connect(_on_lever_input.bind(i))
	_new_round()


func _new_round() -> void:
	_pattern.clear()
	_input_index = 0
	for i in sequence_length:
		_pattern.append(randi() % levers.size())
	_play_pattern()


func _play_pattern() -> void:
	_showing = true
	for idx in _pattern:
		_flash(braziers[idx])
		await get_tree().create_timer(0.7).timeout
	_showing = false


func _flash(node: Node2D) -> void:
	var tween := create_tween()
	tween.tween_property(node, "modulate", Color(2, 2, 1), 0.15)
	tween.tween_property(node, "modulate", Color.WHITE, 0.3)


func _on_lever_input(_vp: Node, event: InputEvent, _shape: int, lever_index: int) -> void:
	if solved or _showing:
		return
	if not (event is InputEventMouseButton and event.pressed) \
			and not event.is_action_pressed("interact"):
		return

	_flash(braziers[lever_index])
	if lever_index != _pattern[_input_index]:
		_new_round()  # wrong lever: restart with a fresh pattern
		return

	_input_index += 1
	if _input_index >= _pattern.size():
		complete_puzzle()
