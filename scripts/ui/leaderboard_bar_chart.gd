class_name LeaderboardBarChart
extends Control
## Vertical bar chart for leaderboard scores. Call set_entries() with
## dictionaries containing "username" and "score".

const AXIS_LEFT := 64.0
const AXIS_RIGHT := 24.0
const AXIS_TOP := 28.0
const AXIS_BOTTOM := 52.0
const SLOT_WIDTH := 104.0
const MIN_WIDTH := 1000.0
const MIN_HEIGHT := 320.0

const GRID_COLOR := Color(0.85, 0.83, 0.92, 0.18)
const AXIS_COLOR := Color(0.9098039, 0.77254903, 0.42745098, 0.85)
const BAR_COLOR := Color(0.4392157, 0.32941177, 0.65882355, 0.95)
const TOP_BAR_COLOR := Color(0.9098039, 0.77254903, 0.42745098, 1.0)
const BAR_OUTLINE := Color(0.9490196, 0.92156863, 0.8666667, 0.9)
const TEXT_COLOR := Color(0.9490196, 0.92156863, 0.8666667, 1.0)

var _entries: Array[Dictionary] = []


func _ready() -> void:
	resized.connect(queue_redraw)
	queue_redraw()


func set_entries(entries: Array[Dictionary]) -> void:
	_entries = entries.duplicate(true)
	_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("score", 0)) > int(b.get("score", 0))
	)

	var width := maxf(MIN_WIDTH, float(_entries.size()) * SLOT_WIDTH + AXIS_LEFT + AXIS_RIGHT)
	custom_minimum_size = Vector2(width, MIN_HEIGHT)
	queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_font("font")
	if font == null:
		font = ThemeDB.fallback_font
	var font_size: int = get_theme_font_size("font_size")
	if font_size < 14:
		font_size = 14

	var plot_left := AXIS_LEFT
	var plot_top := AXIS_TOP
	var plot_width := maxf(1.0, size.x - AXIS_LEFT - AXIS_RIGHT)
	var plot_height := maxf(1.0, size.y - AXIS_TOP - AXIS_BOTTOM)
	var axis_bottom := plot_top + plot_height

	var max_axis := _nice_maximum(_highest_score())

	for i in range(5):
		var fraction := float(i) / 4.0
		var y := axis_bottom - fraction * plot_height
		draw_line(
			Vector2(plot_left, y),
			Vector2(plot_left + plot_width, y),
			GRID_COLOR,
			1.0,
			true
		)
		var label := str(int(round(max_axis * fraction)))
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(
			font,
			Vector2(plot_left - label_size.x - 8.0, y + font_size * 0.35),
			label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			TEXT_COLOR
		)

	draw_line(
		Vector2(plot_left, plot_top),
		Vector2(plot_left, axis_bottom),
		AXIS_COLOR,
		1.5,
		true
	)
	draw_line(
		Vector2(plot_left, axis_bottom),
		Vector2(plot_left + plot_width, axis_bottom),
		AXIS_COLOR,
		1.5,
		true
	)

	if _entries.is_empty():
		return

	var slot := plot_width / float(_entries.size())
	var bar_width := clampf(slot * 0.62, 12.0, 72.0)

	for i in range(_entries.size()):
		var entry: Dictionary = _entries[i]
		var username := str(entry.get("username", ""))
		var score := maxi(0, int(entry.get("score", 0)))
		var center_x := plot_left + slot * (float(i) + 0.5)
		var bar_height := plot_height * (float(score) / max_axis)
		var bar_rect := Rect2(
			center_x - bar_width * 0.5,
			axis_bottom - bar_height,
			bar_width,
			bar_height
		)

		draw_rect(bar_rect, TOP_BAR_COLOR if i == 0 else BAR_COLOR)
		draw_rect(bar_rect, BAR_OUTLINE, false, 1.5, true)

		var score_text := str(score)
		var score_size := font.get_string_size(score_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(
			font,
			Vector2(center_x - score_size.x * 0.5, bar_rect.position.y - 5.0),
			score_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			TEXT_COLOR
		)

		var display_name := username
		if display_name.length() > 10:
			display_name = display_name.substr(0, 9) + "."
		var name_size := font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(
			font,
			Vector2(center_x - name_size.x * 0.5, axis_bottom + font_size + 10.0),
			display_name,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			TEXT_COLOR
		)


func _highest_score() -> int:
	var highest := 0
	for entry in _entries:
		highest = maxi(highest, int(entry.get("score", 0)))
	return highest


func _nice_maximum(value: int) -> float:
	if value <= 0:
		return 1.0

	var raw: float = float(value)
	var exponent: float = floor(log(raw) / log(10.0))
	var base: float = pow(10.0, exponent)
	var normalized: float = raw / base
	var nice := 10.0
	if normalized <= 1.0:
		nice = 1.0
	elif normalized <= 2.0:
		nice = 2.0
	elif normalized <= 5.0:
		nice = 5.0
	return nice * base
