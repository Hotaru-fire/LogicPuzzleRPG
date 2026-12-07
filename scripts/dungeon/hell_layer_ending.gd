extends Node
## After Nick Bielzabub falls, the Hellboss Layer hands the story to the ending.

const ENDING_SCENE := "res://scenes/main/ending.tscn"

var _transitioning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _transitioning:
		return
	if not Session.cleared_spawns.has("hellboss_defeated"):
		return
	_transitioning = true
	call_deferred("_go_to_ending")


func _go_to_ending() -> void:
	# Let the battle overlay finish returning to the map first.
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree():
		return
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(ENDING_SCENE)
	if error != OK:
		push_error("Could not open the ending scene: " + str(error))
