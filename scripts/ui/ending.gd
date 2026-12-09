extends Control
## Ending and credits, shown after Nick is defeated and the Princess rescued.
## The whole layout - title, story, every credit line and the return button -
## lives in ending.tscn so it can be edited in the editor. This script only
## fills in the state-dependent bits and runs the fade / credits scroll.

const MAIN_MENU_SCENE := "res://scenes/main/MainMenu.tscn"

@onready var _column: VBoxContainer = $Center/Column
@onready var _title: Label = $Center/Column/Title
@onready var _story: Label = $Center/Column/Story
@onready var _glow: TextureRect = $Glow
@onready var _vignette: TextureRect = $Vignette
@onready var _credits_scroll: ScrollContainer = \
	$Center/Column/CreditsMargin/CreditsScroll
@onready var _return_button: Button = \
	$Center/Column/ButtonRow/ReturnButton

## True when the final boss has been defeated: the full ending plays.
## Opened from the main menu before that, the scene is just the credits.
var _is_true_ending := false


func _ready() -> void:
	_is_true_ending = Session.cleared_spawns.has("hellboss_defeated")
	Session.stop_gameplay_time()
	AudioManager.play_music(&"menu")

	_title.text = (
		"THE PRINCESS IS FREE" if _is_true_ending else "CREDITS"
	)
	_story.visible = _is_true_ending
	if _glow.texture == null:
		_glow.texture = _make_glow_texture()
	if is_instance_valid(_vignette) and _vignette.texture == null:
		_vignette.texture = _make_vignette_texture()
	_add_embers()
	_pulse_glow()
	if not _return_button.pressed.is_connected(_on_return_pressed):
		_return_button.pressed.connect(_on_return_pressed)
	_animate_in()


## Darkened edges so the text pops against the castle backdrop.
func _make_vignette_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.02, 0.01, 0.04, 0.0))
	gradient.add_point(0.55, Color(0.02, 0.01, 0.04, 0.25))
	gradient.set_color(1, Color(0.01, 0.0, 0.02, 0.92))

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.45)
	texture.fill_to = Vector2(1.0, 1.0)
	return texture


## Slow drifting embers for atmosphere.
func _add_embers() -> void:
	if has_node("Embers"):
		return
	var embers := CPUParticles2D.new()
	embers.name = "Embers"
	embers.amount = 40
	embers.lifetime = 6.0
	embers.preprocess = 4.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = get_viewport_rect().size * 0.5
	embers.position = get_viewport_rect().size * 0.5
	embers.direction = Vector2.UP
	embers.spread = 20.0
	embers.gravity = Vector2(0.0, -8.0)
	embers.initial_velocity_min = 6.0
	embers.initial_velocity_max = 22.0
	embers.scale_amount_min = 0.1
	embers.scale_amount_max = 0.35
	embers.color = Color(1.0, 0.45, 0.2, 0.5)
	embers.texture = _glow.texture
	add_child(embers)
	move_child(embers, 1)


func _pulse_glow() -> void:
	if not is_instance_valid(_glow):
		return
	var pulse := create_tween().set_loops()
	pulse.tween_property(_glow, "modulate:a", 0.65, 1.6).set_trans(
		Tween.TRANS_SINE
	)
	pulse.tween_property(_glow, "modulate:a", 1.0, 1.9).set_trans(
		Tween.TRANS_SINE
	)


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
