extends Node

func _ready() -> void:
	var bad := 0
	for dir in ["res://scenes", "res://scripts", "res://resources"]:
		for f in _walk(dir):
			if f.contains(".tmp") or f.contains("willosuna"):
				continue
			if f.ends_with(".tscn") or f.ends_with(".gd") or f.ends_with(".tres"):
				var r := load(f)
				if r == null:
					print("LOAD FAIL: ", f); bad += 1
	print("static load failures: ", bad)

	var packed := load("res://scenes/maps/levels/Floor 1/current_level.tscn") as PackedScene
	var level := packed.instantiate()
	get_tree().root.add_child.call_deferred(level)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().current_scene = level
	await get_tree().create_timer(1.5).timeout
	var mgr := get_tree().get_first_node_in_group("dungeon_manager")
	print("manager: ", mgr != null)
	for rid in ["room_d", "room_e", "room_f", "room_g", "room_h"]:
		await mgr.load_floor("res://scenes/maps/levels/Floor 2/rooms/%s.tscn" % rid, true, ^"DungeonSpawn")
		await get_tree().create_timer(0.8).timeout
		var enemies := get_tree().get_nodes_in_group("enemies").size()
		var player := level.get_node("player") as Node2D
		var spawn := mgr.current_floor.get_node("DungeonSpawn") as Node2D
		print(rid, " enemies=", enemies, " player_at_spawn=", player.global_position.distance_to(spawn.global_position) < 40.0, " music=", AudioManager.current_music())
	await mgr.load_floor("res://scenes/maps/levels/Floor 1/rooms/room_a.tscn", true, ^"DungeonSpawn")
	await get_tree().create_timer(0.8).timeout
	print("room_a loaded from Floor 1/rooms")
	# return trip to Floor 2 hub using the new return markers
	for k in ["D", "E", "F", "G"]:
		await mgr.load_floor("res://scenes/maps/levels/Floor 2/dungeon_2_floor.tscn", true, NodePath("Room%sReturn" % k))
		await get_tree().create_timer(0.3).timeout
		var p := (level.get_node("player") as Node2D).global_position
		print("return marker Room", k, " -> player at ", p)
	get_tree().quit()


func _walk(dir: String) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	if d == null: return out
	for sub in d.get_directories():
		out.append_array(_walk(dir + "/" + sub))
	for f in d.get_files():
		out.append(dir + "/" + f)
	return out
