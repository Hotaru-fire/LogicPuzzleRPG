extends Area2D

const DoorPrompt := preload("res://scripts/dungeon/door_prompt.gd")
const DOOR_TEXTURE: Texture2D = preload("res://assets/main/sprites/dungeon_entrance.png")
const DUNGEON_SCENE := "res://scenes/maps/levels/Floor 1/current_level.tscn"

@export var prompt_text := "Press F: enter the dungeon"

var player_nearby := false
var _door_visual: Sprite2D
var _prompt: Label


func _ready() -> void:
	add_to_group("dungeon_entrance")
	var offset := _collision_offset()

	# The overworld entrance stays a normal dungeon door; only the interior
	# room/floor doors use the torch-lit staircase visual.
	_door_visual = Sprite2D.new()
	_door_visual.name = "DoorVisual"
	_door_visual.texture = DOOR_TEXTURE
	_door_visual.position = offset
	_door_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_door_visual.z_index = 0
	add_child(_door_visual)

	_prompt = DoorPrompt.make_label(prompt_text, Color(0.75, 0.95, 0.55, 1.0))
	_prompt.position = offset
	add_child(_prompt)
	_prompt.hide()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _collision_offset() -> Vector2:
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		return shape.position
	return Vector2.ZERO


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = true
		_prompt.show()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		_prompt.hide()


func _unhandled_input(event: InputEvent) -> void:
	if player_nearby and event.is_action_pressed("interact"):
		AudioManager.play_sfx(&"stairs")
		SceneTransition.change_scene(DUNGEON_SCENE)
