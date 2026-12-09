class_name DoorPrompt
extends RefCounted

## Shared typography for dungeon door prompts. Nunito matches the rest of the
## game's UI, with a heavy dark outline so the text stays readable over tiles.

const FONT: Font = preload("res://assets/fonts/Nunito/static/Nunito-Bold.ttf")
const FONT_SIZE := 15
const CREAM := Color(1.0, 0.95, 0.84, 1.0)
const LOCKED := Color(1.0, 0.58, 0.48, 1.0)


static func style(label: Label, accent: Color) -> void:
	if label == null:
		return
	# Centered above the staircase, independent of the offsets saved in scenes.
	label.anchor_left = 0.0
	label.anchor_top = 0.0
	label.anchor_right = 0.0
	label.anchor_bottom = 0.0
	label.offset_left = -150.0
	label.offset_top = -76.0
	label.offset_right = 150.0
	label.offset_bottom = -46.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 10
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", CREAM)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 1.0))
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_color_override("font_hover_color", accent)


static func set_locked(label: Label, locked: bool) -> void:
	if label == null:
		return
	label.add_theme_color_override("font_color", LOCKED if locked else CREAM)


static func make_label(text_value: String, accent: Color) -> Label:
	var label := Label.new()
	label.name = "Label"
	label.text = text_value
	style(label, accent)
	return label
