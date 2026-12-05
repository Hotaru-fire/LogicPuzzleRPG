class_name EmberMirrorPuzzle
extends PuzzleBase
## Room F: rotate mirrors to bounce the ember beam into the target crystal.

const STEP := 8.0
const MAX_DIST := 1800.0
const MAX_REFLECTIONS := 12
const MIRROR_HIT_RADIUS := 12.0
const CRYSTAL_HIT_RADIUS := 16.0

const STATUS_IDLE := Color(0.9, 0.78, 0.62)
const STATUS_LIT := Color(1.0, 0.86, 0.42)

const BEAM_LIT_COLORS: Array[Color] = [
	Color(1.0, 0.5, 0.12, 0.28),
	Color(1.0, 0.66, 0.2, 1.0),
	Color(1.0, 0.97, 0.72, 1.0),
]
const BEAM_IDLE_COLORS: Array[Color] = [
	Color(1.0, 0.42, 0.1, 0.16),
	Color(1.0, 0.58, 0.16, 0.85),
	Color(1.0, 0.9, 0.6, 0.9),
]

@export var emitter_path: NodePath = ^"Emitter"
@export var crystal_path: NodePath = ^"Crystal"
@export var beam_paths: Array[NodePath] = [
	^"BeamGlow",
	^"Beam",
	^"BeamCore",
]
@export var status_path: NodePath = ^"StatusLabel"
@export var emitter_direction := Vector2.RIGHT

var _mirrors: Array[Area2D] = []
var _orientations: Dictionary = {}
var _near_bodies: Dictionary = {}
var _labels: Dictionary = {}
var _plate_tweens: Dictionary = {}

var _emitter: Node2D
var _crystal: Node2D
var _crystal_glow: Sprite2D
var _crystal_outer: Polygon2D
var _crystal_inner: Polygon2D
var _status_label: Label
var _beam_lines: Array[Line2D] = []
var _beam_end: Node2D
var _wall_layers: Array[TileMapLayer] = []
var _glow_tween: Tween
var _glow_lit := false


func _setup_puzzle() -> void:
	_prepare_scene()
	for mirror in _mirrors:
		_orientations[mirror] = int(mirror.get_meta("start_orientation", 1))
		_set_mirror_orientation(mirror, int(_orientations[mirror]))
	_set_crystal_lit(false)
	_update_status("Rotate the mirrors with F.", STATUS_IDLE)
	_calculate_beam()


func _prepare_scene() -> void:
	_emitter = get_node_or_null(emitter_path) as Node2D
	_crystal = get_node_or_null(crystal_path) as Node2D
	_status_label = get_node_or_null(status_path) as Label
	_beam_end = get_node_or_null("BeamEnd")
	_beam_lines.clear()
	for path in beam_paths:
		var line := get_node_or_null(path) as Line2D
		if line != null:
			_beam_lines.append(line)

	if _crystal != null:
		_crystal_glow = _crystal.get_node_or_null("Glow") as Sprite2D
		_crystal_outer = _crystal.get_node_or_null("Outer") as Polygon2D
		_crystal_inner = _crystal.get_node_or_null("Inner") as Polygon2D

	_wall_layers.clear()
	var room := get_parent()
	if room != null:
		for path in ["Layout/WallLayer", "TileMaps/WallLayer"]:
			var layer := room.get_node_or_null(path) as TileMapLayer
			if layer != null:
				_wall_layers.append(layer)

	_mirrors.clear()
	_orientations.clear()
	_near_bodies.clear()
	_labels.clear()
	for tween in _plate_tweens.values():
		var plate_tween := tween as Tween
		if plate_tween != null and plate_tween.is_valid():
			plate_tween.kill()
	_plate_tweens.clear()
	for child in get_children():
		if child is Area2D and child.is_in_group("ember_mirror"):
			var mirror := child as Area2D
			_mirrors.append(mirror)
			_near_bodies[mirror.name] = null
			var label := mirror.get_node_or_null("Label") as Label
			if label != null:
				_labels[mirror.name] = label
				label.visible = false
			if not mirror.body_entered.is_connected(_on_mirror_entered.bind(mirror)):
				mirror.body_entered.connect(_on_mirror_entered.bind(mirror))
			if not mirror.body_exited.is_connected(_on_mirror_exited.bind(mirror)):
				mirror.body_exited.connect(_on_mirror_exited.bind(mirror))


func _unhandled_input(event: InputEvent) -> void:
	if solved or not event.is_action_pressed("interact"):
		return
	for mirror in _mirrors:
		if _near_bodies.get(mirror.name) != null:
			_toggle_mirror(mirror)
			get_viewport().set_input_as_handled()
			return


func _toggle_mirror(mirror: Area2D) -> void:
	var orientation := 1 - int(_orientations.get(mirror, 1))
	_orientations[mirror] = orientation
	_set_mirror_orientation(mirror, orientation)
	AudioManager.play_sfx(&"lever", -6.0)
	_calculate_beam()


func _set_mirror_orientation(mirror: Area2D, orientation: int) -> void:
	var plate := mirror.get_node_or_null("Plate") as Node2D
	if plate == null:
		return
	var target := PI / 4.0 if orientation == 0 else -PI / 4.0
	var running := _plate_tweens.get(mirror) as Tween
	if running != null and running.is_valid():
		running.kill()
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(plate, "rotation", target, 0.14)
	_plate_tweens[mirror] = tween


func _calculate_beam() -> void:
	if _emitter == null:
		return

	var origin := _emitter.global_position
	var dir := emitter_direction.normalized()
	var points: Array[Vector2] = [origin]
	var lit := false
	var visited: Dictionary = {}

	for _reflection in range(MAX_REFLECTIONS):
		var nearest_dist := _wall_distance(origin, dir)
		var nearest_mirror: Area2D = null
		var nearest_crystal := false

		for mirror in _mirrors:
			var hit_distance := _ray_hit_distance(
				origin, dir, mirror.global_position, MIRROR_HIT_RADIUS
			)
			if hit_distance > 0.0 and hit_distance < nearest_dist:
				nearest_dist = hit_distance
				nearest_mirror = mirror
				nearest_crystal = false

		if _crystal != null:
			var crystal_distance := _ray_hit_distance(
				origin, dir, _crystal.global_position, CRYSTAL_HIT_RADIUS
			)
			if crystal_distance > 0.0 and crystal_distance < nearest_dist:
				nearest_dist = crystal_distance
				nearest_mirror = null
				nearest_crystal = true

		var hit := origin + dir * nearest_dist
		points.append(hit)

		if nearest_crystal:
			lit = true
			break
		if nearest_mirror == null:
			break

		var visit_key := "%s:%s" % [nearest_mirror.name, dir]
		if visited.has(visit_key):
			break
		visited[visit_key] = true

		dir = _reflect(dir, int(_orientations.get(nearest_mirror, 1)))
		origin = hit

	_set_beam_points(points)
	_set_crystal_lit(lit)
	_set_beam_lit(lit)

	if lit and not solved:
		AudioManager.play_sfx(&"puzzle_correct")
		_update_status("The crystal is lit! The forge gate opens.", STATUS_LIT)
		complete_puzzle()
	elif not solved:
		_update_status(
			"The ember beam is blocked. Follow it to the mirror that needs turning.",
			STATUS_IDLE
		)


func _reflect(direction: Vector2, orientation: int) -> Vector2:
	if orientation == 0:
		# Backslash mirror: right -> down, down -> right, and so on.
		return Vector2(direction.y, direction.x)
	# Slash mirror: right -> up, up -> right, and so on.
	return Vector2(-direction.y, -direction.x)


func _wall_distance(origin: Vector2, direction: Vector2) -> float:
	var distance := STEP
	while distance <= MAX_DIST:
		if _is_wall(origin + direction * distance):
			return distance
		distance += STEP
	return MAX_DIST


func _is_wall(point: Vector2) -> bool:
	for layer in _wall_layers:
		var cell := layer.local_to_map(layer.to_local(point))
		if layer.get_cell_source_id(cell) != -1:
			return true
	return false


func _ray_hit_distance(
	origin: Vector2, direction: Vector2, target: Vector2, radius: float
) -> float:
	var offset := target - origin
	var along := offset.dot(direction)
	if along <= 0.0:
		return -1.0
	var perpendicular := absf(offset.x * direction.y - offset.y * direction.x)
	if perpendicular > radius:
		return -1.0
	return along


func _set_beam_points(points: Array[Vector2]) -> void:
	for line in _beam_lines:
		var local_points := PackedVector2Array()
		for point in points:
			local_points.append(line.to_local(point))
		line.points = local_points
	if _beam_end != null and not points.is_empty():
		_beam_end.position = to_local(points[points.size() - 1])
		_beam_end.visible = points.size() > 1


func _set_beam_lit(lit: bool) -> void:
	var colors := BEAM_LIT_COLORS if lit else BEAM_IDLE_COLORS
	for index in _beam_lines.size():
		var line := _beam_lines[index]
		line.default_color = colors[index % colors.size()]


func _set_crystal_lit(lit: bool) -> void:
	if _crystal_glow != null:
		_crystal_glow.modulate = (
			Color(1.0, 0.62, 0.2, 0.62) if lit else Color(1.0, 0.38, 0.12, 0.14)
		)
		if lit != _glow_lit:
			if _glow_tween != null and _glow_tween.is_valid():
				_glow_tween.kill()
			if lit:
				_glow_tween = create_tween().set_loops()
				_glow_tween.tween_property(
					_crystal_glow, "modulate:a", 0.4, 0.7
				).set_trans(Tween.TRANS_SINE)
				_glow_tween.tween_property(
					_crystal_glow, "modulate:a", 0.72, 0.7
				).set_trans(Tween.TRANS_SINE)
			else:
				_crystal_glow.modulate.a = 0.14
			_glow_lit = lit
	if _crystal_outer != null:
		_crystal_outer.color = (
			Color(1.0, 0.58, 0.16, 1.0) if lit else Color(0.38, 0.13, 0.09, 1.0)
		)
	if _crystal_inner != null:
		_crystal_inner.color = (
			Color(1.0, 0.93, 0.62, 1.0) if lit else Color(0.62, 0.22, 0.12, 1.0)
		)


func _update_status(text: String, color: Color) -> void:
	if _status_label == null:
		return
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", color)


func _on_mirror_entered(body: Node2D, mirror: Area2D) -> void:
	if not body.is_in_group("player") or solved:
		return
	_near_bodies[mirror.name] = body
	var label := _labels.get(mirror.name) as Label
	if label != null:
		label.visible = true


func _on_mirror_exited(body: Node2D, mirror: Area2D) -> void:
	if not body.is_in_group("player"):
		return
	if _near_bodies.get(mirror.name) == body:
		_near_bodies[mirror.name] = null
	var label := _labels.get(mirror.name) as Label
	if label != null:
		label.visible = false


func _apply_solved_state() -> void:
	super._apply_solved_state()
	_prepare_scene()
	for mirror in _mirrors:
		var solution := int(mirror.get_meta("solution_orientation", 1))
		_orientations[mirror] = solution
		_set_mirror_orientation(mirror, solution)
		var label := _labels.get(mirror.name) as Label
		if label != null:
			label.visible = false
	_calculate_beam()
	_set_crystal_lit(true)
	_update_status("The crystal is lit! The forge gate opens.", STATUS_LIT)
