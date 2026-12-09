extends Control
## Small procedural icon for an accessory. No texture assets needed: each
## item type is drawn with simple shapes and its own tint.

var icon_type := "ring"
var tint := Color(0.9, 0.5, 0.2)


func _ready() -> void:
	custom_minimum_size = Vector2(26, 26)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(type: String, color: Color) -> void:
	icon_type = type
	tint = color
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	match icon_type:
		"ring":
			draw_arc(center + Vector2(0, 3), 7.0, 0.0, TAU, 24, tint, 2.2)
			draw_circle(center + Vector2(0, -6), 4.0, tint.lightened(0.35))
			draw_circle(center + Vector2(-1.2, -7.2), 1.2, Color(1, 1, 1, 0.85))
		"amulet":
			draw_line(center + Vector2(-8, -9), center + Vector2(0, 1), tint, 1.6)
			draw_line(center + Vector2(8, -9), center + Vector2(0, 1), tint, 1.6)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, 2), center + Vector2(6, 8),
				center + Vector2(0, 15), center + Vector2(-6, 8)
			]), tint)
			draw_circle(center + Vector2(0, 8), 2.0, Color(1, 1, 1, 0.7))
		"cloak":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-9, 10), center + Vector2(-5, -6),
				center + Vector2(0, -11), center + Vector2(5, -6),
				center + Vector2(9, 10)
			]), tint)
			draw_line(
				center + Vector2(-4, -5), center + Vector2(4, -5),
				tint.darkened(0.4), 1.4
			)
		"locket":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, 11), center + Vector2(-8, 2),
				center + Vector2(-8, -4), center + Vector2(-4, -8),
				center + Vector2(0, -4), center + Vector2(4, -8),
				center + Vector2(8, -4), center + Vector2(8, 2)
			]), tint)
			draw_circle(center + Vector2(-3, -3), 1.5, Color(1, 1, 1, 0.8))
		"charm":
			draw_circle(center, 8.0, tint)
			draw_circle(center, 4.0, Color(1.0, 0.96, 0.8))
			draw_arc(center, 8.0, 0.0, TAU, 20, tint.darkened(0.35), 1.6)
		_:
			draw_circle(center, 7.0, tint)
