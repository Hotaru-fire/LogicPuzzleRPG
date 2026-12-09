class_name RandomEnemySpawner
extends Node2D
## Spawns random enemies on walkable floor. Add as child of a room.
## Stops spawning when puzzle is solved or room is left/freed.

signal enemy_spawned(enemy: Node2D)
signal all_enemies_defeated

@export var enemy_scenes: Array[PackedScene] = []
@export var max_alive: int = 4
@export var total_to_spawn: int = 6
@export var spawn_interval: float = 5.0
@export var initial_delay: float = 3.0
## Global-space rect where enemies may spawn. If zero-sized, uses SpawnArea child.
@export var spawn_area_rect: Rect2 = Rect2()
## Optional: Marker2D nodes to pick spawn positions from (random point near marker is not used;
## markers are sampled directly). If empty, SpawnPoints children are used.
@export var spawn_points: Array[Node2D] = []
@export var min_distance_from_player: float = 150.0
@export var min_distance_between_spawns: float = 60.0
## Puzzle id to watch; spawning stops when this id is in Session.cleared_spawns.
@export var puzzle_id: String = "f2_room_d_puzzle"
## Optional explicit puzzle node; if unset, searches parent for PuzzleBase with matching id.
@export var puzzle_node: NodePath

const MAX_SPAWN_ATTEMPTS := 20
const TELEGRAPH_TIME := 0.55
const TELEGRAPH_RADIUS := 14.0
const SPAWN_QUERY_RADIUS := 14.0

var _spawned_total: int = 0
var _alive: Array[Node2D] = []
var _active: bool = false
var _timer: float = 0.0
var _puzzle: Node = null
var _all_defeated_emitted: bool = false

@onready var _room: Node = get_parent()


func _ready() -> void:
	randomize()
	_resolve_puzzle()
	if _is_puzzle_solved():
		# Puzzle already solved - random spawns must not respawn on reload.
		queue_free()
		return
	if puzzle_node != NodePath() and _puzzle == null:
		push_warning("RandomEnemySpawner: puzzle_node not found: %s" % str(puzzle_node))
	_timer = maxf(initial_delay, 0.0)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	_cleanup_alive()
	if _is_puzzle_solved():
		# Stop spawning; existing enemies may remain.
		_active = false
		_check_all_defeated()
		return

	var player := _get_player()
	if player == null:
		return
	if not _active:
		# Start only after player is present in room.
		_active = true

	if _spawned_total >= total_to_spawn:
		_check_all_defeated()
		return
	if _alive.size() >= max_alive:
		return

	_timer -= delta
	if _timer > 0.0:
		return
	_timer = spawn_interval
	_try_spawn(player)


func _try_spawn(player: Node2D) -> void:
	if enemy_scenes.is_empty():
		push_warning("RandomEnemySpawner '%s': no enemy_scenes assigned." % name)
		return

	for _i in range(MAX_SPAWN_ATTEMPTS):
		var pos := _pick_spawn_position()
		if pos == Vector2.INF:
			continue
		if not _is_valid_spawn(pos, player):
			continue
		_spawn_with_telegraph(pos)
		return
	# Skip this spawn rather than looping forever.


func _pick_spawn_position() -> Vector2:
	var points := _get_spawn_points()
	if not points.is_empty():
		var point := points[randi() % points.size()] as Node2D
		if point != null and is_instance_valid(point):
			return point.global_position

	var rect := _get_spawn_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		push_warning("RandomEnemySpawner '%s': no valid spawn area/points." % name)
		return Vector2.INF

	var x := randf_range(rect.position.x, rect.position.x + rect.size.x)
	var y := randf_range(rect.position.y, rect.position.y + rect.size.y)
	return Vector2(x, y)


func _get_spawn_points() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for p in spawn_points:
		if p != null and is_instance_valid(p):
			result.append(p)
	if not result.is_empty():
		return result
	var container := get_node_or_null("SpawnPoints")
	if container == null and _room != null:
		# Rooms keep their floor markers under EnemySpawnPoints; reuse them
		# when a spawner has no dedicated point set.
		container = _room.get_node_or_null("EnemySpawnPoints")
	if container != null:
		for child in container.get_children():
			if child is Node2D:
				result.append(child as Node2D)
	return result


func _get_spawn_rect() -> Rect2:
	if spawn_area_rect.size.x > 0.0 and spawn_area_rect.size.y > 0.0:
		# Treat exported rect as global-space rect.
		return spawn_area_rect

	var area_node := get_node_or_null("SpawnArea")
	if area_node == null:
		return Rect2()
	if area_node is ReferenceRect:
		var rr := area_node as ReferenceRect
		var rect_pos := rr.global_position
		return Rect2(rect_pos, rr.size)
	if area_node is CollisionShape2D:
		var shape_node := area_node as CollisionShape2D
		var shape := shape_node.shape
		if shape is RectangleShape2D:
			var rect_shape := shape as RectangleShape2D
			var size := rect_shape.size * shape_node.global_scale
			return Rect2(shape_node.global_position - size * 0.5, size)
	var poly := get_node_or_null("SpawnArea/Polygon2D") as Polygon2D
	if poly != null:
		return _rect_from_polygon(poly)
	if area_node is Polygon2D:
		return _rect_from_polygon(area_node as Polygon2D)
	return Rect2()


func _rect_from_polygon(poly: Polygon2D) -> Rect2:
	var pts := poly.polygon
	if pts.is_empty():
		return Rect2()
	var min_p := poly.to_global(pts[0])
	var max_p := min_p
	for i in range(1, pts.size()):
		var gp := poly.to_global(pts[i])
		min_p.x = minf(min_p.x, gp.x)
		min_p.y = minf(min_p.y, gp.y)
		max_p.x = maxf(max_p.x, gp.x)
		max_p.y = maxf(max_p.y, gp.y)
	return Rect2(min_p, max_p - min_p)


func _is_valid_spawn(pos: Vector2, player: Node2D) -> bool:
	if pos.distance_to(player.global_position) < min_distance_from_player:
		return false
	for enemy in _alive:
		if is_instance_valid(enemy) and pos.distance_to(enemy.global_position) < min_distance_between_spawns:
			return false
	# Avoid puzzle door/exit/player entry by distance checks to known room objects.
	if _is_too_close_to_blocked_objects(pos):
		return false
	return _is_position_clear(pos)


func _is_too_close_to_blocked_objects(pos: Vector2) -> bool:
	if _room == null:
		return false
	# Keep away from exits, return stairs, and puzzle doors.
	for node_name in ["RoomEEntrance", "PuzzleDoor", "RoomEntry", "DungeonSpawn"]:
		var n := _room.get_node_or_null(node_name) as Node2D
		if n != null and pos.distance_to(n.global_position) < 72.0:
			return true
	for door in get_tree().get_nodes_in_group("room_door"):
		if door is Node2D and pos.distance_to((door as Node2D).global_position) < 72.0:
			return true
	for exit_door in get_tree().get_nodes_in_group("floor_exit"):
		if exit_door is Node2D and pos.distance_to((exit_door as Node2D).global_position) < 72.0:
			return true
	# Keep away from plates/crates/lever in puzzle.
	var puzzle := _get_puzzle_node()
	if puzzle != null:
		for child in puzzle.find_children("*", "", true, false):
			if child is Node2D:
				var n2d := child as Node2D
				if child.is_in_group("crate") or child.is_in_group("plate") or child.is_in_group("reset_lever"):
					if pos.distance_to(n2d.global_position) < 56.0:
						return true
	return false


func _is_position_clear(pos: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	if space == null:
		return false
	var params := PhysicsPointQueryParameters2D.new()
	params.position = pos
	params.collide_with_areas = true
	params.collide_with_bodies = true
	params.collision_mask = 0xFFFFFFFF
	var hits := space.intersect_point(params, 16)
	for hit in hits:
		var collider: Object = hit.get("collider")
		if collider == null:
			continue
		if collider is Node:
			var node := collider as Node
			if node.is_in_group("player"):
				continue
			# Any other body/area at point means unsafe (walls, crates, doors, plates, exits).
			return false
		return false

	# Also check a small circle so we don't spawn inside tile/wall edges.
	var shape := CircleShape2D.new()
	shape.radius = SPAWN_QUERY_RADIUS
	var shape_params := PhysicsShapeQueryParameters2D.new()
	shape_params.shape = shape
	shape_params.transform = Transform2D(0.0, pos)
	shape_params.collide_with_areas = true
	shape_params.collide_with_bodies = true
	shape_params.collision_mask = 0xFFFFFFFF
	var shape_hits := space.intersect_shape(shape_params, 16)
	for hit in shape_hits:
		var collider: Object = hit.get("collider")
		if collider is Node:
			var node := collider as Node
			if node.is_in_group("player"):
				continue
			if node.is_in_group("enemies"):
				# alive enemies handled by distance check; still reject overlap.
				return false
			return false
		return false
	return true


func _spawn_with_telegraph(pos: Vector2) -> void:
	var telegraph := Node2D.new()
	telegraph.global_position = pos
	telegraph.name = "SpawnTelegraph"
	add_child(telegraph)
	var ring := Polygon2D.new()
	ring.polygon = _make_circle_polygon(TELEGRAPH_RADIUS, 16)
	ring.color = Color(1.0, 0.35, 0.25, 0.55)
	telegraph.add_child(ring)

	var tween := create_tween()
	tween.tween_property(ring, "modulate:a", 0.15, TELEGRAPH_TIME * 0.5)
	tween.tween_property(ring, "modulate:a", 0.8, TELEGRAPH_TIME * 0.5)
	tween.tween_callback(func() -> void:
		if is_instance_valid(telegraph):
			telegraph.queue_free()
		if is_inside_tree() and not _is_puzzle_solved():
			_spawn_enemy_at(pos)
	)


func _make_circle_polygon(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var angle := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts


func _spawn_enemy_at(pos: Vector2) -> void:
	if _spawned_total >= total_to_spawn or _alive.size() >= max_alive:
		return
	var scene: PackedScene = enemy_scenes[randi() % enemy_scenes.size()]
	if scene == null:
		return
	var enemy := scene.instantiate() as Node2D
	if enemy == null:
		push_error("RandomEnemySpawner '%s': enemy scene root is not Node2D." % name)
		return

	# Mark as random spawn; must NOT be recorded in cleared_spawns.
	enemy.set_meta("random_spawn", true)
	enemy.set_meta("spawn_id", "")
	# Random spawns inside dungeon rooms must count toward the player's
	# dungeon enemies defeated save data.
	if get_tree().get_first_node_in_group("dungeon_manager") != null:
		enemy.set_meta("counts_as_dungeon_enemy", true)
	if _room != null:
		enemy.position = _room.to_local(pos)
		_room.add_child(enemy)
	else:
		enemy.global_position = pos
		add_child(enemy)

	# Scale randomly spawned enemies to the current dungeon level.
	# Level is shared and CONTINUES from floor 1; never resets per floor/room.
	var manager := get_tree().get_first_node_in_group("dungeon_manager")
	if manager != null and manager.has_method("apply_dungeon_level_to"):
		manager.call("apply_dungeon_level_to", enemy)
	elif enemy.has_method("set_dungeon_level"):
		enemy.call("set_dungeon_level", Session.dungeon_level)

	_spawned_total += 1
	_alive.append(enemy)
	enemy_spawned.emit(enemy)

	if enemy.has_signal("tree_exited"):
		enemy.tree_exited.connect(_on_enemy_tree_exited.bind(enemy))
	_check_all_defeated()


func _on_enemy_tree_exited(enemy: Node2D) -> void:
	if _alive.has(enemy):
		_alive.erase(enemy)
	_cleanup_alive()
	_check_all_defeated()


func _cleanup_alive() -> void:
	for i in range(_alive.size() - 1, -1, -1):
		var e := _alive[i]
		if not is_instance_valid(e) or not e.is_inside_tree():
			_alive.remove_at(i)


func _check_all_defeated() -> void:
	if _all_defeated_emitted:
		return
	if _spawned_total >= total_to_spawn and _alive.is_empty():
		_all_defeated_emitted = true
		all_enemies_defeated.emit()


func _resolve_puzzle() -> void:
	if puzzle_node != NodePath():
		_puzzle = get_node_or_null(puzzle_node)
		if _puzzle != null:
			return
	if _room == null:
		return
	for node in _room.find_children("*", "", true, false):
		if node is PuzzleBase:
			var pb := node as PuzzleBase
			if puzzle_id.is_empty() or pb.puzzle_id == puzzle_id:
				_puzzle = pb
				return
		# Also accept by exported puzzle_id property.
		if not puzzle_id.is_empty() and node.get("puzzle_id") != null:
			if str(node.get("puzzle_id")) == puzzle_id:
				_puzzle = node
				return


func _get_puzzle_node() -> Node:
	if _puzzle != null and is_instance_valid(_puzzle):
		return _puzzle
	_resolve_puzzle()
	return _puzzle


func _is_puzzle_solved() -> bool:
	var session := _get_session()
	if not puzzle_id.is_empty() and session != null:
		var cleared: Variant = session.get("cleared_spawns")
		if cleared is Array and cleared.has(puzzle_id):
			return true
	var p := _get_puzzle_node()
	if p != null and p.get("solved") == true:
		return true
	return false


func _get_session() -> Node:
	return get_node_or_null("/root/Session")


func _get_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D
