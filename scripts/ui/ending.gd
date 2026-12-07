extends Control
## Ending and credits, shown after Nick Bielzabub is defeated and the
## Princess is rescued.

const MAIN_MENU_SCENE := "res://scenes/main/MainMenu.tscn"
const TITLE_FONT = preload("res://assets/fonts/Nunito/static/Nunito-Black.ttf")
const BODY_FONT = preload("res://assets/fonts/Nunito/static/Nunito-Regular.ttf")
const BOLD_FONT = preload("res://assets/fonts/Nunito/static/Nunito-Bold.ttf")

const CREDITS := [
	"A LOGICAL PUZZLER RPG",
	"",
	"STARRING",
	"The Hero  ·  The Priestess  ·  The Princess",
	"",
	"VILLAINS",
	"Juhantor, The Bison Guardian",
	"Antichristos Petros Kapunis",
	"Nick Bielzabub, Lord of the Catwalk",
	"",
	"WITH",
	"Casiphia  ·  Porcillion  ·  the denizens of the dungeon",
	"",
	"MADE WITH",
	"Godot Engine",
	"",
	"MUSIC & SOUND",
	"The AudioManager library",
	"",
	"ART & CHARACTERS",
	"The project character packs",
	"",
	"DESIGN & CODE",
	"The LogicalPuzzlerpg team",
	"",
	"SPECIAL THANKS",
	"Every hero who kept dodging.",
	"",
	"THE END",
]

var _credits_scroll: ScrollContainer
var _column: VBoxContainer
## True when the final boss has been defeated: the full ending plays.
## Opened from the main menu before that, the scene is just the credits.
var _is_true_ending := false


func _ready() -> void:
	_is_true_ending = Session.cleared_spawns.has("hellboss_defeated")
	Session.stop_gameplay_time()
	AudioManager.play_music(&"menu")
	_build_ui()
	_animate_in()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.01, 0.04, 1.0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	# Soft pink Hell-light behind the title.
	var glow := TextureRect.new()
	glow.texture = _make_glow_texture()
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.custom_minimum_size = Vector2(780, 0)
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	_column = column

	var title := Label.new()
	title.name = "Title"
	title.text = (
		"THE PRINCESS IS FREE" if _is_true_ending else "CREDITS"
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42))
	title.add_theme_color_override(
		"font_outline_color", Color(0.16, 0.02, 0.08)
	)
	title.add_theme_constant_override("outline_size", 8)
	column.add_child(title)

	var story := Label.new()
	story.name = "Story"
	story.text = (
		"Nick Bielzabub's catwalk goes dark. The Hellboss Layer falls silent,\n"
		+ "and the Princess walks free at last."
	)
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.add_theme_font_override("font", BODY_FONT)
	story.add_theme_font_size_override("font_size", 17)
	story.add_theme_color_override("font_color", Color(0.9, 0.82, 0.95))
	story.visible = _is_true_ending
	column.add_child(story)

	var credits_heading := Label.new()
	credits_heading.text = "CREDITS"
	credits_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_heading.add_theme_font_override("font", TITLE_FONT)
	credits_heading.add_theme_font_size_override("font_size", 20)
	credits_heading.add_theme_color_override(
		"font_color", Color(0.78, 0.5, 0.95)
	)
	column.add_child(credits_heading)

	var credits_margin := MarginContainer.new()
	credits_margin.custom_minimum_size = Vector2(0, 330)
	credits_margin.add_theme_constant_override("margin_left", 40)
	credits_margin.add_theme_constant_override("margin_right", 40)
	column.add_child(credits_margin)

	_credits_scroll = ScrollContainer.new()
	_credits_scroll.name = "CreditsScroll"
	_credits_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_credits_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	credits_margin.add_child(_credits_scroll)

	var credits_box := VBoxContainer.new()
	credits_box.name = "CreditsBox"
	credits_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credits_box.add_theme_constant_override("separation", 4)
	_credits_scroll.add_child(credits_box)

	for index in range(CREDITS.size()):
		var line: String = CREDITS[index]
		var label := Label.new()
		label.text = line
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_override(
			"font",
			BOLD_FONT if _is_heading_line(index) else BODY_FONT
		)
		label.add_theme_font_size_override(
			"font_size", 17 if _is_heading_line(index) else 15
		)
		label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.82, 0.45)
			if _is_heading_line(index)
			else Color(0.86, 0.84, 0.92)
		)
		credits_box.add_child(label)

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(button_row)

	var return_button := Button.new()
	return_button.name = "ReturnButton"
	return_button.text = "Return to Main Menu"
	return_button.custom_minimum_size = Vector2(260, 46)
	return_button.pressed.connect(_on_return_pressed)
	button_row.add_child(return_button)


func _is_heading_line(index: int) -> bool:
	var line: String = CREDITS[index]
	if line.is_empty():
		return false
	var previous_is_blank := index == 0 or str(CREDITS[index - 1]).is_empty()
	return previous_is_blank and line == line.to_upper()


func _make_glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.55, 0.12, 0.4, 0.55))
	gradient.set_color(1, Color(0.02, 0.0, 0.04, 0.0))
	gradient.add_point(0.4, Color(0.3, 0.05, 0.28, 0.35))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.35)
	texture.fill_to = Vector2(1.0, 1.0)
	return texture


func _animate_in() -> void:
	if is_instance_valid(_column):
		_column.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(_column, "modulate:a", 1.0, 1.4)

	await get_tree().process_frame
	if is_instance_valid(_credits_scroll):
		var bar := _credits_scroll.get_v_scroll_bar()
		if bar != null and bar.max_value > _credits_scroll.size.y:
			var scroll := create_tween()
			scroll.tween_interval(2.0)
			scroll.tween_property(
				_credits_scroll,
				"scroll_vertical",
				int(bar.max_value),
				24.0
			)


func _on_return_pressed() -> void:
	AudioManager.play_sfx(&"ui_confirm")
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
