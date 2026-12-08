extends Control

signal dialogue_finished

const CHARS_PER_SECOND := 40.0
const PRIESTESS_FONT_SCALE := 1.5
const BOLD_EMBOLDEN := 0.6

@onready var panel: Control = %PanelContainer
@onready var name_label: Label = %NameLabel
@onready var text_label = %DialogueText   # works for Label or RichTextLabel
@onready var click_hint: Label = %ClickHintLabel

var _lines: Array = []
var _index := 0
var _tween: Tween
var _typing := false
var _active := false
var _base_name_font_size := 20
var _base_text_font_size := 16


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep working while the game is paused
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.hide()
	click_hint.hide()
	_base_name_font_size = name_label.get_theme_font_size("font_size")
	_base_text_font_size = text_label.get_theme_font_size("normal_font_size")


# lines: Array of Dictionaries, e.g.
# [{"speaker": "Priestess", "text": "Hello!", "portrait": "res://art/priestess.png"}]
func start(lines: Array) -> void:
	if lines.is_empty() or _active:
		return
	_lines = lines
	_index = 0
	_active = true
	show()
	panel.show()
	get_tree().paused = true
	_show_line()


func _show_line() -> void:
	var line: Dictionary = _lines[_index]
	name_label.text = line.get("speaker", "")
	_apply_speaker_style(str(line.get("speaker", "")))

	var text: String = line.get("text", "")
	text_label.text = text
	text_label.visible_ratio = 0.0
	click_hint.hide()
	_typing = true
	AudioManager.play_sfx(&"dialogue_blip", -8.0, 0.15)

	if _tween:
		_tween.kill()
	_tween = create_tween()
	var duration: float = max(text.length() / CHARS_PER_SECOND, 0.05)
	_tween.tween_property(text_label, "visible_ratio", 1.0, duration)
	_tween.finished.connect(_on_typing_done)


func _on_typing_done() -> void:
	_typing = false
	click_hint.show()


## The Priestess's name is bold and her text is bigger. Every other speaker
## keeps the normal DialogueBox styling.
func _apply_speaker_style(speaker: String) -> void:
	var is_priestess := speaker.to_lower().contains("priestess")
	if not is_priestess:
		name_label.remove_theme_font_override("font")
		name_label.remove_theme_font_size_override("font_size")
		text_label.remove_theme_font_override("normal_font")
		text_label.remove_theme_font_size_override("normal_font_size")
		return

	var name_bold := FontVariation.new()
	name_bold.base_font = name_label.get_theme_font("font")
	name_bold.variation_embolden = BOLD_EMBOLDEN
	name_label.add_theme_font_override("font", name_bold)
	name_label.add_theme_font_size_override(
		"font_size", int(round(_base_name_font_size * PRIESTESS_FONT_SCALE))
	)

	text_label.remove_theme_font_override("normal_font")
	text_label.add_theme_font_size_override(
		"normal_font_size",
		int(round(_base_text_font_size * PRIESTESS_FONT_SCALE))
	)


# Clicking anywhere on the screen continues the dialogue. Handled in _input
# so the click works even over the dialogue panel itself.
func _input(event: InputEvent) -> void:
	if not _active:
		return
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		get_viewport().set_input_as_handled()
		_advance_dialogue()


func _unhandled_input(event: InputEvent) -> void:
	if not _active or not event.is_action_pressed("ui_accept"):
		return
	get_viewport().set_input_as_handled()
	_advance_dialogue()


func _advance_dialogue() -> void:
	if not _active:
		return
	if _typing:
		# First press: finish the current line instantly
		_tween.kill()
		text_label.visible_ratio = 1.0
		_on_typing_done()
	else:
		# Second press: go to the next line, or close
		_index += 1
		if _index >= _lines.size():
			_close()
		else:
			_show_line()


func _close() -> void:
	_active = false
	click_hint.hide()
	panel.hide()
	get_tree().paused = false
	dialogue_finished.emit()
