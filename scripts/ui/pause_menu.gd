extends Control

const SettingsDialog := preload("res://scripts/ui/settings_dialog.gd")

var _settings_dialog: Control


func _ready() -> void:
	var settings_button := get_node_or_null("VBoxContainer2/SettingsButton") as Button
	if settings_button != null:
		settings_button.pressed.connect(_open_settings)


func _open_settings() -> void:
	if _settings_dialog == null or not is_instance_valid(_settings_dialog):
		_settings_dialog = SettingsDialog.new()
		_settings_dialog.visible = false
		get_parent().add_child(_settings_dialog)
		_settings_dialog.closed.connect(func() -> void: show())
	hide()
	_settings_dialog.show()


func _input(event):
	if (
		event.is_action_pressed("pause_game")
		and not event.is_echo()
		and not SceneTransition.transition_in_progress
	):
		get_tree().paused = !get_tree().paused
		visible = get_tree().paused
		if _settings_dialog != null and is_instance_valid(_settings_dialog):
			_settings_dialog.hide()
		AudioManager.play_sfx(&"pause_open" if visible else &"pause_close")

func save_game():
	print("SAVE FUNCTION STARTED")
	print("CURRENT SCENE: ", get_tree().current_scene.name)
	print("CURRENT SCENE PATH: ", get_tree().current_scene.scene_file_path)

	var player = get_tree().current_scene.get_node("player")
	
	print("PLAYER FOUND: ", player)

	var save_data = {
		"player_position_x": player.position.x,
		"player_position_y": player.position.y,
		"hp": player.hp,
		"mana": player.mana,
		"character": PlayerData.selected_character,
		"scene": get_tree().current_scene.scene_file_path,
		"player_name": PlayerData.player_name,
	}

	var file = FileAccess.open("user://savegame.json", FileAccess.WRITE)

	if file == null:
		return

	file.store_string(JSON.stringify(save_data))

	print("SAVE FILE CREATED")
	print("SAVE DATA: ", save_data)

func _on_save_quit_button_pressed():
	save_game()
	Session.stop_gameplay_time()

	if Session.is_logged_in():
		if GameAPI.save_progress():
			var response: Array = await GameAPI.response_received
			while str(response[2].get("action", "")) != "save_progress":
				response = await GameAPI.response_received

			if bool(response[0]):
				print("DATABASE SAVE COMPLETED: ", response[1])
			else:
				push_error("DATABASE SAVE FAILED: " + str(response[1]))
		else:
			push_error("DATABASE SAVE COULD NOT BE STARTED.")

	get_tree().paused = false
	visible = false
	get_tree().change_scene_to_file("res://scenes/main/MainMenu.tscn")


func _on_resume_button_pressed() -> void:
	get_tree().paused = false
	visible = false
