extends Control
## Bar graph of player scores for the leaderboard.
## Call set_entries() with the leaderboard rows; bars animate upward.
##
##   chart.set_entries([{"username": "Ana", "score": 120}, ...], Session.username)

const MAX_BARS := 10
const GOLD := Color(0.95, 0.80, 0.35)
const SILVER := Color(0.78, 0.80, 0.86)
const BRONZE := Color(0.80, 0.52, 0.30)
const OTHER := Color(0.50, 0.42, 0.66)
const MINE := Color(0.40, 0.88, 0.72)
const GRID_COLOR := Color(1, 1, 1, 0.08)
const AXIS_TEXT := Color(0.72, 0.71, 0.76)
const TEXT_COLOR := Color(0.95, 0.93, 0.88)

var _entries: Array = []
var _highlight := ""
var _progress := 1.0
var _hover := -1
var _tween: Tween
var _bar_rects: Array[Rect2] = []


func _init() -> void:
	custom_minimum_size = Vector2(0, 300)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	# PASS keeps hover working while letting the mouse wheel scroll the page.
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_entries(entries: Array, highlight_username := "") -> void:
	_entries = []
	for entry in entries:
		if entry is Dictionary:
			_entries.append({
				"username": str(entry.get("username", "?")),
				"score": _to_score(entry.get("score", 0)),
			})
		if _entries.size() >= MAX_BARS:
			break
	_highlight = highlight_username
	_hover = -1

	_progress = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_progress, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


# Accepts int, float, numeric String, or null (a player with no score yet).
func _to_score(value: Variant) -> int:
	if value is int or value is float:
		return maxi(int(value), 0)
	if value is String and (value as String).is_valid_float():
		return maxi(int((value as String).to_float()), 0)
	return 0


func _set_progress(value: float) -> void:
	_progress = value
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hit := -1
		for i in _bar_rects.size():
			# Whole column is hoverable, not just the bar.
			var r := _bar_rects[i]
			if event.position.x >= r.position.x - 6.0 and event.position.x <= r.end.x + 6.0 and event.position.y >= 0.0:
				hit = i
				break
		if hit != _hover:
			_hover = hit
			queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1
		queue_redraw()


func _bar_color(i: int, is_me: bool) -> Color:
	if is_me:
		return MINE
	match i:
		0: return GOLD
		1: return SILVER
		2: return BRONZE
		_: return OTHER


func _draw() -> void:
	var font := get_theme_default_font()
	var font_size := 14
	_bar_rects.clear()

	if _entries.is_empty():
		var msg := "No scores yet"
		var w := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AXIS_TEXT)
		return

	var max_score := 1
	for e in _entries:
		max_score = maxi(max_score, int(e["score"]))
	var axis_max := _nice_ceiling(max_score)

	var left := font.get_string_size(_fmt(axis_max), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 22.0
	var right := 18.0
	var top := 34.0
	var bottom := 50.0
	var plot := Rect2(left, top, maxf(size.x - left - right, 10.0), maxf(size.y - top - bottom, 10.0))

	# Gridlines + y-axis labels
	var lines := 4
	for i in lines + 1:
		var y := plot.end.y - plot.size.y * float(i) / float(lines)
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), GRID_COLOR, 1.0)
		var label := _fmt(int(round(axis_max * float(i) / float(lines))))
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(plot.position.x - lw - 10, y + 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, AXIS_TEXT)

	# Bars
	var count := _entries.size()
	var slot := plot.size.x / float(count)
	var bar_w := minf(slot * 0.6, 60.0)
	var tooltip_data := {}
	for i in count:
		var e: Dictionary = _entries[i]
		var score := int(e["score"])
		var h := plot.size.y * (float(score) / float(axis_max)) * clampf(_progress, 0.0, 1.0)
		var x := plot.position.x + slot * i + (slot - bar_w) * 0.5
		var is_me: bool = _highlight != "" and e["username"] == _highlight
		var color := _bar_color(i, is_me)
		var hovered := i == _hover
		if hovered:
			color = color.lightened(0.18)
		var rect := Rect2(x, plot.end.y - h, bar_w, h)
		_bar_rects.append(Rect2(x, plot.position.y, bar_w, plot.size.y))

		# soft column highlight on hover
		if hovered:
			draw_rect(Rect2(x - 6.0, plot.position.y, bar_w + 12.0, plot.size.y), Color(1, 1, 1, 0.05))

		if h > 1.0:
			var sb := StyleBoxFlat.new()
			sb.bg_color = color
			sb.corner_radius_top_left = 6
			sb.corner_radius_top_right = 6
			if is_me:
				sb.border_color = Color(1, 1, 1, 0.85)
				sb.set_border_width_all(2)
			draw_style_box(sb, rect)
			# subtle shine on the left half
			draw_rect(Rect2(x + 3.0, rect.position.y + 6.0, 4.0, maxf(h - 10.0, 0.0)), Color(1, 1, 1, 0.12))

		# Score above the bar
		var s := _fmt(score)
		var sw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(x + (bar_w - sw) * 0.5, rect.position.y - 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TEXT_COLOR)

		# Name (trimmed to the slot width) + rank under the bar
		var name_text := _fit_text(font, str(e["username"]), slot - 6.0, font_size)
		var nw := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(x + (bar_w - nw) * 0.5, plot.end.y + 20), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TEXT_COLOR if (is_me or hovered) else AXIS_TEXT)
		var rank_text := "#%d" % (i + 1)
		var rw := font.get_string_size(rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(x + (bar_w - rw) * 0.5, plot.end.y + 38), rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color if i < 3 or is_me else AXIS_TEXT)

		if hovered:
			tooltip_data = {"text": "#%d  %s  -  %s pts" % [i + 1, e["username"], s], "x": x + bar_w * 0.5, "y": rect.position.y}

	draw_line(Vector2(plot.position.x, plot.end.y), Vector2(plot.end.x, plot.end.y), AXIS_TEXT, 2.0)

	if not tooltip_data.is_empty():
		_draw_tooltip(font, tooltip_data["text"], tooltip_data["x"], tooltip_data["y"])


func _draw_tooltip(font: Font, text: String, cx: float, bar_top: float) -> void:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 20.0
	var th := 28.0
	var x := clampf(cx - tw * 0.5, 4.0, size.x - tw - 4.0)
	var y := maxf(bar_top - 48.0, 4.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.09, 0.96)
	sb.border_color = GOLD
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	draw_style_box(sb, Rect2(x, y, tw, th))
	draw_string(font, Vector2(x + 10.0, y + 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TEXT_COLOR)


# 1340 -> "1,340"
func _fmt(value: int) -> String:
	var s := str(absi(value))
	var out := ""
	var n := s.length()
	for i in n:
		out += s[i]
		var remaining := n - i - 1
		if remaining > 0 and remaining % 3 == 0:
			out += ","
	return ("-" if value < 0 else "") + out


# Trims text with an ellipsis so it never exceeds max_width pixels.
func _fit_text(font: Font, text: String, max_width: float, font_size: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
		return text
	var t := text
	while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
		t = t.substr(0, t.length() - 1)
	return t + "…"


# Rounds the top of the axis up to a tidy number (e.g. 87 -> 100, 1340 -> 1500).
func _nice_ceiling(value: int) -> int:
	if value <= 4:
		return 4
	var magnitude := pow(10.0, floor(log(float(value)) / log(10.0)))
	for step: float in [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0]:
		var candidate: float = step * magnitude
		if candidate >= value:
			return int(ceil(candidate / 4.0) * 4.0)
	return int(10.0 * magnitude)
