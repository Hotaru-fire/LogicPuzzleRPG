extends Node2D
## The Princess, held captive at the top of Nick Bielzabub's catwalk.
## Talking to her is optional flavor; the ending frees her for good.

const INTERACTION_DISTANCE := 70.0
const DIALOGUE_BOX_SCENE = preload("res://scenes/dialogue/DialogueBox.tscn")

@export var captive := true

var player: Node2D
var player_nearby := false
var dialogue_open := false
var _intro_box: Control = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt: Label = $Prompt


func _ready() -> void:
	add_to_group("princess")
	player = get_tree().get_first_node_in_group("player") as Node2D
	prompt.hide()
	_refresh_state()


func _process(_delta: float) -> void:
	if Session.cleared_spawns.has("hellboss_defeated"):
		captive = false
	_refresh_state()

	if not is_instance_valid(player) or not player.is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		player_nearby = false
	else:
		player_nearby = (
			global_position.distance_to(player.global_position)
			<= INTERACTION_DISTANCE
		)
	prompt.visible = (
		player_nearby and not dialogue_open and not _player_busy()
	)


func _refresh_state() -> void:
	if is_instance_valid(sprite):
		sprite.modulate = (
			Color.WHITE
			if not captive
			else Color(0.85, 0.8, 1.0)
		)
	if is_instance_valid(prompt):
		prompt.text = (
			"Press F: speak with the captive Princess"
			if captive
			else "Press F: speak with the Princess"
		)


## Do not steal F from doors (or the Priestess) while she is nearby.
func _player_busy() -> bool:
	for door in get_tree().get_nodes_in_group("room_door"):
		if door.get("player_nearby"):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not player_nearby or dialogue_open:
		return
	if not event.is_action_pressed("interact"):
		return
	if _player_busy():
		return
	_open_dialogue()


func _open_dialogue() -> void:
	var box := _get_dialogue_box()
	if (
		box == null
		or not box.has_method("start")
		or not box.has_signal("dialogue_finished")
	):
		return

	dialogue_open = true
	var lines: Array
	if captive:
		lines = [
			{"speaker": "Princess", "text": "Hero! You came..."},
			{
				"speaker": "Princess",
				"text": "Nick Bielzabub keeps me on this catwalk like a trophy. He is vain, but he is cruel."
			},
			{
				"speaker": "Princess",
				"text": "Please... end this. I want to go home."
			},
		]
	else:
		lines = [
			{
				"speaker": "Princess",
				"text": "You did it! The catwalk is quiet at last."
			},
			{"speaker": "Princess", "text": "Take me home, hero."},
		]

	box.call("start", lines)
	await Signal(box, "dialogue_finished")
	dialogue_open = false


func _get_dialogue_box() -> Control:
	var companion := get_tree().get_first_node_in_group("priestess_companion")
	if companion != null:
		var existing := companion.get("dialogue_box") as Control
		if is_instance_valid(existing):
			return existing

	_intro_box = DIALOGUE_BOX_SCENE.instantiate() as Control
	var host := get_tree().current_scene
	if _intro_box == null or host == null:
		if is_instance_valid(_intro_box):
			_intro_box.queue_free()
			_intro_box = null
		return null

	host.add_child(_intro_box)
	return _intro_box
