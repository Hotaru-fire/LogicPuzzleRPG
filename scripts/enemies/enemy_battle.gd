extends Node2D

@export var boss_battle_scale := Vector2(6, 6)
@export var boss_battle_position := Vector2(924, 182)

## Antichristos only. Leave this at (0, 0) to keep him at the regular
## Enemy/AnimatedSprite2D position. Set another value to override it with
## absolute battle-scene coordinates (X goes right, Y goes down).
@export var antichristos_battle_position := Vector2.ZERO

var _base_enemy_scale := Vector2.ONE
var _base_enemy_position := Vector2.ZERO
const MEMORY_PUZZLE_SCENE = preload("res://scenes/battle/MemoryPuzzle.tscn")
const MAGIC_CUP_PUZZLE_SCENE = preload("res://scenes/battle/MagicCupPuzzle.tscn")
const RUNE_COMBO_SCENE = preload("res://scenes/battle/RuneCombo.tscn")
const STYLED_PROJECTILE_SCENE = preload("res://scenes/battle/StyledProjectile.tscn")
const FIRE_AURA_SCRIPT = preload("res://scripts/effects/fire_aura.gd")
const DIALOGUE_BOX_SCENE = preload("res://scenes/dialogue/DialogueBox.tscn")
const ENEMY_SPRITE_FRAMES: Dictionary[String, SpriteFrames] = {
	"goblin": preload("res://resources/mobs/Goblin.tres"),
	"orc": preload("res://resources/mobs/orc.tres"),
	"boss": preload("res://resources/mobs/Minotaur.tres")
}

const MELEE_CHARACTERS := [1]  # 1 = Knight
const DASH_SPEED := 600.0
const PROJECTILE_RELEASE_FRAME := {2: 3, 3: 3, 4: 3}
const PROJECTILE_SCENES := {
	2: preload("res://scenes/battle/MageProjectile.tscn"),
	3: preload("res://scenes/battle/MageProjectile.tscn"),  # Rogue placeholder
	4: preload("res://scenes/battle/ArrowProjectile.tscn"),
}

# How far left of the enemy sprite's center the Knight stops / projectiles land.
# Empty space left between the Knight and the enemy when he stops.
@export var melee_gap := 20.0
@export var projectile_hit_offset := 60.0

# Turns the Puzzle Skill stays on cooldown after being used.
const SKILL_COOLDOWN_TURNS := 2

# Turns the Ultimate attack stays on cooldown after being used.
const ULTIMATE_COOLDOWN_TURNS := 3
# The Ultimate starts the battle on a 2-turn cooldown.
const ULTIMATE_STARTING_COOLDOWN := 2

# Each escape attempt has this chance to succeed. A failed attempt uses the turn.
const RUN_SUCCESS_CHANCE := 0.5

# Brief invulnerability after the hero is hit.
const PLAYER_INVULNERABLE_MSEC := 250
## Bosses hit this much harder now that players asked for a challenge.
const BOSS_DAMAGE_MULTIPLIER := 1.5

# Faster puzzle clears have a higher chance to boost the follow-up attack.
const PUZZLE_SPEED_BONUS_MIN_CHANCE := 0.2
const PUZZLE_SPEED_BONUS_MAX_CHANCE := 0.8
const PUZZLE_SPEED_BONUS_MULTIPLIER := 1.75

# Visual identity for the Ultimate: gold energy, screen flashes, and sparks.
const ULTIMATE_COLOR := Color(1.0, 0.82, 0.28)
const ULTIMATE_FONT = preload("res://assets/fonts/upheaval/upheavtt.ttf")

# true = enemy dashes to the player, false = enemy fires a projectile
const ENEMY_IS_MELEE := {
	"goblin": true,
	"orc": true,
	"boss": false,
}

const ENEMY_PROJECTILE_SCENE := preload("res://scenes/battle/MageProjectile.tscn")  # placeholder
const ENEMY_DASH_SPEED := 1000.0

# Antichristos mutters about the god he believes is the only true one.
const ANTICHRISTOS_TURN_LINES := [
	"Mmm... my god is the true god... the rest are echoes.",
	"Do you hear him? He speaks in the spaces between...",
	"Every breath you take is heresy...",
	"He promised me a crown of stars...",
	"He says the other gods are thieves wearing stolen faces...",
	"When the sanctum opens, he will eat the false heaven...",
	"You cannot kill a truth...",
	"Kneel. It is easier than thinking.",
]

const ANTICHRISTOS_RAGE_LINES := [
	"Yes... YES... feed the flame of my rage!",
	"My god answers... he heals what you break!",
	"Another wound... another prayer answered!",
	"Do you see? He loves me!",
]

const ANTICHRISTOS_HURT_LINES := [
	"Blasphemer! You cannot cut the truth!",
	"My god... why is the light so quiet?",
	"Lies... your weapons are lies...",
]

const ANTICHRISTOS_PHASE2_LINES := [
	"Enough! My god will not be mocked by dust!",
	"I feel him inside my chest... he is waking!",
	"The mask of patience is gone. Behold the true flame!",
]

# Antichristos rotates through his own litany of counterattacks instead of
# the generic boss volley. "lances" extra spectral spears accompany each one.
const ANTICHRISTOS_ATTACKS := [
	{
		"name": "PROFANE LANCE",
		"line": "Kneel before the one true god...",
		"lances": 0,
	},
	{
		"name": "TRIAD OF IDOLS",
		"line": "Three false faces... and three spears.",
		"lances": 2,
	},
	{
		"name": "CROWN OF STARS",
		"line": "He crowns me with falling stars!",
		"lances": 3,
	},
	{
		"name": "MARTYR'S WRATH",
		"line": "Every wound is a hymn! Sing with me!",
		"lances": 4,
	},
]

# Nick Bielzabub: the final boss of the Hellboss Layer. He is vain, loud and
# utterly convinced the catwalk belongs to him. His two girlfriends back him up.
const HELLBOSS_INTRO_LINES := [
	"Welcome to MY catwalk, little hero. The lighting is exquisite, no?",
	"I am Nick Bielzabub, Lord of the Catwalk, and Hell is my runway.",
	"You came for the Princess? She is in the VIP lounge. You are not on the list.",
]
const HELLBOSS_TURN_LINES := [
	"Watch the hips. Everyone watches the hips.",
	"Strike a pose, darling. It may be your last.",
	"Hell applauds only the beautiful.",
	"Do you know how long it took me to get this silhouette?",
	"The runway is mine. The Princess is mine. The encore is mine.",
]
const HELLBOSS_HURT_LINES := [
	"Careful! This face is insured.",
	"My costume! Do you know what this cost?",
	"Rude. Utterly rude.",
]
const HELLBOSS_PHASE2_LINES := [
	"Enough! Bring me my girlfriends' power!",
	"The catwalk is on fire tonight, darling!",
	"This is my FINAL look!",
]
const CASIPHIA_RESURRECT_LINES := [
	"Casiphia: Not today, darling. Love brings you back.",
	"Casiphia: Nicky, my sweet little demon, rise.",
	"Casiphia: Death is such a bad look on you.",
]
const PORCILLION_HEAT_LINES := [
	"Porcillion: Ohhh, hero... why is it so hot in here?",
	"Porcillion: I am in heat, and you are looking delicious.",
	"Porcillion: Come closer, little hero. I do not bite. Much.",
	"Porcillion: Nicky, may I keep this one?",
]
const GIRLFRIEND_FRAMES := {
	# Casiphia: the loving succubus who brings him back.
	"casiphia": preload("res://resources/mobs/Casiphia.tres"),
	# Porcillion: the red imp whose heat empowers him.
	"porcillion": preload("res://resources/mobs/Porcillion.tres"),
}
const HELLBOSS_MAX_HEAT := 5

## ---------------------------------------------------------------------------
## NICK BEELZEBUB, DEMON PRINCE OF THE SANCTUM
## He throws tridents, burns the arena and keeps the captured Princess as a
## bargaining chip. He revives at full HP once, and grows angrier every time
## he is wounded (the rage only lasts for his next turn).
## ---------------------------------------------------------------------------
const BEELZEBUB_INTRO_LINES := [
	"Ah... the hero, in MY sanctum. Did you bring flowers for the Princess?",
	"I am Nick Beelzebub. This palace is my body and Hell is my blood.",
	"The Princess is my crown jewel, hero. She sings your name while she weeps.",
	"Let me show you how a demon welcomes a guest. Trident first, manners later.",
]
const BEELZEBUB_TURN_LINES := [
	"Did you hear that? The Princess just gasped for you.",
	"Every tear she sheds is a hymn to my name.",
	"My trident thirsts, hero. Shall I introduce you?",
	"She begs me to spare you, you know. It is adorable.",
	"I will hang your heart beside her cage.",
	"Run, little hero. The flames love a moving target.",
]
const BEELZEBUB_HURT_LINES := [
	"Insolent worm! That was my favorite rib!",
	"You dare scratch a prince? The Princess will pay for that.",
	"Hot... hotter... YES, give me more pain!",
	"My blood is lava, hero. Keep cutting.",
]
const BEELZEBUB_RAGE_LINES := [
	"YES! Every wound is fuel!",
	"Can you feel it? The air is catching fire!",
	"The Princess screamed when you did that. Do it again!",
	"My rage is a furnace, and you keep feeding it!",
]
const BEELZEBUB_REVIVE_LINES := [
	"Did you think a prince dies once? Hell spits me back out!",
	"The Princess wept for me. How sweet... now I will make her weep louder.",
	"I am reborn in flame, hero. Try again.",
]
const BEELZEBUB_CUP_LINES := [
	"Three cups, hero. One holds a gift with your name on it.",
	"Watch closely. Demons never play fair, but I always play to win.",
	"Choose well. The bomb is very fond of brave little heroes.",
]
const BEELZEBUB_PHASE2_LINES := [
	"Enough! You will not take her from me!",
	"Burn, hero, burn! This is my true face!",
]
## Rage now burns for several enemy turns instead of one.
const BEELZEBUB_RAGE_TURNS := 3
## Three hits from Beelzebub ignite Hellfire. Its total damage is 30 at 3
## stacks and +15 for every 2 stacks beyond that (5 -> 45, 7 -> 60...).
const BEELZEBUB_HITS_FOR_HELLFIRE := 3
## Flat base damage of Nick's projectiles (both Sanctum and Hell Layer).
const BEELZEBUB_PROJECTILE_DAMAGE := 20
const HELLFIRE_BASE_DAMAGE := 30
const HELLFIRE_DAMAGE_PER_2_STACKS := 15
const HELLFIRE_TICKS := 5
const HELLFIRE_MAX_STACKS := 15
## Damage the player takes when the magic cup guess is wrong.
const CUP_FAIL_DAMAGE := 50

# How far right of the player the enemy stops / projectiles land
@export var enemy_stop_offset := 200.0
@export var enemy_projectile_hit_offset := 40.0
# Where the projectile leaves the enemy, relative to its sprite
@export var enemy_projectile_origin := Vector2(-80, -20)

# ---------------------------------------------------------------------------
# PRIESTESS BATTLE SUPPORT
# The companion Priestess heals, converts a fraction of the damage the player
# deals into healing, and casts a shield and a blessing. Every skill has its
# own cooldown that is shown in her panel. All of it scales with her level,
# which always matches the player's.
# ---------------------------------------------------------------------------
const PRIESTESS_SUPPORT_INTERVAL := 1
# Mirrors priestess.gd: she gains levels faster than the hero.
const PRIESTESS_LEVELS_PER_PLAYER_LEVEL := 2
const PRIESTESS_LEVEL_HEAD_START := 1
# Turns each Priestess skill stays on cooldown after being used.
const PRIESTESS_SKILL_COOLDOWN := 5
## Her healing and shielding are reduced to this fraction of their base.
const PRIESTESS_SUPPORT_MULTIPLIER := 0.35
const PRIESTESS_LIFESTEAL_RATIO := 0.004
# Her kit scales generously with her (fast-growing) level so every level-up
# is felt: heals, shields, blessings and siphon all get stronger.
const PRIESTESS_HEAL_BASE := 5
const PRIESTESS_HEAL_PER_LEVEL := 4
const PRIESTESS_SHIELD_BASE := 10
const PRIESTESS_SHIELD_PER_LEVEL := 6
const PRIESTESS_BUFF_BASE := 0.05
const PRIESTESS_BUFF_PER_LEVEL := 0.02
const PRIESTESS_BUFF_TURNS := 3
const PRIESTESS_SIPHON_MISSING_HP_RATIO := 0.18
const PRIESTESS_SIPHON_DAMAGE_PER_LEVEL := 2
## Below this HP fraction she prioritizes healing / draining.
const PRIESTESS_LOW_HP_RATIO := 0.35
const PRIESTESS_WOUNDED_HP_RATIO := 0.6

const PRIESTESS_HEAL_LINES := [
	"Light, gather in his wounds.",
	"Hold on, hero. I am here.",
	"Not yet. Your story is not finished.",
	"Breathe. The pain will pass.",
	"The gods are not done with you.",
	"Stay with me, champion.",
	"A little warmth for a stubborn heart.",
	"May the dawn find you standing.",
]

const PRIESTESS_SHIELD_LINES := [
	"Stand behind my prayer.",
	"No darkness reaches you while I hold the line.",
	"A veil of light upon your shoulders.",
	"They will strike. They will not break you.",
	"I have bound your fate to safer hands.",
	"Let their hatred break against this ward.",
]

const PRIESTESS_BUFF_LINES := [
	"Your blade remembers the sun.",
	"Go. Strike with the weight of every dawn.",
	"I lend you the strength of a thousand hymns.",
	"Let your courage burn brighter.",
	"The light walks with you.",
	"Rise, and make them believe.",
]

const PRIESTESS_LIFESTEAL_LINES := [
	"Every blow you land feeds the light.",
	"Your courage returns to you.",
	"Warmth for warmth. Steel for steel.",
	"I catch what spills from their ruin.",
	"The light remembers every wound you give.",
]

var enemy_attacking := false
var boss_rage := 0
var _speech_tween: Tween
var _antichristos_attack_index := 0
var _antichristos_phase2 := false
var _antichristos_revived := false

var _hellboss_max_hp := 0
var _hellboss_revived := false
var _hellboss_phase2 := false
var _hellboss_turn := 0
var _porcillion_heat := 0
var _casiphia_node: Node2D
var _porcillion_node: Node2D
var _porcillion_heat_label: Label
## Casiphia's empowering rite: +15% boss damage for two enemy turns.
var _imp_boost_turns := 0
var _imp_boost_cooldown := 0

var _beelzebub_max_hp := 0
var _beelzebub_revived := false
var _beelzebub_phase2 := false
var _beelzebub_turn := 0
## The Minotaur rises once at half HP and fights enraged.
var _minotaur_enraged := false
var _beelzebub_rage := 0
var _beelzebub_rage_turns := 0
## Hits taken since the last Hellfire burst.
var _beelzebub_hit_stacks := 0
var _hellfire_running := false
var _hellfire_ticks_left := 0
var _hellfire_total_damage := 0
var _hellfire_damage_left := 0
## Heal amounts waiting for Hellfire to finish before their green bar shows.
var _pending_heal_display := 0.0
var _beelzebub_aura: Node2D
## Enemy turn number on which each gated attack becomes available again.
## The hardest dodge pattern has a 2-turn cooldown (used again 3 turns later),
## the magic cup attack has a 3-turn cooldown.
var _beelzebub_hard_available_turn := 2
var _beelzebub_cup_available_turn := 3
var _puzzle_speed_multiplier := 1.0

var _priestess_active := false
var _priestess_level := 1
var _priestess_turn_count := 0
var _priestess_shield := 0
var _priestess_buff_turns := 0
var _priestess_buff_bonus := 0.0
var _priestess_lifesteal_accum := 0.0
var _priestess_line_bags: Dictionary = {}
var _priestess_last_lines: Dictionary = {}
var _priestess_bubble_tween: Tween
var _tutorial_subtitle_tween: Tween
var _priestess_ui_hidden := false
var _tutorial_battle := false
var _tutorial_dodge_taught := false
var _tutorial_attack_pulse: Tween
var _priestess_cooldowns: Dictionary = {
	"mend": 0,
	"aegis": 0,
	"blessing": 0,
	"siphon": 0,
}

@onready var player_node: Node2D = $player
@onready var projectile_spawn: Marker2D = $player/ProjectileSpawn

var current_puzzle = null
var current_rune_combo = null
## How many times the Puzzle Skill has been used (grows its sequence).
var _rune_combo_uses := 0
## Damage multiplier from the last Rune Combo, consumed by the next attack.
var _rune_combo_multiplier := 1.0
var enemy_hp := 20
var enemy_damage := 10
var enemy_type := ""
var puzzle_turn := 0
var player_max_hp: int:
	get:
		return PlayerData.current_max_hp
	set(value):
		PlayerData.set_max_hp(value)
var player_hp: int:
	get:
		return PlayerData.current_hp
	set(value):
		PlayerData.set_current_hp(value)

var player_turn := true
var battle_ended := false
var player_hit_effect_running := false
var boss_hit_effect_running := false
var skill_cooldown := 0
var ultimate_cooldown := ULTIMATE_STARTING_COOLDOWN
## Once a boss breaks the RUN button it stays broken for this battle.
var _run_button_broken := false
## Timestamp until which the hero ignores further hits (i-frames).
var _invulnerable_until_msec := 0
## Aggregated equipment passives for this battle (reset each battle).
var _passives: Dictionary = {}
var _first_hit_mitigated := false
var _wounded_locket_used := false
var _sanctum_flame_turns_left := 0
## Cached status-bar text so labels only update when something changes.
var _last_player_status := ""
var _last_enemy_status := ""
var _spark_texture: GradientTexture2D = null

@onready var boss_hp_bar: ProgressBar = \
	$CanvasLayer/MarginContainerBoss/BossUI/BossHPBar
@onready var player_hp_bar: ProgressBar = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/PlayerHPBar
@onready var _hellfire_overlay: Control = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/PlayerHPBar/HellfireOverlay
@onready var _player_status_label: Label = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/PlayerStatusLabel
@onready var _enemy_status_label: Label = \
	$CanvasLayer/MarginContainerBoss/BossUI/EnemyStatusLabel
@onready var _healing_overlay: Control = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/PlayerHPBar/HealingOverlay
@onready var _shield_bar: ProgressBar = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/ShieldBar
@onready var turn_label: Label = $CanvasLayer/TurnLabel
@onready var attack_button: Button = \
	$CanvasLayer/Actions/HBoxContainer/AttackButton
@onready var skill_button: Button = \
	$CanvasLayer/Actions/HBoxContainer/PuzzleSkillButton
@onready var ultimate_button: Button = \
	$CanvasLayer/Actions/HBoxContainer/UltimateButton
@onready var run_button: Button = \
	$CanvasLayer/Actions/HBoxContainer/RunButton
@onready var player_name_label: Label = \
	$CanvasLayer/MarginContainerPlayer/PlayerUI/PlayerNameLabel
@onready var enemy_sprite: AnimatedSprite2D = $Enemy/AnimatedSprite2D
@onready var player_sprite: AnimatedSprite2D = $player/AnimatedSprite2D
@onready var enemy_name_label: Label = \
	$CanvasLayer/MarginContainerBoss/BossUI/BossNameLabel
@onready var boss_ui: Control = $CanvasLayer/MarginContainerBoss/BossUI
@onready var player_ui: Control = $CanvasLayer/MarginContainerPlayer/PlayerUI
@onready var actions: Control = $CanvasLayer/Actions
@onready var dodge_popup: Control = $CanvasLayer/DodgePopup
@onready var dodge_battle: Control = $CanvasLayer/DodgePopup/DodgeBattle
@onready var boss_rage_label: Label = \
	$CanvasLayer/MarginContainerBoss/BossUI/BossRageLabel
@onready var boss_rage_bar: ProgressBar = \
	$CanvasLayer/MarginContainerBoss/BossUI/BossRageBar
@onready var speech_bubble: Control = $CanvasLayer/SpeechBubble
@onready var speech_label: Label = $CanvasLayer/SpeechBubble/SpeechLabel
@onready var priestess_ui: Control = $CanvasLayer/PriestessUI
@onready var _tutorial_subtitle: Label = $CanvasLayer/TutorialSubtitle
@onready var _priestess_name_label: Label = \
	$CanvasLayer/PriestessUI/VBox/HeaderRow/HeaderInfo/PriestessNameLabel
@onready var _priestess_speech_label: Label = \
	$CanvasLayer/PriestessUI/VBox/PriestessSpeechLabel
@onready var _priestess_status_label: Label = \
	$CanvasLayer/PriestessUI/VBox/PriestessStatusLabel
@onready var _priestess_heal_ability_label: Label = \
	$CanvasLayer/PriestessUI/VBox/AbilityGrid/HealAbility
@onready var _priestess_shield_ability_label: Label = \
	$CanvasLayer/PriestessUI/VBox/AbilityGrid/ShieldAbility
@onready var _priestess_blessing_ability_label: Label = \
	$CanvasLayer/PriestessUI/VBox/AbilityGrid/BlessingAbility
@onready var _priestess_lifesteal_ability_label: Label = \
	$CanvasLayer/PriestessUI/VBox/AbilityGrid/LifestealAbility
@onready var _priestess_sprite: AnimatedSprite2D = \
	$PriestessAlly/AnimatedSprite2D
@onready var _priestess_hint_label: Label = \
	$BackgroundUI/Background/PlayerPanel/Platform/PriestessHint


func _ready() -> void:
	enemy_type = _resolve_enemy_type()
	# Passives come from the equipped equipment, so a new battle re-reads them.
	_passives = PlayerData.get_passive_totals()
	if not _load_enemy_sprite_frames():
		attack_button.disabled = true
		skill_button.disabled = true
		ultimate_button.disabled = true
		run_button.disabled = true
		return

	if not dodge_battle.player_hit.is_connected(_on_dodge_player_hit):
		dodge_battle.player_hit.connect(_on_dodge_player_hit)
	if not PlayerData.health_changed.is_connected(_on_player_health_changed):
		PlayerData.health_changed.connect(_on_player_health_changed)
	if not run_button.pressed.is_connected(_on_run_button_pressed):
		run_button.pressed.connect(_on_run_button_pressed)
	if not skill_button.pressed.is_connected(_on_skill_button_pressed):
		skill_button.pressed.connect(_on_skill_button_pressed)
	if not ultimate_button.pressed.is_connected(_on_ultimate_button_pressed):
		ultimate_button.pressed.connect(_on_ultimate_button_pressed)

	enemy_hp = maxi(BattleData.enemy_hp, 1)
	enemy_damage = maxi(BattleData.enemy_damage, 0)
	if (
		enemy_type == "boss"
		and BattleData.enemy == null
		and BattleData.enemy_name.is_empty()
	):
		enemy_hp = 500
	boss_hp_bar.max_value = enemy_hp
	boss_hp_bar.value = enemy_hp
	var display_enemy_name := BattleData.enemy_name.strip_edges()
	match enemy_type:
		"goblin":
			enemy_name_label.text = "GOBLIN"
		"orc":
			enemy_name_label.text = "ORC"
		_:
			enemy_name_label.text = (
				display_enemy_name
				if not display_enemy_name.is_empty()
				else enemy_type.to_upper()
			)
	enemy_name_label.text += "  LV. %d" % clampi(
		BattleData.enemy_level,
		1,
		Session.MAX_ENEMY_LEVEL
	)

	_on_player_health_changed(player_hp, player_max_hp)
	player_name_label.text = Session.username
	load_selected_character()

	enemy_sprite.stop()
	enemy_sprite.frame = 0
	enemy_sprite.frame_progress = 0.0
	if enemy_type in ["goblin", "orc"]:
		enemy_sprite.scale = Vector2(3, 3)
	_base_enemy_scale = enemy_sprite.scale
	_base_enemy_position = enemy_sprite.position
	if enemy_type == "boss":
		enemy_sprite.scale = (
			BattleData.boss_battle_scale
			if BattleData.boss_battle_scale != Vector2.ZERO
			else boss_battle_scale
		)
		enemy_sprite.position = (
			BattleData.boss_battle_position
			if BattleData.boss_battle_position != Vector2.ZERO
			else boss_battle_position
		)
		# Antichristos fights at the player's own size instead of the
		# oversized boss scale, and lines up with the regular enemy model
		# unless a custom battle position is set in the Inspector.
		if _is_antichristos():
			enemy_sprite.scale = player_sprite.scale
			enemy_sprite.position = (
				antichristos_battle_position
				if antichristos_battle_position != Vector2.ZERO
				else _base_enemy_position
			)
		elif _is_beelzebub():
			# He fights at the hero's size and stands on the same ground line.
			enemy_sprite.scale = player_sprite.scale
			enemy_sprite.position = _base_enemy_position
		elif _is_hellboss():
			# The catwalk lord and his wives stand on the hero's floor line.
			enemy_sprite.position = _base_enemy_position
	_play_enemy_idle()
	player_sprite.play("idle_right")
	dodge_popup.visible = false
	# Bosses are meant to be committed fights: no escape option.
	run_button.visible = true
	run_button.tooltip_text = (
		"Bosses will not let you escape."
		if enemy_type == "boss"
		else "Try to escape (%d%% chance)." % int(
			RUN_SUCCESS_CHANCE * 100.0
		)
	)
	update_turn_ui()
	_setup_priestess_assist()
	_setup_battle_tutorial()

	if _is_antichristos():
		_setup_antichristos_battle_aura()
		call_deferred(
			"_show_boss_speech",
			_random_line(ANTICHRISTOS_TURN_LINES),
			3.5
		)
	elif _is_hellboss():
		_setup_hellboss_support()
		call_deferred(
			"_show_boss_speech",
			_random_line(HELLBOSS_INTRO_LINES),
			4.5
		)
	elif _is_beelzebub():
		_setup_beelzebub_support()
		call_deferred(
			"_show_boss_speech",
			_random_line(BEELZEBUB_INTRO_LINES),
			5.0
		)


func _resolve_enemy_type() -> String:
	var resolved_type := BattleData.enemy_type.strip_edges().to_lower()
	if not resolved_type.is_empty():
		return resolved_type

	var identity := BattleData.enemy_name.to_lower()
	if identity.contains("orc"):
		return "orc"
	if identity.contains("goblin") or identity.contains("dummy"):
		return "goblin"
	if identity.contains("boss") or identity.contains("minotaur"):
		return "boss"

	if is_instance_valid(BattleData.enemy):
		var scene_path: String = BattleData.enemy.scene_file_path.to_lower()
		if scene_path.contains("orc"):
			return "orc"
		if scene_path.contains("goblin"):
			return "goblin"

	return "boss"


func _is_antichristos() -> bool:
	return enemy_type == "boss" and BattleData.boss_id == "antichristos"


func _is_hellboss() -> bool:
	return enemy_type == "boss" and BattleData.boss_id == "hellboss"


func _is_beelzebub() -> bool:
	return enemy_type == "boss" and BattleData.boss_id == "beelzebub"


func _is_minotaur() -> bool:
	return enemy_type == "boss" and (
		BattleData.boss_id == "minotaur" or BattleData.boss_id.is_empty()
	)


## Both named bosses get speech bubbles and custom counterattacks.
func _boss_can_speak() -> bool:
	return _is_antichristos() or _is_hellboss() or _is_beelzebub()


## Breathing shroud of violet-black energy around Antichristos in battle,
## matching the aura he wears in the world encounter.
func _setup_antichristos_battle_aura() -> void:
	if not is_instance_valid(enemy_sprite):
		return
	var enemy_root := enemy_sprite.get_parent() as Node2D
	if enemy_root == null:
		return

	var aura_texture := _make_dark_aura_texture()

	var aura := Sprite2D.new()
	aura.name = "AntichristosAura"
	aura.texture = aura_texture
	aura.position = enemy_sprite.position
	aura.z_index = -1
	aura.modulate = Color(0.55, 0.15, 0.85, 0.5)
	aura.scale = Vector2(2.0, 2.0)
	var aura_material := CanvasItemMaterial.new()
	aura_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	aura.material = aura_material
	enemy_root.add_child(aura)
	enemy_root.move_child(aura, 0)

	var wisps := CPUParticles2D.new()
	wisps.name = "AntichristosAuraWisps"
	wisps.amount = 26
	wisps.lifetime = 1.8
	wisps.preprocess = 2.0
	wisps.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	wisps.emission_sphere_radius = 42.0
	wisps.direction = Vector2.UP
	wisps.spread = 40.0
	wisps.gravity = Vector2(0.0, -40.0)
	wisps.initial_velocity_min = 6.0
	wisps.initial_velocity_max = 26.0
	wisps.scale_amount_min = 0.12
	wisps.scale_amount_max = 0.35
	wisps.color = Color(0.5, 0.1, 0.75, 0.55)
	wisps.texture = aura_texture
	wisps.position = enemy_sprite.position
	wisps.z_index = 1
	var wisp_material := CanvasItemMaterial.new()
	wisp_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	wisps.material = wisp_material
	enemy_root.add_child(wisps)

	var pulse := create_tween().set_loops()
	pulse.tween_property(
		aura, "scale", Vector2(2.7, 2.7), 1.25
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.parallel().tween_property(aura, "modulate:a", 0.85, 1.25)
	pulse.tween_property(
		aura, "scale", Vector2(1.9, 1.9), 1.45
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.parallel().tween_property(aura, "modulate:a", 0.32, 1.45)


func _make_dark_aura_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.75, 0.3, 1.0, 0.85))
	gradient.set_color(1, Color(0.05, 0.0, 0.1, 0.0))
	gradient.add_point(0.45, Color(0.4, 0.08, 0.6, 0.5))
	gradient.add_point(0.75, Color(0.15, 0.0, 0.25, 0.22))

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## ---------------------------------------------------------------------------
## NICK BIELZABUB & HIS POKEMON GIRLFRIENDS
## Casiphia brings him back once when he falls. Porcillion gets hotter every
## other turn, which sharpens his attacks and fills the dodge with hearts.
## ---------------------------------------------------------------------------
func _setup_hellboss_support() -> void:
	_hellboss_max_hp = enemy_hp
	_casiphia_node = _add_girlfriend_sprite(
		"Casiphia",
		GIRLFRIEND_FRAMES["casiphia"],
		Vector2(-300.0, 0.0),
		Color(1.0, 0.72, 0.9)
	)
	_porcillion_node = _add_girlfriend_sprite(
		"Porcillion",
		GIRLFRIEND_FRAMES["porcillion"],
		Vector2(-150.0, 0.0),
		Color(1.0, 0.62, 0.52)
	)
	if is_instance_valid(_porcillion_node):
		_porcillion_heat_label = (
			_porcillion_node.get_node_or_null("HeatLabel") as Label
		)
	_update_porcillion_heat_label()
	_update_casiphia_label()
	_imp_boost_cooldown = 3


func _add_girlfriend_sprite(
	display_name: String,
	frames: SpriteFrames,
	offset: Vector2,
	tint: Color
) -> Node2D:
	var holder := Node2D.new()
	holder.name = display_name
	holder.position = enemy_sprite.position + offset

	if frames != null:
		var sprite := AnimatedSprite2D.new()
		sprite.name = "Sprite"
		sprite.sprite_frames = frames
		sprite.animation = &"idle"
		sprite.modulate = tint
		sprite.scale = Vector2(3.0, 3.0)
		# The hero stands to their left, so they face left.
		sprite.flip_h = true
		holder.add_child(sprite)
		sprite.play(&"idle")

	var heat_label := Label.new()
	heat_label.name = "HeatLabel"
	heat_label.text = ""
	heat_label.position = Vector2(-64.0, -64.0)
	heat_label.size = Vector2(128.0, 18.0)
	heat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heat_label.add_theme_font_size_override("font_size", 11)
	heat_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.6))
	heat_label.add_theme_color_override(
		"font_outline_color", Color(0.08, 0.0, 0.05)
	)
	heat_label.add_theme_constant_override("outline_size", 4)
	holder.add_child(heat_label)

	var enemy_root := enemy_sprite.get_parent() as Node2D
	if enemy_root != null:
		enemy_root.add_child(holder)
	else:
		add_child(holder)
	return holder


## Casiphia's empowering rite: every third enemy turn she blesses Nick with
## +15% damage for two turns.
func _tick_imp_boost() -> void:
	if _imp_boost_cooldown > 0:
		_imp_boost_cooldown -= 1
	if _imp_boost_cooldown > 0:
		return
	_imp_boost_turns = 2
	_imp_boost_cooldown = 3
	_play_girlfriend_animation(_casiphia_node, &"attack")
	_show_boss_speech("Casiphia: Burn brighter for me, Nicky!", 2.5)
	if is_instance_valid(enemy_sprite):
		_spawn_floating_text(
			"+15% DMG",
			enemy_sprite.global_position + Vector2(0.0, -60.0),
			Color(1.0, 0.6, 0.2),
			28,
			60.0,
			0.8
		)


func _update_porcillion_heat_label() -> void:
	if not is_instance_valid(_porcillion_heat_label):
		return
	if _porcillion_heat <= 0:
		_porcillion_heat_label.text = ""
		return
	_porcillion_heat_label.text = "♥ IN HEAT %d" % _porcillion_heat


func _update_casiphia_label() -> void:
	if not is_instance_valid(_casiphia_node):
		return
	var label := _casiphia_node.get_node_or_null("NameLabel") as Label
	if label == null:
		return
	label.text = (
		"CASIPHIA  ·  RESURRECT READY"
		if not _hellboss_revived
		else "CASIPHIA  ·  RESURRECT SPENT"
	)


## Plays a one-shot animation on a summon, then settles her back to idle.
func _play_girlfriend_animation(holder: Node2D, animation: StringName) -> void:
	if not is_instance_valid(holder):
		return
	var sprite := holder.get_node_or_null("Sprite") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(animation):
		return
	sprite.play(animation)
	await sprite.animation_finished
	if is_instance_valid(sprite) and sprite.sprite_frames.has_animation(&"idle"):
		sprite.play(&"idle")


## Casiphia's one-time resurrection: Nick refuses to stay dead while his
## girlfriend is watching.
func _casiphia_resurrect() -> void:
	_hellboss_revived = true
	var restored := maxi(int(round(float(_hellboss_max_hp) * 0.5)), 1)
	enemy_hp = restored
	boss_hp_bar.max_value = maxf(boss_hp_bar.max_value, float(_hellboss_max_hp))
	boss_hp_bar.value = enemy_hp
	_update_casiphia_label()
	# Second phase: her love stokes Porcillion's heat to the maximum.
	_hellboss_phase2 = true
	_porcillion_heat = HELLBOSS_MAX_HEAT
	_update_porcillion_heat_label()
	_spawn_screen_flash(Color(1.0, 0.45, 0.8), 0.6, 0.6)
	_spawn_floating_text(
		"RESURRECTED",
		enemy_sprite.global_position,
		Color(1.0, 0.6, 0.85),
		42,
		90.0,
		1.0
	)
	AudioManager.play_sfx(&"level_up", -4.0)
	_show_boss_speech(_random_line(CASIPHIA_RESURRECT_LINES), 4.0)
	_play_girlfriend_animation(_casiphia_node, &"attack")
	await get_tree().create_timer(1.2).timeout


## The Minotaur's second phase: he heals to half HP and becomes enraged.
func _minotaur_enrage() -> void:
	_minotaur_enraged = true
	var maximum := maxi(int(round(boss_hp_bar.max_value)), 1)
	enemy_hp = maxi(int(round(float(maximum) * 0.5)), 1)
	boss_hp_bar.value = enemy_hp
	_spawn_screen_flash(Color(1.0, 0.25, 0.1), 0.8, 0.8)
	_shake_screen(24.0, 0.6)
	_spawn_floating_text(
		"ENRAGED!",
		enemy_sprite.global_position,
		Color(1.0, 0.35, 0.15),
		46,
		100.0,
		1.2
	)
	AudioManager.play_sfx(&"level_up", -3.0)
	_show_boss_speech("Enough! Now you face the beast!", 3.0)
	await get_tree().create_timer(1.2).timeout


## Antichristos' second phase: he rises at half health, enraged, with faster
## and denser dodge patterns.
func _antichristos_ascend() -> void:
	_antichristos_revived = true
	_antichristos_phase2 = true
	var maximum := maxi(int(round(boss_hp_bar.max_value)), 1)
	enemy_hp = maxi(int(round(float(maximum) * 0.5)), 1)
	boss_hp_bar.value = enemy_hp
	boss_rage = 10
	_update_rage_ui()
	if is_instance_valid(dodge_battle):
		dodge_battle.set("antichristos_rage", boss_rage)
	_spawn_screen_flash(Color(0.62, 0.2, 1.0), 0.85, 0.8)
	_shake_screen(24.0, 0.6)
	_spawn_floating_text(
		"ASCENDED!",
		enemy_sprite.global_position,
		Color(0.8, 0.4, 1.0),
		46,
		100.0,
		1.2
	)
	AudioManager.play_sfx(&"level_up", -3.0)
	_show_boss_speech(
		"My god has not abandoned me... he has made me HIS!",
		3.4
	)
	await get_tree().create_timer(1.2).timeout


## Beelzebub's one-time comeback: he returns at FULL health in a pillar of
## fire, then the fight continues.
func _beelzebub_revive() -> void:
	_beelzebub_revived = true
	enemy_hp = maxi(_beelzebub_max_hp, 1)
	boss_hp_bar.max_value = maxf(boss_hp_bar.max_value, float(_beelzebub_max_hp))
	boss_hp_bar.value = enemy_hp
	_beelzebub_rage = 0
	_beelzebub_rage_turns = 0
	_update_beelzebub_rage_ui()
	_spawn_screen_flash(Color(1.0, 0.35, 0.08), 0.75, 0.7)
	_spawn_floating_text(
		"REBORN IN FLAME",
		enemy_sprite.global_position,
		Color(1.0, 0.55, 0.2),
		38,
		90.0,
		1.0
	)
	AudioManager.play_sfx(&"level_up", -4.0)
	_show_boss_speech(_random_line(BEELZEBUB_REVIVE_LINES), 4.5)
	await get_tree().create_timer(1.2).timeout


## Called after every dodge. Porcillion heats up every other boss turn,
## which raises Nick's damage and the heart density of her pattern.
func _hellboss_after_dodge() -> void:
	if _hellboss_turn % 2 != 0:
		return
	if _porcillion_heat < HELLBOSS_MAX_HEAT:
		_porcillion_heat += 1
	_update_porcillion_heat_label()
	_show_boss_speech(_random_line(PORCILLION_HEAT_LINES), 3.0)
	_play_girlfriend_animation(_porcillion_node, &"attack")
	if is_instance_valid(_porcillion_node):
		var tween := create_tween()
		tween.tween_property(
			_porcillion_node, "scale", Vector2(1.18, 1.18), 0.18
		)
		tween.tween_property(
			_porcillion_node, "scale", Vector2.ONE, 0.25
		)


## ---------------------------------------------------------------------------
## NICK BEELZEBUB SUPPORT
## A burning aura, his rage gauge and a fiery speech bubble.
## ---------------------------------------------------------------------------
func _setup_beelzebub_support() -> void:
	_beelzebub_max_hp = enemy_hp
	# His projectiles hit for a flat 20, regardless of dungeon scaling.
	enemy_damage = 20
	_update_beelzebub_rage_ui()
	_setup_beelzebub_battle_aura()
	_style_beelzebub_speech()


## Layered fire aura behind him in battle: flickering flame tongues, a
## breathing core glow, drifting embers and a pulsing ground ring.
func _setup_beelzebub_battle_aura() -> void:
	if not is_instance_valid(enemy_sprite):
		return
	var enemy_root := enemy_sprite.get_parent() as Node2D
	if enemy_root == null:
		return

	var aura := FIRE_AURA_SCRIPT.new()
	aura.name = "BeelzebubFireAura"
	aura.radius = 46.0
	aura.ember_amount = 30
	aura.position = enemy_sprite.position
	enemy_root.add_child(aura)
	enemy_root.move_child(aura, 0)
	_beelzebub_aura = aura


func _style_beelzebub_speech() -> void:
	if not is_instance_valid(speech_bubble) or not is_instance_valid(speech_label):
		return
	var fire_box := StyleBoxFlat.new()
	fire_box.bg_color = Color(0.12, 0.03, 0.02, 0.95)
	fire_box.border_color = Color(1.0, 0.45, 0.12, 0.95)
	fire_box.set_border_width_all(2)
	fire_box.set_corner_radius_all(8)
	fire_box.content_margin_left = 12.0
	fire_box.content_margin_top = 8.0
	fire_box.content_margin_right = 12.0
	fire_box.content_margin_bottom = 8.0
	speech_bubble.add_theme_stylebox_override("panel", fire_box)
	speech_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.62))
	speech_label.add_theme_color_override(
		"font_outline_color", Color(0.25, 0.03, 0.0)
	)
	speech_label.add_theme_constant_override("outline_size", 4)
	speech_label.add_theme_font_size_override("font_size", 15)


## Each wound raises his rage. It burns for several enemy turns, then
## cools down to zero.
func _beelzebub_gain_rage() -> void:
	_beelzebub_rage = mini(_beelzebub_rage + 1, 10)
	_beelzebub_rage_turns = BEELZEBUB_RAGE_TURNS
	_update_beelzebub_rage_ui()
	if _beelzebub_rage % 3 == 0:
		_show_boss_speech(_random_line(BEELZEBUB_RAGE_LINES))


func _beelzebub_end_rage_turn() -> void:
	if _beelzebub_rage_turns <= 0:
		return
	_beelzebub_rage_turns -= 1
	if _beelzebub_rage_turns <= 0:
		_beelzebub_rage = 0
	_update_beelzebub_rage_ui()


func _update_beelzebub_rage_ui() -> void:
	var active := _beelzebub_rage > 0
	if is_instance_valid(boss_rage_label):
		boss_rage_label.visible = active
		boss_rage_label.text = "RAGE x%d  (+%d%% DMG · %dT)" % [
			_beelzebub_rage,
			int(round(float(_beelzebub_rage) * 12.0)),
			maxi(_beelzebub_rage_turns, 0),
		]
		boss_rage_label.add_theme_color_override(
			"font_color", Color(1.0, 0.45, 0.15)
		)
	if is_instance_valid(boss_rage_bar):
		boss_rage_bar.visible = active
		boss_rage_bar.max_value = 10.0
		boss_rage_bar.value = float(_beelzebub_rage)


## Registers one hit from Beelzebub. Stacks keep growing, and from the third
## hit on every hit refreshes Hellfire with stack-scaled damage.
func _register_beelzebub_hit() -> void:
	_beelzebub_hit_stacks = mini(_beelzebub_hit_stacks + 1, HELLFIRE_MAX_STACKS)
	print("Hellfire stacks: ", _beelzebub_hit_stacks)
	if _beelzebub_hit_stacks < BEELZEBUB_HITS_FOR_HELLFIRE:
		return
	var bonus_steps := maxi(
		(_beelzebub_hit_stacks - BEELZEBUB_HITS_FOR_HELLFIRE) / 2, 0
	)
	var total_damage := (
		HELLFIRE_BASE_DAMAGE + HELLFIRE_DAMAGE_PER_2_STACKS * bonus_steps
	)
	_start_hellfire(total_damage)


## Hellfire: fixed damage spread over 5 one-second ticks. Unlike spear
## projectiles, it can be absorbed by the Priestess's shield. The purple
## segment on the HP bar shows what is still pending.
func _start_hellfire(total_damage: int) -> void:
	_hellfire_total_damage = maxi(total_damage, 1)
	_hellfire_damage_left = maxi(_hellfire_damage_left, _hellfire_total_damage)
	_hellfire_ticks_left = HELLFIRE_TICKS
	_update_hellfire_overlay()
	_show_boss_speech("Hellfire clings to you, hero. Let it burn.", 2.5)
	if _hellfire_running:
		return
	_hellfire_running = true
	while _hellfire_ticks_left > 0 and is_inside_tree() and not battle_ended:
		await get_tree().create_timer(1.0).timeout
		if not is_inside_tree() or battle_ended:
			break
		var tick_damage := int(
			ceil(float(_hellfire_damage_left) / float(_hellfire_ticks_left))
		)
		_hellfire_ticks_left -= 1
		_hellfire_damage_left = maxi(_hellfire_damage_left - tick_damage, 0)
		# Hellfire can be soaked by the Priestess's shield.
		var unblocked := _priestess_absorb_damage(tick_damage)
		player_hp = maxi(player_hp - unblocked, 0)
		_update_hellfire_overlay()
		_shake_screen(8.0, 0.2)
		AudioManager.play_sfx(&"hurt", -8.0, 0.05)
		if is_instance_valid(player_sprite) and unblocked > 0:
			_spawn_floating_text(
				"HELLFIRE -%d" % unblocked,
				player_sprite.global_position + Vector2(0.0, -20.0),
				Color(0.75, 0.35, 1.0),
				30,
				60.0,
				0.7
			)
			player_sprite.modulate = Color(0.8, 0.4, 1.0)
			var tween := create_tween()
			tween.tween_property(player_sprite, "modulate", Color.WHITE, 0.3)
		if player_hp <= 0:
			player_defeated()
			break
	_hellfire_running = false
	if _hellfire_ticks_left <= 0:
		_hellfire_ticks_left = 0
		_hellfire_damage_left = 0
		_update_hellfire_overlay()
		_flush_pending_heal_display()


## Shows the queued green heal bar once Hellfire has fully resolved.
func _flush_pending_heal_display() -> void:
	if _pending_heal_display <= 0.0:
		return
	if is_instance_valid(_healing_overlay):
		_healing_overlay.call("show_heal", _pending_heal_display)
	_pending_heal_display = 0.0


func _update_hellfire_overlay() -> void:
	if not is_instance_valid(_hellfire_overlay):
		return
	_hellfire_overlay.call(
		"set_pending", float(_hellfire_damage_left)
	)


func _load_enemy_sprite_frames() -> bool:
	var frames: SpriteFrames
	if BattleData.enemy_sprite_frames_type == enemy_type:
		frames = BattleData.enemy_sprite_frames
	if frames == null and ENEMY_SPRITE_FRAMES.has(enemy_type):
		frames = ENEMY_SPRITE_FRAMES[enemy_type]
	if frames == null:
		push_error(
			"No SpriteFrames were supplied for enemy type '%s'." % enemy_type
		)
		return false

	enemy_sprite.sprite_frames = frames
	return true


func _play_enemy_idle() -> void:
	if enemy_sprite.sprite_frames == null:
		return

	for animation in [
		&"idle",
		&"default_Idle",
		&"idle_left",
		&"idle_right",
		&"idle_down",
		&"idle_up"
	]:
		if enemy_sprite.sprite_frames.has_animation(animation):
			enemy_sprite.play(animation)
			return

	enemy_sprite.stop()


func _process(_delta: float) -> void:
	_refresh_status_labels()


## Compact buff / debuff readout under both health bars.
func _refresh_status_labels() -> void:
	if is_instance_valid(_player_status_label):
		var player_parts: PackedStringArray = []
		if _priestess_shield > 0:
			player_parts.append("SHIELD %d" % _priestess_shield)
		if _priestess_buff_turns > 0:
			player_parts.append(
				"ATK +%d%% (%dT)"
				% [
					int(round(_priestess_buff_bonus * 100.0)),
					_priestess_buff_turns,
				]
			)
		if _hellfire_damage_left > 0:
			player_parts.append("HELLFIRE %d" % _hellfire_damage_left)
		if _wounded_locket_used:
			player_parts.append("LOCKET SPENT")
		var player_text := "  ·  ".join(player_parts)
		if player_text != _last_player_status:
			_last_player_status = player_text
			_player_status_label.text = player_text

	if is_instance_valid(_enemy_status_label):
		var enemy_parts: PackedStringArray = []
		if boss_rage > 0:
			enemy_parts.append("RAGE x%d" % boss_rage)
		if _beelzebub_rage > 0:
			enemy_parts.append(
				"RAGE x%d (%dT)"
				% [_beelzebub_rage, _beelzebub_rage_turns]
			)
		if _porcillion_heat > 0:
			enemy_parts.append("HEAT %d" % _porcillion_heat)
		if _imp_boost_turns > 0:
			enemy_parts.append("ATK +15%% (%dT)" % _imp_boost_turns)
		if _sanctum_flame_turns_left > 0:
			enemy_parts.append("FLAME %dT" % _sanctum_flame_turns_left)
		if _minotaur_enraged:
			enemy_parts.append("ENRAGED")
		if _hellboss_revived:
			enemy_parts.append("REVIVE SPENT")
		if _beelzebub_revived:
			enemy_parts.append("REBORN SPENT")
		var enemy_text := "  ·  ".join(enemy_parts)
		if enemy_text != _last_enemy_status:
			_last_enemy_status = enemy_text
			_enemy_status_label.text = enemy_text


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return

	# Instant-kill cheat (ignore key repeat)
	if event.keycode == KEY_F6 and not event.echo and not battle_ended:
		print("CHEAT ACTIVATED: INSTANT KILL!")
		await damage_boss(enemy_hp)
		return

	# Show / hide the Priestess skills panel (P by default).
	if event.is_action_pressed("toggle_priestess_panel") and not event.echo:
		_toggle_priestess_ui()

func update_turn_ui() -> void:
	if battle_ended:
		attack_button.disabled = true
		skill_button.disabled = true
		ultimate_button.disabled = true
		run_button.disabled = true
		return

	if player_turn:
		turn_label.text = "PLAYER TURN"
		attack_button.disabled = false
		_apply_skill_cooldown_ui()
		_apply_ultimate_cooldown_ui()
		run_button.disabled = _run_button_broken
	else:
		turn_label.text = "ENEMY TURN" if enemy_type != "boss" else "BOSS TURN"
		attack_button.disabled = true
		skill_button.disabled = true
		ultimate_button.disabled = true
		run_button.disabled = true


func _apply_skill_cooldown_ui() -> void:
	if skill_cooldown > 0:
		skill_button.disabled = true
		skill_button.text = "PUZZLE SKILL (%d)" % skill_cooldown
		skill_button.tooltip_text = (
			"Puzzle Skill recharges in %d turn(s)." % skill_cooldown
		)
	else:
		skill_button.disabled = false
		skill_button.text = "PUZZLE SKILL"
		skill_button.tooltip_text = "Solve the rune combo to strike the enemy."


func _apply_ultimate_cooldown_ui() -> void:
	if ultimate_cooldown > 0:
		ultimate_button.disabled = true
		ultimate_button.text = "ULTIMATE (%d)" % ultimate_cooldown
		ultimate_button.tooltip_text = (
			"Ultimate recharges in %d turn(s)." % ultimate_cooldown
		)
	else:
		ultimate_button.disabled = false
		ultimate_button.text = "ULTIMATE"
		ultimate_button.tooltip_text = (
			"Unleash a massive level-scaled strike. Recharges every %d turns."
			% ULTIMATE_COOLDOWN_TURNS
		)


func _on_run_button_pressed() -> void:
	if not player_turn or battle_ended:
		return

	# Boss fights cannot be escaped: the boss smashes the button instead.
	if enemy_type == "boss":
		_break_run_button()
		return

	attack_button.disabled = true
	skill_button.disabled = true
	ultimate_button.disabled = true
	run_button.disabled = true

	if randf() >= RUN_SUCCESS_CHANCE:
		# Failed escape: the attempt costs the player's turn.
		turn_label.text = "ESCAPE FAILED!"
		AudioManager.play_sfx(&"ui_error", -4.0)
		await get_tree().create_timer(0.9).timeout
		if battle_ended or not is_inside_tree():
			return

		player_turn = false
		update_turn_ui()
		$BattleTimer.start()
		await $BattleTimer.timeout
		if not battle_ended:
			boss_turn()
		return

	battle_ended = true
	BattleData.enemy_defeated = false
	turn_label.text = "YOU ESCAPED!"
	actions.hide()

	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return
	_end_battle("run")


## Bosses do not let you flee: pressing RUN makes them smash the button.
func _break_run_button() -> void:
	if _run_button_broken:
		return
	_run_button_broken = true
	run_button.disabled = true
	AudioManager.play_sfx(&"hit_alt", -2.0, 0.05)
	_show_boss_speech("Run? From ME? How adorable, hero.", 3.0)
	turn_label.text = "RUN BROKEN!"
	_punch_label(turn_label, 1.6, 0.4)
	_spawn_screen_flash(Color(1.0, 0.2, 0.1), 0.6, 0.2)

	# The boss lunges at the button before it shatters.
	var attack_played := _play_enemy_anim(&"attack")
	_spawn_attack_sparks(
		run_button.global_position + run_button.size * 0.5,
		Color(1.0, 0.35, 0.2),
		22,
		0.4,
		80.0,
		220.0,
		0.2,
		0.6
	)

	run_button.pivot_offset = run_button.size * 0.5
	var tween := create_tween()
	tween.tween_property(run_button, "modulate", Color(2.0, 0.45, 0.35), 0.06)
	tween.tween_property(run_button, "rotation", 0.1, 0.05)
	tween.tween_property(run_button, "rotation", -0.1, 0.05)
	tween.tween_property(run_button, "rotation", 0.06, 0.05)
	tween.tween_property(run_button, "rotation", 0.0, 0.05)
	tween.tween_property(run_button, "modulate", Color(0.55, 0.5, 0.5), 0.1)
	await tween.finished
	run_button.text = "BROKEN"

	# Always leave the attack animation: otherwise the boss freezes on its
	# last frame.
	if attack_played:
		await get_tree().create_timer(0.25).timeout
	if is_inside_tree() and not battle_ended:
		_play_enemy_idle()


func _on_attack_button_pressed() -> void:
	if not player_turn or battle_ended:
		return

	_hide_boss_speech()
	print("Opening attack puzzle")
	attack_button.disabled = true
	skill_button.disabled = true
	ultimate_button.disabled = true
	run_button.disabled = true
	boss_ui.visible = false
	player_ui.visible = false
	turn_label.visible = false
	actions.visible = false
	puzzle_turn += 1
	_puzzle_speed_multiplier = 1.0

	print("Opening Memory Puzzle")
	current_puzzle = MEMORY_PUZZLE_SCENE.instantiate()
	current_puzzle.turn_number = puzzle_turn
	$CanvasLayer.add_child(current_puzzle)
	current_puzzle.puzzle_finished.connect(_on_puzzle_finished)
	if _tutorial_battle:
		_stop_attack_pulse()
		_show_tutorial_subtitle(
			"Watch the tiles light up, then repeat the pattern in the same order.",
			8.0
		)


## Opens the Puzzle Skill (Rune Combo). Every use rolls a fresh difficulty.
## The skill is always a memory test: the rune sequence is shown briefly,
## disappears, and the player has to recreate it from memory.
## Rune combo timer after equipment passives (never below 1 second).
func _rune_combo_time_limit(base: float) -> float:
	return maxf(base + float(_passives.get("timer_bonus", 0.0)), 1.0)


## Never Cools: bonus multiplier when the combo ends with time to spare.
func _apply_never_cools(
	multiplier: float, cleared: bool, time_left: float
) -> float:
	var bonus := float(_passives.get("never_cools_bonus", 0.0))
	if (
		not cleared
		or bonus <= 0.0
		or time_left < float(_passives.get("never_cools_min_time", 2.0))
	):
		return multiplier
	return multiplier * (1.0 + bonus)


func _open_rune_combo() -> void:
	_rune_combo_uses += 1
	var difficulty := randi_range(0, 2)
	var length := 3
	var time_limit := 12.0
	match difficulty:
		0:
			# Easy: short rune chain, generous clock.
			length = randi_range(3, 4)
			time_limit = randf_range(10.0, 13.0)
		1:
			# Medium: longer chain, tighter clock.
			length = randi_range(4, 5)
			time_limit = randf_range(8.0, 10.0)
		_:
			# Hard: long chain, short clock.
			length = randi_range(5, 6)
			time_limit = randf_range(6.0, 8.0)

	# Longer sequences get more viewing time, since memorizing them is the
	# actual challenge (the countdown only starts after the preview).
	var preview := 1.4 + float(length) * 0.4

	# Equipment passives can lengthen or shorten the timer, never below 1s.
	time_limit = _rune_combo_time_limit(time_limit)

	var combo_id := "rune_combo_%s_skill_%d" % [enemy_type, _rune_combo_uses]
	print(
		"Opening Rune Combo: ", combo_id,
		" length=", length,
		" time=", snappedf(time_limit, 0.1),
		" preview=", snappedf(preview, 0.1)
	)

	current_rune_combo = RUNE_COMBO_SCENE.instantiate()
	current_rune_combo.memory_mode = true
	current_rune_combo.memory_preview_time = preview
	$CanvasLayer.add_child(current_rune_combo)
	current_rune_combo.combo_finished.connect(_on_rune_combo_finished)
	current_rune_combo.start(length, time_limit, combo_id)


## The Rune Combo reports its own damage multiplier: 1.5 for a fast clear, 1.0
## for a slow clear, 0.5 for a timeout with half the runes done, 0.0 otherwise.
func _on_rune_combo_finished(
	multiplier: float, clear_time: float, cleared: bool
) -> void:
	if battle_ended:
		return

	print(
		"Rune Combo finished: cleared=", cleared,
		" time=", clear_time, "s multiplier=", multiplier
	)
	# Never Cools checks how much of the clock was left on a clear.
	var time_left := 0.0
	if is_instance_valid(current_rune_combo):
		time_left = maxf(
			float(current_rune_combo._time_limit) - clear_time, 0.0
		)
	current_rune_combo = null

	var never_cools := float(_passives.get("never_cools_bonus", 0.0))
	multiplier = _apply_never_cools(multiplier, cleared, time_left)
	if (
		cleared
		and never_cools > 0.0
		and time_left >= float(_passives.get("never_cools_min_time", 2.0))
		and is_instance_valid(player_sprite)
	):
		_passive_message(
			"NEVER COOLS +%d%%" % int(round(never_cools * 100.0)),
			player_sprite.global_position,
			Color(1.0, 0.6, 0.2)
		)

	if multiplier > 0.0:
		_rune_combo_multiplier = multiplier
		await get_tree().create_timer(0.9).timeout
		if battle_ended:
			return
		await player_attack()
		if battle_ended:
			return
	else:
		print("Rune Combo failed; no damage.")

	boss_ui.visible = true
	player_ui.visible = true
	turn_label.visible = true
	actions.visible = true
	player_turn = false
	update_turn_ui()

	$BattleTimer.start()
	await $BattleTimer.timeout
	if not battle_ended:
		boss_turn()


func _on_skill_button_pressed() -> void:
	if not player_turn or battle_ended or skill_cooldown > 0:
		return

	_hide_boss_speech()
	print("Opening Puzzle Skill (Rune Combo)")
	skill_cooldown = SKILL_COOLDOWN_TURNS
	attack_button.disabled = true
	skill_button.disabled = true
	ultimate_button.disabled = true
	run_button.disabled = true
	boss_ui.visible = false
	player_ui.visible = false
	turn_label.visible = false
	actions.visible = false

	_open_rune_combo()


func _on_ultimate_button_pressed() -> void:
	if not player_turn or battle_ended or ultimate_cooldown > 0:
		return

	print("ULTIMATE unleashed!")
	ultimate_cooldown = ULTIMATE_COOLDOWN_TURNS
	attack_button.disabled = true
	skill_button.disabled = true
	ultimate_button.disabled = true
	run_button.disabled = true
	turn_label.visible = true
	turn_label.text = "ULTIMATE!"
	_play_ultimate_windup()

	await get_tree().create_timer(0.35).timeout
	if battle_ended or not is_inside_tree():
		return

	# The character-specific spectacle plays DURING the attack animation.
	if is_instance_valid(enemy_sprite):
		_play_ultimate_character_finish(enemy_sprite.global_position)

	await player_attack(true)
	if battle_ended:
		return

	player_turn = false
	update_turn_ui()

	$BattleTimer.start()
	await $BattleTimer.timeout
	if not battle_ended:
		boss_turn()


func _calculate_player_damage() -> int:
	var raw := maxi(PlayerData.saved_attack, 1)
	# Slight variance keeps fights less flat while remaining predictable.
	var damage := maxi(int(round(float(raw) * randf_range(0.95, 1.05))), 1)
	# A fast puzzle clear grants a one-shot damage bonus.
	if _puzzle_speed_multiplier > 1.0:
		damage = maxi(
			int(round(float(damage) * _puzzle_speed_multiplier)), damage + 1
		)
		_puzzle_speed_multiplier = 1.0
	# The Rune Combo multiplier is consumed by this attack as well.
	if _rune_combo_multiplier != 1.0:
		damage = maxi(
			int(round(float(damage) * _rune_combo_multiplier)), 1
		)
		_rune_combo_multiplier = 1.0
	return _priestess_apply_attack_buff(damage)


func _calculate_ultimate_damage() -> int:
	# Finisher: mostly scales with the player's level, with attack as a bonus.
	var level := maxi(Session.level, 1)
	var attack := maxi(PlayerData.saved_attack, 0)
	var raw := float(attack) * 1.8 + float(level) * 15.0
	return _priestess_apply_attack_buff(maxi(int(round(raw)), 1))


func _play_ultimate_windup() -> void:
	if not is_inside_tree() or not is_instance_valid(player_sprite):
		return

	_spawn_screen_flash(Color(1.0, 0.72, 0.18), 0.38, 0.35)
	_punch_label(turn_label, 1.5, 0.45)
	_spawn_shockwave(player_sprite.global_position, 0.0, 24.0, 110.0, ULTIMATE_COLOR)
	_spawn_shockwave(
		player_sprite.global_position,
		0.08,
		24.0,
		70.0,
		Color(1.0, 0.55, 0.12)
	)

	if is_instance_valid(player_sprite):
		player_sprite.modulate = Color(2.0, 1.75, 0.7)
		var tween := create_tween()
		tween.tween_property(player_sprite, "modulate", Color.WHITE, 0.45)


## Quick strobe frames layered over an impact for extra punch.
func _spawn_impact_frames(color: Color) -> void:
	for index in 3:
		_spawn_screen_flash(
			color,
			0.85 if index == 0 else 0.45,
			0.06 + float(index) * 0.05
		)


func _play_ultimate_impact(amount: int) -> void:
	if not is_inside_tree() or not is_instance_valid(enemy_sprite):
		return

	var impact_position := enemy_sprite.global_position
	_spawn_screen_flash(Color(1.0, 0.92, 0.5), 0.9, 0.42)
	_spawn_impact_frames(Color(1.0, 0.96, 0.75))
	_spawn_light_pillar(impact_position)
	_spawn_impact_glow(impact_position)
	_spawn_shockwave(impact_position, 0.0, 24.0, 200.0, ULTIMATE_COLOR)
	_spawn_shockwave(
		impact_position,
		0.08,
		24.0,
		145.0,
		Color(1.0, 0.55, 0.12)
	)
	_spawn_attack_sparks(
		impact_position,
		Color(1.0, 0.86, 0.42),
		64,
		0.7,
		220.0,
		620.0,
		0.35,
		1.1
	)
	_spawn_damage_popup(amount, impact_position)
	_flash_and_shake_enemy()


## Character-specific ultimate spectacle layered over the shared impact.
func _play_ultimate_character_finish(center: Vector2) -> void:
	match PlayerData.selected_character:
		1:
			_spawn_ultimate_sword_slashes(center)
		2, 3:
			_spawn_ultimate_laser(center)
		4:
			_spawn_ultimate_arrows(center)
		_:
			_spawn_ultimate_laser(center)


## Knight: a flurry of bright sword slashes around the enemy.
func _spawn_ultimate_sword_slashes(center: Vector2) -> void:
	for index in 7:
		var slash := Polygon2D.new()
		slash.polygon = _make_slash_shape(90.0, 12.0)
		slash.color = Color(1.0, 0.96, 0.78, 0.95)
		slash.position = center + Vector2(
			randf_range(-34.0, 34.0), randf_range(-34.0, 34.0)
		)
		slash.rotation = randf_range(-PI, PI)
		var material := CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		slash.material = material
		add_child(slash)
		var tween := slash.create_tween().set_parallel(true)
		tween.tween_property(slash, "scale", Vector2(1.5, 1.5), 0.16)
		tween.tween_property(slash, "modulate:a", 0.0, 0.24).set_delay(0.1)
		tween.finished.connect(slash.queue_free)
		await get_tree().create_timer(0.05).timeout
	_spawn_ultimate_explosion(center, 0.8)


## Mage: a huge laser from the hero into the enemy, then a blast.
func _spawn_ultimate_laser(center: Vector2) -> void:
	var start := (
		player_sprite.global_position
		if is_instance_valid(player_sprite)
		else Vector2(200.0, center.y)
	)
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var beam := Line2D.new()
	beam.width = 8.0
	beam.default_color = Color(0.55, 0.4, 1.0, 0.85)
	beam.points = PackedVector2Array([start, center])
	beam.material = material
	beam.z_index = 21
	add_child(beam)

	var core := Line2D.new()
	core.width = 3.0
	core.default_color = Color(1.0, 0.95, 1.0, 0.95)
	core.points = PackedVector2Array([start, center])
	core.material = material
	core.z_index = 22
	add_child(core)

	var charge := beam.create_tween().set_parallel(true)
	charge.tween_property(beam, "width", 46.0, 0.14)
	charge.tween_property(core, "width", 16.0, 0.14)
	await get_tree().create_timer(0.2).timeout
	if not is_inside_tree():
		return

	var release := beam.create_tween().set_parallel(true)
	release.tween_property(beam, "width", 0.0, 0.3)
	release.tween_property(beam, "modulate:a", 0.0, 0.3)
	release.tween_property(core, "width", 0.0, 0.3)
	release.tween_property(core, "modulate:a", 0.0, 0.3)
	release.finished.connect(beam.queue_free)
	release.finished.connect(core.queue_free)
	_spawn_ultimate_explosion(center, 1.2)


## Archer: a volley of arrows that each burst where they land.
func _spawn_ultimate_arrows(center: Vector2) -> void:
	var start := (
		player_sprite.global_position
		if is_instance_valid(player_sprite)
		else Vector2(200.0, center.y)
	)
	for index in 6:
		var arrow := Polygon2D.new()
		arrow.polygon = PackedVector2Array([
			Vector2(-24, -2), Vector2(10, -2), Vector2(18, 0),
			Vector2(10, 2), Vector2(-24, 2), Vector2(-28, 0)
		])
		arrow.color = Color(1.0, 0.9, 0.55)
		arrow.position = start + Vector2(0.0, randf_range(-18.0, 18.0))
		arrow.rotation = (center - arrow.position).angle()
		arrow.z_index = 21
		add_child(arrow)

		var target := center + Vector2(
			randf_range(-40.0, 40.0), randf_range(-40.0, 40.0)
		)
		var tween := arrow.create_tween()
		tween.tween_property(
			arrow, "global_position", target, randf_range(0.16, 0.28)
		)
		tween.tween_callback(_spawn_arrow_explosion.bind(arrow, target))
		await get_tree().create_timer(0.04).timeout


func _spawn_arrow_explosion(arrow: Node2D, at: Vector2) -> void:
	if is_instance_valid(arrow):
		arrow.queue_free()
	if is_inside_tree():
		_spawn_ultimate_explosion(at, 0.6)


## Big flashy explosion sprite: ring, glow and embers.
func _spawn_ultimate_explosion(center: Vector2, size_scale := 1.0) -> void:
	var ring := Line2D.new()
	ring.width = 6.0 * size_scale
	ring.default_color = Color(1.0, 0.75, 0.35, 0.95)
	ring.closed = true
	ring.points = _make_circle_points(24.0, 32)
	ring.position = center
	ring.z_index = 22
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = material
	add_child(ring)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector2(6.0, 6.0) * size_scale, 0.4)
	tween.tween_property(ring, "modulate:a", 0.0, 0.4)
	tween.finished.connect(ring.queue_free)

	_spawn_impact_glow(
		center,
		2.0 * size_scale,
		14.0 * size_scale,
		0.45,
		Color(1.0, 0.8, 0.4),
		0.95
	)
	_spawn_attack_sparks(
		center,
		Color(1.0, 0.8, 0.4),
		int(26 * size_scale),
		0.5,
		120.0,
		380.0,
		0.25,
		0.7
	)


## Thin crescent used for the Knight's sword slashes.
func _make_slash_shape(length: float, thickness: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var segments := 8
	for index in segments + 1:
		var t := float(index) / float(segments)
		points.append(Vector2(
			lerpf(-length * 0.5, length * 0.5, t),
			-sin(t * PI) * thickness
		))
	for index in range(segments, -1, -1):
		var t := float(index) / float(segments)
		points.append(Vector2(
			lerpf(-length * 0.5, length * 0.5, t),
			-sin(t * PI) * thickness * 0.25
		))
	return points


func _play_normal_impact(amount: int) -> void:
	if not is_inside_tree() or not is_instance_valid(enemy_sprite):
		return

	var impact_position := enemy_sprite.global_position
	_spawn_screen_flash(Color(1.0, 0.9, 0.55), 0.14, 0.16)
	_spawn_impact_glow(
		impact_position,
		1.0,
		4.0,
		0.2,
		Color(1.0, 0.95, 0.75),
		0.7
	)
	_spawn_shockwave(
		impact_position,
		0.0,
		14.0,
		55.0,
		Color(1.0, 0.82, 0.45),
		4.0,
		0.28
	)
	_spawn_attack_sparks(
		impact_position,
		Color(1.0, 0.85, 0.45),
		14,
		0.35,
		120.0,
		280.0,
		0.2,
		0.55
	)
	_spawn_damage_popup(
		amount,
		impact_position,
		Color(1.0, 0.92, 0.62),
		38,
		70.0,
		0.6
	)


func _play_enemy_impact(amount: int) -> void:
	if not is_inside_tree() or not is_instance_valid(player_sprite):
		return

	var impact_position := player_sprite.global_position
	_spawn_screen_flash(Color(0.95, 0.18, 0.12), 0.18, 0.2)
	_spawn_impact_glow(
		impact_position,
		1.0,
		4.5,
		0.22,
		Color(1.0, 0.3, 0.22),
		0.7
	)
	_spawn_shockwave(
		impact_position,
		0.0,
		12.0,
		48.0,
		Color(1.0, 0.3, 0.22),
		3.5,
		0.3
	)
	_spawn_attack_sparks(
		impact_position,
		Color(1.0, 0.35, 0.25),
		12,
		0.35,
		100.0,
		250.0,
		0.2,
		0.5
	)
	_spawn_damage_popup(
		amount,
		impact_position,
		Color(1.0, 0.4, 0.32),
		42,
		80.0,
		0.65
	)


func _spawn_heal_sparks(center: Vector2) -> void:
	var sparks := CPUParticles2D.new()
	sparks.global_position = center
	sparks.amount = 30
	sparks.lifetime = 0.9
	sparks.one_shot = true
	sparks.explosiveness = 0.55
	sparks.direction = Vector2.UP
	sparks.spread = 55.0
	sparks.gravity = Vector2(0.0, -80.0)
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 150.0
	sparks.scale_amount_min = 0.2
	sparks.scale_amount_max = 0.65
	sparks.color = Color(0.6, 1.0, 0.65)
	sparks.texture = _get_spark_texture()
	sparks.z_index = 21
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sparks.material = material
	add_child(sparks)
	sparks.emitting = true

	await get_tree().create_timer(sparks.lifetime + 0.2).timeout
	if is_instance_valid(sparks):
		sparks.queue_free()


func _spawn_screen_flash(color: Color, peak_alpha: float, fade_time: float) -> void:
	var layer := get_node_or_null("CanvasLayer") as CanvasLayer
	if layer == null:
		return

	var flash := ColorRect.new()
	flash.color = Color(color.r, color.g, color.b, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flash.material = material
	layer.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.move_child(flash, 0)

	var tween := create_tween()
	tween.tween_property(flash, "color:a", peak_alpha, 0.05)
	tween.tween_property(flash, "color:a", 0.0, fade_time)
	tween.finished.connect(flash.queue_free)


func _punch_label(label: Label, target_scale: float, duration: float) -> void:
	if not is_instance_valid(label):
		return

	label.pivot_offset = label.size * 0.5
	label.modulate = ULTIMATE_COLOR
	var tween := create_tween()
	tween.tween_property(
		label, "scale", Vector2.ONE * target_scale, duration * 0.25
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(
		label, "scale", Vector2.ONE, duration * 0.75
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(label, "modulate", Color.WHITE, duration)


func _spawn_shockwave(
	center: Vector2,
	delay: float,
	start_radius: float,
	end_radius: float,
	color: Color,
	width := 10.0,
	duration := 0.55
) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if not is_inside_tree():
		return

	var ring := Line2D.new()
	ring.width = width
	ring.default_color = color
	ring.closed = true
	ring.points = _make_circle_points(start_radius, 40)
	ring.global_position = center
	ring.z_index = 20
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = material
	add_child(ring)

	var scale_factor := end_radius / maxf(start_radius, 1.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(
		ring, "scale", Vector2.ONE * scale_factor, duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "modulate:a", 0.0, duration)
	tween.finished.connect(ring.queue_free)


func _make_circle_points(radius: float, count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(count):
		var angle := TAU * float(index) / float(count)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _spawn_light_pillar(center: Vector2) -> void:
	var pillar := Line2D.new()
	pillar.width = 34.0
	pillar.points = PackedVector2Array([
		Vector2(0.0, -700.0),
		Vector2(0.0, 700.0)
	])
	pillar.global_position = center
	pillar.z_index = 18
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.9, 0.45, 0.0))
	gradient.set_color(1, Color(1.0, 0.9, 0.45, 0.0))
	gradient.add_point(0.5, Color(1.0, 0.95, 0.7, 1.0))
	pillar.gradient = gradient
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	pillar.material = material
	add_child(pillar)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(pillar, "width", 0.0, 0.35).set_trans(
		Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_IN)
	tween.tween_property(pillar, "modulate:a", 0.0, 0.35)
	tween.finished.connect(pillar.queue_free)


func _spawn_impact_glow(
	center: Vector2,
	start_scale := 3.0,
	end_scale := 14.0,
	duration := 0.32,
	tint := Color.WHITE,
	alpha := 0.95
) -> void:
	var glow := Sprite2D.new()
	glow.texture = _get_spark_texture()
	glow.global_position = center
	glow.scale = Vector2.ONE * start_scale
	glow.modulate = Color(tint.r, tint.g, tint.b, alpha)
	glow.z_index = 22
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = material
	add_child(glow)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(
		glow, "scale", Vector2.ONE * end_scale, duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(glow, "modulate:a", 0.0, duration)
	tween.finished.connect(glow.queue_free)


func _spawn_attack_sparks(
	center: Vector2,
	color: Color,
	count: int,
	lifetime: float,
	min_speed: float,
	max_speed: float,
	scale_min: float,
	scale_max: float
) -> void:
	var sparks := CPUParticles2D.new()
	sparks.global_position = center
	sparks.amount = count
	sparks.lifetime = lifetime
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.direction = Vector2.UP
	sparks.spread = 180.0
	sparks.gravity = Vector2(0.0, 650.0)
	sparks.initial_velocity_min = min_speed
	sparks.initial_velocity_max = max_speed
	sparks.scale_amount_min = scale_min
	sparks.scale_amount_max = scale_max
	sparks.color = color
	sparks.texture = _get_spark_texture()
	sparks.z_index = 21
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sparks.material = material
	add_child(sparks)
	sparks.emitting = true

	await get_tree().create_timer(sparks.lifetime + 0.2).timeout
	if is_instance_valid(sparks):
		sparks.queue_free()


func _spawn_damage_popup(
	amount: int,
	center: Vector2,
	color := Color(1.0, 0.9, 0.35),
	font_size := 54,
	rise_distance := 110.0,
	duration := 0.8
) -> void:
	_spawn_floating_text(
		"-%d" % amount,
		center,
		color,
		font_size,
		rise_distance,
		duration
	)


func _spawn_heal_popup(amount: int, center: Vector2) -> void:
	_spawn_floating_text(
		"+%d" % amount,
		center,
		Color(0.55, 1.0, 0.6),
		42,
		90.0,
		0.9
	)


func _spawn_floating_text(
	text: String,
	center: Vector2,
	color: Color,
	font_size: int,
	rise_distance: float,
	duration: float
) -> void:
	var popup := Label.new()
	popup.text = text
	popup.add_theme_font_override("font", ULTIMATE_FONT)
	popup.add_theme_font_size_override("font_size", font_size)
	popup.add_theme_color_override("font_color", color)
	popup.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.02))
	popup.add_theme_constant_override("outline_size", 10)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.z_index = 30
	add_child(popup)
	popup.global_position = center + Vector2(-50.0, -110.0)

	var start_position := popup.global_position
	var tween := create_tween().set_parallel(true)
	tween.tween_property(
		popup, "global_position",
		start_position + Vector2(0.0, -rise_distance),
		duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, duration).set_delay(0.25)
	tween.tween_property(
		popup, "scale", Vector2(1.25, 1.25), 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.finished.connect(popup.queue_free)


func _flash_and_shake_enemy() -> void:
	if not is_instance_valid(enemy_sprite):
		return

	var original_position := enemy_sprite.position
	var original_scale := enemy_sprite.scale
	enemy_sprite.modulate = Color(2.2, 1.9, 0.9)

	var flash_tween := create_tween()
	flash_tween.tween_property(enemy_sprite, "modulate", Color.WHITE, 0.35)

	var punch_tween := create_tween()
	punch_tween.tween_property(
		enemy_sprite, "scale", original_scale * 1.12, 0.07
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	punch_tween.tween_property(
		enemy_sprite, "scale", original_scale, 0.22
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var shake_tween := create_tween()
	for index in range(6):
		var offset := Vector2(randf_range(-12.0, 12.0), randf_range(-7.0, 7.0))
		shake_tween.tween_property(
			enemy_sprite, "position", original_position + offset, 0.035
		)
	shake_tween.tween_property(enemy_sprite, "position", original_position, 0.06)


func _get_spark_texture() -> GradientTexture2D:
	if _spark_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		gradient.set_color(1, Color(1.0, 0.6, 0.1, 0.0))
		gradient.add_point(0.35, Color(1.0, 0.9, 0.55, 0.9))
		_spark_texture = GradientTexture2D.new()
		_spark_texture.gradient = gradient
		_spark_texture.width = 64
		_spark_texture.height = 64
		_spark_texture.fill = GradientTexture2D.FILL_RADIAL
		_spark_texture.fill_from = Vector2(0.5, 0.5)
		_spark_texture.fill_to = Vector2(1.0, 0.5)
	return _spark_texture


func _calculate_enemy_damage() -> int:
	var base := maxi(enemy_damage, 1)
	if _is_antichristos():
		base = maxi(int(round(float(base) * (1.0 + 0.07 * boss_rage))), 1)
	elif _is_hellboss():
		# Same flat base as his Sanctum fight; Porcillion's heat still
		# sharpens it a little.
		base = BEELZEBUB_PROJECTILE_DAMAGE
		base = maxi(
			int(round(float(base) * (1.0 + 0.08 * float(_porcillion_heat)))),
			1
		)
		if _imp_boost_turns > 0:
			# Casiphia's empowering rite: +15%.
			base = maxi(int(round(float(base) * 1.15)), 1)
	elif _is_beelzebub():
		# Flat projectile base, independent of dungeon scaling. Even at max
		# rage this tops out at 44 before the hero's defense.
		base = BEELZEBUB_PROJECTILE_DAMAGE
		if _beelzebub_rage > 0:
			base = maxi(
				int(round(
					float(base) * (1.0 + 0.12 * float(_beelzebub_rage))
				)),
				1
			)
	var defense := maxi(PlayerData.saved_defense, 0)
	# Every boss hits harder in this difficulty pass.
	if enemy_type == "boss":
		base = maxi(int(round(float(base) * BOSS_DAMAGE_MULTIPLIER)), 1)
	var mitigation := clampf(float(defense) / float(defense + 80), 0.0, 0.45)
	var reduced := int(round(float(base) * (1.0 - mitigation)))
	return maxi(reduced, 1)


func _on_puzzle_finished(success: bool) -> void:
	if battle_ended:
		return

	print("Puzzle finished. Success: ", success)
	var elapsed := 0.0
	var allowed := 15.0
	if is_instance_valid(current_puzzle):
		elapsed = float(current_puzzle.get("puzzle_elapsed_seconds"))
		allowed = maxf(float(current_puzzle.get("puzzle_time")), 0.001)
		current_puzzle.queue_free()
		current_puzzle = null

	if success:
		# The faster the pattern was solved, the better the odds that the
		# follow-up strike hits much harder.
		var speed_ratio := clampf(1.0 - elapsed / allowed, 0.0, 1.0)
		var bonus_chance := lerpf(
			PUZZLE_SPEED_BONUS_MIN_CHANCE,
			PUZZLE_SPEED_BONUS_MAX_CHANCE,
			speed_ratio
		)
		if randf() < bonus_chance:
			_puzzle_speed_multiplier = PUZZLE_SPEED_BONUS_MULTIPLIER
			if is_instance_valid(player_sprite):
				_spawn_floating_text(
					"FAST CLEAR! +%d%% DMG"
					% int(round((PUZZLE_SPEED_BONUS_MULTIPLIER - 1.0) * 100.0)),
					player_sprite.global_position,
					Color(1.0, 0.9, 0.45),
					30,
					70.0,
					0.8
				)
		else:
			print(
				"Puzzle clear took %.2fs; no speed bonus this time." % elapsed
			)

		await get_tree().create_timer(1.0).timeout
		if battle_ended:
			return

		await player_attack()
		if battle_ended:
			return
	else:
		print("Puzzle failed! ", enemy_type.capitalize(), " takes no damage.")

	if battle_ended:
		return

	boss_ui.visible = true
	player_ui.visible = true
	turn_label.visible = true
	actions.visible = true
	player_turn = false
	update_turn_ui()

	if _tutorial_battle:
		if success:
			_show_tutorial_subtitle(
				"Well struck! Now the enemy attacks - dodge with W, A, S, D.",
				5.0
			)
		else:
			_show_tutorial_subtitle(
				"The pattern slipped away, but no harm done. Try again next turn.",
				4.0
			)

	$BattleTimer.start()
	await $BattleTimer.timeout
	if not battle_ended:
		boss_turn()


func damage_boss(amount: int, is_ultimate := false) -> void:
	if battle_ended:
		return

	var final_amount := maxi(amount, 1)
	var previous_hp := enemy_hp
	enemy_hp = maxi(enemy_hp - final_amount, 0)
	boss_hp_bar.max_value = maxf(boss_hp_bar.max_value, float(maxi(enemy_hp, 1)))
	boss_hp_bar.value = enemy_hp
	if is_ultimate:
		_play_ultimate_impact(final_amount)
		AudioManager.play_sfx(&"hit", 2.0, 0.05)
		AudioManager.play_sfx(&"hit_alt", -2.0, 0.05)
	else:
		_play_normal_impact(final_amount)
		AudioManager.play_sfx(
			&"hit" if randi() % 2 == 0 else &"hit_alt", -3.0, 0.08
		)
	print(
		enemy_type.capitalize(),
		" took ",
		final_amount,
		" damage (",
		previous_hp,
		" -> ",
		enemy_hp,
		"/",
		int(boss_hp_bar.max_value),
		")"
	)
	_priestess_on_player_damage_dealt(final_amount)
	_apply_lifesteal(final_amount)
	_arm_sanctum_flame()

	if _is_antichristos() and enemy_hp > 0 and randf() < 0.35:
		_show_boss_speech(_random_line(ANTICHRISTOS_HURT_LINES))

	if _is_hellboss() and enemy_hp > 0 and randf() < 0.3:
		_show_boss_speech(_random_line(HELLBOSS_HURT_LINES))

	if _is_beelzebub() and enemy_hp > 0:
		if randf() < 0.35:
			_show_boss_speech(_random_line(BEELZEBUB_HURT_LINES))
		# Every wound stokes his rage for his next turn.
		_beelzebub_gain_rage()

	if _is_minotaur() and enemy_hp > 0:
		# The Minotaur's rage builds as he is wounded: more axes each dodge.
		boss_rage = mini(boss_rage + 1, 10)
		_update_minotaur_rage_ui()

	if (
		_is_antichristos()
		and enemy_hp > 0
		and not _antichristos_phase2
		and enemy_hp <= int(round(boss_hp_bar.max_value)) / 2
	):
		_enter_antichristos_phase2()

	if (
		_is_hellboss()
		and enemy_hp > 0
		and not _hellboss_phase2
		and _hellboss_max_hp > 0
		and enemy_hp <= int(round(float(_hellboss_max_hp) * 0.5))
	):
		_hellboss_phase2 = true
		_porcillion_heat = maxi(_porcillion_heat, 2)
		_update_porcillion_heat_label()
		_show_boss_speech(_random_line(HELLBOSS_PHASE2_LINES), 3.4)

	if (
		_is_beelzebub()
		and enemy_hp > 0
		and not _beelzebub_phase2
		and _beelzebub_max_hp > 0
		and enemy_hp <= int(round(float(_beelzebub_max_hp) * 0.5))
	):
		_beelzebub_phase2 = true
		_show_boss_speech(_random_line(BEELZEBUB_PHASE2_LINES), 3.4)

	# Casiphia's love refuses to let him die the first time.
	if _is_hellboss() and enemy_hp <= 0 and not _hellboss_revived:
		await _casiphia_resurrect()

	# Beelzebub is spat back out of Hell at full strength, once.
	if _is_beelzebub() and enemy_hp <= 0 and not _beelzebub_revived:
		await _beelzebub_revive()

	# The Minotaur refuses to fall: once at 0 HP he rises at half health,
	# enraged.
	if _is_minotaur() and enemy_hp <= 0 and not _minotaur_enraged:
		await _minotaur_enrage()

	# Antichristos ascends once at 0 HP, returning at half health in a rage.
	if _is_antichristos() and enemy_hp <= 0 and not _antichristos_revived:
		await _antichristos_ascend()

	if enemy_hp <= 0:
		enemy_hp = 0
		boss_hp_bar.value = 0
		if enemy_type == "boss":
			await boss_defeated()
		else:
			await enemy_defeated()
		return

	if not is_ultimate:
		if enemy_type == "boss":
			boss_hit_effect()
		else:
			await boss_hit_effect()


func boss_hit_effect() -> void:
	if boss_hit_effect_running or battle_ended:
		return

	boss_hit_effect_running = true
	enemy_sprite.modulate = Color(1.0, 0.2, 0.2)
	await get_tree().create_timer(0.15).timeout
	if is_instance_valid(enemy_sprite):
		enemy_sprite.modulate = Color.WHITE
	boss_hit_effect_running = false


func boss_turn() -> void:
	if battle_ended:
		return

	print(enemy_type.to_upper(), " TURN")
	# Sanctum Flame burns before the enemy acts.
	_tick_sanctum_flame()
	if _is_antichristos():
		_show_boss_speech(_random_line(ANTICHRISTOS_TURN_LINES))
	elif _is_hellboss():
		_hellboss_turn += 1
		_tick_imp_boost()
		_show_boss_speech(_random_line(HELLBOSS_TURN_LINES))
	elif _is_beelzebub():
		_beelzebub_turn += 1
		_show_boss_speech(_random_line(BEELZEBUB_TURN_LINES))
	start_dodge_phase()


func start_dodge_phase() -> void:
	if battle_ended:
		return

	attack_button.disabled = true
	skill_button.disabled = true
	actions.visible = false
	boss_ui.visible = true
	player_ui.visible = true
	turn_label.visible = true

	# Beelzebub's magic cup replaces the dodge on its own cooldown.
	if _is_beelzebub() and _beelzebub_turn >= _beelzebub_cup_available_turn:
		_beelzebub_cup_available_turn = _beelzebub_turn + 3
		turn_label.text = "MAGIC CUP!"
		await _run_cup_puzzle()
		if not battle_ended:
			_finish_enemy_turn()
		return

	turn_label.text = "DODGE THE SIGIL!" if _is_antichristos() else "DODGE!"
	dodge_popup.visible = true

	if _tutorial_battle and not _tutorial_dodge_taught:
		_tutorial_dodge_taught = true
		_show_tutorial_subtitle(
			"Here it comes! Move with W, A, S, D to dodge the attack.", 5.0
		)

	match enemy_type:
		"goblin":
			dodge_battle.start_goblin_dodge()
		"orc":
			dodge_battle.start_orc_dodge()
		_:
			if _is_antichristos():
				dodge_battle.start_antichristos_dodge(boss_rage)
			elif _is_hellboss():
				dodge_battle.start_hellboss_dodge(_porcillion_heat)
			elif _is_beelzebub():
				# Two medium patterns rotate; the hardest one only returns
				# after a two-turn cooldown.
				var pattern := 0
				if _beelzebub_turn >= _beelzebub_hard_available_turn:
					pattern = 2
					_beelzebub_hard_available_turn = _beelzebub_turn + 3
					turn_label.text = "DODGE THE INFERNO!"
				else:
					pattern = 1 if _beelzebub_turn % 2 == 0 else 0
				dodge_battle.start_beelzebub_dodge(pattern, _beelzebub_rage)
			else:
				dodge_battle.start_boss_dodge(boss_rage, _minotaur_enraged)

	await dodge_battle.dodge_finished
	if battle_ended:
		return

	if _is_hellboss():
		_hellboss_after_dodge()

	_finish_enemy_turn()


## Shared tail of an enemy turn: hand control back to the player, tick
## cooldowns and let Beelzebub's rage cool down.
func _finish_enemy_turn() -> void:
	dodge_popup.visible = false
	turn_label.text = "PLAYER TURN"
	actions.visible = true
	if skill_cooldown > 0:
		skill_cooldown -= 1
	if ultimate_cooldown > 0:
		ultimate_cooldown -= 1
	player_turn = true
	update_turn_ui()
	_priestess_on_player_turn_started()
	_beelzebub_end_rage_turn()
	if _imp_boost_turns > 0:
		_imp_boost_turns -= 1

	if _tutorial_battle:
		_show_tutorial_subtitle(
			"Your turn again. Press ATTACK and repeat the pattern.", 6.0
		)
		_pulse_attack_button()


## The magic cup attack: the player gets one guess. A correct guess wounds
## Beelzebub, a wrong guess (or running out of time) wounds the player.
func _run_cup_puzzle() -> void:
	if battle_ended:
		return

	_show_boss_speech(_random_line(BEELZEBUB_CUP_LINES), 4.0)
	await get_tree().create_timer(0.9).timeout
	if battle_ended or not is_inside_tree():
		return

	var cup_puzzle = MAGIC_CUP_PUZZLE_SCENE.instantiate()
	$CanvasLayer.add_child(cup_puzzle)
	var guessed_correctly: bool = await cup_puzzle.cup_puzzle_finished
	if is_instance_valid(cup_puzzle):
		cup_puzzle.queue_free()
	if battle_ended:
		return

	if guessed_correctly:
		_show_boss_speech("Impossible... my cups never lie!", 3.0)
		await get_tree().create_timer(0.5).timeout
		if battle_ended:
			return
		var damage := maxi(
			int(round(float(_beelzebub_max_hp) * 0.12)), 30
		)
		await damage_boss(damage)
		return

	_show_boss_speech("Wrong cup, hero. The bomb was always yours.", 3.0)
	# A failed cup puzzle hurts a lot.
	var incoming := CUP_FAIL_DAMAGE
	var unblocked := _priestess_absorb_damage(incoming)
	unblocked = _apply_first_hit_reduction(unblocked)
	player_hp = maxi(player_hp - unblocked, 0)
	_invulnerable_until_msec = Time.get_ticks_msec() + PLAYER_INVULNERABLE_MSEC
	_maybe_trigger_wounded_locket()
	if unblocked > 0:
		_shake_screen(14.0, 0.35)
		AudioManager.play_sfx(&"hurt", -2.0, 0.06)
		_play_enemy_impact(unblocked)
		player_hit_effect()
		if player_hp > 0:
			_register_beelzebub_hit()
	if player_hp <= 0:
		player_defeated()


## Shakes the whole battle view: world sprites plus every UI canvas layer.
func _shake_screen(strength := 12.0, duration := 0.3) -> void:
	_shake_canvas_item(self, "position", position, strength, duration)
	for child in get_children():
		if child is CanvasLayer:
			var layer := child as CanvasLayer
			_shake_canvas_item(layer, "offset", layer.offset, strength, duration)


func _shake_canvas_item(
	target: Object,
	property: String,
	original: Vector2,
	strength: float,
	duration: float
) -> void:
	if target == null:
		return
	var tween := create_tween()
	var steps := 6
	for step in steps:
		var falloff := 1.0 - float(step) / float(steps)
		var offset := Vector2(
			randf_range(-strength, strength) * falloff,
			randf_range(-strength * 0.5, strength * 0.5) * falloff
		)
		tween.tween_property(target, property, original + offset, duration / steps)
	tween.tween_property(target, property, original, duration / steps)


# ---------------------------------------------------------------------------
# EQUIPMENT PASSIVES
# Values live in equipment_catalog.gd; this only reacts to them.
# ---------------------------------------------------------------------------
## Short battle message for a triggered passive.
func _passive_message(text: String, at: Vector2, color: Color) -> void:
	_spawn_floating_text(text, at, color, 24, 56.0, 0.9)


## Careless Blows: the first hit of the battle is reduced.
func _apply_first_hit_reduction(damage: int) -> int:
	var reduction := float(_passives.get("first_hit_reduction", 0.0))
	if _first_hit_mitigated or reduction <= 0.0:
		return damage
	_first_hit_mitigated = true
	var reduced := maxi(int(round(float(damage) * (1.0 - reduction))), 1)
	if is_instance_valid(player_sprite):
		_passive_message(
			"CARELESS BLOWS -%d" % (damage - reduced),
			player_sprite.global_position,
			Color(0.6, 0.85, 1.0)
		)
	return reduced


## Between Torchlight: chance to avoid an attack completely.
func _try_passive_dodge() -> bool:
	var chance := float(_passives.get("dodge_chance", 0.0))
	if chance <= 0.0 or randf() >= chance:
		return false
	if is_instance_valid(player_sprite):
		_passive_message(
			"DODGED!", player_sprite.global_position, Color(0.75, 0.95, 1.0)
		)
	AudioManager.play_sfx(&"whoosh", -4.0, 0.05)
	return true


## Beats When Wounded: one emergency heal per battle.
func _maybe_trigger_wounded_locket() -> void:
	var heal_ratio := float(_passives.get("wounded_heal", 0.0))
	if _wounded_locket_used or heal_ratio <= 0.0 or player_hp <= 0:
		return
	var threshold := float(_passives.get("wounded_threshold", 0.3))
	if float(player_hp) / float(maxi(player_max_hp, 1)) > threshold:
		return
	_wounded_locket_used = true
	var heal := maxi(int(round(float(player_max_hp) * heal_ratio)), 1)
	player_hp = mini(player_hp + heal, player_max_hp)
	if is_instance_valid(player_sprite):
		_passive_message(
			"HEART LOCKET +%d" % heal,
			player_sprite.global_position,
			Color(1.0, 0.6, 0.8)
		)
		_spawn_heal_sparks(player_sprite.global_position)


## Hungry Edge: heal a share of the damage the hero deals.
func _apply_lifesteal(damage: int) -> void:
	var ratio := float(_passives.get("lifesteal", 0.0))
	if ratio <= 0.0 or damage <= 0:
		return
	var before := player_hp
	player_hp = mini(
		player_hp + maxi(int(round(float(damage) * ratio)), 1),
		player_max_hp
	)
	var healed := player_hp - before
	if healed > 0 and is_instance_valid(player_sprite):
		_passive_message(
			"+%d" % healed, player_sprite.global_position, Color(1.0, 0.7, 0.5)
		)


## Sanctum Flame: arms / refreshes the burn on a player attack.
func _arm_sanctum_flame() -> void:
	var turns := int(_passives.get("sanctum_flame_turns", 0))
	if turns > 0 and float(_passives.get("sanctum_flame", 0.0)) > 0.0:
		_sanctum_flame_turns_left = turns


## Ticks the burn at the start of the enemy's turn.
func _tick_sanctum_flame() -> void:
	if _sanctum_flame_turns_left <= 0 or enemy_hp <= 1:
		return
	var ratio := float(_passives.get("sanctum_flame", 0.0))
	if ratio <= 0.0:
		return
	var burn := maxi(int(round(float(PlayerData.saved_attack) * ratio)), 1)
	# The burn never lands the killing blow.
	burn = mini(burn, enemy_hp - 1)
	enemy_hp -= burn
	boss_hp_bar.value = enemy_hp
	_sanctum_flame_turns_left -= 1
	_spawn_damage_popup(
		burn, enemy_sprite.global_position, Color(1.0, 0.5, 0.15), 34, 70.0, 0.7
	)
	_passive_message(
		"SANCTUM FLAME",
		enemy_sprite.global_position + Vector2(0.0, -30.0),
		Color(1.0, 0.55, 0.2)
	)


func _on_dodge_player_hit() -> void:
	print("1. hit received, attacking=", enemy_attacking, " ended=", battle_ended)
	if battle_ended or enemy_attacking:
		return
	if Time.get_ticks_msec() < _invulnerable_until_msec:
		print("Player is still immune (i-frames).")
		return
	enemy_attacking = true
	# Snapshot which projectile hit us before the counterattack animation
	# gives other projectiles a chance to land.
	var hit_damage_multiplier := 1.0
	var hit_flat_damage := 0
	if is_instance_valid(dodge_battle):
		hit_damage_multiplier = float(
			dodge_battle.get("last_hit_damage_multiplier")
		)
		hit_flat_damage = int(dodge_battle.get("last_hit_flat_damage"))

	print(enemy_type.capitalize(), " attack hit the player!")
	await get_tree().create_timer(0.5).timeout
	print("2. starting enemy_attack")
	if battle_ended:
		enemy_attacking = false
		return

	print("3. enemy_attack finished")
	await enemy_attack()
	if battle_ended:
		enemy_attacking = false
		return

	var incoming_damage := _calculate_enemy_damage()
	if hit_flat_damage > 0:
		# Flat-damage attacks (the succubus' hearts) always deal their own
		# value - exactly 1 HP - instead of the boss's damage.
		incoming_damage = hit_flat_damage
	else:
		# Summon attacks carry their own (reduced) damage multiplier.
		incoming_damage = maxi(
			int(round(float(incoming_damage) * hit_damage_multiplier)),
			1
		)
	# Between Torchlight can avoid the hit entirely, then Careless Blows
	# softens the first one that does land.
	if _try_passive_dodge():
		incoming_damage = 0
	else:
		incoming_damage = _apply_first_hit_reduction(incoming_damage)
	# Spear projectiles punch straight through the Priestess's shield.
	player_hp = maxi(player_hp - incoming_damage, 0)
	# Half a second of immunity after taking a hit.
	_invulnerable_until_msec = Time.get_ticks_msec() + PLAYER_INVULNERABLE_MSEC
	_maybe_trigger_wounded_locket()
	print("Player HP: ", player_hp, " (-", incoming_damage, ")")
	if incoming_damage > 0:
		_shake_screen(16.0, 0.35)
		AudioManager.play_sfx(&"hurt", -2.0, 0.06)
		_play_enemy_impact(incoming_damage)
		if enemy_type == "boss":
			player_hit_effect()
		else:
			await player_hit_effect()

	# His strikes leave the hero burning.
	if (_is_beelzebub() or _is_hellboss()) and incoming_damage > 0 and player_hp > 0:
		_register_beelzebub_hit()

	# A hit that lands on the hero bleeds off one Minotaur rage stack.
	if _is_minotaur() and incoming_damage > 0 and boss_rage > 0:
		boss_rage -= 1
		_update_minotaur_rage_ui()
		if is_instance_valid(dodge_battle):
			dodge_battle.set("beelzebub_rage", boss_rage)

	enemy_attacking = false

	if _is_antichristos():
		_absorb_hit_rage()

	if player_hp <= 0:
		player_defeated()
	elif Session.is_logged_in() and not BattleData.battle_overlay_active and not GameAPI.save_progress():
		push_error("Could not start saving player HP after an enemy attack.")


func _on_player_health_changed(current_hp: int, maximum_hp: int) -> void:
	player_hp_bar.max_value = maximum_hp
	player_hp_bar.value = current_hp


func _absorb_hit_rage() -> void:
	# Rage is deliberately capped so a long fight stays recoverable.
	boss_rage = mini(boss_rage + 1, 10)
	var maximum := maxi(int(round(boss_hp_bar.max_value)), 1)
	var heal_amount := maxi(int(round(float(maximum) * 0.015)), 1)
	var before := enemy_hp
	enemy_hp = mini(enemy_hp + heal_amount, maximum)
	boss_hp_bar.value = enemy_hp
	var healed := enemy_hp - before
	if healed > 0:
		AudioManager.play_sfx(&"heal", -8.0)
		_spawn_floating_text(
			"+%d" % healed,
			enemy_sprite.global_position,
			Color(0.55, 1.0, 0.6),
			34,
			70.0,
			0.8
		)
		_spawn_heal_sparks(enemy_sprite.global_position)
	_update_rage_ui()
	if is_instance_valid(dodge_battle):
		dodge_battle.set("antichristos_rage", boss_rage)
	_show_boss_speech(_random_line(ANTICHRISTOS_RAGE_LINES))


func _enter_antichristos_phase2() -> void:
	_antichristos_phase2 = true
	boss_rage = mini(boss_rage + 2, 10)
	_update_rage_ui()
	if is_instance_valid(dodge_battle):
		dodge_battle.set("antichristos_rage", boss_rage)
	_spawn_screen_flash(Color(0.62, 0.2, 1.0), 0.55, 0.5)
	_show_boss_speech(_random_line(ANTICHRISTOS_PHASE2_LINES), 3.4)


## The Minotaur's rage bar fills as he takes damage.
func _update_minotaur_rage_ui() -> void:
	if is_instance_valid(boss_rage_label):
		boss_rage_label.visible = boss_rage > 0
		boss_rage_label.text = "RAGE x%d  ·  MORE AXES" % boss_rage
		boss_rage_label.add_theme_color_override(
			"font_color", Color(0.95, 0.55, 0.2)
		)
	if is_instance_valid(boss_rage_bar):
		boss_rage_bar.visible = boss_rage > 0
		boss_rage_bar.max_value = 10.0
		boss_rage_bar.value = float(boss_rage)


func _update_rage_ui() -> void:
	if not is_instance_valid(boss_rage_label):
		return
	boss_rage_label.visible = boss_rage > 0
	boss_rage_label.text = "RAGE x%d  (+%d%% DMG)" % [
		boss_rage,
		int(round(float(boss_rage) * 7.0)),
	]
	if is_instance_valid(boss_rage_bar):
		boss_rage_bar.visible = boss_rage > 0
		boss_rage_bar.max_value = 10.0
		boss_rage_bar.value = float(boss_rage)


func _random_line(lines: Array) -> String:
	if lines.is_empty():
		return ""
	return str(lines[randi() % lines.size()])


func _show_boss_speech(text: String, duration := 2.8) -> void:
	if not _boss_can_speak() or text.is_empty():
		return
	if not is_instance_valid(speech_bubble) or not is_instance_valid(speech_label):
		return

	speech_label.text = (
		("✦ NICK BEELZEBUB: " + text) if _is_beelzebub() else text
	)
	speech_bubble.visible = true
	speech_bubble.modulate.a = 1.0

	if _speech_tween and _speech_tween.is_valid():
		_speech_tween.kill()
	_speech_tween = create_tween()
	_speech_tween.tween_interval(duration)
	_speech_tween.tween_property(speech_bubble, "modulate:a", 0.0, 0.35)
	_speech_tween.tween_callback(_hide_boss_speech)


func _hide_boss_speech() -> void:
	if is_instance_valid(speech_bubble):
		speech_bubble.visible = false
		speech_bubble.modulate.a = 1.0


func player_hit_effect() -> void:
	if player_hit_effect_running:
		return

	player_hit_effect_running = true
	player_sprite.modulate = Color(1.0, 0.15, 0.15)
	await get_tree().create_timer(0.2).timeout
	if is_instance_valid(player_sprite) and player_hp > 0:
		player_sprite.modulate = Color.WHITE
	player_hit_effect_running = false


## Randomly spawned room enemies carry this meta so they are counted in the
## dungeon enemies database even if the battle flag was not set by their scene.
func _counts_as_dungeon_enemy() -> bool:
	if BattleData.enemy_is_dungeon:
		return true
	var engaged := BattleData.enemy as Node
	return (
		is_instance_valid(engaged)
		and bool(engaged.get_meta("counts_as_dungeon_enemy", false))
	)


## Which area's "defeat 10 orcs" objective this orc belonged to, if any.
## Floor 1 shares one counter; Rooms D/E/F each have their own.
func _orc_objective_area_id() -> String:
	var path := BattleData.current_floor_path
	if path.is_empty():
		path = BattleData.return_scene
	if path.is_empty():
		return ""
	if path.contains("Floor 1/"):
		return "floor1"
	for room_id in ["room_d", "room_e", "room_f"]:
		if path.contains(room_id + ".tscn"):
			return room_id
	return ""


func _record_orc_objective_kill() -> void:
	if enemy_type != "orc":
		return
	var area_id := _orc_objective_area_id()
	if area_id.is_empty():
		return
	var kills := Session.record_orc_kill(area_id)
	print(
		"ORC OBJECTIVE [",
		area_id,
		"]: ",
		kills,
		"/",
		Session.ORC_OBJECTIVE_TARGET
	)


## Gold dropped by the defeated boss as coins.
func _boss_gold_drop() -> int:
	# The Minotaur and Antichristos both drop a fixed 600.
	if BattleData.boss_id in ["minotaur", "antichristos"]:
		return 600
	return maxi(BattleData.enemy_gold_reward, Session.BOSS_GOLD) * 2


## Hands gold to the dungeon as coin pickups. Falls back to awarding it
## directly when there is no dungeon (e.g. the tutorial battle).
func _drop_gold(amount: int) -> void:
	if amount <= 0:
		return
	var drop_position := BattleData.return_position
	if is_instance_valid(BattleData.enemy) and BattleData.enemy is Node2D:
		drop_position = (BattleData.enemy as Node2D).global_position

	var dungeon_manager := get_tree().get_first_node_in_group("dungeon_manager")
	if (
		dungeon_manager == null
		or not dungeon_manager.has_method("drop_gold")
		or not dungeon_manager.is_inside_tree()
	):
		# The dungeon is stashed while a battle overlay runs: the manager
		# drops these coins as soon as it is back in the tree.
		if BattleData.battle_overlay_active:
			BattleData.pending_gold_drop += amount
			BattleData.pending_gold_drop_position = drop_position
		else:
			Session.award_gold(amount)
		return
	dungeon_manager.call("drop_gold", amount, drop_position)


func enemy_defeated() -> void:
	if battle_ended:
		return

	battle_ended = true
	BattleData.enemy_defeated = true
	print(enemy_type.to_upper(), " DEFEATED!")
	turn_label.visible = true
	turn_label.text = "ENEMY DEFEATED!"
	attack_button.disabled = true
	skill_button.disabled = true
	ultimate_button.disabled = true
	actions.visible = false
	enemy_sprite.modulate = Color.WHITE

	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return
	if is_instance_valid(enemy_sprite):
		if enemy_sprite.sprite_frames.has_animation("hurt"):
			enemy_sprite.play("hurt")
		else:
			enemy_sprite.stop()

	var should_save_progress := false
	var kill_recorded := false
	var spawn_id := str(BattleData.get_meta("enemy_spawn_id", ""))
	if not spawn_id.is_empty():
		should_save_progress = Session.record_cleared_spawn(spawn_id)

	if not BattleData.kill_counted:
		BattleData.kill_counted = true
		kill_recorded = true
		_record_orc_objective_kill()
		if _counts_as_dungeon_enemy():
			# Gold is dropped as coins in the dungeon instead of awarded here.
			Session.record_dungeon_enemy_kill(
				BattleData.enemy_exp_reward,
				0,
				BattleData.enemy_score_reward
			)
			print(
				"DUNGEON KILLS: ",
				Session.dungeon_enemies_defeated,
				"/10"
			)
		else:
			Session.record_normal_mob_kill(
				BattleData.enemy_exp_reward,
				0,
				BattleData.enemy_score_reward
			)
		_drop_gold(
			BattleData.enemy_gold_reward * Session.GOLD_DROP_MULTIPLIER
		)
		should_save_progress = true

	if should_save_progress and not BattleData.battle_overlay_active:
		if Session.is_logged_in():
			print("Saving enemy kill and reward data to database...")
			if not GameAPI.save_progress():
				push_error("Could not start saving the enemy kill and cleared spawn.")
		elif kill_recorded:
			print("WARNING: Not logged in; kill count was not saved.")
		else:
			print("WARNING: Not logged in; cleared spawn was not saved.")

	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return

	_end_battle("win")


func boss_defeated() -> void:
	if battle_ended:
		return

	battle_ended = true
	BattleData.enemy_defeated = true
	BattleData.kill_counted = true
	print("BOSS DEFEATED!")
	turn_label.visible = true
	turn_label.text = "BOSS DEFEATED!"
	attack_button.disabled = true
	skill_button.disabled = true
	ultimate_button.disabled = true
	actions.visible = false
	_hide_boss_speech()

	if BattleData.boss_id == "minotaur":
		PlayerData.saved_boss_completed = true
	if BattleData.boss_id == "antichristos":
		# Unlocks the door from the Gilded Vault to the final sanctum.
		Session.record_cleared_spawn("f2_antichristos_defeated")
	if BattleData.boss_id == "hellboss":
		# The Hellboss Layer watches this flag and hands over to the ending.
		Session.record_cleared_spawn("hellboss_defeated")
	if BattleData.boss_id == "beelzebub":
		# Room H's boss is only driven back; he waits in the Hellboss Layer.
		Session.record_cleared_spawn("beelzebub_retreated")
	# Defeating the boss raises the dungeon level by one; it is persisted by
	# the save below and never re-granted because the boss does not respawn.
	Session.add_dungeon_level(1)
	PlayerData.saved_hp = player_hp
	PlayerData.saved_current_scene = BattleData.return_scene
	PlayerData.saved_position = BattleData.return_position
	# Boss gold is dropped as a big pile of coins.
	Session.record_boss_kill(Session.BOSS_EXP, 0, Session.BOSS_SCORE)
	_drop_gold(_boss_gold_drop())

	print("TOTAL BOSSES KILLED: ", Session.bosses_killed)
	print("TOTAL MOBS DEFEATED: ", Session.mobs_defeated)
	print("BOSS COMPLETED: ", PlayerData.saved_boss_completed)
	if Session.is_logged_in() and not BattleData.battle_overlay_active:
		print("Saving boss progress to database...")
		if not GameAPI.save_progress():
			push_error("Could not start saving boss completion and rewards.")
	elif not Session.is_logged_in():
		print("WARNING: Not logged in. Boss progress was not saved.")

	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return

	# Let the boss have last words before the death animation plays out.
	await _show_boss_defeat_dialogue()
	if not is_instance_valid(self):
		return

	# Nick Beelzebub does not die in the Sanctum: he fades back to Hell for
	# the final showdown. Every other boss plays its normal death animation.
	if BattleData.boss_id == "beelzebub":
		await _beelzebub_retreat()
	elif is_instance_valid(enemy_sprite):
		if enemy_sprite.sprite_frames.has_animation("hurt"):
			enemy_sprite.play("hurt")
		else:
			enemy_sprite.stop()

	# Let the death animation play, then return to the floor the fight started on.
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self):
		return

	_end_battle("win")


## He is not slain yet: he vanishes in flame and waits in the Hellboss Layer.
func _beelzebub_retreat() -> void:
	_show_boss_speech(
		"This is not over, hero. I will be waiting in Hell... with the Princess.",
		4.0
	)
	_spawn_screen_flash(Color(1.0, 0.4, 0.1), 0.55, 0.6)
	var tween := create_tween().set_parallel(true)
	if is_instance_valid(enemy_sprite):
		tween.tween_property(enemy_sprite, "modulate:a", 0.0, 1.3)
	if is_instance_valid(_beelzebub_aura):
		tween.tween_property(_beelzebub_aura, "modulate:a", 0.0, 1.3)
	await tween.finished


func _show_boss_defeat_dialogue() -> void:
	var lines: Array = []
	var speaker := BattleData.enemy_name.strip_edges()
	if speaker.is_empty():
		speaker = "Boss"

	var defeat_lines: PackedStringArray = BattleData.enemy_defeat_lines
	if (
		defeat_lines.is_empty()
		and is_instance_valid(BattleData.enemy)
		and BattleData.enemy.has_method("get_defeat_lines")
	):
		defeat_lines = BattleData.enemy.call("get_defeat_lines")

	for line in defeat_lines:
		lines.append({"speaker": speaker, "text": line})

	if lines.is_empty():
		return

	var box := DIALOGUE_BOX_SCENE.instantiate()
	$CanvasLayer.add_child(box)
	if not box.has_method("start") or not box.has_signal("dialogue_finished"):
		box.queue_free()
		return

	box.call("start", lines)
	await Signal(box, "dialogue_finished")
	if is_instance_valid(box):
		box.queue_free()


func player_defeated() -> void:
	if battle_ended:
		return

	battle_ended = true
	print("PLAYER DEFEATED!")
	turn_label.text = "YOU WERE DEFEATED!"
	attack_button.disabled = true
	skill_button.disabled = true
	ultimate_button.disabled = true
	actions.visible = false
	_end_battle("lose")
	Session.begin_player_death()


func _end_battle(result: String) -> void:
	_hide_boss_speech()
	var bm := get_node_or_null("/root/BattleManager")
	if BattleData.battle_overlay_active and bm != null and bm.has_method("end_battle"):
		bm.call("end_battle", result)
		return
	# Fallback for legacy scene-swap flow.
	if not BattleData.return_scene.is_empty():
		var error := get_tree().change_scene_to_file(BattleData.return_scene)
		if error != OK:
			push_error(
				"Could not return from battle to '%s'. Error: %s"
				% [BattleData.return_scene, error]
			)
	else:
		push_error("Cannot return to dungeon: BattleData.return_scene is empty!")


func load_selected_character() -> void:
	match PlayerData.selected_character:
		1:
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Knight.tres"
			)
		2:
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Mage.tres"
			)
		3:
			push_warning("Rogue SpriteFrames not created yet. Using Mage.")
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Mage.tres"
			)
		4:
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Archer.tres"
			)
		_:
			player_sprite.sprite_frames = preload(
				"res://resources/player characters/Mage.tres"
			)


func player_attack(is_ultimate := false) -> void:
	if PlayerData.selected_character in MELEE_CHARACTERS:
		await _melee_attack(is_ultimate)
	else:
		await _ranged_attack(is_ultimate)


func _melee_attack(is_ultimate := false) -> void:
	var start_pos := player_node.global_position

	var enemy_left_edge := (
		enemy_sprite.global_position.x - _sprite_half_width(enemy_sprite)
	)
	var player_half := _sprite_half_width(player_sprite)
	# The sprite may sit off-center from the player node, so account for that.
	var sprite_offset := player_sprite.global_position.x - player_node.global_position.x

	var target_pos := Vector2(
		enemy_left_edge - melee_gap - player_half - sprite_offset,
		start_pos.y
	)
	var travel_time := start_pos.distance_to(target_pos) / DASH_SPEED

	# Dash in
	player_sprite.flip_h = false
	player_sprite.play("walk_right")
	var dash := create_tween()
	dash.tween_property(player_node, "global_position", target_pos, travel_time)
	await dash.finished
	if not is_inside_tree():
		return

	# Strike
	if player_sprite.sprite_frames and player_sprite.sprite_frames.has_animation("attack_right"):
		player_sprite.play("attack_right")
		await player_sprite.animation_finished
	else:
		await get_tree().create_timer(0.2).timeout
	if not is_inside_tree() or battle_ended:
		return

	# Not awaited, so the return dash isn't delayed. Lethal hits set
	# battle_ended synchronously, which the caller checks afterwards.
	damage_boss(
		_calculate_ultimate_damage() if is_ultimate else _calculate_player_damage(),
		is_ultimate
	)

	# Dash back (no walk_left, so flip walk_right)
	player_sprite.flip_h = true
	player_sprite.play("walk_right")
	var back := create_tween()
	back.tween_property(player_node, "global_position", start_pos, travel_time)
	await back.finished
	if not is_inside_tree():
		return

	player_sprite.flip_h = false
	player_sprite.play("idle_right")


func _ranged_attack(is_ultimate := false) -> void:
	var char_id: int = PlayerData.selected_character
	var frames := player_sprite.sprite_frames
	var release_frame: int = mini(
		PROJECTILE_RELEASE_FRAME.get(char_id, 3),
		frames.get_frame_count("attack_right") - 1
	)

	if player_sprite.sprite_frames and player_sprite.sprite_frames.has_animation("attack_right"):
		player_sprite.play("attack_right")
		while (
			player_sprite.animation == &"attack_right"
			and player_sprite.frame < release_frame
		):
			await player_sprite.frame_changed
			if not is_inside_tree() or battle_ended:
				return
	else:
		await get_tree().create_timer(0.2).timeout

	var projectile = PROJECTILE_SCENES.get(
		char_id, PROJECTILE_SCENES[2]
	).instantiate()
	add_child(projectile)
	projectile.z_index = 10
	projectile.global_position = projectile_spawn.global_position
	projectile.launch(
		enemy_sprite.global_position + Vector2(-projectile_hit_offset, 0)
	)

	await player_sprite.animation_finished
	if is_inside_tree() and not battle_ended:
		player_sprite.play("idle_right")

	# Avoid hanging the battle if a projectile never reports a hit.
	var wait_frames := 120
	while (
		is_instance_valid(projectile)
		and not projectile.get("has_hit")
		and wait_frames > 0
		and is_inside_tree()
		and not battle_ended
	):
		await get_tree().process_frame
		wait_frames -= 1

	if not is_inside_tree() or battle_ended:
		return
	damage_boss(
		_calculate_ultimate_damage() if is_ultimate else _calculate_player_damage(),
		is_ultimate
	)


func enemy_attack() -> void:
	if _is_antichristos():
		await _antichristos_counterattack()
		return
	if ENEMY_IS_MELEE.get(enemy_type, false):
		await _enemy_melee_attack()
	else:
		await _enemy_ranged_attack()


func _antichristos_counterattack() -> void:
	var attack: Dictionary = ANTICHRISTOS_ATTACKS[
		_antichristos_attack_index % ANTICHRISTOS_ATTACKS.size()
	]
	_antichristos_attack_index += 1
	turn_label.text = str(attack.get("name", "DARK SERMON"))
	_show_boss_speech(str(attack.get("line", "")), 2.2)

	var extra_lances := int(attack.get("lances", 0))
	if _antichristos_phase2:
		extra_lances += 1
	for index in range(extra_lances):
		_spawn_antichristos_lance(index, extra_lances)

	await _enemy_ranged_attack()


func _spawn_antichristos_lance(index: int, total: int) -> void:
	if not is_instance_valid(enemy_sprite) or not is_instance_valid(player_sprite):
		return

	var spread := (float(index) - float(total - 1) * 0.5) * 46.0
	var projectile = ENEMY_PROJECTILE_SCENE.instantiate()
	add_child(projectile)
	projectile.z_index = 10
	projectile.modulate = Color(0.78, 0.42, 1.0, 0.72)
	projectile.global_position = (
		enemy_sprite.global_position
		+ enemy_projectile_origin * _enemy_scale_ratio()
		+ Vector2(0.0, spread)
	)
	# Same half-second wind-up as every other projectile.
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree() or battle_ended or not is_instance_valid(projectile):
		if is_instance_valid(projectile):
			projectile.queue_free()
		return
	projectile.launch(
		player_sprite.global_position
		+ Vector2(enemy_projectile_hit_offset, spread * 0.6)
	)


## The charged cross fires three purple lasers at the hero.
func _fire_unholy_lasers(from_position: Vector2) -> void:
	var target := player_sprite.global_position
	for index in 3:
		var offset := Vector2(0.0, (float(index) - 1.0) * 90.0)
		var laser = STYLED_PROJECTILE_SCENE.instantiate()
		laser.style = "unholy_laser"
		laser.speed = 900.0
		add_child(laser)
		laser.z_index = 11
		laser.global_position = from_position
		laser.launch(target + offset)
		await get_tree().create_timer(0.06).timeout


func _play_enemy_anim(anim: StringName) -> bool:
	var frames := enemy_sprite.sprite_frames
	if frames != null and frames.has_animation(anim):
		if anim == &"attack":
			frames.set_animation_loop(anim, false)
		enemy_sprite.play(anim)
		return true
	return false


func _enemy_melee_attack() -> void:
	var start_pos := enemy_sprite.global_position
	var target_pos := Vector2(
		player_node.global_position.x + enemy_stop_offset,
		start_pos.y
	)
	var travel_time := start_pos.distance_to(target_pos) / ENEMY_DASH_SPEED

	# Dash in
	_play_enemy_anim(&"walk")
	var dash := create_tween()
	dash.tween_property(enemy_sprite, "global_position", target_pos, travel_time)
	await dash.finished
	if not is_inside_tree() or battle_ended:
		return

	# Strike (returns at the end of the animation, which is the moment of impact)
	if _play_enemy_anim(&"attack"):
		await enemy_sprite.animation_finished
	if not is_inside_tree():
		return

	# Return dash runs in the background so damage isn't delayed
	_enemy_return(start_pos, travel_time)


func _enemy_return(start_pos: Vector2, travel_time: float) -> void:
	_play_enemy_anim(&"walk")
	var back := create_tween()
	back.tween_property(enemy_sprite, "global_position", start_pos, travel_time)
	await back.finished
	if is_inside_tree() and not battle_ended:
		_play_enemy_idle()


func _enemy_ranged_attack() -> void:
	var frames := enemy_sprite.sprite_frames
	var has_attack := frames != null and frames.has_animation("attack")

	if has_attack:
		enemy_sprite.play("attack")
		# Release the projectile halfway through the animation
		var release_frame: int = frames.get_frame_count("attack") / 2
		while enemy_sprite.animation == "attack" and enemy_sprite.frame < release_frame:
			await enemy_sprite.frame_changed
			if not is_inside_tree() or battle_ended:
				return

	var projectile
	if _is_beelzebub() or _is_hellboss():
		# A flaming trident, thrown when the hero fails to dodge.
		projectile = STYLED_PROJECTILE_SCENE.instantiate()
		projectile.style = "trident"
	elif _is_antichristos():
		# His retaliation is an unholy cross.
		projectile = STYLED_PROJECTILE_SCENE.instantiate()
		projectile.style = "satanic_cross"
	elif _is_minotaur():
		# A huge slash with impact frames.
		projectile = STYLED_PROJECTILE_SCENE.instantiate()
		projectile.style = "slash"
	else:
		projectile = ENEMY_PROJECTILE_SCENE.instantiate()
	add_child(projectile)
	projectile.z_index = 10
	projectile.global_position = (
		enemy_sprite.global_position
		+ enemy_projectile_origin * _enemy_scale_ratio()
	)

	# Wind-up: the projectile is spawned first, then launched. The unholy
	# cross charges a full second before it fires.
	var wind_up := 1.0 if _is_antichristos() else 0.5
	if _is_antichristos():
		var charge: Tween = projectile.create_tween()
		charge.tween_property(projectile, "scale", Vector2(1.6, 1.6), wind_up)
		charge.parallel().tween_property(
			projectile, "modulate", Color(1.8, 1.2, 2.2), wind_up
		)
		# Turn the holy cross upside down before it fires.
		charge.parallel().tween_property(projectile, "rotation", PI, wind_up)
	await get_tree().create_timer(wind_up).timeout
	if not is_inside_tree() or battle_ended:
		if is_instance_valid(projectile):
			projectile.queue_free()
		return
	if _is_antichristos():
		# Instead of flying, the charged cross fires unholy lasers.
		await _fire_unholy_lasers(projectile.global_position)
		if is_instance_valid(projectile):
			projectile.queue_free()
	else:
		projectile.launch(
			player_sprite.global_position + Vector2(enemy_projectile_hit_offset, 0)
		)

	if has_attack and enemy_sprite.is_playing():
		await enemy_sprite.animation_finished
	if is_inside_tree() and not battle_ended:
		_play_enemy_idle()

	# Avoid hanging the battle if a projectile never reports a hit.
	var wait_frames := 120
	while (
		is_instance_valid(projectile)
		and not projectile.get("has_hit")
		and wait_frames > 0
		and is_inside_tree()
		and not battle_ended
	):
		await get_tree().process_frame
		wait_frames -= 1


func _sprite_half_width(sprite: AnimatedSprite2D) -> float:
	var frames := sprite.sprite_frames
	if frames == null or not frames.has_animation(sprite.animation):
		return 32.0
	var tex := frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return 32.0
	return tex.get_size().x * absf(sprite.global_scale.x) / 2.0


func _enemy_scale_ratio() -> Vector2:
	return enemy_sprite.scale / _base_enemy_scale


# ---------------------------------------------------------------------------
# PRIESTESS BATTLE SUPPORT
# ---------------------------------------------------------------------------
func _setup_priestess_assist() -> void:
	# The Priestess aids every battle, even when she is not following the
	# player in the current scene (for example after a direct scene swap).
	var companion := get_tree().get_first_node_in_group("priestess_companion")
	_priestess_active = true
	if is_instance_valid(companion) and companion.has_method("get_level"):
		_priestess_level = maxi(int(companion.call("get_level")), 1)
	else:
		_priestess_level = (
			maxi(Session.level, 1) * PRIESTESS_LEVELS_PER_PLAYER_LEVEL
			+ PRIESTESS_LEVEL_HEAD_START
		)

	# The panel stays hidden until the player asks for it with P, so the
	# battle screen stays clean while she keeps helping in the background.
	_priestess_ui_hidden = true
	if is_instance_valid(priestess_ui):
		priestess_ui.visible = false
	if is_instance_valid(_priestess_sprite):
		_priestess_sprite.visible = _priestess_active
	_update_priestess_hint()
	if is_instance_valid(_priestess_hint_label):
		_priestess_hint_label.visible = _priestess_active
	if not _priestess_active:
		return

	if is_instance_valid(_priestess_name_label):
		_priestess_name_label.text = "PRIESTESS  ·  LV. %d" % _priestess_level
	_update_priestess_abilities()
	_update_priestess_status()
	call_deferred("_priestess_on_player_turn_started")


## The first battle (the tutorial orc) is a guided lesson: the Priestess
## walks the player through attacking, solving the pattern and dodging.
func _setup_battle_tutorial() -> void:
	_tutorial_battle = (
		BattleData.has_meta("enemy_spawn_id")
		and str(BattleData.get_meta("enemy_spawn_id")) == "tutorial_orc"
	)
	if not _tutorial_battle:
		return

	# Her skills panel stays hidden during the lesson; guidance is shown
	# as a floating subtitle instead.
	if is_instance_valid(_priestess_hint_label):
		_priestess_hint_label.visible = false
	if is_instance_valid(dodge_battle):
		dodge_battle.tutorial_mode = true

	call_deferred(
		"_show_tutorial_subtitle",
		"Your first battle, hero. It is your turn - press ATTACK to strike.",
		8.0
	)
	_pulse_attack_button()


## Floating subtitle used for tutorial guidance (instead of the Priestess
## skills panel). Fades out after [param duration] seconds.
func _show_tutorial_subtitle(text: String, duration := 4.0) -> void:
	if not is_instance_valid(_tutorial_subtitle) or text.is_empty():
		return

	_tutorial_subtitle.text = text
	_tutorial_subtitle.visible = true
	_tutorial_subtitle.modulate.a = 1.0

	if _tutorial_subtitle_tween and _tutorial_subtitle_tween.is_valid():
		_tutorial_subtitle_tween.kill()
	_tutorial_subtitle_tween = create_tween()
	_tutorial_subtitle_tween.tween_interval(duration)
	_tutorial_subtitle_tween.tween_property(
		_tutorial_subtitle, "modulate:a", 0.0, 0.4
	)
	_tutorial_subtitle_tween.tween_callback(
		func() -> void: _tutorial_subtitle.visible = false
	)


## Pulses the ATTACK button so the player's eye is drawn to it.
func _pulse_attack_button() -> void:
	if not is_instance_valid(attack_button):
		return
	if _tutorial_attack_pulse and _tutorial_attack_pulse.is_valid():
		_tutorial_attack_pulse.kill()
	attack_button.modulate = Color.WHITE
	_tutorial_attack_pulse = create_tween().set_loops()
	_tutorial_attack_pulse.tween_property(
		attack_button, "modulate", Color(1.0, 0.9, 0.45), 0.6
	)
	_tutorial_attack_pulse.tween_property(
		attack_button, "modulate", Color.WHITE, 0.6
	)


func _stop_attack_pulse() -> void:
	if _tutorial_attack_pulse and _tutorial_attack_pulse.is_valid():
		_tutorial_attack_pulse.kill()
	if is_instance_valid(attack_button):
		attack_button.modulate = Color.WHITE


## Shows / hides the Priestess skills panel during battle. Bound to the
## `toggle_priestess_panel` action (P by default).
func _toggle_priestess_ui() -> void:
	if not _priestess_active or not is_instance_valid(priestess_ui):
		return

	_priestess_ui_hidden = not _priestess_ui_hidden
	priestess_ui.visible = not _priestess_ui_hidden
	if _priestess_ui_hidden:
		AudioManager.play_sfx(&"pause_close", -8.0, 0.03)
	else:
		AudioManager.play_sfx(&"pause_open", -8.0, 0.03)


## Keeps the hint under the player panel in sync with the actual key binding.
func _update_priestess_hint() -> void:
	if not is_instance_valid(_priestess_hint_label):
		return

	var key_name := "P"
	for input_event in InputMap.action_get_events(&"toggle_priestess_panel"):
		if input_event is InputEventKey:
			var key := input_event as InputEventKey
			var code := key.physical_keycode
			if code == 0:
				code = key.keycode
			key_name = OS.get_keycode_string(code)
			break

	_priestess_hint_label.text = (
		"Press %s to show / hide Priestess skills" % key_name
	)
	_priestess_hint_label.tooltip_text = _priestess_hint_label.text


func _priestess_cooldown(skill: String) -> int:
	# Siphon shares Mend's cooldown.
	var key := "mend" if skill == "siphon" else skill
	return maxi(int(_priestess_cooldowns.get(key, 0)), 0)


func _priestess_start_cooldown(skill: String) -> void:
	var key := "mend" if skill == "siphon" else skill
	_priestess_cooldowns[key] = PRIESTESS_SKILL_COOLDOWN
	_update_priestess_abilities()


func _priestess_tick_cooldowns() -> void:
	for skill in _priestess_cooldowns:
		_priestess_cooldowns[skill] = maxi(
			int(_priestess_cooldowns[skill]) - 1,
			0
		)


func _priestess_on_player_turn_started() -> void:
	if not _priestess_active or battle_ended:
		return

	_priestess_turn_count += 1
	if _priestess_buff_turns > 0:
		_priestess_buff_turns -= 1
		if _priestess_buff_turns <= 0:
			_priestess_buff_bonus = 0.0
	_priestess_tick_cooldowns()
	_update_priestess_status()
	_priestess_cast_for_need()
	_update_priestess_abilities()


func _priestess_heal_power() -> int:
	return maxi(
		int(round(
			float(PRIESTESS_HEAL_BASE + PRIESTESS_HEAL_PER_LEVEL * _priestess_level)
			* PRIESTESS_SUPPORT_MULTIPLIER
		)),
		1
	)


func _priestess_shield_power() -> int:
	return maxi(
		int(round(
			float(
				PRIESTESS_SHIELD_BASE + PRIESTESS_SHIELD_PER_LEVEL * _priestess_level
			) * PRIESTESS_SUPPORT_MULTIPLIER
		)),
		1
	)


func _priestess_blessing_power() -> float:
	return PRIESTESS_BUFF_BASE + PRIESTESS_BUFF_PER_LEVEL * float(_priestess_level)


## Reads the battle and chooses the skill the hero needs most instead of
## cycling blindly: healing when he is hurt, wards and blessings when safe.
func _priestess_cast_for_need() -> void:
	var maximum := maxi(player_max_hp, 1)
	var ratio := float(player_hp) / float(maximum)
	var mend_ready := _priestess_cooldown("mend") <= 0
	var aegis_ready := _priestess_cooldown("aegis") <= 0
	var blessing_ready := _priestess_cooldown("blessing") <= 0

	# Critical: Mend (which now also casts Siphon) if it is ready.
	if ratio <= PRIESTESS_LOW_HP_RATIO:
		if mend_ready and _priestess_cast_heal() > 0:
			return

	# Wounded: the combined Mend + Siphon cast covers both.
	if ratio <= PRIESTESS_WOUNDED_HP_RATIO:
		if mend_ready and _priestess_cast_heal() > 0:
			return

	# Healthy: keep both wards fresh, filling whichever is missing first,
	# and do not waste skills once both are already up.
	if ratio >= 0.99:
		if _priestess_shield <= 0 and aegis_ready:
			_priestess_cast_shield()
		elif _priestess_buff_turns <= 1 and blessing_ready:
			_priestess_cast_buff()
		return

	# Mid health with the heal skills recharging: fall back to the wards.
	if mend_ready and _priestess_cast_heal() > 0:
		return
	if aegis_ready:
		_priestess_cast_shield()
	elif blessing_ready:
		_priestess_cast_buff()


func _priestess_cast_heal() -> int:
	var healed := _priestess_apply_heal(_priestess_heal_power())
	if healed <= 0:
		return 0
	_priestess_start_cooldown("mend")
	# Siphon is woven into the same cast and shares Mend's cooldown.
	_priestess_cast_siphon()
	_play_priestess_cast_animation()
	_show_priestess_speech(
		_priestess_line("heal", PRIESTESS_HEAL_LINES),
		2.6
	)
	return healed


## Active Siphon: drains a little of Nick's energy (never the killing blow)
## and turns it into healing for the hero.
func _priestess_cast_siphon() -> void:
	var missing := maxi(player_max_hp - player_hp, 0)
	if missing <= 0:
		return

	var heal_amount := maxi(
		int(round(float(missing) * PRIESTESS_SIPHON_MISSING_HP_RATIO))
		+ _priestess_level * 2,
		1
	)
	var healed := _priestess_apply_heal(heal_amount)

	if is_instance_valid(enemy_sprite) and enemy_hp > 1:
		var drain_damage := mini(
			maxi(_priestess_level * PRIESTESS_SIPHON_DAMAGE_PER_LEVEL, 1),
			enemy_hp - 1
		)
		enemy_hp -= drain_damage
		boss_hp_bar.value = enemy_hp
		_spawn_damage_popup(
			drain_damage,
			enemy_sprite.global_position,
			Color(0.78, 0.5, 1.0),
			34,
			70.0,
			0.7
		)

	_priestess_start_cooldown("siphon")
	_play_priestess_cast_animation()
	if healed > 0:
		_show_priestess_speech(
			_priestess_line("lifesteal", PRIESTESS_LIFESTEAL_LINES),
			2.6
		)


func _priestess_apply_heal(amount: int) -> int:
	if amount <= 0 or battle_ended:
		return 0

	var before := player_hp
	player_hp = mini(player_hp + amount, player_max_hp)
	var healed := player_hp - before
	if healed <= 0:
		return 0

	# The heal shows as a green segment on the HP bar that drains away slowly.
	# HP is already restored above; if Hellfire is still ticking, wait for it
	# to finish so the purple and green bars never overlap.
	if is_instance_valid(_healing_overlay):
		if _hellfire_running or _hellfire_ticks_left > 0:
			_pending_heal_display += float(healed)
		else:
			_healing_overlay.call("show_heal", float(healed))
	return healed


func _priestess_on_player_damage_dealt(amount: int) -> void:
	if not _priestess_active or amount <= 0 or battle_ended:
		return

	_priestess_lifesteal_accum += float(amount) * PRIESTESS_LIFESTEAL_RATIO
	var whole := floori(_priestess_lifesteal_accum)
	if whole <= 0 or _priestess_cooldown("siphon") > 0:
		return

	_priestess_lifesteal_accum -= float(whole)
	var healed := _priestess_apply_heal(whole)
	if healed > 0:
		_priestess_start_cooldown("siphon")
		_show_priestess_speech(
			_priestess_line("lifesteal", PRIESTESS_LIFESTEAL_LINES),
			1.8
		)


func _priestess_cast_shield() -> void:
	var shield_amount := _priestess_shield_power()
	_priestess_shield = mini(_priestess_shield + shield_amount, 99999)
	_update_priestess_status()
	_priestess_start_cooldown("aegis")
	_play_priestess_cast_animation()
	AudioManager.play_sfx(&"heal", -6.0, 0.04)

	if is_instance_valid(player_sprite):
		var center := player_sprite.global_position
		_spawn_shockwave(
			center,
			0.0,
			18.0,
			80.0,
			Color(0.55, 0.8, 1.0),
			4.0,
			0.45
		)
		_spawn_impact_glow(center, 1.0, 5.0, 0.4, Color(0.5, 0.8, 1.0), 0.7)
		_spawn_floating_text(
			"SHIELD +%d" % shield_amount,
			center,
			Color(0.6, 0.85, 1.0),
			32,
			70.0,
			0.8
		)
	_show_priestess_speech(
		_priestess_line("shield", PRIESTESS_SHIELD_LINES),
		3.0
	)


func _priestess_cast_buff() -> void:
	# Always refreshes to the full duration instead of stacking oddly.
	_priestess_buff_bonus = _priestess_blessing_power()
	_priestess_buff_turns = PRIESTESS_BUFF_TURNS
	_update_priestess_status()
	_priestess_start_cooldown("blessing")
	_play_priestess_cast_animation()
	AudioManager.play_sfx(&"ui_confirm", -4.0, 0.03)

	if is_instance_valid(player_sprite):
		var center := player_sprite.global_position
		_spawn_shockwave(center, 0.0, 18.0, 85.0, ULTIMATE_COLOR, 4.0, 0.45)
		_spawn_attack_sparks(
			center,
			Color(1.0, 0.9, 0.5),
			18,
			0.4,
			90.0,
			240.0,
			0.2,
			0.6
		)
		_spawn_floating_text(
			"ATK +%d%%" % int(round(_priestess_buff_bonus * 100.0)),
			center,
			Color(1.0, 0.9, 0.5),
			32,
			70.0,
			0.8
		)
	_show_priestess_speech(
		_priestess_line("buff", PRIESTESS_BUFF_LINES),
		3.0
	)


func _priestess_absorb_damage(incoming: int) -> int:
	if not _priestess_active or _priestess_shield <= 0 or incoming <= 0:
		return incoming

	var absorbed := mini(_priestess_shield, incoming)
	_priestess_shield -= absorbed
	_update_priestess_status()

	if absorbed > 0 and is_instance_valid(player_sprite):
		var center := player_sprite.global_position
		_spawn_shockwave(
			center,
			0.0,
			14.0,
			60.0,
			Color(0.55, 0.8, 1.0),
			3.5,
			0.35
		)
		_spawn_floating_text(
			"BLOCK %d" % absorbed,
			center,
			Color(0.6, 0.85, 1.0),
			30,
			60.0,
			0.7
		)
	return incoming - absorbed


func _priestess_apply_attack_buff(amount: int) -> int:
	if not _priestess_active or _priestess_buff_turns <= 0:
		return amount
	return maxi(
		int(round(float(amount) * (1.0 + _priestess_buff_bonus))),
		amount + 1
	)


func _update_priestess_abilities() -> void:
	var blessing_percent := int(round(_priestess_blessing_power() * 100.0))

	_set_priestess_ability(
		_priestess_heal_ability_label,
		"mend",
		"✚ Mend  +%d HP" % _priestess_heal_power(),
		"Restores HP when you need it most. Scales with her level."
	)
	_set_priestess_ability(
		_priestess_shield_ability_label,
		"aegis",
		"◈ Aegis  %d shield" % _priestess_shield_power(),
		"Grants a damage-absorbing shield. Scales with her level."
	)
	_set_priestess_ability(
		_priestess_blessing_ability_label,
		"blessing",
		"✦ Blessing  +%d%%" % blessing_percent,
		"Raises your attack for %d turns. Scales with her level."
		% PRIESTESS_BUFF_TURNS
	)
	_set_priestess_ability(
		_priestess_lifesteal_ability_label,
		"siphon",
		"❖ Siphon  %d%% missing HP"
		% int(round(PRIESTESS_SIPHON_MISSING_HP_RATIO * 100.0)),
		"Drains the enemy to heal you when you are wounded."
	)


## Writes a skill's effect and remaining cooldown into its label, dimming it
## while the skill is recharging.
func _set_priestess_ability(
	label: Label,
	skill: String,
	base_text: String,
	tooltip: String
) -> void:
	if not is_instance_valid(label):
		return

	var remaining := _priestess_cooldown(skill)
	label.text = (
		base_text
		if remaining <= 0
		else "%s  ·  CD %dT" % [base_text, remaining]
	)
	label.modulate = (
		Color.WHITE if remaining <= 0 else Color(1.0, 1.0, 1.0, 0.45)
	)
	label.tooltip_text = tooltip


func _update_priestess_status() -> void:
	_update_shield_bar()
	if not is_instance_valid(_priestess_status_label):
		return

	var parts: PackedStringArray = []
	if _priestess_shield > 0:
		parts.append("◈ Shield %d" % _priestess_shield)
	if _priestess_buff_turns > 0:
		parts.append(
			"✦ Blessing +%d%% (%dT)"
			% [int(round(_priestess_buff_bonus * 100.0)), _priestess_buff_turns]
		)

	var has_shield := _priestess_shield > 0
	var has_blessing := _priestess_buff_turns > 0
	if has_shield and has_blessing:
		_priestess_status_label.text = "  ·  ".join(parts)
		_priestess_status_label.add_theme_color_override(
			"font_color", Color(0.82, 0.88, 1.0)
		)
	elif has_shield:
		_priestess_status_label.text = parts[0]
		_priestess_status_label.add_theme_color_override(
			"font_color", Color(0.6, 0.85, 1.0)
		)
	elif has_blessing:
		_priestess_status_label.text = parts[0]
		_priestess_status_label.add_theme_color_override(
			"font_color", Color(0.98, 0.85, 0.5)
		)
	else:
		_priestess_status_label.text = "✦ Ready to aid"
		_priestess_status_label.add_theme_color_override(
			"font_color", Color(0.62, 0.6, 0.72)
		)


## Thin cyan bar under the HP bar showing the Priestess's remaining shield.
func _update_shield_bar() -> void:
	if not is_instance_valid(_shield_bar):
		return
	var shield_amount := maxi(_priestess_shield, 0)
	_shield_bar.visible = shield_amount > 0
	if shield_amount <= 0:
		_shield_bar.value = 0.0
		return
	_shield_bar.max_value = maxf(float(player_max_hp), float(shield_amount))
	_shield_bar.value = float(shield_amount)
	_shield_bar.tooltip_text = "Shield: %d" % shield_amount


func _play_priestess_cast_animation() -> void:
	if not is_instance_valid(_priestess_sprite):
		return
	if _priestess_sprite.sprite_frames != null and (
		_priestess_sprite.sprite_frames.has_animation("heal_right")
	):
		_priestess_sprite.play("heal_right")
	else:
		return
	await get_tree().create_timer(0.7).timeout
	if is_instance_valid(_priestess_sprite) and not battle_ended:
		_priestess_sprite.play("idle_right")


func _priestess_line(category: String, lines: Array) -> String:
	if lines.is_empty():
		return ""

	var bag: Array = _priestess_line_bags.get(category, [])
	if bag.is_empty():
		bag = lines.duplicate()
		bag.shuffle()
		var previous := str(_priestess_last_lines.get(category, ""))
		if bag.size() > 1 and str(bag.back()) == previous:
			var first = bag[0]
			bag[0] = bag[bag.size() - 1]
			bag[bag.size() - 1] = first
		_priestess_line_bags[category] = bag

	var line := str(bag.pop_back())
	_priestess_last_lines[category] = line
	return line


func _show_priestess_speech(text: String, duration := 2.8) -> void:
	if not _priestess_active or text.is_empty():
		return
	if not is_instance_valid(priestess_ui) or not is_instance_valid(
		_priestess_speech_label
	):
		return

	_priestess_speech_label.text = text
	_priestess_speech_label.modulate.a = 1.0
	if not _priestess_ui_hidden:
		priestess_ui.visible = true

	if _priestess_bubble_tween and _priestess_bubble_tween.is_valid():
		_priestess_bubble_tween.kill()
	_priestess_bubble_tween = create_tween()
	_priestess_bubble_tween.tween_interval(duration)
	_priestess_bubble_tween.tween_property(
		_priestess_speech_label,
		"modulate:a",
		0.0,
		0.4
	)
