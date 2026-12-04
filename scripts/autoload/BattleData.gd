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

var enemy_hp := 20
var enemy_damage := 10
var enemy_exp_reward := 25
var enemy_gold_reward := 8
var enemy_score_reward := 10

var enemy_defeated := false
var kill_counted := false
var enemy_is_dungeon := false

var return_position := Vector2.ZERO
var return_scene := ""
var current_floor_path := ""
var returning_from_battle := false
var enemy_instance_id := 0
var room_enemy_snapshot: Array[Dictionary] = []
var battle_return_grace_until_msec := 0
var battle_overlay_active := false
