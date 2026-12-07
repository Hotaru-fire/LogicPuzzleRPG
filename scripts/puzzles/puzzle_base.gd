class_name PuzzleBase
extends Node2D
## Base class for every Floor 2 puzzle. Each room's puzzle extends this.
## Put ONE puzzle node in each non-boss map and give it a unique puzzle_id.

signal puzzle_solved(puzzle_id: String, clear_time: float)

## Unique per map, e.g. "f2_room_d_puzzle". Also saved in cleared_spawns.
@export var puzzle_id: String = ""
## Door / barrier / chest that opens when the puzzle is solved.
@export var reward_node: Node2D

var solved: bool = false
var _start_msec: int = 0


func _ready() -> void:
	if puzzle_id.is_empty():
		push_error("PuzzleBase: puzzle_id is empty on " + str(get_path()))
		return
	if reward_node == null and get_parent() != null:
		# Room rearrangements can break a stored NodePath; use the room's tagged door.
		for child in get_parent().get_children():
			if child.is_in_group("puzzle_reward"):
				reward_node = child as Node2D
				break

	# Session.load_analytics() populates cleared_spawns from the load_save response.
	if Session.cleared_spawns.has(puzzle_id):
		_apply_solved_state()
		return

	_start_msec = Time.get_ticks_msec()
	_setup_puzzle()


## Override: build / reset this puzzle's objects.
func _setup_puzzle() -> void:
	pass


## Call this from a subclass when the player completes the puzzle.
func complete_puzzle() -> void:
	if solved:
		return
	solved = true
	AudioManager.play_puzzle_complete()

	var clear_time: float = maxf(
		(Time.get_ticks_msec() - _start_msec) / 1000.0,
		0.001
	)
	_apply_solved_state()
	puzzle_solved.emit(puzzle_id, clear_time)

	# Session owns every field the game_data.php save_progress action accepts.
	var newly_cleared := Session.record_cleared_spawn(puzzle_id)
	if not Session.record_puzzle_clear(clear_time):
		push_warning("PuzzleBase: clear time was not accepted for " + puzzle_id)
	if newly_cleared and Session.is_logged_in():
		GameAPI.save_progress()


func _apply_solved_state() -> void:
	solved = true
	if reward_node == null:
		return
	if reward_node.has_method("open"):
		reward_node.call("open")
		return
	if reward_node is CollisionObject2D:
		for shape in reward_node.find_children(
			"*", "CollisionShape2D", true, false
		):
			shape.set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property(reward_node, "modulate:a", 0.0, 0.3)
