extends Control

signal dodge_finished
signal player_hit

var attacks := []
var antichristos_rage := 0
var beelzebub_rage := 0
## When true (first tutorial battle), only the slowest and sparsest
## patterns run so the player can learn to dodge without pressure.
var tutorial_mode := false

@export var dodge_duration := 5.0

var dodge_timer := 0.0

var dodge_active := false
var hit_cooldown := false

const PROJECTILE_RADIUS := 10.0
const FALLBACK_BOX_SIZE := Vector2(850.0, 280.0)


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


func _on_attack_body_entered(body):
	if not dodge_active or hit_cooldown:
		return
	if body.name == "Player":
		print("HEART HIT!")
		hit_cooldown = true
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
	lifetime := -1.0
):
	var attack = Area2D.new()

	attack.collision_layer = 2
	attack.collision_mask = 1

	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()

	shape.size = Vector2(attack_size, attack_size)
	collision.shape = shape

	attack.add_child(collision)

	attack.body_entered.connect(_on_attack_body_entered)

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
	# Tridents are shown first and only fly one second later.
	if style == "trident":
		attack.set_meta("launch_delay", 1.0)
	if lifetime >= 0.0:
		attack.set_meta("lifetime", lifetime)

	attacks.append(attack)

	print("Attack spawned!")
	return attack


## Scales a list of unit-space points into a PackedVector2Array.
func _poly(points: Array, scale_factor: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append((point as Vector2) * scale_factor)
	return out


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


## A jagged flame silhouette with a brighter core.
func _add_fire_visual(
	attack: Area2D,
	attack_size: float,
	color: Color
) -> void:
	var s := attack_size / 20.0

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
					attack.rotation = homing_direction.angle()
				attack.set_meta("homing_time", homing_time - delta)
			continue

		var direction = attack.get_meta("direction")
		var speed = attack.get_meta("speed", 200.0)
		attack.position += direction * speed * delta

		# Projectiles live only inside the battle box.
		if not despawn_bounds.has_point(attack.position):
			attack.queue_free()
			attacks.remove_at(index)


func pattern_horizontal():
	spawn_attack(Vector2(820, 70), Vector2.LEFT)
	spawn_attack(Vector2(820, 140), Vector2.LEFT)
	spawn_attack(Vector2(820, 210), Vector2.LEFT)


func pattern_alternating():
	spawn_attack(Vector2(820, 70), Vector2.LEFT)
	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(820, 210), Vector2.LEFT)
	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(820, 70), Vector2.LEFT)
	await get_tree().create_timer(0.4).timeout

	spawn_attack(Vector2(820, 210), Vector2.LEFT)


func pattern_center_burst():
	spawn_attack(Vector2(820, 140), Vector2.LEFT)

	await get_tree().create_timer(0.5).timeout

	spawn_attack(Vector2(820, 100), Vector2.LEFT)
	spawn_attack(Vector2(820, 180), Vector2.LEFT)

	await get_tree().create_timer(0.5).timeout

	spawn_attack(Vector2(820, 60), Vector2.LEFT)
	spawn_attack(Vector2(820, 140), Vector2.LEFT)
	spawn_attack(Vector2(820, 220), Vector2.LEFT)



func start_boss_dodge():
	clear_attacks()
	dodge_active = true
	hit_cooldown = false
	dodge_timer = dodge_duration
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)

	print("BOSS DODGE STARTED!")

	# Start the countdown separately so it runs
	# while the boss attack patterns are playing.
	update_boss_timer()

	while dodge_timer > 0:
		var pattern = randi_range(1, 4)

		match pattern:
			1:
				await pattern_boss_cross()
			2:
				await pattern_boss_rain()
			3:
				await pattern_boss_squeeze()
			4:
				await pattern_boss_aimed()

		if dodge_timer > 0:
			await get_tree().create_timer(0.3).timeout

	finish_dodge()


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
	spawn_attack(Vector2(820, 140), Vector2.LEFT)

	await get_tree().create_timer(0.35).timeout
	spawn_attack(Vector2(30, 140), Vector2.RIGHT)

	await get_tree().create_timer(0.35).timeout
	spawn_attack(Vector2(425, 30), Vector2.DOWN)

	await get_tree().create_timer(0.35).timeout
	spawn_attack(Vector2(425, 250), Vector2.UP)


func pattern_boss_rain():
	spawn_attack(Vector2(150, 30), Vector2.DOWN)

	await get_tree().create_timer(0.25).timeout
	spawn_attack(Vector2(350, 30), Vector2.DOWN)

	await get_tree().create_timer(0.25).timeout
	spawn_attack(Vector2(550, 30), Vector2.DOWN)

	await get_tree().create_timer(0.25).timeout
	spawn_attack(Vector2(750, 30), Vector2.DOWN)


func pattern_boss_squeeze():
	spawn_attack(Vector2(30, 70), Vector2.RIGHT)
	spawn_attack(Vector2(820, 210), Vector2.LEFT)

	await get_tree().create_timer(0.6).timeout

	spawn_attack(Vector2(30, 210), Vector2.RIGHT)
	spawn_attack(Vector2(820, 70), Vector2.LEFT)

	await get_tree().create_timer(0.6).timeout

	spawn_attack(Vector2(30, 140), Vector2.RIGHT)
	spawn_attack(Vector2(820, 140), Vector2.LEFT)


func pattern_boss_aimed():
	var heart_position: Vector2 = $BattleBox/Player.position
	var spawn_position := Vector2(820, 140)

	var direction := (heart_position - spawn_position).normalized()

	spawn_attack(spawn_position, direction)

	await get_tree().create_timer(0.7).timeout

	heart_position = $BattleBox/Player.position
	spawn_position = Vector2(820, 140)
	direction = (heart_position - spawn_position).normalized()

	spawn_attack(spawn_position, direction)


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
			170.0 if tutorial_mode else 250.0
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
			100.0 if tutorial_mode else 120.0
		)

	await get_tree().create_timer(1.5).timeout


# SHOCKWAVE: two sparse fans, slower.
func pattern_orc_shockwave():
	for angle in [-30, 0, 30]:
		var dir = Vector2.LEFT.rotated(deg_to_rad(angle))
		spawn_attack(Vector2(820, 140), dir, 140.0)

	await get_tree().create_timer(1.0).timeout

	for angle in [-15, 15]:
		var dir = Vector2.LEFT.rotated(deg_to_rad(angle))
		spawn_attack(Vector2(820, 140), dir, 140.0)

	await get_tree().create_timer(0.8).timeout


# RAGE: one side at a time, slower, fewer.
func pattern_orc_rage():
	for i in 4:
		var y := randf_range(50.0, 230.0)

		if i % 2 == 0:
			spawn_attack(Vector2(30, y), Vector2.RIGHT, 220.0)
		else:
			spawn_attack(Vector2(820, y), Vector2.LEFT, 220.0)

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


# =========================
# HELLBOSS DODGE BATTLE
# =========================
# Nick Bielzabub, Lord of the Catwalk, turns Hell into a burning runway.
# Porcillion's heat (passed in as `heat`) adds extra heart shots.

func start_hellboss_dodge(heat: int = 0):
	clear_attacks()
	dodge_active = true
	hit_cooldown = false
	antichristos_rage = maxi(heat, 0)
	dodge_timer = dodge_duration + 3.0
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)

	print("HELLBOSS DODGE STARTED! HEAT=", antichristos_rage)

	update_boss_timer()

	var turn := 0
	while dodge_timer > 0:
		match turn % 3:
			0:
				await pattern_hell_catwalk()
			1:
				await pattern_hell_horniness()
			2:
				await pattern_hell_rain()

		turn += 1
		if dodge_timer > 0:
			await get_tree().create_timer(0.5).timeout

	finish_dodge()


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
	dodge_timer = dodge_duration + 2.0
	visible = true

	$BattleBox/Player.position = Vector2(425, 140)

	print("BEELZEBUB DODGE STARTED! PATTERN=", pattern, " RAGE=", beelzebub_rage)

	update_boss_timer()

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
	return base_speed * (1.0 + 0.04 * float(beelzebub_rage))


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
		hazard.set_meta("homing_speed", 150.0)


# MEDIUM: three trident sweeps, then one aimed trident at the player.
func pattern_bee_trident_volley():
	var color := Color(1.0, 0.65, 0.28)

	for i in 3:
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


# MEDIUM: two fire rains with a moving gap, then side flames.
func pattern_bee_fire_storm():
	var color := _bee_fire_color()
	var gap := randi_range(0, 7)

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
		gap = clampi(gap + randi_range(-1, 1), 0, 7)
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

	# A single flame clings to an edge, then hunts the player.
	spawn_edge_hazard(22.0)
	await get_tree().create_timer(0.3).timeout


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
	for i in 3:
		spawn_edge_hazard(24.0)
		await get_tree().create_timer(0.25).timeout

	var gap := randi_range(0, 7)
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
