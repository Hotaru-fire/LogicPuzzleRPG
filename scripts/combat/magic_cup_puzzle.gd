extends Control
## Nick Beelzebub's magic cup attack.
## Three cups are shown. The magic bomb is revealed under one of them, the
## cups are shuffled, and the player has one guess: a correct guess damages
## the boss, a wrong guess (or running out of time) damages the player.

signal cup_puzzle_finished(success: bool)

const FONT = preload("res://assets/fonts/Nunito/static/Nunito-Black.ttf")
const CUP_SLOT_X := [130.0, 295.0, 460.0]
const CUP_SIZE := Vector2(110.0, 120.0)
const SHUFFLE_ROUNDS := 5
const SHUFFLE_TIME := 0.22
const GUESS_TIME := 8.0
const BOMB_TEXT := "BOMB"

const FIRE_COLOR := Color(1.0, 0.55, 0.15)
const DARK_RED := Color(0.12, 0.02, 0.02, 0.96)
const CUP_BODY := Color(0.72, 0.28, 0.1)
const CUP_RIM := Color(1.0, 0.68, 0.24)

var _cups: Array[Button] = []
var _bomb_cup: Button
var _bomb_label: Label
var _prompt: Label
var _title: Label
var _guessing := false
var _resolved := false
var _guess_start_msec := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	_build_ui()
	call_deferred("_run_sequence")


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.0, 0.01, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = DARK_RED
	panel_style.border_color = FIRE_COLOR
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(14)
	panel_style.shadow_color = Color(0, 0, 0, 0.55)
	panel_style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -380.0
	panel.offset_top = -190.0
	panel.offset_right = 380.0
	panel.offset_bottom = 190.0
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_title = Label.new()
	_title.text = "MAGIC CUP  ·  NICK BEELZEBUB"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font", FONT)
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", FIRE_COLOR)
	vbox.add_child(_title)

	var table := Control.new()
	table.custom_minimum_size = Vector2(700.0, 190.0)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(table)

	for index in 3:
		var cup := _make_cup(index)
		cup.position = Vector2(CUP_SLOT_X[index], 30.0)
		cup.size = CUP_SIZE
		table.add_child(cup)
		_cups.append(cup)

	_bomb_cup = _cups[randi_range(0, _cups.size() - 1)]
	_bomb_label = Label.new()
	_bomb_label.text = BOMB_TEXT
	_bomb_label.size = Vector2(80.0, 60.0)
	_bomb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bomb_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bomb_label.add_theme_font_override("font", FONT)
	_bomb_label.add_theme_font_size_override("font_size", 30)
	_bomb_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	_bomb_label.add_theme_color_override(
		"font_outline_color", Color(0.35, 0.05, 0.0)
	)
	_bomb_label.add_theme_constant_override("outline_size", 8)
	_bomb_label.visible = false
	_bomb_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(_bomb_label)

	_prompt = Label.new()
	_prompt.text = "The demon readies his cups..."
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_override("font", FONT)
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.86, 0.62))
	vbox.add_child(_prompt)


func _make_cup(index: int) -> Button:
	var cup := Button.new()
	cup.flat = true
	cup.focus_mode = Control.FOCUS_NONE
	cup.disabled = true
	cup.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cup.pressed.connect(_on_cup_pressed.bind(index))

	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(12, 18),
		Vector2(98, 18),
		Vector2(86, 108),
		Vector2(24, 108),
	])
	body.color = CUP_BODY
	cup.add_child(body)

	var rim := Polygon2D.new()
	rim.polygon = PackedVector2Array([
		Vector2(6, 8),
		Vector2(104, 8),
		Vector2(98, 22),
		Vector2(12, 22),
	])
	rim.color = CUP_RIM
	cup.add_child(rim)

	var shine := Polygon2D.new()
	shine.polygon = PackedVector2Array([
		Vector2(30, 30),
		Vector2(42, 30),
		Vector2(38, 92),
		Vector2(28, 92),
	])
	shine.color = Color(1.0, 0.8, 0.5, 0.35)
	cup.add_child(shine)

	var mark := Label.new()
	mark.text = "?"
	mark.position = Vector2(0, 30)
	mark.size = CUP_SIZE
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_theme_font_override("font", FONT)
	mark.add_theme_font_size_override("font_size", 34)
	mark.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	mark.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.0))
	mark.add_theme_constant_override("outline_size", 6)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cup.add_child(mark)

	return cup


func _run_sequence() -> void:
	if not is_inside_tree():
		return
	await _wait(0.5)
	if not is_inside_tree():
		return

	_prompt.text = "Watch closely... the magic bomb hides under a cup."
	AudioManager.play_sfx(&"discovery", -6.0)
	_bomb_label.position = _bomb_position_for(_bomb_cup)
	_bomb_label.visible = true
	_pulse_bomb()
	await _wait(1.5)
	if not is_inside_tree():
		return
	_bomb_label.visible = false

	_prompt.text = "He shuffles..."
	await _shuffle()

	if not is_inside_tree() or _resolved:
		return
	_prompt.text = "Which cup hides the magic bomb? Pick one!"
	_guessing = true
	_guess_start_msec = Time.get_ticks_msec()
	_set_cups_enabled(true)
	_start_guess_timer()


func _shuffle() -> void:
	for round_index in SHUFFLE_ROUNDS:
		if not is_inside_tree():
			return
		var first := randi_range(0, _cups.size() - 1)
		var second := (first + randi_range(1, _cups.size() - 1)) % _cups.size()
		var cup_a := _cups[first]
		var cup_b := _cups[second]
		var position_a := cup_a.position
		var position_b := cup_b.position
		AudioManager.play_sfx(&"whoosh", -10.0, 0.03)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(cup_a, "position", position_b, SHUFFLE_TIME).set_trans(
			Tween.TRANS_SINE
		)
		tween.tween_property(cup_b, "position", position_a, SHUFFLE_TIME).set_trans(
			Tween.TRANS_SINE
		)
		await tween.finished


func _start_guess_timer() -> void:
	var timer := get_tree().create_timer(GUESS_TIME)
	timer.timeout.connect(_on_guess_timeout)


func _on_guess_timeout() -> void:
	if not _guessing or _resolved:
		return
	_guessing = false
	_set_cups_enabled(false)
	_prompt.text = "Too slow! The bomb finds you."
	await _resolve(null)


func _on_cup_pressed(index: int) -> void:
	if not _guessing or _resolved:
		return
	_guessing = false
	_set_cups_enabled(false)
	await _resolve(_cups[index])


func _resolve(chosen: Button) -> void:
	if _resolved:
		return
	_resolved = true

	_bomb_label.position = _bomb_position_for(_bomb_cup)
	_bomb_label.visible = true
	_bomb_label.modulate = Color(1.0, 1.0, 1.0)

	var success := chosen != null and chosen == _bomb_cup
	if chosen != null and chosen != _bomb_cup:
		chosen.modulate = Color(1.0, 0.4, 0.4)
	if success:
		_prompt.text = "You found the bomb! Nick Beelzebub snarls."
		AudioManager.play_sfx(&"puzzle_correct", -2.0)
		_save_clear_time()
	else:
		_prompt.text = "The bomb was here. Nick Beelzebub laughs."
		AudioManager.play_sfx(&"puzzle_wrong", -2.0)

	await _wait(1.3)
	if not is_inside_tree():
		return
	cup_puzzle_finished.emit(success)


## Saves the clear time through the shared Session -> GameAPI path.
func _save_clear_time() -> void:
	if _guess_start_msec <= 0:
		return
	var clear_time := maxf(
		float(Time.get_ticks_msec() - _guess_start_msec) / 1000.0, 0.001
	)
	_guess_start_msec = 0
	var saved := Session.record_puzzle_clear(clear_time)
	print("MAGIC CUP clear time: ", clear_time, "s (saved=", saved, ")")
	if saved and Session.is_logged_in():
		GameAPI.save_progress()


func _bomb_position_for(cup: Button) -> Vector2:
	return cup.position + Vector2(15.0, 30.0)


func _set_cups_enabled(enabled: bool) -> void:
	for cup in _cups:
		if is_instance_valid(cup):
			cup.disabled = not enabled


func _pulse_bomb() -> void:
	if not is_instance_valid(_bomb_label):
		return
	var tween := create_tween().set_loops(3)
	tween.tween_property(_bomb_label, "scale", Vector2(1.3, 1.3), 0.2).set_trans(
		Tween.TRANS_BACK
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(_bomb_label, "scale", Vector2.ONE, 0.2)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
