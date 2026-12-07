extends Control

# Decorative overlay for the battle player platform. Draws a subtle lattice,
# corner brackets, and small gold ornaments so the wide footer is not empty.

const GOLD := Color(0.8392157, 0.6039216, 0.4627451)


func _ready() -> void:
	resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return

	_draw_lattice()
	_draw_center_emblem()
	_draw_top_ornament()
	_draw_side_medallions()
	_draw_bottom_ornament()
	_draw_corner_brackets()


func _draw_lattice() -> void:
	var spacing := 96.0
	var color := Color(GOLD.r, GOLD.g, GOLD.b, 0.045)
	var width := size.x
	var height := size.y
	var x := -height

	while x < width + height:
		draw_line(Vector2(x, 0.0), Vector2(x + height, height), color, 1.0)
		draw_line(Vector2(x + height, 0.0), Vector2(x, height), color, 1.0)
		x += spacing


func _draw_center_emblem() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.53)
	var color := Color(GOLD.r, GOLD.g, GOLD.b, 0.055)
	_draw_diamond_outline(center, 132.0, color, 1.0)
	_draw_diamond_outline(center, 148.0, color, 1.0)


func _draw_top_ornament() -> void:
	var center_x := size.x * 0.5
	var y := 34.0
	var color := Color(GOLD.r, GOLD.g, GOLD.b, 0.3)
	var bright := Color(GOLD.r, GOLD.g, GOLD.b, 0.6)
	var half_gap := 32.0
	var line_length := 150.0

	draw_line(
		Vector2(center_x - half_gap - line_length, y),
		Vector2(center_x - half_gap, y),
		color,
		1.0
	)
	draw_line(
		Vector2(center_x + half_gap, y),
		Vector2(center_x + half_gap + line_length, y),
		color,
		1.0
	)
	_draw_diamond(Vector2(center_x, y), 8.0, bright)
	_draw_diamond(Vector2(center_x - half_gap, y), 3.5, color)
	_draw_diamond(Vector2(center_x + half_gap, y), 3.5, color)


func _draw_side_medallions() -> void:
	var y := size.y * 0.5
	var color := Color(GOLD.r, GOLD.g, GOLD.b, 0.26)
	var inset := 58.0

	for center_x in [inset, size.x - inset]:
		_draw_diamond(Vector2(center_x, y), 11.0, color)
		_draw_diamond(Vector2(center_x, y), 17.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.12))
		draw_line(Vector2(center_x - 40.0, y), Vector2(center_x - 22.0, y), color, 1.0)
		draw_line(Vector2(center_x + 22.0, y), Vector2(center_x + 40.0, y), color, 1.0)
		draw_line(Vector2(center_x, y - 30.0), Vector2(center_x, y - 22.0), color, 1.0)
		draw_line(Vector2(center_x, y + 22.0), Vector2(center_x, y + 30.0), color, 1.0)
		_draw_diamond(Vector2(center_x - 46.0, y), 3.0, color)
		_draw_diamond(Vector2(center_x + 46.0, y), 3.0, color)


func _draw_bottom_ornament() -> void:
	var center_x := size.x * 0.5
	var y := size.y - 20.0
	var color := Color(GOLD.r, GOLD.g, GOLD.b, 0.22)

	draw_line(Vector2(center_x - 120.0, y), Vector2(center_x - 16.0, y), color, 1.0)
	draw_line(Vector2(center_x + 16.0, y), Vector2(center_x + 120.0, y), color, 1.0)
	_draw_diamond(Vector2(center_x, y), 5.5, color)
	_draw_diamond(Vector2(center_x - 130.0, y), 2.5, color)
	_draw_diamond(Vector2(center_x + 130.0, y), 2.5, color)


func _draw_corner_brackets() -> void:
	var inset := 14.0
	var length := 30.0
	var color := Color(GOLD.r, GOLD.g, GOLD.b, 0.24)
	var right := size.x - inset
	var bottom := size.y - inset

	draw_line(Vector2(inset, inset + length), Vector2(inset, inset), color, 2.0)
	draw_line(Vector2(inset, inset), Vector2(inset + length, inset), color, 2.0)
	draw_line(Vector2(right - length, inset), Vector2(right, inset), color, 2.0)
	draw_line(Vector2(right, inset), Vector2(right, inset + length), color, 2.0)
	draw_line(Vector2(inset, bottom - length), Vector2(inset, bottom), color, 2.0)
	draw_line(Vector2(inset, bottom), Vector2(inset + length, bottom), color, 2.0)
	draw_line(Vector2(right - length, bottom), Vector2(right, bottom), color, 2.0)
	draw_line(Vector2(right, bottom - length), Vector2(right, bottom), color, 2.0)


func _draw_diamond(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0)
	])
	draw_colored_polygon(points, color)


func _draw_diamond_outline(
	center: Vector2, radius: float, color: Color, line_width: float
) -> void:
	var points := PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
		center + Vector2(0.0, -radius)
	])
	draw_polyline(points, color, line_width)
