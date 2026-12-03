extends StaticBody2D
## Reward barrier used by the Room D puzzle. PuzzleBase.open() calls open().
## Assign a Sprite2D to door_sprite and swap closed_texture in the Inspector.

@export var door_sprite: Sprite2D
@export var closed_texture: Texture2D
@export var opened_texture: Texture2D
@export var open_fade_time := 0.35

var _opened := false


func _ready() -> void:
	if door_sprite == null:
		# NodePath exports can fail to resolve on instancing; use the known child.
		door_sprite = get_node_or_null("DoorVisual") as Sprite2D
	if door_sprite != null and door_sprite.texture == null:
		door_sprite.texture = closed_texture
	if _opened:
		visible = false


func open() -> void:
	if _opened:
		return
	_opened = true
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", true)
	if door_sprite == null:
		visible = false
		return
	if opened_texture != null:
		door_sprite.texture = opened_texture
		return
	# No opened texture: hide the door completely when solved.
	visible = false
