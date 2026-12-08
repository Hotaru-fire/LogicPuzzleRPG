extends Control
## Rune Combo puzzle attack, used as a child of enemy_battle.tscn.
## The player repeats a sequence of arrow runes before the timer runs out.
## Clear times are saved through Session.record_puzzle_clear(), the same
## function every other puzzle uses, which persists into player_puzzle_stats.

signal combo_finished(multiplier: float, clear_time: float, cleared: bool)

## When true the sequence is shown for a moment, then hidden.
@export var memory_mode := false
## How long the sequence stays visible in memory mode.
@export var memory_preview_time := 1.5

const ARROWS := {
	"up": "↑",
	"down": "↓",
	"left": "←",
	"right": "→",
}
const DIRECTIONS: Array[String] = ["up", "down", "left", "right"]

var _sequence: Array[String] = []
var _arrow_labels: Array[Label] = []
var _progress := 0
var _input_allowed := false
var _finished := false
var _timed_out := false
var _time_limit := 10.0
var _start_msec := 0
var _clear_time := 0.0
var _puzzle_id := ""

@onready var _arrow_row: HBoxContainer = $Panel/VBox/ArrowRow
@onready var _timer_bar: ProgressBar = $Panel/VBox/TimerBar
@onready var _prompt: Label = $Panel/VBox/Prompt
@onready var _combo_timer: Timer = $ComboTimer


func _ready() -> void:
	visible = false
	_combo_timer.timeout.connect(_on_timer_timeout)


## Entry point used by enemy_battle.gd.
func start(length: int, time_limit: float, puzzle_id: String) -> void:
	_puzzle_id = puzzle_id
	_time_limit = maxf(time_limit, 0.5)
	_sequence = _generate_sequence(clampi(length, 1, 12))
	_progress = 0
	_finished = false
	_timed_out = false
	_input_allowed = false
	_clear_time = 0.0

	_build_arrow_labels()
	_timer_bar.max_value = _time_limit
	_timer_bar.value = _time_limit
	_combo_timer.wait_time = _time_limit
	_combo_timer.one_shot = true
	visible = true
	_prompt.text = "RUNE COMBO"

	if memory_mode:
		_prompt.text = "Memorize the runes..."
		_set_arrows_visible(true)
		await get_tree().create_timer(memory_preview_time).timeout
		if not is_inside_tree():
			return
		_set_arrows_visible(false)
	else:
		_set_arrows_visible(true)

	if not is_inside_tree():
		return
	_prompt.text = "Repeat the runes! (0/%d)" % _sequence.size()
	_input_allowed = true
	_start_msec = Time.get_ticks_msec()
	_combo_timer.start()


func _process(_delta: float) -> void:
	if _input_allowed and not _combo_timer.is_stopped():
		_timer_bar.value = _combo_timer.time_left


func _input(event: InputEvent) -> void:
	if not _input_allowed or _finished:
		return

	var direction := ""
	if event.is_action_pressed("ui_up"):
		direction = "up"
	elif event.is_action_pressed("ui_down"):
		direction = "down"
	elif event.is_action_pressed("ui_left"):
		direction = "left"
	elif event.is_action_pressed("ui_right"):
		direction = "right"
	if direction.is_empty():
		return

	get_viewport().set_input_as_handled()
	_handle_direction(direction)


func _handle_direction(direction: String) -> void:
	if direction == _sequence[_progress]:
		if _progress < _arrow_labels.size():
			var label := _arrow_labels[_progress]
			label.visible = true
			label.add_theme_color_override(
				"font_color", Color(0.55, 1.0, 0.55)
			)
		_progress += 1
		AudioManager.play_sfx(&"ui_click", -6.0, 0.03)
		if _progress >= _sequence.size():
			_clear_time = _elapsed_seconds()
			_finish(true)
		else:
			_prompt.text = "Repeat the runes! (%d/%d)" % [
				_progress, _sequence.size()
			]
	else:
		AudioManager.play_sfx(&"ui_error", -4.0)
		_finish(false)


func _on_timer_timeout() -> void:
	_timed_out = true
	_finish(false)


func _finish(cleared: bool) -> void:
	if _finished:
		return
	_finished = true
	_input_allowed = false
	var remaining := _combo_timer.time_left
	_combo_timer.stop()
	if _clear_time <= 0.0:
		_clear_time = _elapsed_seconds()

	var multiplier := 0.0
	if cleared:
		multiplier = 1.5 if remaining > _time_limit * 0.5 else 1.0
		var saved := Session.record_puzzle_clear(_clear_time)
		print(
			"RUNE COMBO [", _puzzle_id, "] cleared in ", _clear_time,
			"s (saved=", saved, ", multiplier=", multiplier, ")"
		)
		if saved and Session.is_logged_in():
			GameAPI.save_progress()
	else:
		# Timeouts with at least half the runes done still chip the enemy.
		if _timed_out and _progress * 2 >= _sequence.size():
			multiplier = 0.5
		print(
			"RUNE COMBO [", _puzzle_id, "] failed after ", _clear_time,
			"s; progress=", _progress, "/", _sequence.size(),
			" timed_out=", _timed_out
		)

	_prompt.text = "CLEARED!" if cleared else "FAILED!"
	combo_finished.emit(multiplier, _clear_time, cleared)
	queue_free()


func _generate_sequence(length: int) -> Array[String]:
	var sequence: Array[String] = []
	for _index in length:
		sequence.append(DIRECTIONS[randi() % DIRECTIONS.size()])
	return sequence


func _build_arrow_labels() -> void:
	for child in _arrow_row.get_children():
		child.queue_free()
	_arrow_labels.clear()

	for direction in _sequence:
		var label := Label.new()
		label.text = ARROWS[direction]
		label.add_theme_font_size_override("font_size", 38)
		label.add_theme_color_override(
			"font_color", Color(0.95, 0.85, 0.6)
		)
		_arrow_row.add_child(label)
		_arrow_labels.append(label)


func _set_arrows_visible(value: bool) -> void:
	for label in _arrow_labels:
		if is_instance_valid(label):
			label.visible = value


func _elapsed_seconds() -> float:
	return float(Time.get_ticks_msec() - _start_msec) / 1000.0
