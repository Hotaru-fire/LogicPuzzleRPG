class_name PoisonVialPuzzle
extends PuzzleBase
## Room E: deduce the safe vial order from clues, then press F at the vials in that order.
##
## The puzzle renders on screen in a screen-fitted panel (not on the dungeon floor).
## The panel starts CLOSED; once the player is on this floor they can OPEN / CLOSE it
## themselves with `toggle_action` (default Tab) or the on-screen close button.
## In-world vial areas stay invisible and only handle proximity + the F-key; the
## on-screen vials are clickable too. Once `solved`, the panel is DISABLED: it can no
## longer be opened and vial input stops.

@export var lever_order: Array[String] = ["Green", "Blue", "Purple", "Yellow", "Red"]
@export var vials: Array[Area2D] = []
## Input action that toggles the panel open / closed while the player is on this floor.
@export var toggle_action: StringName = &"toggle_venom_panel"
## Pop in / pop out animation time in seconds.
@export var pop_seconds: float = 0.22

const POP_OUT_SCALE := Vector2(0.55, 0.55)
const POP_MARGIN := 24.0
## Fallback key used if `toggle_action` was never registered in the InputMap.
const FALLBACK_TOGGLE_KEY: Key = KEY_TAB

## Fallback vial colors if an in-world visual can't be read.
const VIAL_COLORS: Dictionary = {
	"Green": Color(0.25, 0.9, 0.4, 1.0),
	"Blue": Color(0.25, 0.55, 1.0, 1.0),
	"Purple": Color(0.65, 0.35, 0.95, 1.0),
	"Yellow": Color(0.95, 0.82, 0.2, 1.0),
	"Red": Color(1.0, 0.3, 0.3, 1.0),
}

var _input_index: int = 0
var _mistakes: int = 0
var _player_near: Dictionary = {}
var _near_bodies: Dictionary = {}
var _labels: Dictionary = {}
var _poisoned_player: Node = null
var _poison_base_speed := 0.0

## Screen-space popout state.
var _popped: bool = false
## While false (before setup / after solving) the panel can't be opened and vials
## can't be pressed. The panel can always be CLOSED.
var _panel_enabled: bool = true
var _pop_tween: Tween = null
var _screen_vials: Dictionary = {}
var _vial_colors: Dictionary = {}
var _vial_active: Dictionary = {}
var _vial_highlighted: Dictionary = {}

@onready var feedback_label: Label = get_node_or_null(
	"PuzzleLayer/Backdrop/PuzzlePanel/PanelContent/FeedbackLabel"
) as Label
@onready var clue_label: Label = get_node_or_null(
	"PuzzleLayer/Backdrop/PuzzlePanel/PanelContent/ClueBoard/ClueLabel"
) as Label
@onready var puzzle_layer: CanvasLayer = get_node_or_null("PuzzleLayer") as CanvasLayer
@onready var puzzle_panel: Control = get_node_or_null(
	"PuzzleLayer/Backdrop/PuzzlePanel"
) as Control
@onready var backdrop: Control = get_node_or_null("PuzzleLayer/Backdrop") as Control
@onready var vials_row: Control = get_node_or_null(
	"PuzzleLayer/Backdrop/PuzzlePanel/PanelContent/VialsRow"
) as Control
@onready var close_button: Button = get_node_or_null(
	"PuzzleLayer/Backdrop/PuzzlePanel/PanelContent/Header/CloseButton"
) as Button


func _ready() -> void:
	# Start closed; the player opens it manually while on this floor.
	if puzzle_layer != null:
		puzzle_layer.visible = false
	_popped = false
	_panel_enabled = true
	_discover_vials()
	_collect_vial_colors()
	_build_screen_vials()
	if puzzle_panel != null:
		puzzle_panel.scale = Vector2.ONE
		puzzle_panel.modulate = Color.WHITE
	if close_button != null and not close_button.pressed.is_connected(_on_close_pressed):
		close_button.pressed.connect(_on_close_pressed)
	_register_toggle_action()
	get_viewport().size_changed.connect(_fit_to_screen)
	super._ready()


func _setup_puzzle() -> void:
	_input_index = 0
	_mistakes = 0
	_player_near.clear()
	_near_bodies.clear()
	_discover_vials()
	_collect_vial_colors()
	for vial in vials:
		var vial_name := str(vial.name)
		_player_near[vial_name] = false
		if not vial.body_entered.is_connected(_on_body_entered.bind(vial_name)):
			vial.body_entered.connect(_on_body_entered.bind(vial_name))
		if not vial.body_exited.is_connected(_on_body_exited.bind(vial_name)):
			vial.body_exited.connect(_on_body_exited.bind(vial_name))
		_set_vial_state(vial_name, false)
	_start_vial_idle()
	_update_feedback("Read the clues, then pull the vials in the safe order.")
	_set_clues()
	_fit_to_screen()


func _start_vial_idle() -> void:
	for vial in vials:
		var visual := vial.get_node_or_null("Visual") as Node2D
		if visual == null:
			continue
		var tween := create_tween().set_loops()
		tween.tween_interval(randf_range(0.0, 0.6))
		tween.tween_property(
			visual, "scale", Vector2(1.05, 1.05), 0.9
		).set_trans(Tween.TRANS_SINE)
		tween.tween_property(
			visual, "scale", Vector2.ONE, 0.9
		).set_trans(Tween.TRANS_SINE)


func _discover_vials() -> void:
	if not vials.is_empty():
		return
	var holder := get_node_or_null("Vials")
	if holder == null:
		return
	for child in holder.get_children():
		if child is Area2D:
			vials.append(child as Area2D)


func _set_clues() -> void:
	if clue_label == null:
		return
	clue_label.text = (
		"- Green is not last.\n"
		+ "- Green is somewhere before Blue.\n"
		+ "- Blue is somewhere before Red.\n"
		+ "- Blue is not next to Yellow.\n"
		+ "- Yellow is immediately before Red."
	)


# ---------------------------------------------------------------------------
# Player-controlled open / close
# ---------------------------------------------------------------------------

## Register a sane default binding if the action is missing from the project.
func _register_toggle_action() -> void:
	if InputMap.has_action(toggle_action):
		return
	InputMap.add_action(toggle_action)
	var key := InputEventKey.new()
	key.physical_keycode = FALLBACK_TOGGLE_KEY
	InputMap.action_add_event(toggle_action, key)


## Called for every input event. Toggles the panel while the player is on this
## floor; blocked once the puzzle is solved (panel disabled) or paused.
func _input(event: InputEvent) -> void:
	if not is_inside_tree():
		return
	if not _panel_enabled_toggle():
		return
	var tree := get_tree()
	if tree != null and tree.paused:
		return
	if not _is_toggle_press(event):
		return
	_toggle_panel()
	get_viewport().set_input_as_handled()


func _panel_enabled_toggle() -> bool:
	return not solved and _panel_enabled


func _is_toggle_press(event: InputEvent) -> bool:
	if event.is_action_pressed(toggle_action):
		return true
	# Belt-and-braces: also respond to the raw fallback key in case the
	# project's InputMap doesn't know `toggle_action`.
	if InputMap.has_action(toggle_action):
		return false
	return (
		event is InputEventKey
		and not event.is_echo()
		and event.pressed
		and (event as InputEventKey).keycode == FALLBACK_TOGGLE_KEY
	)


## Open the panel if closed, close it if open. No-op once disabled/solved.
func _toggle_panel() -> void:
	if not _panel_enabled or solved:
		return
	_set_popped(not _popped)
	if _popped:
		AudioManager.play_sfx(&"pause_open")
	else:
		AudioManager.play_sfx(&"pause_close")


func _on_close_pressed() -> void:
	if _popped:
		_set_popped(false)
		AudioManager.play_sfx(&"pause_close")


# ---------------------------------------------------------------------------
# Vial interaction (unchanged logic, panel-aware)
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if solved or not _panel_enabled or not event.is_action_pressed("interact"):
		return
	for vial in vials:
		if _player_near.get(str(vial.name), false):
			_select_vial(str(vial.name))
			get_viewport().set_input_as_handled()
			return


func _select_vial(vial_name: String) -> void:
	if solved or not _panel_enabled:
		return
	var expected := str(lever_order[_input_index])
	if vial_name != expected:
		_mistakes += 1
		AudioManager.play_sfx(&"puzzle_wrong")
		_poison_nearby(vial_name)
		_update_feedback(
			"Poison! Wrong vial. Start over. (Mistakes: %d)" % _mistakes
		)
		_flash_vial(vial_name, Color(1.4, 0.35, 0.35))
		_reset_progress()
		return

	AudioManager.play_sfx(&"lever", -6.0)
	_input_index += 1
	_set_vial_state(vial_name, true)
	_flash_vial(vial_name, Color(0.6, 1.6, 0.7))
	_update_feedback("Correct: %d / %d" % [_input_index, lever_order.size()])

	if _input_index >= lever_order.size():
		_update_feedback("The venom lock clicks open!")
		complete_puzzle()


func _reset_progress() -> void:
	_input_index = 0
	for vial in vials:
		_set_vial_state(str(vial.name), false)


func _poison_nearby(vial_name: String) -> void:
	var body := _near_bodies.get(vial_name) as Node
	if body == null:
		body = get_tree().get_first_node_in_group("player")
	if body == null or body.get("speed") == null:
		return
	if body.has_method("flash_green"):
		body.call("flash_green")
	if _poisoned_player != null and is_instance_valid(_poisoned_player):
		return
	_poisoned_player = body
	_poison_base_speed = float(body.get("speed"))
	body.set("speed", _poison_base_speed * 0.5)
	get_tree().create_timer(2.5).timeout.connect(_clear_poison)


func _clear_poison() -> void:
	if _poisoned_player != null and is_instance_valid(_poisoned_player):
		_poisoned_player.set("speed", _poison_base_speed)
	_poisoned_player = null


func _set_vial_state(vial_name: String, active: bool) -> void:
	_vial_active[vial_name] = active
	for vial in vials:
		if vial.name != vial_name:
			continue
		var visual := vial.get_node_or_null("Visual") as CanvasItem
		if visual:
			visual.modulate = Color(0.6, 1.6, 0.7) if active else Color(0.85, 0.95, 0.85)
	_refresh_screen_vial(vial_name)


func _flash_vial(vial_name: String, color: Color) -> void:
	for vial in vials:
		if vial.name != vial_name:
			continue
		var visual := vial.get_node_or_null("Visual") as CanvasItem
		if visual != null:
			var base := visual.modulate
			var tween := create_tween()
			tween.tween_property(visual, "modulate", color, 0.08)
			tween.tween_property(visual, "modulate", base, 0.2)
	var screen_vial := _screen_vials.get(vial_name) as Control
	if screen_vial != null:
		var screen_base := screen_vial.modulate
		var screen_tween := create_tween()
		screen_tween.tween_property(screen_vial, "modulate", color, 0.08)
		screen_tween.tween_property(screen_vial, "modulate", screen_base, 0.2)


func _update_feedback(text: String) -> void:
	if feedback_label:
		feedback_label.text = text


func _on_body_entered(body: Node2D, vial_name: String) -> void:
	if body.is_in_group("player"):
		_player_near[vial_name] = true
		_near_bodies[vial_name] = body
		_vial_highlighted[vial_name] = true
		_refresh_screen_vial(vial_name)


func _on_body_exited(body: Node2D, vial_name: String) -> void:
	if body.is_in_group("player"):
		_player_near[vial_name] = false
		if _near_bodies.get(vial_name) == body:
			_near_bodies.erase(vial_name)
		_vial_highlighted[vial_name] = false
		_refresh_screen_vial(vial_name)


func _is_done(vial_name: String) -> bool:
	var index := lever_order.find(vial_name)
	return index >= 0 and index < _input_index


func _apply_solved_state() -> void:
	super._apply_solved_state()
	_clear_poison()
	_discover_vials()
	_update_feedback("Solved. The path to the Ember Forge is open.")
	if clue_label != null:
		clue_label.text = "VENOM LOCK BROKEN\nThe path to the Ember Forge is open."
		clue_label.add_theme_color_override("font_color", Color(0.62, 1.0, 0.7))
	for vial in vials:
		var visual := vial.get_node_or_null("Visual") as CanvasItem
		if visual != null:
			visual.modulate = Color(0.6, 1.6, 0.7)
		_vial_active[str(vial.name)] = true
		_refresh_screen_vial(str(vial.name))
	_fit_to_screen()
	_disable_panel()


## Once the puzzle is done, shut the panel down completely: it can't be re-opened,
## vials can't be pressed, and in-world vial areas stop responding. Always closes
## any open panel.
func _disable_panel() -> void:
	_panel_enabled = false
	# Block in-world vial proximity pulls.
	for vial in vials:
		if is_instance_valid(vial):
			vial.monitoring = false
	_player_near.clear()
	_near_bodies.clear()
	# Block on-screen vial presses.
	for screen_vial in _screen_vials.values():
		if screen_vial is Button:
			(screen_vial as Button).disabled = true
	# Keep the close affordance usable; toggling is off, but closing always works.
	if close_button != null:
		close_button.disabled = false
	_set_popped(false)


# ---------------------------------------------------------------------------
# Screen-space popout
# ---------------------------------------------------------------------------

func _set_popped(popped: bool) -> void:
	# Closing is always allowed; opening requires the panel to be enabled.
	if popped and (not _panel_enabled or solved):
		return
	if _popped == popped:
		return
	_popped = popped
	if puzzle_layer == null or puzzle_panel == null:
		return
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = null

	if popped:
		_fit_to_screen()
		puzzle_layer.visible = true
		puzzle_panel.scale = POP_OUT_SCALE
		puzzle_panel.modulate = Color(1, 1, 1, 0)
		_pop_tween = create_tween().set_parallel()
		_pop_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_pop_tween.tween_property(puzzle_panel, "scale", Vector2.ONE, pop_seconds)
		_pop_tween.tween_property(puzzle_panel, "modulate:a", 1.0, pop_seconds * 0.8)
		if backdrop != null:
			backdrop.modulate = Color(1, 1, 1, 0)
			_pop_tween.tween_property(backdrop, "modulate:a", 1.0, pop_seconds)
		return

	_pop_tween = create_tween().set_parallel()
	_pop_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pop_tween.tween_property(puzzle_panel, "scale", POP_OUT_SCALE, pop_seconds)
	_pop_tween.tween_property(puzzle_panel, "modulate:a", 0.0, pop_seconds * 0.8)
	if backdrop != null:
		_pop_tween.tween_property(backdrop, "modulate:a", 0.0, pop_seconds * 0.8)
	_pop_tween.finished.connect(func() -> void:
		if not _popped and puzzle_layer != null:
			puzzle_layer.visible = false
			puzzle_panel.scale = Vector2.ONE
			puzzle_panel.modulate = Color.WHITE
	)


func is_popped() -> bool:
	return _popped


## Whether the player may open/close this panel right now.
func is_panel_enabled() -> bool:
	return _panel_enabled and not solved


## Keep the panel inside the player's screen with a small margin and scale pivot
## at its center. Anchored full-rect + stretch makes it fit any screen size.
func _fit_to_screen() -> void:
	if puzzle_panel == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = DisplayServer.window_get_size()
	if backdrop != null:
		backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
		backdrop.offset_left = 0.0
		backdrop.offset_top = 0.0
		backdrop.offset_right = 0.0
		backdrop.offset_bottom = 0.0
		backdrop.position = Vector2.ZERO
		backdrop.size = viewport_size
	var panel_size := Vector2(
		maxf(viewport_size.x - POP_MARGIN * 2.0, 32.0),
		maxf(viewport_size.y - POP_MARGIN * 2.0, 32.0)
	)
	puzzle_panel.anchors_preset = Control.PRESET_TOP_LEFT
	puzzle_panel.position = Vector2(POP_MARGIN, POP_MARGIN)
	puzzle_panel.size = panel_size
	puzzle_panel.pivot_offset = panel_size * 0.5


# ---------------------------------------------------------------------------
# On-screen vials
# ---------------------------------------------------------------------------

func _collect_vial_colors() -> void:
	for vial in vials:
		var color := VIAL_COLORS.get(vial.name, Color(0.8, 0.9, 0.8, 1.0)) as Color
		var visual := vial.get_node_or_null("Visual")
		if visual != null and visual.get("color") != null:
			color = visual.get("color") as Color
		_vial_colors[vial.name] = color


func _build_screen_vials() -> void:
	if vials_row == null:
		return
	for child in vials_row.get_children():
		vials_row.remove_child(child)
		child.queue_free()
	_screen_vials.clear()
	_labels.clear()
	for vial in vials:
		var vial_name := vial.name
		var button := Button.new()
		button.name = "ScreenVial_" + vial_name
		button.text = vial_name
		button.custom_minimum_size = Vector2(140, 150)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.add_theme_font_override(
			"font", preload("res://assets/fonts/Nunito/static/Nunito-Black.ttf")
		)
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(_on_screen_vial_pressed.bind(vial_name))
		vials_row.add_child(button)
		_screen_vials[vial_name] = button
		_labels[vial_name] = button
		_vial_active[vial_name] = false
		_vial_highlighted[vial_name] = bool(_player_near.get(vial_name, false))
		_refresh_screen_vial(vial_name)


func _on_screen_vial_pressed(vial_name: String) -> void:
	if solved or not _panel_enabled:
		return
	_select_vial(vial_name)


func _refresh_screen_vial(vial_name: String) -> void:
	var button := _screen_vials.get(vial_name) as Button
	if button == null:
		return
	var color := _vial_colors.get(vial_name, Color(0.8, 0.9, 0.8, 1.0)) as Color
	var active := bool(_vial_active.get(vial_name, false))
	var highlighted := bool(_vial_highlighted.get(vial_name, false))

	var normal := _make_vial_style(color, active, highlighted, 1.0)
	var hover := _make_vial_style(color, active, true, 1.12)
	var pressed := _make_vial_style(color, active, true, 0.9)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.remove_theme_stylebox_override(state)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("disabled", normal)

	# Readable label with a dark fill + light outline over the vial color.
	var dark := Color(0.04, 0.07, 0.05, 1.0)
	button.add_theme_color_override("font_color", dark)
	button.add_theme_color_override("font_hover_color", dark)
	button.add_theme_color_override("font_pressed_color", dark)
	button.add_theme_color_override("font_focus_color", dark)
	button.add_theme_color_override("font_disabled_color", dark)
	button.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.75))
	button.add_theme_constant_override("outline_size", 3)

	if active:
		# Show which safe-order slot this vial fills, e.g. "2. Blue  [ok]".
		var place := lever_order.find(vial_name) + 1
		button.text = "%d. %s  [ok]" % [place, vial_name]
	else:
		button.text = vial_name


## Styled vial chip: tinted rounded card, stateful border, soft shadow.
func _make_vial_style(color: Color, active: bool, highlighted: bool, brightness: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var bg := color * brightness
	bg.a = color.a
	if active:
		# Solved slot: brighter, "glowing" liquid.
		bg = bg.lightened(0.3)
	elif not highlighted:
		bg = bg.darkened(0.06)
	style.bg_color = bg

	var radius := 16
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius

	var border_width := 4 if active else (3 if highlighted else 2)
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	if active:
		style.border_color = Color(1.0, 0.97, 0.78, 1.0)
	elif highlighted:
		style.border_color = Color(1.0, 1.0, 1.0, 0.95)
	else:
		style.border_color = bg.darkened(0.45)

	style.content_margin_left = 12.0
	style.content_margin_top = 14.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 14.0

	style.shadow_color = Color(0, 0, 0, 0.5 if (active or highlighted) else 0.32)
	style.shadow_size = 12 if (active or highlighted) else 6
	style.shadow_offset = Vector2(0, 4)
	style.anti_aliasing = true
	return style
