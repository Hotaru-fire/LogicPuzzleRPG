extends Node
## Dev preview: configures the Minotaur's battle data before the child
## enemy_battle scene enters the tree.
##
## _enter_tree runs top-down (parent first), which is why the data is set
## here instead of in _ready.


func _enter_tree() -> void:
	BattleData.enemy_type = "boss"
	BattleData.boss_id = "minotaur"
	BattleData.enemy_name = "Juhantor, The Bison Guardian"
	BattleData.enemy_level = 10
	BattleData.enemy_hp = 260
	BattleData.enemy_damage = 28
	BattleData.enemy_exp_reward = 150
	BattleData.enemy_gold_reward = 80
	BattleData.enemy_score_reward = 120
	BattleData.boss_battle_scale = Vector2.ZERO
	BattleData.boss_battle_position = Vector2.ZERO
	BattleData.enemy_sprite_frames = load(
		"res://resources/mobs/Minotaur.tres"
	)
	BattleData.enemy_sprite_frames_type = "boss"
	BattleData.enemy_defeat_lines = PackedStringArray([
		"Impossible... the labyrinth has chosen you.",
	])
	BattleData.enemy_defeated = false
	BattleData.kill_counted = false
	BattleData.enemy_is_dungeon = false
	BattleData.returning_from_battle = false
	BattleData.return_scene = (
		"res://scenes/maps/levels/Floor 2/rooms/room_d.tscn"
	)
	BattleData.return_position = Vector2(552, 552)
