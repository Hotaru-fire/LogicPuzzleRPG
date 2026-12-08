extends Control

signal test_finished(success: bool)

# A quick "chimp test": the numbered tiles are shown briefly, then hidden.
# The player must click the tiles back in ascending number order before time runs out.

const GRID_COLUMNS := 4
const TILE_COUNT := 16
const SEQUENCE_LENGTH := 6
const MEMORIZE_TIME := 1.8
const TEST_TIME := 10.0
const RESULT_DELAY := 0.9
const TILE_SIZE := Vector2(84, 84)

const COLOR_TEXT := Color(0.9411765, 0.84313726, 0.77254903, 1.0)
const COLOR_MUTED := Color(0.72, 0.63, 0.64, 1.0)
const COLOR_SUCCESS := Color(0.55, 1.0, 0.62, 1.0)
const COLOR_FAILURE := Color(1.0, 0.39, 0.39, 1.0)

var _tiles: Array[Button] = []
var _sequence_cells: Array[int] = []
var _next_step := 0
var _test_active := false
var _accepting_input := false
var _counting_down := false
var _time_left := 0.0
var _start_msec := 0

var _style_tile: StyleBoxFlat
var _style_tile_hover: StyleBoxFlat
var _style_tile_pressed: StyleBoxFlat

@onready var _instruction_label: Label = $Center/Panel/Margin/VBox/InstructionLabel
@onready var _time_label: Label = $Center/Panel/Margin/VBox/TimeLabel
@onready var _timer_bar: ProgressBar = $Center/Panel/Margin/VBox/TimerBar
@onready var _tile_grid: GridContainer = $Center/Panel/Margin/VBox/TileGrid
@onready var _result_label: Label = $Center/Panel/Margin/VBox/ResultLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_style_tile = _make_style(Color(0.24, 0.15, 0.2, 1.0), Color(0.47, 0.33, 0.4, 1.0))
	_style_tile_hover = _make_style(Color(0.34, 0.21, 0.28, 1.0), Color(0.84, 0.6, 0.46, 1.0))
	_style_tile_pressed = _make_style(Color(0.17, 0.1, 0.14, 1.0), Color(0.62, 0.42, 0.34, 1.0))
	_build_tiles()
	start_test()


func _process(delta: float) -> void:
	if not _counting_down:
		return

	_time_left = maxf(_time_left - delta, 0.0)
	_timer_bar.value = _time_left
	_time_label.text = "Time: %.1f" % _time_left

	if _time_left <= 0.0:
		_finish_test(false, "OUT OF TIME!")


func _build_tiles() -> void:
	_tile_grid.columns = GRID_COLUMNS
	for index in TILE_COUNT:
		var tile := Button.new()
		tile.custom_minimum_size = TILE_SIZE
		tile.focus_mode = Control.FOCUS_NONE
		tile.add_theme_font_override("font", _get_font())
		tile.add_theme_font_size_override("font_size", 30)
		tile.add_theme_color_override("font_color", COLOR_TEXT)
		tile.add_theme_color_override("font_hover_color", COLOR_TEXT)
		tile.add_theme_color_override("font_pressed_color", COLOR_TEXT)
		tile.add_theme_color_override("font_disabled_color", COLOR_MUTED)
		_apply_tile_style(tile)
		tile.pressed.connect(_on_tile_pressed.bind(index))
		_tile_grid.add_child(tile)
		_tiles.append(tile)


func _get_font() -> Font:
	var font := load("res://assets/fonts/Nunito/static/Nunito-Black.ttf")
	return font as Font


func _make_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_right = 10
	style.corner_radius_bottom_left = 10
	return style


func _apply_tile_style(tile: Button) -> void:
	tile.add_theme_stylebox_override("normal", _style_tile)
	tile.add_theme_stylebox_override("hover", _style_tile_hover)
	tile.add_theme_stylebox_override("pressed", _style_tile_pressed)


func start_test() -> void:
	_test_active = true
	_accepting_input = false
	_counting_down = false
	_next_step = 0
	_time_left = TEST_TIME
	_start_msec = 0

	_result_label.text = ""
	_result_label.modulate = Color.WHITE
	_instruction_label.text = "Memorize the %d numbered tiles..." % SEQUENCE_LENGTH
	_time_label.text = "Memorize..."
	_timer_bar.max_value = TEST_TIME
	_timer_bar.value = TEST_TIME

	for tile in _tiles:
		tile.text = ""
		tile.disabled = false
		tile.modulate = Color.WHITE
		_apply_tile_style(tile)

	_create_sequence()

	# Reveal the numbers for a short memorization window.
	for step in SEQUENCE_LENGTH:
		var cell := _sequence_cells[step]
		_tiles[cell].text = str(step + 1)
		_tiles[cell].modulate = Color(1.0, 0.95, 0.78, 1.0)

	await get_tree().create_timer(MEMORIZE_TIME).timeout

	if not is_inside_tree() or not _test_active:
		return

	# Hide every number and start the clock.
	for step in SEQUENCE_LENGTH:
		_tiles[_sequence_cells[step]].text = ""
		_tiles[_sequence_cells[step]].modulate = Color.WHITE

	_instruction_label.text = "Click the tiles in order: 1 to %d!" % SEQUENCE_LENGTH
	_time_left = TEST_TIME
	_timer_bar.value = TEST_TIME
	_time_label.text = "Time: %.1f" % _time_left
	_accepting_input = true
	_counting_down = true
	_start_msec = Time.get_ticks_msec()


func _create_sequence() -> void:
	_sequence_cells.clear()

	var all_cells: Array[int] = []
	for index in TILE_COUNT:
		all_cells.append(index)
	all_cells.shuffle()

	for step in SEQUENCE_LENGTH:
		_sequence_cells.append(all_cells[step])


func _on_tile_pressed(cell: int) -> void:
	if not _test_active or not _accepting_input:
		return

	var expected_cell := _sequence_cells[_next_step]
	if cell != expected_cell:
		_tiles[cell].modulate = COLOR_FAILURE
		_finish_test(false, "WRONG TILE!")
		return

	var tile := _tiles[cell]
	tile.text = str(_next_step + 1)
	tile.modulate = COLOR_SUCCESS
	tile.disabled = true
	_next_step += 1

	if _next_step >= SEQUENCE_LENGTH:
		_finish_test(true, "SUCCESS!")


func _finish_test(success: bool, message: String) -> void:
	if not _test_active:
		return

	_test_active = false
	_accepting_input = false
	_counting_down = false

	for tile in _tiles:
		tile.disabled = true

	_result_label.text = message
	_result_label.modulate = COLOR_SUCCESS if success else COLOR_FAILURE
	_instruction_label.text = "Healing..." if success else "No healing this time."
	if success:
		AudioManager.play_puzzle_complete()
		_save_clear_time()

	await get_tree().create_timer(RESULT_DELAY).timeout

	if not is_inside_tree():
		return

	test_finished.emit(success)


## Saves the clear time through the shared Session -> GameAPI path.
func _save_clear_time() -> void:
	if _start_msec <= 0:
		return
	var clear_time := maxf(
		float(Time.get_ticks_msec() - _start_msec) / 1000.0, 0.001
	)
	_start_msec = 0
	var saved := Session.record_puzzle_clear(clear_time)
	print("CHIMP MEMORY TEST clear time: ", clear_time, "s (saved=", saved, ")")
	if saved and Session.is_logged_in():
		GameAPI.save_progress()
