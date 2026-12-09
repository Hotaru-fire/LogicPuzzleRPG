extends Node2D
## A dropped gold coin. The hero collects it by walking over it in the dungeon.

const PICKUP_RADIUS := 38.0
const GOLD_FONT = preload("res://assets/fonts/Nunito/static/Nunito-Black.ttf")

@export var amount := 10

var _player: Node2D
var _time := 0.0
var _collected := false
## Short delay so the coin is visible before it can be picked up.
var _pickup_delay := 0.6
var _visual: Node2D


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_build_visual()
	_time = randf() * TAU


func _build_visual() -> void:
	_visual = Node2D.new()
	_visual.name = "Visual"
	add_child(_visual)

	var shadow := Polygon2D.new()
	var shadow_points := PackedVector2Array()
	for index in 14:
		var angle := TAU * float(index) / 14.0
		shadow_points.append(Vector2(cos(angle) * 7.0, sin(angle) * 3.0))
	shadow.polygon = shadow_points
	shadow.position = Vector2(0.0, 7.0)
	shadow.color = Color(0.0, 0.0, 0.0, 0.35)
	add_child(shadow)

	var coin := Polygon2D.new()
	var points := PackedVector2Array()
	for index in 12:
		var angle := TAU * float(index) / 12.0
		points.append(Vector2(cos(angle), sin(angle)) * 7.0)
	coin.polygon = points
	coin.color = Color(1.0, 0.8, 0.25)
	_visual.add_child(coin)

	var rim := Line2D.new()
	rim.width = 1.4
	rim.closed = true
	rim.default_color = Color(0.72, 0.5, 0.08)
	rim.points = points
	_visual.add_child(rim)

	var shine := Polygon2D.new()
	shine.polygon = PackedVector2Array([
		Vector2(-3, -2), Vector2(0, -4), Vector2(2, -1), Vector2(-1, 1)
	])
	shine.color = Color(1.0, 0.96, 0.72)
	_visual.add_child(shine)


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_visual):
		_visual.position.y = sin(_time * 3.0) * 4.0
	if _collected:
		return
	_pickup_delay = maxf(_pickup_delay - delta, 0.0)
	if _pickup_delay > 0.0:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		return
	if global_position.distance_to(_player.global_position) <= PICKUP_RADIUS:
		_collect()


func _collect() -> void:
	_collected = true
	Session.award_gold(amount)
	AudioManager.play_sfx(&"gold", -4.0, 0.04)
	_spawn_gold_popup()

	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.8, 1.8), 0.15)
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.tween_property(self, "position:y", position.y - 18.0, 0.2)
	tween.finished.connect(queue_free)


## Golden "+N G" popup that rises and fades.
func _spawn_gold_popup() -> void:
	var popup := Label.new()
	popup.text = "+%d G" % amount
	popup.add_theme_font_override("font", GOLD_FONT)
	popup.add_theme_font_size_override("font_size", 20)
	popup.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
	popup.add_theme_color_override(
		"font_outline_color", Color(0.25, 0.12, 0.0)
	)
	popup.add_theme_constant_override("outline_size", 6)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.z_index = 30
	popup.position = position + Vector2(-28.0, -32.0)

	var parent := get_parent()
	if parent == null:
		popup.queue_free()
		return
	parent.add_child(popup)

	var tween := popup.create_tween().set_parallel(true)
	tween.tween_property(
		popup, "position", popup.position + Vector2(0.0, -34.0), 0.7
	)
	tween.tween_property(popup, "modulate:a", 0.0, 0.6).set_delay(0.25)
	tween.finished.connect(popup.queue_free)
