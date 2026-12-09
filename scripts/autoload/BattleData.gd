extends Node

var enemy = null
var enemy_name := ""
var enemy_type := ""
var boss_id := ""
var boss_battle_scale := Vector2.ZERO
var boss_battle_position := Vector2.ZERO
var enemy_level := 1
var enemy_sprite_frames: SpriteFrames
var enemy_sprite_frames_type := ""
var enemy_defeat_lines: PackedStringArray = []

var enemy_hp := 20
var enemy_damage := 10
var enemy_exp_reward := 25
var enemy_gold_reward := 8
var enemy_score_reward := 10

var enemy_defeated := false
var kill_counted := false
var enemy_is_dungeon := false
## Gold waiting to be dropped once the dungeon scene is back (battles stash it).
var pending_gold_drop := 0
var pending_gold_drop_position := Vector2.ZERO

var return_position := Vector2.ZERO
var return_scene := ""
var current_floor_path := ""
var returning_from_battle := false
var enemy_instance_id := 0
var room_enemy_snapshot: Array[Dictionary] = []
var battle_return_grace_until_msec := 0
var battle_overlay_active := false


func reset_runtime_state() -> void:
	enemy = null
	enemy_name = ""
	enemy_type = ""
	boss_id = ""
	boss_battle_scale = Vector2.ZERO
	boss_battle_position = Vector2.ZERO
	enemy_level = 1
	enemy_sprite_frames = null
	enemy_sprite_frames_type = ""
	enemy_defeat_lines = []

	enemy_hp = 20
	enemy_damage = 10
	enemy_exp_reward = 25
	enemy_gold_reward = 8
	enemy_score_reward = 10

	enemy_defeated = false
	kill_counted = false
	enemy_is_dungeon = false
	pending_gold_drop = 0
	pending_gold_drop_position = Vector2.ZERO

	return_position = Vector2.ZERO
	return_scene = ""
	current_floor_path = ""
	returning_from_battle = false
	enemy_instance_id = 0
	room_enemy_snapshot.clear()
	battle_return_grace_until_msec = 0
	battle_overlay_active = false

	if has_meta("enemy_spawn_id"):
		remove_meta("enemy_spawn_id")
