extends Node
## After Nick falls in the Hellboss Layer: hide his summons, play the rescue
## cutscene, then hand the story to the ending / credits scene.

const ENDING_SCENE := "res://scenes/main/ending.tscn"
const RESCUE_SCENE = preload("res://scenes/cutscenes/princess_rescue.tscn")

var _transitioning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _transitioning:
		return
	if not Session.cleared_spawns.has("hellboss_defeated"):
		return
	_transitioning = true
	_hide_summoned_wives()
	call_deferred("_go_to_ending")


## Once Nick is beaten his two summons vanish from the layer.
func _hide_summoned_wives() -> void:
	var host := get_parent()
	for wife_name in ["Casiphia", "Porcillion"]:
		var wife := host.get_node_or_null(wife_name) as CanvasItem
		if wife != null:
			wife.visible = false


func _go_to_ending() -> void:
	# Let the battle overlay finish returning to the map first.
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree():
		return

	# The rescue plays in the layer before the credits scene.
	var host := get_tree().current_scene
	if host != null:
		var rescue := RESCUE_SCENE.instantiate()
		if rescue != null:
			host.add_child(rescue)
			if rescue.has_signal("cutscene_finished"):
				await rescue.cutscene_finished
	if not is_inside_tree():
		return

	get_tree().paused = false
	var error := get_tree().change_scene_to_file(ENDING_SCENE)
	if error != OK:
		push_error("Could not open the ending scene: " + str(error))
