extends SceneTree
# Builds res://resources/ui/game_theme.tres  (run headless with --script)

const FONT := "res://assets/fonts/Nunito/Nunito-VariableFont_wght.ttf"
const NAVY := Color(0.055, 0.062, 0.11, 0.97)
const NAVY_LIGHT := Color(0.10, 0.115, 0.19, 1)
const NAVY_HOVER := Color(0.16, 0.17, 0.27, 1)
const GOLD := Color(0.91, 0.78, 0.45, 1)
const GOLD_DIM := Color(0.62, 0.52, 0.32, 1)
const TEXT := Color(0.93, 0.91, 0.84, 1)
const TEXT_DIM := Color(0.62, 0.62, 0.66, 1)


func _box(bg: Color, border: Color, bw := 2, radius := 8, margin := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_border_width_all(bw)
	sb.border_color = border
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin + 4
	sb.content_margin_right = margin + 4
	sb.content_margin_top = margin - 2
	sb.content_margin_bottom = margin - 2
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	return sb


func _init() -> void:
	var t := Theme.new()
	var font := load(FONT) as Font
	if font:
		t.default_font = font
	t.default_font_size = 16

	# Buttons
	t.set_stylebox("normal", "Button", _box(NAVY_LIGHT, GOLD_DIM))
	t.set_stylebox("hover", "Button", _box(NAVY_HOVER, GOLD))
	t.set_stylebox("pressed", "Button", _box(Color(0.22, 0.2, 0.12, 1), GOLD))
	t.set_stylebox("disabled", "Button", _box(Color(0.07, 0.075, 0.1, 0.9), Color(0.25, 0.25, 0.3)))
	var focus := _box(Color(0, 0, 0, 0), GOLD, 2, 8)
	focus.shadow_size = 0
	t.set_stylebox("focus", "Button", focus)
	for key in ["font_color", "font_focus_color"]:
		t.set_color(key, "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", TEXT_DIM)
	t.set_font_size("font_size", "Button", 18)

	# Panels
	t.set_stylebox("panel", "Panel", _box(NAVY, GOLD_DIM, 2, 10, 12))
	t.set_stylebox("panel", "PanelContainer", _box(NAVY, GOLD_DIM, 2, 10, 12))

	# Labels
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	# Sliders
	var track := _box(Color(0.03, 0.03, 0.06, 1), Color(0.25, 0.25, 0.32), 1, 4, 2)
	track.shadow_size = 0
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := _box(GOLD_DIM, GOLD_DIM, 0, 4, 2)
	fill.shadow_size = 0
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(GOLD, GOLD, 0, 4, 2))

	# Progress bars (HP/EXP): rounded, dark background
	var pb_bg := _box(Color(0.04, 0.04, 0.07, 0.95), Color(0.3, 0.28, 0.35), 2, 6, 2)
	pb_bg.shadow_size = 0
	t.set_stylebox("background", "ProgressBar", pb_bg)

	# Line edits (login / register)
	var le := _box(Color(0.03, 0.035, 0.07, 1), GOLD_DIM, 2, 6, 8)
	le.shadow_size = 0
	t.set_stylebox("normal", "LineEdit", le)
	var le_focus := _box(Color(0.05, 0.055, 0.1, 1), GOLD, 2, 6, 8)
	le_focus.shadow_size = 0
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", GOLD)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_DIM)

	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", GOLD)

	var err := ResourceSaver.save(t, "res://resources/ui/game_theme.tres")
	print("theme saved err=", err)
	quit()
