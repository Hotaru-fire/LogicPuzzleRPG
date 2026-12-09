extends Node
## Dev preview: configures Nick Beelzebub's battle data before the child
## enemy_battle scene enters the tree, so running this scene fights Nick
## instead of the default Minotaur.
##
## _enter_tree runs top-down (parent first), which is why the data is set
## here instead of in _ready.


func _enter_tree() -> void:
	BattleData.enemy_type = "boss"
	BattleData.boss_id = "beelzebub"
	BattleData.enemy_name = "Nick Beelzebub"
	BattleData.enemy_level = 10
	BattleData.enemy_hp = 650
	BattleData.enemy_damage = 5
	BattleData.enemy_exp_reward = 1500
	BattleData.enemy_gold_reward = 900
	BattleData.enemy_score_reward = 2500
	BattleData.boss_battle_scale = Vector2.ZERO
	BattleData.boss_battle_position = Vector2.ZERO
	BattleData.enemy_sprite_frames = load(
		"res://resources/mobs/NickBeelzebub.tres"
	)
	BattleData.enemy_sprite_frames_type = "boss"
	BattleData.enemy_defeat_lines = PackedStringArray([
		"This is not over, hero. I am not dying in this sanctum.",
	])
	BattleData.enemy_defeated = false
	BattleData.kill_counted = false
	BattleData.enemy_is_dungeon = false
	BattleData.returning_from_battle = false
	BattleData.return_scene = (
		"res://scenes/maps/levels/Floor 2/rooms/room_h.tscn"
	)
	BattleData.return_position = Vector2(552, 552)
