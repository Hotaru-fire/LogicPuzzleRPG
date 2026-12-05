extends Node
## Autoload "Floor2Objectives". Reuses the persistent objective panel in
## current_level.tscn and shows Floor 2 objectives + control hints there.
## Floor 1 keeps its original Minotaur trial list.

const FLOOR2_DIR := "res://scenes/maps/levels/Floor 2/"
const ENTRY_MAP := FLOOR2_DIR + "dungeon_2_floor.tscn"
const ROOM_D := FLOOR2_DIR + "rooms/room_d.tscn"
const ROOM_E := FLOOR2_DIR + "rooms/room_e.tscn"
const ROOM_F := FLOOR2_DIR + "rooms/room_f.tscn"
const ROOM_G := FLOOR2_DIR + "rooms/room_g.tscn"
const LABEL_PREFIX := "Floor2Objective_"

var _panel: PanelContainer
var _box: VBoxContainer
var _originals: Array[Control] = []
var _dynamic: Array[Label] = []
var _in_floor2 := false
var _last_key := ""


func _process(_delta: float) -> void:
	if not is_instance_valid(_panel) or not is_instance_valid(_box):
		_reset_refs()
		_find_panel()
		if _panel == null:
			return

	var manager := get_tree().get_first_node_in_group("dungeon_manager")
	var floor_node: Node = null
	if manager != null:
		floor_node = manager.get("current_floor") as Node
	var path := ""
	if is_instance_valid(floor_node):
		path = floor_node.scene_file_path
	var is_floor2 := path.begins_with(FLOOR2_DIR)

	if is_floor2 != _in_floor2:
		_in_floor2 = is_floor2
		for original in _originals:
			if is_instance_valid(original):
				original.visible = not is_floor2
		_last_key = ""
	if not is_floor2:
		for label in _dynamic:
			if is_instance_valid(label):
				label.visible = false
		return

	var data := _build_objectives(path)
	var key := path + "|" + str(data["lines"]) + "|" + str(data["hint"])
	if key == _last_key:
		return
	_last_key = key
	_render(data)


func _reset_refs() -> void:
	_panel = null
	_box = null
	_originals.clear()
	_dynamic.clear()
	_in_floor2 = false
	_last_key = ""


func _find_panel() -> void:
	var manager := get_tree().get_first_node_in_group("dungeon_manager")
	if manager == null:
		return
	var panel := manager.get_parent().get_node_or_null(
		"MinotaurTrialsLayer/MarginContainer/MinotaurTrialsPanel"
	) as PanelContainer
	if panel == null:
		return
	_panel = panel
	_box = panel.get_node_or_null("VBoxContainer") as VBoxContainer
	if _box == null:
		_panel = null
		return
	_originals.clear()
	for name in ["TitleLabel", "Trial1Label", "Trial2Label", "Trial3Label", "ProgressLabel"]:
		var control := _box.get_node_or_null(str(name)) as Control
		if control != null:
			_originals.append(control)


func _build_objectives(path: String) -> Dictionary:
	var d := Session.cleared_spawns.has("f2_room_d_puzzle")
	var e := Session.cleared_spawns.has("f2_room_e_puzzle")
	var f := Session.cleared_spawns.has("f2_room_f_puzzle")
	var boss := PlayerData.saved_boss_completed or Session.bosses_killed > 0
	var title := "Objective: Floor 2"
	var lines: Array[String] = []
	var hint := "Follow the doors deeper into the dungeon."

	match path:
		ENTRY_MAP:
			title = "Objective: Defeat the Minotaur"
			lines = [
				_mark(boss) + " Defeat the Minotaur",
			]
			hint = "The Minotaur guards this floor. Attack it to complete Floor 2."
		ROOM_D:
			title = "Objective: Room D - Stone Weight"
			lines = [
				_mark(d) + " Push all 3 crates onto the blue plates",
				_mark(d) + " Open the door to Room E",
			]
			hint = "Walk into a crate to push it. A plate lights up when a crate sits on it. Press F at the red lever to reset."
		ROOM_E:
			title = "Objective: Room E - Venom Cellar"
			lines = [
				_mark(e) + " Read the venom vial clues",
				_mark(e) + " Pull the vials in the safe order",
				_mark(e) + " Open the door to Room F",
			]
			hint = "Press F beside each vial. A wrong vial poisons you and restarts the sequence."
		ROOM_F:
			title = "Objective: Room F - Ember Forge"
			lines = [
				_mark(f) + " Rotate mirrors to aim the beam",
				_mark(f) + " Guide the light to the target crystal",
				_mark(f) + " Open the door to the Gilded Vault",
			]
			hint = "Press F at a mirror to turn it 90 degrees. The beam stops at walls, so line up every mirror between the emitter and the crystal."
		ROOM_G:
			title = "Objective: Gilded Vault"
			lines = [
				_mark(boss) + " Defeat the vault guardian",
				_mark(boss) + " Finish Floor 2",
			]
			hint = "Here you may attack. Defeat the guardian to complete Floor 2."

	var done := 0
	for line in lines:
		if line.begins_with("[x]"):
			done += 1
	var progress := "Progress: %d / %d" % [done, lines.size()]
	return {
		"title": title,
		"lines": lines,
		"progress": progress,
		"hint": hint,
	}


func _mark(complete: bool) -> String:
	return "[x]" if complete else "[ ]"


func _render(data: Dictionary) -> void:
	if not is_instance_valid(_box):
		_reset_refs()
		return

	for i in range(_dynamic.size() - 1, -1, -1):
		if not is_instance_valid(_dynamic[i]):
			_dynamic.remove_at(i)

	var lines: Array = data["lines"]
	var needed := lines.size() + 3
	while _dynamic.size() < needed:
		var label := Label.new()
		label.name = LABEL_PREFIX + str(_dynamic.size())
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.set("theme_override_colors/font_shadow_color", Color(0, 0, 0, 1))
		_box.add_child(label)
		_dynamic.append(label)

	for i in _dynamic.size():
		var label := _dynamic[i]
		if is_instance_valid(label):
			label.visible = i < needed

	if _dynamic.size() < needed:
		return

	var title_label := _dynamic[0]
	if is_instance_valid(title_label):
		title_label.text = str(data["title"])
	for i in lines.size():
		var line_label := _dynamic[i + 1]
		if is_instance_valid(line_label):
			line_label.text = lines[i]
	var progress_label := _dynamic[needed - 2]
	if is_instance_valid(progress_label):
		progress_label.text = str(data["progress"])
	var hint_label := _dynamic[needed - 1]
	if is_instance_valid(hint_label):
		hint_label.text = "Tip: " + str(data["hint"])
