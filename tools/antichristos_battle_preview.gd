extends Node
## Dev preview: configures Antichristos Petros Kapunis' battle data before
## the child enemy_battle scene enters the tree, so running this scene fights
## him instead of the default Minotaur.
##
## _enter_tree runs top-down (parent first), which is why the data is set
## here instead of in _ready.

## Pick the hero to play as from the Inspector before running the scene.
@export_enum("Knight", "Mage", "Archer") var playable_character := 0

const CHARACTER_IDS := [1, 2, 4]
const CHARACTER_NAMES := ["Knight", "Mage", "Archer"]


func _enter_tree() -> void:
	var choice := clampi(playable_character, 0, CHARACTER_IDS.size() - 1)
	PlayerData.selected_character = CHARACTER_IDS[choice]
	Session.selected_character = CHARACTER_NAMES[choice]

	BattleData.enemy_type = "boss"
	BattleData.boss_id = "antichristos"
	BattleData.enemy_name = "Antichristos Petros Kapunis"
	BattleData.enemy_level = 10
	BattleData.enemy_hp = 360
	BattleData.enemy_damage = 22
	BattleData.enemy_exp_reward = 400
	BattleData.enemy_gold_reward = 250
	BattleData.enemy_score_reward = 400
	BattleData.boss_battle_scale = Vector2.ZERO
	BattleData.boss_battle_position = Vector2.ZERO
	BattleData.enemy_sprite_frames = load(
		"res://resources/mobs/Antichristos.tres"
	)
	BattleData.enemy_sprite_frames_type = "boss"
	BattleData.enemy_defeat_lines = PackedStringArray([
		"My god... why is the light so quiet?",
	])
	BattleData.enemy_defeated = false
	BattleData.kill_counted = false
	BattleData.enemy_is_dungeon = false
	BattleData.returning_from_battle = false
	BattleData.return_scene = (
		"res://scenes/maps/levels/Floor 2/rooms/room_g.tscn"
	)
	BattleData.return_position = Vector2(928, 420)
