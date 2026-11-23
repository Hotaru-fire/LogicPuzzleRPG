extends PanelContainer
## Reusable audio/display settings panel. Built in code so it can be dropped
## into any scene (main menu, pause menu). Emits `closed` when Back is pressed.

signal closed

const TITLE_FONT := preload("res://assets/fonts/Nunito/static/Nunito-Black.ttf")

var _sliders := {}


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(420, 0)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH


func _ready() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.91, 0.78, 0.45))
	box.add_child(title)

	_add_slider(box, "Master Volume", "master", AudioManager.master_volume)
	_add_slider(box, "Music Volume", "music", AudioManager.music_volume)
	_add_slider(box, "Sound Effects", "sfx", AudioManager.sfx_volume)

	var fullscreen := Button.new()
	fullscreen.toggle_mode = true
	fullscreen.custom_minimum_size = Vector2(0, 40)
	fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen.text = "Fullscreen: %s" % ("On" if fullscreen.button_pressed else "Off")
	fullscreen.toggled.connect(func(on: bool) -> void:
		fullscreen.text = "Fullscreen: %s" % ("On" if on else "Off")
		_on_fullscreen_toggled(on)
	)
	box.add_child(fullscreen)

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 40)
	back.set_meta("no_ui_sound", true)
	back.pressed.connect(_on_back_pressed)
	box.add_child(back)


func _add_slider(parent: Control, text: String, key: String, value: float) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	var head := HBoxContainer.new()
	row.add_child(head)
	var name_label := Label.new()
	name_label.text = text
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var value_label := Label.new()
	value_label.text = "%d%%" % roundi(value * 100.0)
	head.add_child(value_label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = value
	slider.custom_minimum_size = Vector2(0, 22)
	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = "%d%%" % roundi(v * 100.0)
		match key:
			"master": AudioManager.set_master_volume(v)
			"music": AudioManager.set_music_volume(v)
			"sfx": AudioManager.set_sfx_volume(v)
	)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		AudioManager.play_sfx(&"ui_click")
	)
	row.add_child(slider)
	_sliders[key] = slider


func _on_fullscreen_toggled(on: bool) -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED
	)
	AudioManager.play_sfx(&"ui_click")


func _on_back_pressed() -> void:
	AudioManager.play_sfx(&"ui_back")
	hide()
	closed.emit()
