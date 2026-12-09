extends RefCounted
## Small grid A* pathfinder for dungeon rooms.
## Walkability is sampled with physics shape queries, so it respects the
## room's real wall collisions without needing a baked navigation mesh.
##
## Usage:
##   var pf = PATHFINDER_SCRIPT.new()
##   pf.build(get_world_2d().direct_space_state, bounds)
##   var points := pf.find_path(from, to)

const DEFAULT_CELL_SIZE := 24.0
const DIAGONAL_COST := 1.41421356
const AGENT_RADIUS := 9.0

var _cell_size := DEFAULT_CELL_SIZE
var _origin := Vector2.ZERO
var _width := 0
var _height := 0
var _walkable := PackedByteArray()


## Samples walkable cells inside [param bounds] (world space).
## Character bodies and areas are ignored: only walls block.
func build(
	space_state: PhysicsDirectSpaceState2D,
	bounds: Rect2,
	cell_size := DEFAULT_CELL_SIZE,
	collision_mask := 1
) -> void:
	_cell_size = maxf(cell_size, 4.0)
	_origin = bounds.position
	_width = maxi(int(ceil(bounds.size.x / _cell_size)), 1)
	_height = maxi(int(ceil(bounds.size.y / _cell_size)), 1)
	_walkable = PackedByteArray()
	_walkable.resize(_width * _height)

	var shape := CircleShape2D.new()
	shape.radius = AGENT_RADIUS
	for y in _height:
		for x in _width:
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = shape
			query.transform = Transform2D(0.0, _cell_center(x, y))
			query.collision_mask = collision_mask
			query.collide_with_bodies = true
			query.collide_with_areas = false
			var hits := space_state.intersect_shape(query, 8)
			var blocked := false
			for hit in hits:
				var collider: Object = hit.get("collider")
				if collider == null:
					continue
				# Characters (player, enemies, NPCs) never block the path.
				if collider is CharacterBody2D or collider is Area2D:
					continue
				blocked = true
				break
			_walkable[y * _width + x] = 0 if blocked else 1


func is_walkable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= _width or cell.y >= _height:
		return false
	return _walkable[cell.y * _width + cell.x] == 1


## True when a straight line between two world points stays on walkable cells.
func line_is_clear(from: Vector2, to: Vector2) -> bool:
	return _line_is_clear(from, to)


## Returns world-space waypoints from [param from] to [param to], or an empty
## array when no path exists. The path is smoothed to remove grid zig-zags.
func find_path(from: Vector2, to: Vector2, max_visits := 8000) -> PackedVector2Array:
	var empty := PackedVector2Array()
	if _walkable.is_empty():
		return empty

	var start := _nearest_walkable(_to_cell(from))
	var goal := _nearest_walkable(_to_cell(to))
	if start.x < 0 or goal.x < 0:
		return empty
	if start == goal:
		return PackedVector2Array([from, to])

	var open: Array[Vector2i] = [start]
	var came_from := {}
	var g_score := {start: 0.0}
	var f_score := {start: _heuristic(start, goal)}
	var visited := 0

	while not open.is_empty() and visited < max_visits:
		var best_index := 0
		for index in range(1, open.size()):
			if f_score.get(open[index], INF) < f_score.get(open[best_index], INF):
				best_index = index
		var current: Vector2i = open[best_index]
		open.remove_at(best_index)
		visited += 1

		if current == goal:
			return _smooth(_reconstruct(came_from, current, from, to))

		for neighbor in _neighbors(current):
			var step_cost := (
				DIAGONAL_COST
				if neighbor.x != current.x and neighbor.y != current.y
				else 1.0
			)
			var tentative: float = float(g_score[current]) + step_cost
			if tentative < float(g_score.get(neighbor, INF)):
				came_from[neighbor] = current
				g_score[neighbor] = tentative
				f_score[neighbor] = tentative + _heuristic(neighbor, goal)
				if not open.has(neighbor):
					open.append(neighbor)
	return empty


func _neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var next := cell + Vector2i(dx, dy)
			if not is_walkable(next):
				continue
			# Do not cut diagonal corners through walls.
			if dx != 0 and dy != 0:
				if not is_walkable(cell + Vector2i(dx, 0)):
					continue
				if not is_walkable(cell + Vector2i(0, dy)):
					continue
			result.append(next)
	return result


func _reconstruct(
	came_from: Dictionary,
	current: Vector2i,
	from: Vector2,
	to: Vector2
) -> PackedVector2Array:
	var cells: Array[Vector2i] = []
	var cursor := current
	while came_from.has(cursor):
		cells.append(cursor)
		cursor = came_from[cursor]
	cells.append(cursor)
	cells.reverse()

	var path := PackedVector2Array()
	path.append(from)
	for index in range(1, cells.size()):
		path.append(_cell_center(cells[index].x, cells[index].y))
	if path[path.size() - 1].distance_to(to) > 1.0:
		path.append(to)
	return path


## Drops intermediate points when a straight line between two points is clear.
func _smooth(path: PackedVector2Array) -> PackedVector2Array:
	if path.size() <= 2:
		return path

	var result := PackedVector2Array()
	result.append(path[0])
	var index := 1
	while index < path.size() - 1:
		var anchor := result[result.size() - 1]
		var furthest := index
		for candidate in range(path.size() - 1, index - 1, -1):
			if _line_is_clear(anchor, path[candidate]):
				furthest = candidate
				break
		result.append(path[furthest])
		index = furthest + 1
	if result[result.size() - 1].distance_to(path[path.size() - 1]) > 1.0:
		result.append(path[path.size() - 1])
	return result


func _line_is_clear(from: Vector2, to: Vector2) -> bool:
	var distance := from.distance_to(to)
	var steps := maxi(int(distance / (_cell_size * 0.5)), 1)
	for step in range(steps + 1):
		var point := from.lerp(to, float(step) / float(steps))
		if not is_walkable(_to_cell(point)):
			return false
	return true


func _nearest_walkable(cell: Vector2i) -> Vector2i:
	if is_walkable(cell):
		return cell
	for radius in range(1, 8):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if absi(dx) != radius and absi(dy) != radius:
					continue
				var candidate := cell + Vector2i(dx, dy)
				if is_walkable(candidate):
					return candidate
	return Vector2i(-1, -1)


func _heuristic(from: Vector2i, to: Vector2i) -> float:
	var dx := absi(from.x - to.x)
	var dy := absi(from.y - to.y)
	return float(dx + dy) + (DIAGONAL_COST - 2.0) * float(mini(dx, dy))


func _to_cell(position: Vector2) -> Vector2i:
	return Vector2i(
		int(floor((position.x - _origin.x) / _cell_size)),
		int(floor((position.y - _origin.y) / _cell_size))
	)


func _cell_center(x: int, y: int) -> Vector2:
	return _origin + Vector2(
		(float(x) + 0.5) * _cell_size,
		(float(y) + 0.5) * _cell_size
	)
