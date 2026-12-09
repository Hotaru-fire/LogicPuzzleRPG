extends Control
## Rescue cutscene after Nick Beelzebub is defeated in the Hellboss Layer.
## The hero walks to the Princess, frees her from the hellfire chain, they
## talk (and flirt), the Priestess objects, and the three walk out together
## while the screen fades to black. The credits scene follows.

signal cutscene_finished

const WALK_SPEED := 120.0
const APPROACH_OFFSET := Vector2(-70.0, 20.0)
## They take a few slow steps to the left before the screen fades.
const EXIT_DISTANCE := 140.0
const EXIT_DURATION := 2.6
const EXIT_SPEED := EXIT_DISTANCE / EXIT_DURATION
const PATHFINDER_SCRIPT = preload("res://scripts/dungeon/dungeon_pathfinder.gd")

var _fade: ColorRect
var _player: Node2D
var _princess: Node2D
var _priestess: Node2D
var _finished := false
var _was_physics := true
var _was_input := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_princess = get_tree().get_first_node_in_group("princess") as Node2D
	_priestess = get_tree().get_first_node_in_group(
		"priestess_companion"
	) as Node2D
	_build_fade()
	call_deferred("_run")


func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.name = "RescueFadeLayer"
	layer.layer = 80
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _run() -> void:
	if is_instance_valid(_player):
		_was_physics = _player.is_physics_processing()
		_was_input = _player.is_processing_unhandled_input()
		_player.set_physics_process(false)
		_player.set_process_unhandled_input(false)

	# The hero walks up to the captive Princess.
	if is_instance_valid(_player) and is_instance_valid(_princess):
		await _walk_node(
			_player, _princess.global_position + APPROACH_OFFSET
		)

	# Part 1 ends on the hero's line about the chain. Only after he says it
	# is the charm removed.
	await _play_dialogue(_build_dialogue_part_one())
	_remove_chain()
	await get_tree().create_timer(0.4).timeout
	await _play_dialogue(_build_dialogue_part_two())
	await _walk_away()
	await _show_throne_room_return()

	if is_instance_valid(_player):
		_player.set_physics_process(_was_physics)
		_player.set_process_unhandled_input(_was_input)
	_finish()


# ---------------------------------------------------------------------------
# MOVEMENT
# ---------------------------------------------------------------------------
func _walk_node(node: Node2D, target: Vector2) -> void:
	var direction := target - node.global_position
	if direction.length() < 4.0:
		return
	await _walk_path(node, target, WALK_SPEED)
	_play_idle_animation(node, direction)


func _walk_away() -> void:
	var targets: Array = []
	for node in [_player, _princess, _priestess]:
		if is_instance_valid(node):
			targets.append(node)
	if targets.is_empty():
		return

	# The Priestess follows by script; freeze that so she walks with the group.
	if is_instance_valid(_priestess):
		_priestess.set_physics_process(false)

	var tweens: Array[Tween] = []
	for node in targets:
		_play_walk_animation(node, Vector2.LEFT)
		tweens.append(
			_start_path_move(
				node,
				node.global_position + Vector2(-EXIT_DISTANCE, 0.0),
				EXIT_SPEED
			)
		)

	# One second of walking, then the screen fades.
	await get_tree().create_timer(1.0).timeout
	await _fade_to_black()
	for tween in tweens:
		if tween.is_running():
			await tween.finished

	if is_instance_valid(_priestess):
		_priestess.set_physics_process(true)


## Walks [param node] to [param target] along a wall-aware path.
func _walk_path(node: Node2D, target: Vector2, speed: float) -> void:
	var path := _find_walk_path(node.global_position, target)
	if path.is_empty():
		if not _is_line_clear(node.global_position, target):
			return
		path = PackedVector2Array([target])

	for point in path:
		if not is_instance_valid(node):
			return
		var distance := node.global_position.distance_to(point)
		if distance < 4.0:
			continue
		_play_walk_animation(node, point - node.global_position)
		var tween := create_tween()
		tween.tween_property(node, "global_position", point, distance / speed)
		await tween.finished


## Starts a wall-aware move without awaiting it, returning its tween.
func _start_path_move(node: Node2D, target: Vector2, speed: float) -> Tween:
	var path := _find_walk_path(node.global_position, target)
	if path.is_empty():
		if _is_line_clear(node.global_position, target):
			path = PackedVector2Array([target])
		else:
			path = PackedVector2Array([node.global_position])

	var tween := create_tween()
	var previous := node.global_position
	for point in path:
		var distance := previous.distance_to(point)
		if distance < 1.0:
			continue
		tween.tween_property(node, "global_position", point, distance / speed)
		previous = point
	return tween


func _find_walk_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var pathfinder = PATHFINDER_SCRIPT.new()
	var margin := 220.0
	var bounds := Rect2(
		Vector2(minf(from.x, to.x), minf(from.y, to.y))
		- Vector2(margin, margin),
		Vector2(absf(from.x - to.x), absf(from.y - to.y))
		+ Vector2(margin * 2.0, margin * 2.0)
	)
	pathfinder.build(get_world_2d().direct_space_state, bounds, 24.0)
	return pathfinder.find_path(from, to)


func _is_line_clear(from: Vector2, to: Vector2) -> bool:
	var pathfinder = PATHFINDER_SCRIPT.new()
	var margin := 120.0
	var bounds := Rect2(
		Vector2(minf(from.x, to.x), minf(from.y, to.y))
		- Vector2(margin, margin),
		Vector2(absf(from.x - to.x), absf(from.y - to.y))
		+ Vector2(margin * 2.0, margin * 2.0)
	)
	pathfinder.build(get_world_2d().direct_space_state, bounds, 24.0)
	return pathfinder.line_is_clear(from, to)


## Recycles the kidnap scene as the throne-room homecoming, then credits.
func _show_throne_room_return() -> void:
	var host := get_tree().current_scene
	if host == null:
		return
	# Our black fade would cover the throne room: hand over to its own fade.
	if is_instance_valid(_fade):
		_fade.visible = false
	var throne = (
		preload("res://scenes/cutscenes/princess_kidnap.tscn").instantiate()
	)
	if throne == null:
		return
	throne.return_mode = true
	# Keep the pixel art crisp when scaled up.
	throne.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The dungeon root is a Node2D, where a Control has no rect to anchor to.
	# A CanvasLayer gives the cutscene the viewport as its layout parent.
	var layer := CanvasLayer.new()
	layer.name = "ThroneRoomLayer"
	layer.layer = 70
	host.add_child(layer)
	layer.add_child(throne)
	if throne.has_signal("cutscene_finished"):
		await throne.cutscene_finished


func _play_walk_animation(node: Node2D, direction: Vector2) -> void:
	if node.has_method("update_facing_from_direction"):
		node.call("update_facing_from_direction", direction)
	if node.has_method("play_walk_animation"):
		node.call("play_walk_animation")
		return
	var sprite := _find_sprite(node)
	if sprite == null or sprite.sprite_frames == null:
		return
	var facing := _direction_name(direction)
	if sprite.sprite_frames.has_animation("walk_" + facing):
		sprite.play("walk_" + facing)
	elif sprite.sprite_frames.has_animation("walk"):
		sprite.play("walk")


func _play_idle_animation(node: Node2D, direction: Vector2) -> void:
	if node.has_method("play_idle_animation"):
		node.call("play_idle_animation")
		return
	var sprite := _find_sprite(node)
	if sprite == null or sprite.sprite_frames == null:
		return
	var facing := _direction_name(direction)
	if sprite.sprite_frames.has_animation("idle_" + facing):
		sprite.play("idle_" + facing)
	elif sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")


func _find_sprite(node: Node) -> AnimatedSprite2D:
	for child_name in ["AnimatedSprite2D", "Knight", "Sprite2D"]:
		var child := node.get_node_or_null(child_name)
		if child is AnimatedSprite2D:
			return child as AnimatedSprite2D
	return null


func _direction_name(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x > 0.0 else "left"
	return "down" if direction.y > 0.0 else "up"


# ---------------------------------------------------------------------------
# DIALOGUE
# ---------------------------------------------------------------------------
func _play_dialogue(lines: Array) -> void:
	var box := _get_dialogue_box()
	if box == null:
		await get_tree().create_timer(1.0).timeout
		return
	box.call("start", lines)
	await Signal(box, "dialogue_finished")


func _hero_name() -> String:
	var hero_name := Session.username.strip_edges()
	if hero_name.is_empty():
		hero_name = "Hero"
	return hero_name


## First exchange. It ends on the line that makes him remove the chain.
func _build_dialogue_part_one() -> Array:
	return [
		{
			"speaker": "Princess",
			"text": "You came back... you really came back for me.",
		},
		{
			"speaker": _hero_name(),
			"text": "I promised I would. Hold still - that chain looks heavy.",
		},
	]


## Everything after the chain is gone.
func _build_dialogue_part_two() -> Array:
	var hero_name := _hero_name()
	return [
		{
			"speaker": "Princess",
			"text": "It was. But now that you are here, I feel lighter already.",
		},
		{
			"speaker": hero_name,
			"text": "Then let's get you out of Hell.",
		},
		{
			"speaker": "Princess",
			"text": "Wait... I have wanted to do this since then.",
		},
		{"speaker": hero_name, "text": "Do what?"},
		{"speaker": "Princess", "text": "This."},
		{
			"speaker": "Priestess",
			"text": "AHEM. Public display of affection. In a dungeon. In HELL.",
		},
		{
			"speaker": "Princess",
			"text": "Oh, hush. You are just jealous.",
		},
		{
			"speaker": "Priestess",
			"text": "I am not jealous, I am... spiritually concerned.",
		},
		{
			"speaker": hero_name,
			"text": "Come on, you two. Let's go home.",
		},
	]


## Breaks the hellfire chain for good and remembers it.
func _remove_chain() -> void:
	if not is_instance_valid(_princess):
		return
	if _princess.has_method("free_from_chain"):
		_princess.call("free_from_chain")
	else:
		_princess.set("captive", false)
		if _princess.has_method("_refresh_state"):
			_princess.call("_refresh_state")
	Session.record_cleared_spawn("princess_rescued")
	if Session.is_logged_in():
		GameAPI.save_progress()


func _get_dialogue_box() -> Control:
	if is_instance_valid(_priestess):
		var existing := _priestess.get("dialogue_box") as Control
		if is_instance_valid(existing):
			return existing
	return null


# ---------------------------------------------------------------------------
# FADE
# ---------------------------------------------------------------------------
func _fade_to_black() -> void:
	if not is_instance_valid(_fade):
		return
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 1.6)
	await tween.finished


func _finish() -> void:
	if _finished:
		return
	_finished = true
	cutscene_finished.emit()
