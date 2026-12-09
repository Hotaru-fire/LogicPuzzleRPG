extends Control

signal dodge_finished
signal player_hit

var attacks := []
var antichristos_rage := 0
var beelzebub_rage := 0
## Room H's Nick uses faster, more frequent homing flames. The Hell Layer
## keeps the slower ones.
var fast_homing := false
## Damage multiplier of the last projectile that hit the player.
var last_hit_damage_multiplier := 1.0
## Flat damage override of the last projectile (0 = use the normal damage).
var last_hit_flat_damage := 0
## When true (first tutorial battle), only the slowest and sparsest
## patterns run so the player can learn to dodge without pressure.
var tutorial_mode := false

@export var dodge_duration := 5.0

var dodge_timer := 0.0

var dodge_active := false
var hit_cooldown := false

const PROJECTILE_RADIUS := 10.0
const FALLBACK_BOX_SIZE := Vector2(850.0, 280.0)
## Summon attacks (imp fire, succubus heart) hit for a fraction of the boss's
## normal damage so their easy patterns stay fair.
const SUMMON_DAMAGE_MULTIPLIER := 0.35


func clear_attacks() -> void:
	for a in attacks:
		if is_instance_valid(a):
			a.queue_free()
	attacks.clear()


func get_battle_bounds() -> Rect2:
	var box := $BattleBox as Control
	var box_size := box.size
	if box_size.x <= 0.0 or box_size.y <= 0.0:
		box_size = FALLBACK_BOX_SIZE
	return Rect2(Vector2.ZERO, box_size)


func _clamp_spawn_position(position: Vector2) -> Vector2:
	var inner := get_battle_bounds().grow(-PROJECTILE_RADIUS)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return position
	return Vector2(
		clampf(position.x, inner.position.x, inner.end.x),
		clampf(position.y, inner.position.y, inner.end.y)
	)


func finish_dodge():
	dodge_active = false
	clear_attacks()

	$TimeLabel.text = "0.0"
	print("DODGE BATTLE FINISHED!")
	visible = false
	dodge_finished.emit()


func _on_attack_body_entered(body, attack):
	if not dodge_active or hit_cooldown:
		return
	if body.name == "Player":
		print("HEART HIT!")
		hit_cooldown = true
		last_hit_damage_multiplier = 1.0
		last_hit_flat_damage = 0
		if attack != null and is_instance_valid(attack):
			last_hit_damage_multiplier = float(
				attack.get_meta("damage_multiplier", 1.0)
			)
			last_hit_flat_damage = int(attack.get_meta("flat_damage", 0))
			var slow_duration := float(attack.get_meta("slow_duration", 0.0))
			if slow_duration > 0.0:
				var dodge_player := $BattleBox/Player
				if dodge_player.has_method("apply_slow"):
					dodge_player.call(
						"apply_slow",
						slow_duration,
						float(attack.get_meta("slow_factor", 0.5))
					)
		player_hit.emit()
		await get_tree().create_timer(0.8).timeout
		hit_cooldown = false

func start_goblin_dodge():
	clear_attacks()
	hit_cooldown = false
	dodge_active = true
	dodge_timer = dodge_duration
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)
	
	print("DODGE BATTLE STARTED!")
	
	pattern_horizontal()
	await pattern_alternating()
	await pattern_center_burst()
	
	while dodge_timer > 0:
		print("Timer: ", dodge_timer)
		$TimeLabel.text = "%.1f" % dodge_timer
		await get_tree().create_timer(0.1).timeout
		dodge_timer -= 0.1
		
	finish_dodge()


func spawn_attack(
	start_position: Vector2,
	direction: Vector2,
	speed := 200.0,
	color := Color.WHITE,
	attack_size := 20.0,
	style := "square",
	lifetime := -1.0,
	damage_multiplier := 1.0
):
	var attack = Area2D.new()

	attack.collision_layer = 2
	attack.collision_mask = 1

	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()

	if style == "fire_beam" or style == "unholy_laser":
		shape.size = Vector2(attack_size * 5.0, attack_size * 0.55)
	else:
		shape.size = Vector2(attack_size, attack_size)
	collision.shape = shape

	attack.add_child(collision)

	attack.body_entered.connect(_on_attack_body_entered.bind(attack))

	match style:
		"trident":
			_add_trident_visual(attack, attack_size, color)
			if direction != Vector2.ZERO:
				attack.rotation = direction.angle()
		"fire":
			_add_fire_visual(attack, attack_size, color)
		"cross":
			_add_cross_visual(attack, attack_size, color)
		"dagger":
			_add_dagger_visual(attack, attack_size, color)
			if direction != Vector2.ZERO:
				attack.rotation = direction.angle()
		"imp_fire":
			_add_imp_fire_visual(attack, attack_size, color)
		"succubus_heart":
			_add_succubus_heart_visual(attack, attack_size, color)
		"axe":
			_add_axe_visual(attack, attack_size, color)
			if direction != Vector2.ZERO:
				attack.rotation = direction.angle()
		"spear":
			_add_spear_visual(attack, attack_size, color)
			if direction != Vector2.ZERO:
				attack.rotation = direction.angle()
		"fire_beam":
			_add_fire_beam_visual(attack, attack_size, color)
			if direction != Vector2.ZERO:
				attack.rotation = direction.angle()
		"unholy_laser":
			_add_unholy_laser_visual(attack, attack_size, color)
			if direction != Vector2.ZERO:
				attack.rotation = direction.angle()
		_:
			var visual = Polygon2D.new()
			var half := attack_size * 0.5

			visual.color = color
			visual.polygon = PackedVector2Array([
				Vector2(-half, -half),
				Vector2(half, -half),
				Vector2(half, half),
				Vector2(-half, half)
			])

			attack.add_child(visual)

	$BattleBox/AttackContainer.add_child(attack)

	attack.position = _clamp_spawn_position(start_position)
	attack.set_meta("direction", direction)
	attack.set_meta("speed", speed)
	attack.set_meta("style", style)
	attack.set_meta("damage_multiplier", damage_multiplier)
	# Tridents are shown first and only fly one second later.
	if style == "trident":
		attack.set_meta("launch_delay", 1.0)
	if lifetime >= 0.0:
		attack.set_meta("lifetime", lifetime)

	attacks.append(attack)

	_spawn_spark_burst(attack.position, color)
	print("Attack spawned!")
	return attack


## Scales a list of unit-space points into a PackedVector2Array.
func _poly(points: Array, scale_factor: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append((point as Vector2) * scale_factor)
	return out


## Soft radial sprite shared by glows and ember particles.
func _make_radial_texture(
	inner := Color(1.0, 0.9, 0.6, 1.0),
	outer := Color(1.0, 0.3, 0.05, 0.0)
) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, inner)
	gradient.set_color(1, outer)

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _additive_material() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


## A three-pronged spear pointing right (+X). The Area2D itself is rotated to
## the travel direction, so the visual always leads the projectile.
func _add_trident_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

	var shaft := Polygon2D.new()
	shaft.polygon = _poly([
		Vector2(-30, -2), Vector2(8, -2), Vector2(8, 2), Vector2(-30, 2)
	], s)
	shaft.color = Color(color.r * 0.75, color.g * 0.75, color.b * 0.75)
	attack.add_child(shaft)

	var guard := Polygon2D.new()
	guard.polygon = _poly([
		Vector2(5, -9), Vector2(9, -9), Vector2(9, 9), Vector2(5, 9)
	], s)
	guard.color = color
	attack.add_child(guard)

	var center_prong := Polygon2D.new()
	center_prong.polygon = _poly([
		Vector2(9, -2.5), Vector2(21, -2.5), Vector2(26, 0),
		Vector2(21, 2.5), Vector2(9, 2.5)
	], s)
	center_prong.color = color
	attack.add_child(center_prong)

	for side in [-1.0, 1.0]:
		var prong := Polygon2D.new()
		prong.polygon = _poly([
			Vector2(9, 5.0 * side), Vector2(17, 5.0 * side),
			Vector2(20, 8.0 * side), Vector2(17, 11.0 * side),
			Vector2(9, 11.0 * side)
		], s)
		prong.color = Color(
			minf(color.r + 0.1, 1.0),
			minf(color.g + 0.1, 1.0),
			minf(color.b + 0.1, 1.0)
		)
		attack.add_child(prong)

	# Burning tip and a trail of flame, so it reads as Nick's own trident.
	var tip_glow := Sprite2D.new()
	tip_glow.texture = _make_radial_texture()
	tip_glow.position = Vector2(22, 0) * s
	tip_glow.scale = Vector2(0.7, 0.7) * s
	tip_glow.modulate = Color(1.0, 0.65, 0.25, 0.9)
	tip_glow.material = _additive_material()
	attack.add_child(tip_glow)

	var flame_trail := CPUParticles2D.new()
	flame_trail.amount = 12
	flame_trail.lifetime = 0.35
	flame_trail.preprocess = 0.2
	flame_trail.direction = Vector2.LEFT
	flame_trail.spread = 25.0
	flame_trail.gravity = Vector2(0.0, -20.0)
	flame_trail.initial_velocity_min = 20.0
	flame_trail.initial_velocity_max = 60.0
	flame_trail.scale_amount_min = 0.12
	flame_trail.scale_amount_max = 0.3
	flame_trail.color = Color(1.0, 0.5, 0.12, 0.75)
	flame_trail.texture = _make_radial_texture()
	flame_trail.position = Vector2(-26, 0) * s
	flame_trail.material = _additive_material()
	attack.add_child(flame_trail)


## A jagged flame silhouette with a brighter core.
func _add_fire_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

	var glow := Sprite2D.new()
	glow.texture = _make_radial_texture(
		Color(1.0, 0.7, 0.3, 0.7), Color(1.0, 0.25, 0.05, 0.0)
	)
	glow.scale = Vector2(1.3, 1.3) * s
	glow.material = _additive_material()
	attack.add_child(glow)

	var outer := Polygon2D.new()
	outer.polygon = _poly([
		Vector2(-16, 8), Vector2(-7, 14), Vector2(2, 9), Vector2(10, 13),
		Vector2(16, 4), Vector2(11, -4), Vector2(15, -12), Vector2(3, -8),
		Vector2(-4, -15), Vector2(-9, -6), Vector2(-17, -9), Vector2(-12, 0)
	], s)
	outer.color = color
	attack.add_child(outer)

	var inner := Polygon2D.new()
	inner.polygon = _poly([
		Vector2(-7, 4), Vector2(-1, 8), Vector2(4, 4), Vector2(8, 6),
		Vector2(7, -1), Vector2(9, -6), Vector2(1, -3), Vector2(-4, -7),
		Vector2(-3, 0), Vector2(-8, -1)
	], s)
	inner.color = Color(1.0, 0.9, 0.45, 0.95)
	attack.add_child(inner)


## Upright Christian cross.
func _add_cross_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

	var cross := Polygon2D.new()
	cross.polygon = _poly([
		Vector2(-3, -16), Vector2(3, -16), Vector2(3, -5), Vector2(10, -5),
		Vector2(10, 1), Vector2(3, 1), Vector2(3, 16), Vector2(-3, 16),
		Vector2(-3, 1), Vector2(-10, 1), Vector2(-10, -5), Vector2(-3, -5)
	], s)
	cross.color = color
	attack.add_child(cross)

	var core := Polygon2D.new()
	core.polygon = _poly([
		Vector2(-1.2, -13), Vector2(1.2, -13), Vector2(1.2, -2),
		Vector2(6, -2), Vector2(6, -1), Vector2(1.2, -1), Vector2(1.2, 13),
		Vector2(-1.2, 13), Vector2(-1.2, -1), Vector2(-6, -1),
		Vector2(-6, -2), Vector2(-1.2, -2)
	], s)
	core.color = Color(1.0, 1.0, 0.85, 0.85)
	attack.add_child(core)


## Dagger pointing right (+X).
func _add_dagger_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

	var blade := Polygon2D.new()
	blade.polygon = _poly([
		Vector2(-2, -2.5), Vector2(10, -1.8), Vector2(20, 0),
		Vector2(10, 1.8), Vector2(-2, 2.5)
	], s)
	blade.color = Color(0.86, 0.86, 0.96)
	attack.add_child(blade)

	var edge := Polygon2D.new()
	edge.polygon = _poly([
		Vector2(0, 0), Vector2(10, -0.8), Vector2(19, 0), Vector2(10, 0.8)
	], s)
	edge.color = Color(1.0, 1.0, 1.0, 0.85)
	attack.add_child(edge)

	var guard := Polygon2D.new()
	guard.polygon = _poly([
		Vector2(-5, -7), Vector2(-1, -7), Vector2(-1, 7), Vector2(-5, 7)
	], s)
	guard.color = color
	attack.add_child(guard)

	var hilt := Polygon2D.new()
	hilt.polygon = _poly([
		Vector2(-13, -2), Vector2(-5, -2), Vector2(-5, 2), Vector2(-13, 2)
	], s)
	hilt.color = Color(0.4, 0.15, 0.35)
	attack.add_child(hilt)

	var pommel := Polygon2D.new()
	pommel.polygon = _poly([
		Vector2(-16, -3), Vector2(-13, -3), Vector2(-13, 3), Vector2(-16, 3)
	], s)
	pommel.color = color
	attack.add_child(pommel)


## Small horned fireball for the imp summon: a layered ember orb with a hot
## core, devil horns and a soft additive glow.
func _add_imp_fire_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

	var glow := Sprite2D.new()
	glow.texture = _make_radial_texture(
		Color(1.0, 0.65, 0.25, 0.85), Color(1.0, 0.2, 0.05, 0.0)
	)
	glow.scale = Vector2(1.2, 1.2) * s
	glow.modulate = Color(1.0, 0.7, 0.35, 0.8)
	glow.material = _additive_material()
	attack.add_child(glow)

	var outer := Polygon2D.new()
	outer.polygon = _poly([
		Vector2(-11, 0), Vector2(-7, 8), Vector2(0, 11), Vector2(7, 8),
		Vector2(11, 0), Vector2(7, -8), Vector2(0, -11), Vector2(-7, -8)
	], s)
	outer.color = Color(color.r, color.g * 0.5, color.b * 0.4, 0.95)
	attack.add_child(outer)

	var mid := Polygon2D.new()
	mid.polygon = _poly([
		Vector2(-7, 0), Vector2(-4, 6), Vector2(0, 7), Vector2(4, 6),
		Vector2(7, 0), Vector2(4, -6), Vector2(0, -7), Vector2(-4, -6)
	], s)
	mid.color = color
	attack.add_child(mid)

	var core := Polygon2D.new()
	core.polygon = _poly([
		Vector2(-4, 0), Vector2(-2, 4), Vector2(0, 5), Vector2(2, 4),
		Vector2(4, 0), Vector2(2, -4), Vector2(0, -5), Vector2(-2, -4)
	], s)
	core.color = Color(1.0, 0.92, 0.5, 0.95)
	attack.add_child(core)

	for side in [-1.0, 1.0]:
		var horn := Polygon2D.new()
		horn.polygon = _poly([
			Vector2(-7, 6.0 * side), Vector2(-3, 11.0 * side),
			Vector2(0, 6.0 * side)
		], s)
		horn.color = Color(0.35, 0.05, 0.02)
		attack.add_child(horn)

		var horn_tip := Polygon2D.new()
		horn_tip.polygon = _poly([
			Vector2(-4.5, 8.0 * side), Vector2(-3, 11.0 * side),
			Vector2(-1.5, 8.0 * side)
		], s)
		horn_tip.color = Color(0.95, 0.6, 0.22)
		attack.add_child(horn_tip)

	var embers := CPUParticles2D.new()
	embers.amount = 10
	embers.lifetime = 0.45
	embers.preprocess = 0.2
	embers.spread = 180.0
	embers.gravity = Vector2(0.0, -18.0)
	embers.initial_velocity_min = 8.0
	embers.initial_velocity_max = 30.0
	embers.scale_amount_min = 0.1
	embers.scale_amount_max = 0.28
	embers.color = Color(1.0, 0.55, 0.15, 0.7)
	embers.texture = _make_radial_texture()
	embers.material = _additive_material()
	attack.add_child(embers)


## A glowing pink heart for the succubus summon: layered heart, a bright
## shine and drifting sparkles.
func _add_succubus_heart_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

	var glow := Sprite2D.new()
	glow.texture = _make_radial_texture(
		Color(1.0, 0.5, 0.85, 0.8), Color(0.5, 0.0, 0.3, 0.0)
	)
	glow.scale = Vector2(1.1, 1.1) * s
	glow.material = _additive_material()
	attack.add_child(glow)

	var heart := Polygon2D.new()
	heart.polygon = _poly([
		Vector2(0, 10), Vector2(-9, 2), Vector2(-10, -4), Vector2(-6, -9),
		Vector2(0, -5), Vector2(6, -9), Vector2(10, -4), Vector2(9, 2)
	], s)
	heart.color = Color(color.r * 0.65, color.g * 0.35, color.b * 0.55, 0.95)
	attack.add_child(heart)

	var inner := Polygon2D.new()
	inner.polygon = _poly([
		Vector2(0, 7), Vector2(-6, 1), Vector2(-6.5, -3), Vector2(-4, -6),
		Vector2(0, -3), Vector2(4, -6), Vector2(6.5, -3), Vector2(6, 1)
	], s)
	inner.color = color
	attack.add_child(inner)

	var shine := Polygon2D.new()
	shine.polygon = _poly([
		Vector2(-5, -5), Vector2(-2, -7), Vector2(-1, -4), Vector2(-4, -2)
	], s)
	shine.color = Color(1.0, 0.85, 0.95, 0.9)
	attack.add_child(shine)

	var sparkles := CPUParticles2D.new()
	sparkles.amount = 8
	sparkles.lifetime = 0.6
	sparkles.preprocess = 0.3
	sparkles.spread = 180.0
	sparkles.gravity = Vector2(0.0, -10.0)
	sparkles.initial_velocity_min = 5.0
	sparkles.initial_velocity_max = 22.0
	sparkles.scale_amount_min = 0.08
	sparkles.scale_amount_max = 0.2
	sparkles.color = Color(1.0, 0.6, 0.9, 0.8)
	sparkles.texture = _make_radial_texture()
	sparkles.material = _additive_material()
	attack.add_child(sparkles)


## A thrown axe: wooden handle, twin glowing blades and a bright tip.
func _add_axe_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

	var handle := Polygon2D.new()
	handle.polygon = _poly([
		Vector2(-20, -1.6), Vector2(16, -1.6), Vector2(16, 1.6),
		Vector2(-20, 1.6)
	], s)
	handle.color = Color(0.45, 0.28, 0.12)
	attack.add_child(handle)

	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	for side in [-1.0, 1.0]:
		var blade := Polygon2D.new()
		blade.polygon = _poly([
			Vector2(10, 2.0 * side), Vector2(15, 9.0 * side),
			Vector2(22, 12.0 * side), Vector2(20, 4.0 * side),
			Vector2(14, 1.0 * side)
		], s)
		blade.color = color
		blade.material = material
		attack.add_child(blade)

	var tip := Polygon2D.new()
	tip.polygon = _poly([
		Vector2(14, -2.0), Vector2(25, 0.0), Vector2(14, 2.0)
	], s)
	tip.color = color.lightened(0.25)
	tip.material = material
	attack.add_child(tip)


## A spear: wooden shaft, steel guard and a bright leaf head.
func _add_spear_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

	var shaft := Polygon2D.new()
	shaft.polygon = _poly([
		Vector2(-28, -1.4), Vector2(10, -1.4), Vector2(10, 1.4),
		Vector2(-28, 1.4)
	], s)
	shaft.color = Color(0.5, 0.35, 0.2)
	attack.add_child(shaft)

	var head := Polygon2D.new()
	head.polygon = _poly([
		Vector2(8, -5), Vector2(26, 0), Vector2(8, 5)
	], s)
	head.color = color
	attack.add_child(head)

	var guard := Polygon2D.new()
	guard.polygon = _poly([
		Vector2(6, -7), Vector2(9, -7), Vector2(9, 7), Vector2(6, 7)
	], s)
	guard.color = Color(0.65, 0.55, 0.35)
	attack.add_child(guard)


# ---------------------------------------------------------------------------
# NICK'S HOMING FIRE, EXPLOSIONS AND BEAM VOLLEYS
# ---------------------------------------------------------------------------
const EXPLOSION_RADIUS := 58.0

var _soft_texture: GradientTexture2D


func _random_edge_position() -> Vector2:
	var bounds := get_battle_bounds()
	var margin := 24.0
	match randi_range(0, 3):
		0:
			return Vector2(
				randf_range(margin, bounds.size.x - margin), margin
			)
		1:
			return Vector2(
				bounds.size.x - margin,
				randf_range(margin, bounds.size.y - margin)
			)
		2:
			return Vector2(
				randf_range(margin, bounds.size.x - margin),
				bounds.size.y - margin
			)
		_:
			return Vector2(
				margin, randf_range(margin, bounds.size.y - margin)
			)


## A homing flame: chases the hero for 1.5 s, then explodes.
func _spawn_homing_fire() -> void:
	var origin := _random_edge_position()
	var target: Vector2 = $BattleBox/Player.position
	var direction := (target - origin).normalized()
	var fire = spawn_attack(
		origin, direction, 60.0, Color(1.0, 0.4, 0.05), 20.0, "fire"
	)
	if fire == null:
		return
	fire.set_meta("homing_delay", 0.2)
	fire.set_meta("homing_time", 1.5)
	fire.set_meta("homing_speed", 130.0 if fast_homing else 95.0)
	fire.set_meta("explode_on_end", true)
	fire.set_meta("explosion_damage", 10)


## Replaces the despawn with a fiery explosion that hurts nearby heroes.
func _explode_homing_attack(attack: Area2D) -> void:
	var explosion_position: Vector2 = attack.position
	_spawn_explosion_visual(explosion_position)
	var player_node := $BattleBox/Player as Node2D
	if (
		is_instance_valid(player_node)
		and player_node.position.distance_to(explosion_position)
		<= EXPLOSION_RADIUS
	):
		last_hit_flat_damage = int(attack.get_meta("explosion_damage", 10))
		last_hit_damage_multiplier = 1.0
		player_hit.emit()
	attack.queue_free()


func _spawn_explosion_visual(at: Vector2) -> void:
	var ring := Line2D.new()
	ring.width = 4.0
	ring.default_color = Color(1.0, 0.55, 0.15, 0.9)
	ring.closed = true
	var points := PackedVector2Array()
	for index in 20:
		var angle := TAU * float(index) / 20.0
		points.append(Vector2(cos(angle), sin(angle)) * 12.0)
	ring.points = points
	ring.position = at
	ring.z_index = 20
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = material
	$BattleBox/AttackContainer.add_child(ring)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector2(4.5, 4.5), 0.35)
	tween.tween_property(ring, "modulate:a", 0.0, 0.35)
	tween.finished.connect(ring.queue_free)

	_spawn_burst(at, 24, Color(1.0, 0.5, 0.1, 0.9), 0.55, 180.0)


## Small one-shot particle burst used for impacts and explosions.
func _spawn_burst(
	at: Vector2,
	amount: int,
	color: Color,
	lifetime: float,
	max_speed: float
) -> void:
	var burst := CPUParticles2D.new()
	burst.amount = amount
	burst.lifetime = lifetime
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.spread = 180.0
	burst.gravity = Vector2(0.0, 120.0)
	burst.initial_velocity_min = max_speed * 0.2
	burst.initial_velocity_max = max_speed
	burst.scale_amount_min = 0.2
	burst.scale_amount_max = 0.6
	burst.color = color
	burst.texture = _make_soft_texture()
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	burst.material = material
	$BattleBox/AttackContainer.add_child(burst)
	burst.position = at
	burst.emitting = true
	var tween := burst.create_tween()
	tween.tween_interval(lifetime + 0.3)
	tween.tween_callback(burst.queue_free)


func _spawn_spark_burst(at: Vector2, color: Color) -> void:
	_spawn_burst(
		at, 6, Color(color.r, color.g, color.b, 0.8), 0.3, 70.0
	)


## Soft radial dot used by the particle bursts (cached).
func _make_soft_texture() -> GradientTexture2D:
	if _soft_texture != null:
		return _soft_texture
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.95, 0.7, 1.0))
	gradient.add_point(0.4, Color(1.0, 0.5, 0.15, 0.7))
	gradient.set_color(1, Color(0.3, 0.0, 0.0, 0.0))

	_soft_texture = GradientTexture2D.new()
	_soft_texture.gradient = gradient
	_soft_texture.width = 32
	_soft_texture.height = 32
	_soft_texture.fill = GradientTexture2D.FILL_RADIAL
	_soft_texture.fill_from = Vector2(0.5, 0.5)
	_soft_texture.fill_to = Vector2(1.0, 0.5)
	return _soft_texture


## A long, glowing fire beam that points along its travel direction.
func _add_fire_beam_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var half_length := attack_size * 2.5
	var half_thickness := attack_size * 0.32

	var outer := Polygon2D.new()
	outer.polygon = PackedVector2Array([
		Vector2(-half_length, -half_thickness),
		Vector2(half_length - 6.0, -half_thickness * 0.5),
		Vector2(half_length + 10.0, 0.0),
		Vector2(half_length - 6.0, half_thickness * 0.5),
		Vector2(-half_length, half_thickness),
	])
	outer.color = color
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	outer.material = material
	attack.add_child(outer)

	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([
		Vector2(-half_length, -half_thickness * 0.4),
		Vector2(half_length - 8.0, -half_thickness * 0.2),
		Vector2(half_length + 6.0, 0.0),
		Vector2(half_length - 8.0, half_thickness * 0.2),
		Vector2(-half_length, half_thickness * 0.4),
	])
	core.color = Color(1.0, 0.95, 0.7, 0.95)
	core.material = material
	attack.add_child(core)


## One trident appears at an edge and fires a fire beam at the hero (20 dmg).
func _spawn_trident_beam() -> void:
	var origin := _random_edge_position()
	var target: Vector2 = $BattleBox/Player.position
	var direction := (target - origin).normalized()
	var trident = spawn_attack(
		origin, direction, 0.0, Color(1.0, 0.6, 0.2), 22.0, "trident", 1.6
	)
	if trident != null:
		# Charge for a full second before the beam fires.
		var charge := trident.create_tween()
		charge.tween_property(trident, "modulate", Color(2.0, 1.5, 0.7), 1.0)
		charge.parallel().tween_property(trident, "scale", Vector2(1.35, 1.35), 1.0)
	await get_tree().create_timer(1.0).timeout
	if not dodge_active:
		return
	target = $BattleBox/Player.position
	direction = (target - origin).normalized()
	var beam = spawn_attack(
		origin, direction, 430.0, Color(1.0, 0.55, 0.15), 18.0, "fire_beam"
	)
	if beam != null:
		beam.set_meta("flat_damage", 15)


## Continually fires one trident beam volley after another for the whole
## duration of the dodge.
func _schedule_random_beams(total_duration: float) -> void:
	var time_left := total_duration
	while time_left > 0.0 and dodge_active:
		var wait_time := randf_range(1.2, 2.0)
		await get_tree().create_timer(wait_time).timeout
		time_left -= wait_time
		if not dodge_active:
			return
		_spawn_trident_beam()


## Extra flavour added to every one of Nick's attack patterns.
func _bee_signature_attacks() -> void:
	_spawn_homing_fire()
	await get_tree().create_timer(0.15).timeout


## Antichristos' signature move: an unholy cross appears, charges for one
## second, then fires a spread of unholy lasers at the hero.
func _spawn_unholy_cross_charge() -> void:
	var origin := Vector2(randf_range(220.0, 630.0), 20.0)
	var cross = spawn_attack(
		origin, Vector2.ZERO, 0.0, Color(0.78, 0.35, 1.0), 24.0, "cross", 2.0
	)
	if cross != null:
		var charge := cross.create_tween()
		charge.tween_property(cross, "scale", Vector2(1.6, 1.6), 1.0)
		charge.parallel().tween_property(
			cross, "modulate", Color(1.8, 1.1, 2.2), 1.0
		)
		# Flip the cross upside down before it fires.
		charge.parallel().tween_property(cross, "rotation", PI, 1.0)

	await get_tree().create_timer(1.0).timeout
	if not dodge_active:
		return

	var target: Vector2 = $BattleBox/Player.position
	for index in 3:
		var offset := Vector2(0.0, (float(index) - 1.0) * 80.0)
		var direction := (target + offset - origin).normalized()
		var laser = spawn_attack(
			origin,
			direction,
			420.0,
			Color(0.8, 0.3, 1.0),
			16.0,
			"unholy_laser"
		)
		if laser != null:
			laser.set_meta("flat_damage", 10)
		await get_tree().create_timer(0.06).timeout


## A long purple laser beam.
func _add_unholy_laser_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var half_length := attack_size * 2.5
	var half_thickness := attack_size * 0.32
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var outer := Polygon2D.new()
	outer.polygon = PackedVector2Array([
		Vector2(-half_length, -half_thickness),
		Vector2(half_length - 6.0, -half_thickness * 0.5),
		Vector2(half_length + 10.0, 0.0),
		Vector2(half_length - 6.0, half_thickness * 0.5),
		Vector2(-half_length, half_thickness),
	])
	outer.color = color
	outer.material = material
	attack.add_child(outer)

	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([
		Vector2(-half_length, -half_thickness * 0.4),
		Vector2(half_length - 8.0, -half_thickness * 0.2),
		Vector2(half_length + 6.0, 0.0),
		Vector2(half_length - 8.0, half_thickness * 0.2),
		Vector2(-half_length, half_thickness * 0.4),
	])
	core.color = Color(1.0, 0.85, 1.0, 0.95)
	core.material = material
	attack.add_child(core)


func _physics_process(delta):
	var despawn_bounds := get_battle_bounds()

	for index in range(attacks.size() - 1, -1, -1):
		var attack = attacks[index]
		if not is_instance_valid(attack):
			attacks.remove_at(index)
			continue

		var remaining: float = attack.get_meta("lifetime", -1.0)
		if remaining >= 0.0:
			remaining -= delta
			if remaining <= 0.0:
				attack.queue_free()
				attacks.remove_at(index)
				continue
			attack.set_meta("lifetime", remaining)

		# Spawned projectiles hang in the air briefly before launching.
		var launch_delay: float = attack.get_meta("launch_delay", 0.0)
		if launch_delay > 0.0:
			attack.set_meta("launch_delay", launch_delay - delta)
			continue

		# Edge flames wait a moment, then hunt the player for a while.
		if attack.has_meta("homing_delay"):
			var homing_delay: float = attack.get_meta("homing_delay")
			if homing_delay > 0.0:
				attack.set_meta("homing_delay", homing_delay - delta)
			else:
				var homing_time: float = attack.get_meta("homing_time", 0.0)
				if homing_time <= 0.0:
					if bool(attack.get_meta("explode_on_end", false)):
						_explode_homing_attack(attack)
					else:
						attack.queue_free()
					attacks.remove_at(index)
					continue
				var target: Node2D = $BattleBox/Player as Node2D
				if is_instance_valid(target):
					var homing_direction: Vector2 = (
						target.position - attack.position
					).normalized()
					var homing_speed := float(
						attack.get_meta("homing_speed", 150.0)
					)
					attack.position += homing_direction * homing_speed * delta
					if not attack.has_meta("no_rotation"):
						attack.rotation = homing_direction.angle()
				attack.set_meta("homing_time", homing_time - delta)
			continue

		var direction = attack.get_meta("direction")
		var speed = attack.get_meta("speed", 200.0)

		# Wavy projectiles drift sideways as they fly (imp fireballs).
		if attack.has_meta("wave_amplitude"):
			var age: float = attack.get_meta("wave_age", 0.0) + delta
			attack.set_meta("wave_age", age)
			var amplitude: float = attack.get_meta("wave_amplitude")
			var frequency: float = attack.get_meta("wave_frequency", 5.0)
			var perpendicular := Vector2(-direction.y, direction.x)
			attack.position += (
				perpendicular * cos(age * frequency) * amplitude * delta
			)

		attack.position += direction * speed * delta

		# Projectiles live only inside the battle box.
		if not despawn_bounds.has_point(attack.position):
			attack.queue_free()
			attacks.remove_at(index)


func pattern_horizontal():
	spawn_attack(Vector2(820, 70), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")
	spawn_attack(Vector2(820, 140), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")
	spawn_attack(Vector2(820, 210), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")


func pattern_alternating():
	spawn_attack(Vector2(820, 70), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")
	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(820, 210), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")
	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(820, 70), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")
	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(820, 210), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")


func pattern_center_burst():
	spawn_attack(Vector2(820, 140), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")

	await get_tree().create_timer(0.5).timeout

	spawn_attack(Vector2(820, 100), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")
	spawn_attack(Vector2(820, 180), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")

	await get_tree().create_timer(0.5).timeout

	spawn_attack(Vector2(820, 60), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")
	spawn_attack(Vector2(820, 140), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")
	spawn_attack(Vector2(820, 220), Vector2.LEFT, 200.0, Color(0.75, 0.85, 1.0), 18.0, "spear")



func start_boss_dodge(rage := 0, enraged := false):
	clear_attacks()
	dodge_active = true
	hit_cooldown = false
	beelzebub_rage = maxi(rage, 0)
	dodge_timer = dodge_duration
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)

	print("BOSS DODGE STARTED! RAGE=", beelzebub_rage)

	# Start the countdown separately so it runs
	# while the boss attack patterns are playing.
	update_boss_timer()

	while dodge_timer > 0:
		var pattern := randi_range(1, 4)
		var pattern_count := 0

		match pattern:
			1:
				await pattern_boss_cross()
				pattern_count = 4
			2:
				await pattern_boss_rain()
				pattern_count = 4
			3:
				await pattern_boss_squeeze()
				pattern_count = 6
			4:
				await pattern_boss_aimed()
				pattern_count = 2

		_spawn_boss_rage_axes(pattern_count)

		# Enraged Minotaur: random ground stomps.
		if enraged and dodge_timer > 0 and randf() < 0.55:
			await pattern_minotaur_stomp()

		if dodge_timer > 0:
			await get_tree().create_timer(0.3).timeout

	finish_dodge()


## Phase 2 Minotaur stomp: the arena shakes, the hero is pinned to the very
## bottom of the dodge area, and axes are thrown at wherever he stands.
func pattern_minotaur_stomp() -> void:
	var bounds := get_battle_bounds()
	var player := $BattleBox/Player as Node2D
	var arena := $BattleBox as Control

	# Ground-shake.
	var original := arena.position
	var shake := create_tween()
	for step in 5:
		shake.tween_property(
			arena,
			"position",
			original + Vector2(
				randf_range(-8.0, 8.0), randf_range(-4.0, 4.0)
			),
			0.04
		)
	shake.tween_property(arena, "position", original, 0.05)

	# Stomp shockwave at the bottom.
	var stomp_position := Vector2(425.0, bounds.size.y - 12.0)
	var ring := Line2D.new()
	ring.width = 5.0
	ring.default_color = Color(1.0, 0.6, 0.2, 0.9)
	ring.closed = true
	var ring_points := PackedVector2Array()
	for index in 24:
		var angle := TAU * float(index) / 24.0
		ring_points.append(Vector2(cos(angle), sin(angle) * 0.35) * 14.0)
	ring.points = ring_points
	ring.position = stomp_position
	var ring_material := CanvasItemMaterial.new()
	ring_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = ring_material
	$BattleBox/AttackContainer.add_child(ring)
	var ring_tween := ring.create_tween().set_parallel(true)
	ring_tween.tween_property(ring, "scale", Vector2(9.0, 9.0), 0.4)
	ring_tween.tween_property(ring, "modulate:a", 0.0, 0.4)
	ring_tween.finished.connect(ring.queue_free)

	await get_tree().create_timer(0.2).timeout

	# Pin the hero to the very bottom of the arena.
	if is_instance_valid(player):
		player.position = Vector2(
			clampf(player.position.x, 30.0, bounds.size.x - 30.0),
			bounds.size.y - 24.0
		)

	# Axes thrown at the pinned hero's location.
	for index in 4:
		if dodge_timer <= 0:
			return
		var target: Vector2 = (
			player.position if is_instance_valid(player) else Vector2(425, 200)
		)
		var origin := Vector2(
			randf_range(80.0, bounds.size.x - 80.0), 20.0
		)
		spawn_attack(
			origin,
			(target - origin).normalized(),
			240.0,
			Color(0.85, 0.72, 0.55),
			20.0,
			"axe"
		)
		await get_tree().create_timer(0.28).timeout


## Rage adds extra thrown axes, keeping each volley at 10 projectiles max.
func _spawn_boss_rage_axes(base_count: int) -> void:
	var extra := mini(beelzebub_rage, maxi(10 - base_count, 0))
	if extra <= 0:
		return
	var target: Vector2 = $BattleBox/Player.position
	var origin := Vector2(880, 140)
	for index in extra:
		var spread := (float(index) - float(extra - 1) * 0.5) * 26.0
		var direction := (target - origin + Vector2(0.0, spread)).normalized()
		spawn_attack(
			origin + Vector2(0.0, spread),
			direction,
			170.0,
			Color(0.85, 0.72, 0.55),
			20.0,
			"axe"
		)


func update_boss_timer():
	while dodge_timer > 0:
		$TimeLabel.text = "%.1f" % dodge_timer

		await get_tree().create_timer(0.1).timeout

		dodge_timer = maxf(0.0, dodge_timer - 0.1)

	$TimeLabel.text = "0.0"



func pattern_boss_attack():
	spawn_attack(Vector2(820, 140), Vector2.LEFT)

	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(30, 140), Vector2.RIGHT)

	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(425, 30), Vector2.DOWN)

	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(425, 250), Vector2.UP)


func pattern_boss_cross():
	spawn_attack(Vector2(820, 140), Vector2.LEFT, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.35).timeout
	spawn_attack(Vector2(30, 140), Vector2.RIGHT, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.35).timeout
	spawn_attack(Vector2(425, 30), Vector2.DOWN, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.35).timeout
	spawn_attack(Vector2(425, 250), Vector2.UP, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")


func pattern_boss_rain():
	spawn_attack(Vector2(150, 30), Vector2.DOWN, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.25).timeout
	spawn_attack(Vector2(350, 30), Vector2.DOWN, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.25).timeout
	spawn_attack(Vector2(550, 30), Vector2.DOWN, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.25).timeout
	spawn_attack(Vector2(750, 30), Vector2.DOWN, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")


func pattern_boss_squeeze():
	spawn_attack(Vector2(30, 70), Vector2.RIGHT, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")
	spawn_attack(Vector2(820, 210), Vector2.LEFT, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.6).timeout

	spawn_attack(Vector2(30, 210), Vector2.RIGHT, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")
	spawn_attack(Vector2(820, 70), Vector2.LEFT, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.6).timeout

	spawn_attack(Vector2(30, 140), Vector2.RIGHT, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")
	spawn_attack(Vector2(820, 140), Vector2.LEFT, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")


func pattern_boss_aimed():
	var heart_position: Vector2 = $BattleBox/Player.position
	var spawn_position := Vector2(820, 140)

	var direction := (heart_position - spawn_position).normalized()

	spawn_attack(spawn_position, direction, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")

	await get_tree().create_timer(0.7).timeout

	heart_position = $BattleBox/Player.position
	spawn_position = Vector2(820, 140)
	direction = (heart_position - spawn_position).normalized()

	spawn_attack(spawn_position, direction, 200.0, Color(0.85, 0.72, 0.55), 20.0, "axe")


# =========================
# ORC DODGE BATTLE
# =========================

func start_orc_dodge():
	clear_attacks()
	dodge_active = true
	hit_cooldown = false
	dodge_timer = dodge_duration
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)

	print("ORC DODGE STARTED!")

	# Runs the countdown at the same time as the patterns
	update_boss_timer()

	while dodge_timer > 0:
		if tutorial_mode:
			# Tutorial: only the two most readable patterns, with long
			# pauses between them.
			await pattern_orc_slam()
			if dodge_timer > 0:
				await get_tree().create_timer(1.6).timeout
			if dodge_timer > 0:
				await pattern_orc_wall_gap()
			if dodge_timer > 0:
				await get_tree().create_timer(1.6).timeout
			continue

		var pattern = randi_range(1, 4)

		match pattern:
			1:
				await pattern_orc_slam()
			2:
				await pattern_orc_wall_gap()
			3:
				await pattern_orc_shockwave()
			4:
				await pattern_orc_rage()

		if dodge_timer > 0:
			await get_tree().create_timer(1.0).timeout

	finish_dodge()


# SLAM: heavy, fast drops that land on wherever the heart is standing.
# The last slam adds flankers so you can't just step sideways.
# SLAM: slower drops on the heart's position, no flankers.
func pattern_orc_slam():
	var drops := 1 if tutorial_mode else 3
	for i in drops:
		var x: float = $BattleBox/Player.position.x
		spawn_attack(
			Vector2(x, 30),
			Vector2.DOWN,
			170.0 if tutorial_mode else 250.0,
			Color(0.35, 1.0, 0.45),
			20.0,
			"axe"
		)
		await get_tree().create_timer(1.3 if tutorial_mode else 0.9).timeout


# WALL: slow wall with a wider gap (3 rows instead of 2).
func pattern_orc_wall_gap():
	var gap := randi_range(0, 5)
	var gap_width := 3 if tutorial_mode else 2
	var row_step := 2 if tutorial_mode else 1

	for i in range(0, 8, row_step):
		if i >= gap and i <= gap + gap_width:
			continue

		spawn_attack(
			Vector2(820, 30 + i * 30),
			Vector2.LEFT,
			100.0 if tutorial_mode else 120.0,
			Color(0.35, 1.0, 0.45),
			20.0,
			"axe"
		)

	await get_tree().create_timer(1.5).timeout


# SHOCKWAVE: two sparse fans, slower.
func pattern_orc_shockwave():
	for angle in [-30, 0, 30]:
		var dir = Vector2.LEFT.rotated(deg_to_rad(angle))
		spawn_attack(Vector2(820, 140), dir, 140.0, Color(0.35, 1.0, 0.45), 20.0, "axe")

	await get_tree().create_timer(1.0).timeout

	for angle in [-15, 15]:
		var dir = Vector2.LEFT.rotated(deg_to_rad(angle))
		spawn_attack(Vector2(820, 140), dir, 140.0, Color(0.35, 1.0, 0.45), 20.0, "axe")

	await get_tree().create_timer(0.8).timeout


# RAGE: one side at a time, slower, fewer.
func pattern_orc_rage():
	for i in 4:
		var y := randf_range(50.0, 230.0)

		if i % 2 == 0:
			spawn_attack(Vector2(30, y), Vector2.RIGHT, 220.0, Color(0.35, 1.0, 0.45), 20.0, "axe")
		else:
			spawn_attack(Vector2(820, y), Vector2.LEFT, 220.0, Color(0.35, 1.0, 0.45), 20.0, "axe")

		await get_tree().create_timer(0.6).timeout


# =========================
# ANTICHRISTOS DODGE BATTLE
# =========================
# A slower, ritual-like bullet puzzle. Each pattern asks the player to read
# a safe lane, gap, or wedge instead of simply reacting. Rage speeds it up.

## NERFED: three unique patterns only.
## Turn 1: SIGIL (medium) - Turn 2: JUDGMENT (hard)
## Turn 3: SIGIL (medium) - Turn 4: SERMON (hardest) - repeat.
## The two hard patterns therefore only appear every 2nd enemy turn.
func start_antichristos_dodge(rage: int = 0):
	clear_attacks()
	dodge_active = true
	hit_cooldown = false
	antichristos_rage = maxi(rage, 0)
	dodge_timer = dodge_duration + 2.5
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)

	print("ANTICHRISTOS DODGE STARTED! RAGE=", antichristos_rage)

	update_boss_timer()

	var turn := 0
	while dodge_timer > 0:
		match turn % 4:
			0:
				await pattern_anti_sigil()
			1:
				await pattern_anti_judgment()
			2:
				await pattern_anti_sigil()
			3:
				await pattern_anti_sermon()

		turn += 1
		if dodge_timer > 0:
			await get_tree().create_timer(0.6).timeout

	finish_dodge()


func _anti_speed(base_speed: float) -> float:
	# Rage used to accelerate him twice as fast; keep it gentle now.
	return base_speed * (1.0 + 0.03 * float(antichristos_rage))


func _anti_color() -> Color:
	return Color(0.82, 0.45, 1.0)


# SIGIL (MEDIUM): a cross of beams with one safe row and one safe column.
# Stand where the two safe lanes meet.
func pattern_anti_sigil():
	var safe_row := randi_range(0, 2)
	var safe_col := randi_range(0, 2)
	var color := _anti_color()

	for i in 3:
		var y := 70.0 + float(i) * 70.0
		if i != safe_row:
			spawn_attack(Vector2(820, y), Vector2.LEFT, _anti_speed(150.0), color, 16.0, "dagger")
			spawn_attack(Vector2(30, y), Vector2.RIGHT, _anti_speed(150.0), color, 16.0, "dagger")

	for i in 3:
		var x := 170.0 + float(i) * 255.0
		if i != safe_col:
			spawn_attack(Vector2(x, 30), Vector2.DOWN, _anti_speed(150.0), color, 16.0, "dagger")
			spawn_attack(Vector2(x, 250), Vector2.UP, _anti_speed(150.0), color, 16.0, "dagger")

	await get_tree().create_timer(1.15).timeout
	await _spawn_unholy_cross_charge()


# CONFESSION: a falling wall with a two-column gap, then a second wall
# whose gap has moved.
func pattern_anti_confession():
	var color := _anti_color()

	for wave in 2:
		var gap := randi_range(1, 6)
		for i in 8:
			if i == gap or i == gap + 1:
				continue
			spawn_attack(
				Vector2(60.0 + float(i) * 100.0, 30),
				Vector2.DOWN,
				_anti_speed(175.0),
				color,
				18.0,
				"dagger"
			)
		await get_tree().create_timer(0.8).timeout
	await _spawn_unholy_cross_charge()


# JUDGMENT (HARD): four aimed spears from the corners, one after another.
# Slower spears and a longer read window than before.
func pattern_anti_judgment():
	var color := Color(1.0, 0.78, 0.35)
	var origins: Array[Vector2] = [
		Vector2(30, 30),
		Vector2(820, 30),
		Vector2(30, 250),
		Vector2(820, 250),
	]

	for origin in origins:
		var target: Vector2 = $BattleBox/Player.position
		var direction := (target - origin).normalized()
		spawn_attack(origin, direction, _anti_speed(130.0), color, 20.0, "cross")
		await get_tree().create_timer(0.9).timeout
	await _spawn_unholy_cross_charge()


# GENUFLECTION: top and bottom walls share one gap. Kneel in it, then move
# when the gap shifts.
func pattern_anti_genuflection():
	var color := _anti_color()

	for wave in 2:
		var gap := randi_range(1, 6)
		for i in 8:
			if i == gap or i == gap + 1:
				continue
			var x := 60.0 + float(i) * 100.0
			spawn_attack(
				Vector2(x, 30),
				Vector2.DOWN,
				_anti_speed(190.0),
				color,
				16.0,
				"dagger"
			)
			spawn_attack(
				Vector2(x, 250),
				Vector2.UP,
				_anti_speed(190.0),
				color,
				16.0,
				"dagger"
			)
		await get_tree().create_timer(0.75).timeout
	await _spawn_unholy_cross_charge()


# SERMON (HARDEST): horizontal lanes sweep in, leaving one band safe each
# wave. Nerfed from three waves to two, slower, with a longer read window.
func pattern_anti_sermon():
	var color := _anti_color()

	for wave in 2:
		var safe_band := randi_range(0, 3)
		for band in 4:
			if band == safe_band:
				continue
			var y := 45.0 + float(band) * 65.0
			spawn_attack(
				Vector2(820, y),
				Vector2.LEFT,
				_anti_speed(160.0),
				color,
				15.0,
				"dagger"
			)
		await get_tree().create_timer(0.95).timeout
	await _spawn_unholy_cross_charge()


# =========================
# HELLBOSS DODGE BATTLE
# =========================
# Nick Bielzabub, Lord of the Catwalk, turns Hell into a burning runway.
# He reuses his Sanctum kit while his summons add easy, unique attacks.
# Porcillion's heat (passed in as `heat`) speeds everything up.

func start_hellboss_dodge(heat: int = 0):
	clear_attacks()
	dodge_active = true
	hit_cooldown = false
	antichristos_rage = maxi(heat, 0)
	beelzebub_rage = antichristos_rage
	fast_homing = false
	dodge_timer = dodge_duration + 3.0
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)

	print("HELLBOSS DODGE STARTED! HEAT=", antichristos_rage)

	update_boss_timer()
	_schedule_random_beams(dodge_timer)

	var turn := 0
	while dodge_timer > 0:
		# Nick reuses his Sanctum kit: tridents, fire and the inferno.
		match turn % 3:
			0:
				await pattern_bee_trident_volley()
			1:
				await pattern_bee_fire_storm()
			2:
				await pattern_bee_inferno()

		# His wives add their own simple attacks in between.
		await pattern_hellboss_summons()

		turn += 1
		if dodge_timer > 0:
			await get_tree().create_timer(0.5).timeout

	finish_dodge()


## The two wives' attacks: a snaking imp fireball plus several succubus heart
## patterns. Porcillion's hearts deal exactly 1 HP and slow the hero on hit.
func pattern_hellboss_summons() -> void:
	var imp_y := randf_range(70.0, 210.0)
	var imp_from_left := randi() % 2 == 0
	var imp = spawn_attack(
		Vector2(20.0 if imp_from_left else 870.0, imp_y),
		Vector2.RIGHT if imp_from_left else Vector2.LEFT,
		110.0,
		Color(1.0, 0.45, 0.15),
		16.0,
		"imp_fire",
		-1.0,
		SUMMON_DAMAGE_MULTIPLIER
	)
	if imp != null:
		# It snakes up and down: standing still is not safe, but the
		# wobble is slow enough to read.
		imp.set_meta("wave_amplitude", 65.0)
		imp.set_meta("wave_frequency", 4.0)
	await get_tree().create_timer(0.6).timeout
	if dodge_timer <= 0:
		return

	# Succubus pattern 1: a slow, affectionate homing drift.
	var heart = _spawn_succubus_heart(
		Vector2(randf_range(120.0, 720.0), 20.0),
		Vector2.DOWN,
		100.0
	)
	if heart != null:
		heart.set_meta("homing_delay", 0.55)
		heart.set_meta("homing_time", 1.1)
		heart.set_meta("homing_speed", 42.0)
		heart.set_meta("no_rotation", true)
	await get_tree().create_timer(0.6).timeout
	if dodge_timer <= 0:
		return

	# Succubus pattern 2: a readable three-heart fan aimed at the hero.
	var target: Vector2 = $BattleBox/Player.position
	var origin := Vector2(clampf(target.x, 120.0, 720.0), 10.0)
	var aim := (target - origin).normalized()
	for angle in [-22.0, 0.0, 22.0]:
		_spawn_succubus_heart(
			origin, aim.rotated(deg_to_rad(angle)), 85.0
		)
	await get_tree().create_timer(0.6).timeout
	if dodge_timer <= 0:
		return

	# Succubus pattern 3: a slow pair squeezing in from the sides.
	_spawn_succubus_heart(
		Vector2(870, randf_range(80.0, 200.0)), Vector2.LEFT, 75.0
	)
	_spawn_succubus_heart(
		Vector2(20, randf_range(80.0, 200.0)), Vector2.RIGHT, 75.0
	)
	await get_tree().create_timer(0.5).timeout


## Porcillion's hearts: 1 HP damage and a movement slow when they connect.
func _spawn_succubus_heart(
	start_position: Vector2,
	direction: Vector2,
	speed: float
):
	var heart = spawn_attack(
		start_position,
		direction,
		speed,
		Color(1.0, 0.45, 0.75),
		18.0,
		"succubus_heart"
	)
	if heart != null:
		heart.set_meta("flat_damage", 1)
		heart.set_meta("slow_duration", 1.5)
		heart.set_meta("slow_factor", 0.5)
	return heart


func _hell_speed(base_speed: float) -> float:
	return base_speed * (1.0 + 0.04 * float(antichristos_rage))


# CATWALK: spotlit runways sweep across the arena. Step off the runway.
func pattern_hell_catwalk():
	var color := Color(1.0, 0.35, 0.55)

	var safe_lane := randi_range(0, 2)
	for lane in 3:
		if lane != safe_lane:
			var y := 60.0 + float(lane) * 90.0
			spawn_attack(
				Vector2(820, y),
				Vector2.LEFT,
				_hell_speed(165.0),
				color,
				18.0
			)
		await get_tree().create_timer(0.45).timeout
	await get_tree().create_timer(0.7).timeout


# HORNINESS: Porcillion blows kisses that home in on the player. Her heat
# adds one extra heart per level.
func pattern_hell_horniness():
	var color := Color(1.0, 0.5, 0.8)
	var hearts := 2 + mini(antichristos_rage, 4)

	for index in hearts:
		var origin: Vector2
		if index % 2 == 0:
			origin = Vector2(randf_range(120.0, 700.0), 20.0)
		else:
			origin = Vector2(820.0, randf_range(80.0, 220.0))
		var target: Vector2 = $BattleBox/Player.position
		var direction := (target - origin).normalized()
		spawn_attack(origin, direction, _hell_speed(135.0), color, 20.0)
		await get_tree().create_timer(0.55).timeout
	await get_tree().create_timer(0.6).timeout


# HELLFIRE RAIN: burning embers fall from above, leaving a moving gap.
func pattern_hell_rain():
	var color := Color(1.0, 0.55, 0.25)
	var gap := randi_range(0, 7)

	for wave in 2:
		for i in 8:
			if i == gap or i == gap + 1:
				continue
			spawn_attack(
				Vector2(60.0 + float(i) * 100.0, 30.0),
				Vector2.DOWN,
				_hell_speed(160.0),
				color,
				16.0
			)
		gap = clampi(gap + randi_range(-1, 1), 0, 7)
		await get_tree().create_timer(0.85).timeout
	await get_tree().create_timer(0.5).timeout


# =========================
# NICK BEELZEBUB DODGE BATTLE
# =========================
# Three patterns: two medium ones and one hardest one. The hardest pattern
# is gated by a two-turn cooldown in enemy_battle.gd. His rage (built up by
# taking damage) speeds every projectile up.

## pattern: 0 = trident volley (medium), 1 = fire storm (medium),
## 2 = inferno (hardest).
func start_beelzebub_dodge(pattern: int = 0, rage: int = 0):
	clear_attacks()
	dodge_active = true
	hit_cooldown = false
	beelzebub_rage = maxi(rage, 0)
	fast_homing = true
	dodge_timer = dodge_duration + 2.0
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)

	print("BEELZEBUB DODGE STARTED! PATTERN=", pattern, " RAGE=", beelzebub_rage)

	update_boss_timer()
	_schedule_random_beams(dodge_timer)

	match pattern:
		0:
			await pattern_bee_trident_volley()
		1:
			await pattern_bee_fire_storm()
		_:
			await pattern_bee_inferno()

	# Keep light pressure while the countdown runs out.
	while dodge_timer > 0:
		await pattern_bee_filler()

	finish_dodge()


func _bee_speed(base_speed: float) -> float:
	return base_speed * (1.0 + 0.06 * float(beelzebub_rage))


func _bee_fire_color() -> Color:
	return Color(1.0, 0.5, 0.12)


## Spawns a flame at a random edge of the arena. After a short delay it turns
## into a homing projectile that chases the player for a couple of seconds,
## which makes the edges dangerous instead of just decorative.
func spawn_edge_hazard(
	hazard_size := 26.0,
	homing_delay := 0.5,
	homing_time := 2.0
):
	var bounds := get_battle_bounds()
	var margin := 24.0
	var edge := randi_range(0, 3)
	var position: Vector2
	match edge:
		0:
			position = Vector2(
				randf_range(margin, bounds.size.x - margin), margin
			)
		1:
			position = Vector2(
				bounds.size.x - margin,
				randf_range(margin, bounds.size.y - margin)
			)
		2:
			position = Vector2(
				randf_range(margin, bounds.size.x - margin),
				bounds.size.y - margin
			)
		_:
			position = Vector2(
				margin, randf_range(margin, bounds.size.y - margin)
			)

	var hazard = spawn_attack(
		position,
		Vector2.ZERO,
		0.0,
		Color(1.0, 0.4, 0.08),
		hazard_size,
		"fire"
	)
	if hazard != null:
		hazard.set_meta("homing_delay", homing_delay)
		hazard.set_meta("homing_time", homing_time)
		# Slow enough to be dodged, fast enough to be scary.
		hazard.set_meta("homing_speed", 130.0 if fast_homing else 95.0)


# MEDIUM: trident sweeps, sometimes with one safe lane, then one aimed trident.
func pattern_bee_trident_volley():
	var color := Color(1.0, 0.65, 0.28)
	# Only sometimes is a lane left safe.
	var safe_lane := randi_range(0, 2) if randf() < 0.5 else -1

	for i in 3:
		if i != safe_lane:
			spawn_attack(
				Vector2(880, 70.0 + float(i) * 70.0),
				Vector2.LEFT,
				_bee_speed(225.0),
				color,
				22.0,
				"trident"
			)
		await get_tree().create_timer(0.32).timeout

	var target: Vector2 = $BattleBox/Player.position
	var origin := Vector2(880, randf_range(60.0, 220.0))
	spawn_attack(
		origin,
		(target - origin).normalized(),
		_bee_speed(235.0),
		Color(1.0, 0.42, 0.15),
		24.0,
		"trident"
	)
	await get_tree().create_timer(0.6).timeout
	await _bee_signature_attacks()


# MEDIUM: two fire rains with a moving gap, then side flames.
func pattern_bee_fire_storm():
	var color := _bee_fire_color()
	var gap := randi_range(0, 6)

	for wave in 2:
		for i in 8:
			if i == gap or i == gap + 1:
				continue
			spawn_attack(
				Vector2(60.0 + float(i) * 100.0, 20.0),
				Vector2.DOWN,
				_bee_speed(185.0),
				color,
				18.0,
				"fire"
			)
		gap = clampi(gap + randi_range(-1, 1), 0, 6)
		await get_tree().create_timer(0.8).timeout

	for i in 2:
		var y := randf_range(60.0, 220.0)
		spawn_attack(
			Vector2(880, y), Vector2.LEFT, _bee_speed(170.0), color, 20.0, "fire"
		)
		spawn_attack(
			Vector2(20, randf_range(60.0, 220.0)),
			Vector2.RIGHT,
			_bee_speed(170.0),
			color,
			20.0,
			"fire"
		)
		await get_tree().create_timer(0.5).timeout

	# Flames cling to the edges, then hunt the player. Room H's Nick sends
	# more of them than the Hell Layer version.
	spawn_edge_hazard(22.0)
	if fast_homing:
		spawn_edge_hazard(22.0)
	await get_tree().create_timer(0.3).timeout
	await _bee_signature_attacks()


# HARDEST: aimed trident fan, crossfire, burning edges, and a fire wall.
func pattern_bee_inferno():
	var target: Vector2 = $BattleBox/Player.position
	var color := Color(1.0, 0.35, 0.08)

	for angle in [-12.0, 0.0, 12.0]:
		var origin := Vector2(880, 140)
		var direction := (target - origin).normalized().rotated(
			deg_to_rad(angle)
		)
		spawn_attack(
			origin, direction, _bee_speed(205.0), color, 24.0, "trident"
		)
	await get_tree().create_timer(0.45).timeout

	for origin in [
		Vector2(880, 140), Vector2(20, 140), Vector2(425, 20), Vector2(425, 280)
	]:
		# One side stays quiet each time, leaving an escape route.
		if randi() % 4 == 0:
			continue
		target = $BattleBox/Player.position
		spawn_attack(
			origin,
			(target - origin).normalized(),
			_bee_speed(190.0),
			Color(1.0, 0.5, 0.12),
			22.0,
			"trident"
		)
	await get_tree().create_timer(0.5).timeout

	# Burning edges cut down the player's room to maneuver.
	var hazard_count := 4 if fast_homing else 2
	for i in hazard_count:
		spawn_edge_hazard(24.0)
		await get_tree().create_timer(0.25).timeout

	var gap := randi_range(0, 6)
	for i in 8:
		if i == gap or i == gap + 1:
			continue
		spawn_attack(
			Vector2(60.0 + float(i) * 100.0, 20.0),
			Vector2.DOWN,
			_bee_speed(205.0),
			_bee_fire_color(),
			16.0,
			"fire"
		)
	await get_tree().create_timer(0.7).timeout
	await _bee_signature_attacks()


func pattern_bee_filler():
	var y := randf_range(50.0, 230.0)
	if randi() % 2 == 0:
		spawn_attack(
			Vector2(880, y),
			Vector2.LEFT,
			_bee_speed(195.0),
			Color(1.0, 0.6, 0.25),
			18.0,
			"trident"
		)
	else:
		spawn_attack(
			Vector2(20, y),
			Vector2.RIGHT,
			_bee_speed(195.0),
			Color(1.0, 0.6, 0.25),
			18.0,
			"trident"
		)
	await get_tree().create_timer(0.7).timeout
