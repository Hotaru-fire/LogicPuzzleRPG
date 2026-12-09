extends Node2D
## Hand-drawn battle projectile used by the Sanctum bosses.
## style: "trident" (Nick Beelzebub) or "satanic_cross" (Antichristos).

signal hit

@export var speed := 520.0
@export var style := "trident"
@export var tint := Color(1.0, 0.55, 0.2)

var has_hit := false


func _ready() -> void:
	match style:
		"satanic_cross":
			_build_satanic_cross()
		"slash":
			_build_slash()
		"unholy_laser":
			_build_unholy_laser()
		_:
			_build_flaming_trident()


func launch(target: Vector2) -> void:
	var direction := (target - global_position).normalized()
	var duration := global_position.distance_to(target) / maxf(speed, 1.0)
	if style != "satanic_cross":
		rotation = direction.angle()
	else:
		# It flies as a normal cross, then he turns it upside down.
		var flip := create_tween()
		flip.tween_interval(maxf(duration * 0.35, 0.12))
		flip.tween_property(self, "rotation", PI, 0.18)
	var tween := create_tween()
	tween.tween_property(self, "global_position", target, duration)
	tween.finished.connect(_on_arrived)


func _on_arrived() -> void:
	if has_hit:
		return
	has_hit = true
	hit.emit()
	_spawn_impact()
	if style == "slash":
		_play_impact_frames()
	await get_tree().create_timer(0.12).timeout
	queue_free()


# ---------------------------------------------------------------------------
# UNHOLY LASER
# ---------------------------------------------------------------------------
func _build_unholy_laser() -> void:
	var half_length := 70.0
	var half_thickness := 6.0
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var outer := Polygon2D.new()
	outer.polygon = PackedVector2Array([
		Vector2(-half_length, -half_thickness),
		Vector2(half_length - 10.0, -half_thickness * 0.5),
		Vector2(half_length, 0.0),
		Vector2(half_length - 10.0, half_thickness * 0.5),
		Vector2(-half_length, half_thickness),
	])
	outer.color = Color(0.75, 0.25, 1.0, 0.9)
	outer.material = material
	add_child(outer)

	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([
		Vector2(-half_length, -half_thickness * 0.35),
		Vector2(half_length - 12.0, -half_thickness * 0.2),
		Vector2(half_length - 4.0, 0.0),
		Vector2(half_length - 12.0, half_thickness * 0.2),
		Vector2(-half_length, half_thickness * 0.35),
	])
	core.color = Color(1.0, 0.85, 1.0, 0.95)
	core.material = material
	add_child(core)


# ---------------------------------------------------------------------------
# BIG SLASH
# ---------------------------------------------------------------------------
func _build_slash() -> void:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var outer := Polygon2D.new()
	outer.polygon = _crescent_points(46.0, 30.0, 18)
	outer.color = Color(1.0, 0.95, 0.9, 0.95)
	outer.material = material
	add_child(outer)

	var inner := Polygon2D.new()
	inner.polygon = _crescent_points(34.0, 20.0, 18)
	inner.color = Color(1.0, 0.3, 0.25, 0.9)
	inner.material = material
	add_child(inner)


## Quick white slash frames on impact.
func _play_impact_frames() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for index in 3:
		var frame := Polygon2D.new()
		frame.polygon = _crescent_points(
			52.0 + float(index) * 14.0, 34.0 + float(index) * 10.0, 16
		)
		frame.color = Color(1.0, 1.0, 1.0, 0.95 - float(index) * 0.25)
		frame.rotation = randf_range(-0.4, 0.4)
		var material := CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		frame.material = material
		parent.add_child(frame)
		frame.global_position = global_position
		var tween := frame.create_tween()
		tween.tween_property(frame, "scale", Vector2(1.3, 1.3), 0.06)
		tween.tween_property(frame, "modulate:a", 0.0, 0.1)
		tween.tween_callback(frame.queue_free)


func _crescent_points(
	outer_radius: float,
	inner_radius: float,
	segments: int
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in segments + 1:
		var angle := lerpf(
			-PI * 0.45, PI * 0.45, float(index) / float(segments)
		)
		points.append(Vector2(cos(angle), sin(angle)) * outer_radius)
	for index in range(segments, -1, -1):
		var angle := lerpf(
			-PI * 0.45, PI * 0.45, float(index) / float(segments)
		)
		points.append(Vector2(cos(angle), sin(angle)) * inner_radius)
	return points


# ---------------------------------------------------------------------------
# FLAMING TRIDENT
# ---------------------------------------------------------------------------
func _build_flaming_trident() -> void:
	var scale_factor := 1.8
	var shaft := Polygon2D.new()
	shaft.polygon = _poly([
		Vector2(-30, -2), Vector2(8, -2), Vector2(8, 2), Vector2(-30, 2)
	], scale_factor)
	shaft.color = Color(0.6, 0.28, 0.06)
	add_child(shaft)

	var guard := Polygon2D.new()
	guard.polygon = _poly([
		Vector2(5, -9), Vector2(9, -9), Vector2(9, 9), Vector2(5, 9)
	], scale_factor)
	guard.color = tint
	add_child(guard)

	var center_prong := Polygon2D.new()
	center_prong.polygon = _poly([
		Vector2(9, -2.5), Vector2(21, -2.5), Vector2(26, 0),
		Vector2(21, 2.5), Vector2(9, 2.5)
	], scale_factor)
	center_prong.color = Color(1.0, 0.75, 0.3)
	add_child(center_prong)

	for side in [-1.0, 1.0]:
		var prong := Polygon2D.new()
		prong.polygon = _poly([
			Vector2(9, 5.0 * side), Vector2(17, 5.0 * side),
			Vector2(20, 8.0 * side), Vector2(17, 11.0 * side),
			Vector2(9, 11.0 * side)
		], scale_factor)
		prong.color = tint
		add_child(prong)

	var trail := CPUParticles2D.new()
	trail.amount = 26
	trail.lifetime = 0.45
	trail.preprocess = 0.3
	trail.direction = Vector2.LEFT
	trail.spread = 28.0
	trail.gravity = Vector2(0.0, -30.0)
	trail.initial_velocity_min = 30.0
	trail.initial_velocity_max = 90.0
	trail.scale_amount_min = 0.2
	trail.scale_amount_max = 0.5
	trail.color = Color(1.0, 0.5, 0.12, 0.8)
	trail.texture = _make_radial_texture()
	trail.position = Vector2(-40.0, 0.0)
	add_child(trail)


# ---------------------------------------------------------------------------
# SATANIC CROSS
# ---------------------------------------------------------------------------
func _build_satanic_cross() -> void:
	var glow := Sprite2D.new()
	glow.texture = _make_radial_texture()
	glow.modulate = Color(0.6, 0.1, 0.9, 0.45)
	glow.scale = Vector2(1.6, 1.6)
	var glow_material := CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = glow_material
	add_child(glow)

	# Upright cross: it flips upside down while flying.
	var vertical := Polygon2D.new()
	vertical.polygon = PackedVector2Array([
		Vector2(-4, -26), Vector2(4, -26), Vector2(4, 26), Vector2(-4, 26)
	])
	vertical.color = Color(0.35, 0.03, 0.12)
	add_child(vertical)

	var horizontal := Polygon2D.new()
	horizontal.polygon = PackedVector2Array([
		Vector2(-15, -11), Vector2(15, -11), Vector2(15, -4), Vector2(-15, -4)
	])
	horizontal.color = Color(0.5, 0.05, 0.18)
	add_child(horizontal)

	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([
		Vector2(-1.5, -24), Vector2(1.5, -24), Vector2(1.5, 24),
		Vector2(-1.5, 24)
	])
	core.color = Color(1.0, 0.35, 0.65, 0.85)
	add_child(core)


# ---------------------------------------------------------------------------
# SHARED
# ---------------------------------------------------------------------------
func _spawn_impact() -> void:
	var burst := CPUParticles2D.new()
	burst.global_position = global_position
	burst.amount = 20
	burst.lifetime = 0.5
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.spread = 180.0
	burst.gravity = Vector2(0.0, 200.0)
	burst.initial_velocity_min = 40.0
	burst.initial_velocity_max = 160.0
	burst.scale_amount_min = 0.2
	burst.scale_amount_max = 0.5
	burst.color = (
		Color(0.9, 0.25, 0.7) if style == "satanic_cross"
		else Color(1.0, 0.55, 0.15)
	)
	burst.texture = _make_radial_texture()
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	burst.material = material
	get_parent().add_child(burst)
	burst.emitting = true
	var tween := burst.create_tween()
	tween.tween_interval(0.8)
	tween.tween_callback(burst.queue_free)


func _poly(points: Array, scale_factor: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append((point as Vector2) * scale_factor)
	return out


func _make_radial_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.95, 0.7, 1.0))
	gradient.add_point(0.35, Color(1.0, 0.5, 0.15, 0.9))
	gradient.set_color(1, Color(1.0, 0.2, 0.05, 0.0))

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
