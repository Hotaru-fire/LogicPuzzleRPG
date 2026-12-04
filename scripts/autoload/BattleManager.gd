extends Node

signal battle_started
signal battle_ended(result: String)

const BATTLE_SCENE := preload("res://scenes/battle/enemy_battle.tscn")

var is_battle_active: bool = false
var _battle_instance: Node = null
var _stashed_scene: Node = null
var _stashed_scene_process_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT

func start_battle() -> bool:
	if is_battle_active:
		return false
	var tree := get_tree()
	var current_scene := tree.current_scene
	if current_scene == null:
		push_error("BattleManager: no current scene to start battle from.")
		return false

	# Stash the map scene instead of freeing it so puzzle/enemy/spawn state is preserved.
	is_battle_active = true
	BattleData.battle_overlay_active = true
	_stashed_scene = current_scene
	_stashed_scene_process_mode = current_scene.process_mode
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	tree.root.remove_child(current_scene)

	_battle_instance = BATTLE_SCENE.instantiate()
	_battle_instance.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(_battle_instance)
	tree.current_scene = _battle_instance

	battle_started.emit()
	return true


func end_battle(result: String) -> void:
	if not is_battle_active:
		return
	is_battle_active = false
	BattleData.battle_overlay_active = false

	var tree := get_tree()
	var battle_scene := tree.current_scene
	if is_instance_valid(battle_scene) and battle_scene == _battle_instance:
		tree.root.remove_child(battle_scene)
		battle_scene.queue_free()
	elif is_instance_valid(_battle_instance):
		if _battle_instance.get_parent() != null:
			_battle_instance.get_parent().remove_child(_battle_instance)
		_battle_instance.queue_free()
	_battle_instance = null

	if is_instance_valid(_stashed_scene):
		tree.root.add_child(_stashed_scene)
		tree.current_scene = _stashed_scene
		_stashed_scene.process_mode = _stashed_scene_process_mode

	if result == "win":
		_apply_win_result()
	elif result == "run":
		_reset_engaged_enemy()

	_stashed_scene = null
	_stashed_scene_process_mode = Node.PROCESS_MODE_INHERIT

	BattleData.battle_return_grace_until_msec = Time.get_ticks_msec() + 2000
	battle_ended.emit(result)

	# Save after returning to the map scene. Never save while battle scene is active.
	if result in ["win", "run"] and Session.is_logged_in():
		GameAPI.save_progress()


func _apply_win_result() -> void:
	var engaged: Node = BattleData.enemy as Node
	var instance_id: int = int(BattleData.enemy_instance_id)
	var removed := false
	if is_instance_valid(engaged):
		removed = true
		engaged.queue_free()
	elif instance_id != 0:
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node) and node.get_instance_id() == instance_id:
				removed = true
				node.queue_free()
				break

	if removed and BattleData.enemy_is_dungeon:
		var dm: Node = get_tree().get_first_node_in_group("dungeon_manager")
		if dm != null and dm.has_method("mark_enemy_removed_for_battle_win"):
			dm.call("mark_enemy_removed_for_battle_win")

	BattleData.enemy = null
	BattleData.enemy_instance_id = 0
	BattleData.room_enemy_snapshot.clear()


func _reset_engaged_enemy() -> void:
	var engaged: Node = BattleData.enemy as Node
	if is_instance_valid(engaged):
		engaged.set("battle_started", false)
	BattleData.enemy = null
	BattleData.enemy_instance_id = 0
	BattleData.room_enemy_snapshot.clear()
