extends Node
## Autoload "Floor2Objectives". Reuses the persistent objective panel in
## current_level.tscn and shows Floor 2 objectives + control hints there.
## Floor 1 keeps its original Minotaur trial list. The dungeon-level footer
## at the bottom of the panel is shared and always visible.

const FLOOR2_DIR := "res://scenes/maps/levels/Floor 2/"
const FLOOR3_DIR := "res://scenes/maps/levels/Floor 3/"
const HELL_LAYER := FLOOR3_DIR + "hellboss_layer.tscn"
const ENTRY_MAP := FLOOR2_DIR + "dungeon_2_floor.tscn"
const ROOM_D := FLOOR2_DIR + "rooms/room_d.tscn"
const ROOM_E := FLOOR2_DIR + "rooms/room_e.tscn"
const ROOM_F := FLOOR2_DIR + "rooms/room_f.tscn"
const ROOM_G := FLOOR2_DIR + "rooms/room_g.tscn"
const ROOM_H := FLOOR2_DIR + "rooms/room_h.tscn"

var _panel: PanelContainer
var _floor1_nodes: Array[Control] = []
var _title: Label
var _lines: Array[Label] = []
var _progress: Label
var _hint: Label
var _orc_objective_label: Label
var _in_floor2 := false
var _last_key := ""


func _process(_delta: float) -> void:
	if not is_instance_valid(_panel):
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
	var is_floor2 := (
		path.begins_with(FLOOR2_DIR) or path.begins_with(FLOOR3_DIR)
	)

	if is_floor2 != _in_floor2:
		_in_floor2 = is_floor2
		for node in _floor1_nodes:
			if is_instance_valid(node):
				node.visible = not is_floor2
		if _title != null:
			_title.visible = is_floor2
		if _progress != null:
			_progress.visible = is_floor2
		if _hint != null:
			_hint.visible = is_floor2
		if not is_floor2:
			for line in _lines:
				if is_instance_valid(line):
					line.visible = false
		_last_key = ""
	if not is_floor2:
		_update_floor1_orc_objective()
		return

	var data := _build_objectives(path)
	var key := path + "|" + str(data["lines"]) + "|" + str(data["hint"])
	if key == _last_key:
		return
	_last_key = key
	_render(data)


func _reset_refs() -> void:
	_panel = null
	_floor1_nodes.clear()
	_title = null
	_lines.clear()
	_progress = null
	_hint = null
	_orc_objective_label = null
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
	var box := panel.get_node_or_null("VBoxContainer") as VBoxContainer
	if box == null:
		return

	_floor1_nodes.clear()
	for node_name in [
		"TitleLabel",
		"Trial1Label",
		"Trial2Label",
		"Trial3Label",
		"OrcObjectiveLabel",
		"ProgressLabel",
	]:
		var control := box.get_node_or_null(str(node_name)) as Control
		if control != null:
			_floor1_nodes.append(control)

	_orc_objective_label = box.get_node_or_null("OrcObjectiveLabel") as Label
	_title = box.get_node_or_null("Floor2TitleLabel") as Label
	_progress = box.get_node_or_null("Floor2ProgressLabel") as Label
	_hint = box.get_node_or_null("HintLabel") as Label
	_lines.clear()
	for i in range(1, 5):
		var line := box.get_node_or_null("ObjectiveLine%dLabel" % i) as Label
		if line != null:
			_lines.append(line)

	if _title == null or _progress == null or _hint == null or _lines.size() < 4:
		push_error("Objective panel is missing Floor 2 objective labels.")
		return

	_panel = panel


## Floor 1's shared orc objective, kept in the same panel as the trials.
func _update_floor1_orc_objective() -> void:
	if not is_instance_valid(_orc_objective_label):
		return
	var kills := Session.get_orc_kills("floor1")
	var target := Session.ORC_OBJECTIVE_TARGET
	_orc_objective_label.text = "%s Defeat %d orcs (%d/%d)" % [
		_mark(kills >= target),
		target,
		mini(kills, target),
		target,
	]


func _build_objectives(path: String) -> Dictionary:
	var d := Session.cleared_spawns.has("f2_room_d_puzzle")
	var e := Session.cleared_spawns.has("f2_room_e_puzzle")
	var f := Session.cleared_spawns.has("f2_room_f_puzzle")
	var boss := PlayerData.saved_boss_completed or Session.bosses_killed > 0
	var antichristos := Session.cleared_spawns.has("f2_antichristos_defeated")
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
				_orc_line("room_d"),
			]
			hint = "Walk into a crate to push it. A plate lights up when a crate sits on it. Press F at the red lever to reset."
		ROOM_E:
			title = "Objective: Room E - Venom Cellar"
			lines = [
				_mark(e) + " Read the venom vial clues",
				_mark(e) + " Pull the vials in safe order: Green → Blue → Purple → Yellow → Red",
				_mark(e) + " Open the door to Room F",
				_orc_line("room_e"),
			]
			hint = "Press Tab (or K) to open the venom vial panel; Tab again or X to close. Click a vial or press F beside it. A wrong vial poisons you and restarts. Disabled once solved."
		ROOM_F:
			title = "Objective: Room F - Ember Forge"
			lines = [
				_mark(f) + " Rotate mirrors to aim the beam",
				_mark(f) + " Guide the light to the target crystal",
				_mark(f) + " Open the door to the Gilded Vault",
				_orc_line("room_f"),
			]
			hint = "Press F at a mirror to turn it 90 degrees. The beam stops at walls, so line up every mirror between the emitter and the crystal."
		ROOM_G:
			title = "Objective: Gilded Vault"
			lines = [
				_mark(antichristos) + " Defeat Antichristos Petros Kapunis",
				_mark(antichristos) + " Open the way to the final sanctum",
			]
			hint = "Antichristos bars the sanctum door. Approach him to begin the trial."
		ROOM_H:
			title = "Objective: Sanctum of the Stolen Princess"
			lines = [
				_mark(Session.cleared_spawns.has("beelzebub_retreated")) + " Drive Nick Beelzebub back",
				_mark(false) + " Descend into the Hellboss Layer",
				_mark(Session.cleared_spawns.has("hellboss_defeated")) + " Defeat Nick Bielzabub and rescue the Princess",
			]
			hint = "Beelzebub revives once, rages when wounded and hides a bomb in his cups. Press P in battle to see the Priestess's skills."
		HELL_LAYER:
			title = "Objective: Hellboss Layer"
			lines = [
				_mark(Session.cleared_spawns.has("hellboss_defeated")) + " Defeat Nick Bielzabub",
				_mark(false) + " Rescue the Princess",
			]
			hint = "Casiphia resurrects Nick once and Porcillion's heat makes him hit harder. Press P for the Priestess panel."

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


## One objective line for a room's "defeat 10 orcs" counter.
func _orc_line(area_id: String) -> String:
	var target := Session.ORC_OBJECTIVE_TARGET
	var kills := Session.get_orc_kills(area_id)
	return "%s Defeat %d orcs (%d/%d)" % [
		_mark(kills >= target),
		target,
		mini(kills, target),
		target,
	]


func _render(data: Dictionary) -> void:
	if not is_instance_valid(_panel):
		_reset_refs()
		return

	var lines: Array = data["lines"]
	if _title != null:
		_title.text = str(data["title"])
	for i in _lines.size():
		var line_label := _lines[i]
		var has_line := i < lines.size()
		line_label.visible = has_line
		if has_line:
			line_label.text = lines[i]
	if _progress != null:
		_progress.text = str(data["progress"])
	if _hint != null:
		_hint.text = "Tip: " + str(data["hint"])
