extends Control
## Opening cutscene: the Princess is kidnapped by Nick Beelzebub before the
## hero ever reaches the world. Plays once at the start of a new game, while
## the player is hidden, and hands control back to the Priestess tutorial.
##
## The scene is a normal editable node tree (see princess_kidnap.tscn): move
## the actors, recolor the stage or change the text and timings from the
## Inspector without touching this script.

signal cutscene_finished

const FIRE_AURA_SCRIPT = preload("res://scripts/effects/fire_aura.gd")

@export_group("Story Text")
@export_multiline var line_intro := (
	"Long before the hero's arrival... the Sanctum of the Stolen Princess."
)
@export_multiline var line_princess_plea := "Princess: Help! Someone, please!"
@export_multiline var line_boss_taunt := (
	"Nick Beelzebub: Scream louder, my dear. Hell loves an audience."
)
@export_multiline var line_princess_captured := "Princess: No... hero... please..."
@export_multiline var line_boss_final := (
	"Nick Beelzebub: Let him come. I will enjoy breaking him."
)
@export_multiline var line_outro := (
	"And so the Princess was taken into the depths of Hell..."
)

@export_group("Stage")
## Where Beelzebub stops to grab her. His start is the Boss node position.
@export var boss_grab_position := Vector2(780.0, 430.0)
## Where the Princess is dragged. Her start is the Princess node position.
@export var princess_captured_position := Vector2(640.0, 470.0)
@export var aura_radius := 40.0
@export var ember_amount := 18

@export_group("Timing")
@export var fade_in_time := 0.6
@export var fade_out_time := 0.8
@export var boss_entrance_time := 1.7
@export var capture_pull_time := 0.6
@export var princess_fade_time := 0.6
@export var intro_hold := 1.8
@export var princess_plea_hold := 1.4
@export var boss_taunt_hold := 2.2
@export var princess_captured_hold := 1.5
@export var boss_final_hold := 2.2
@export var outro_hold := 1.8

@export_group("Animations")
@export var boss_idle_animation: StringName = &"idle"
@export var boss_walk_animation: StringName = &"walk"
@export var boss_attack_animation: StringName = &"attack"

@export_group("Return Mode")
## When true this scene is recycled as the throne-room homecoming after the
## rescue: no kidnap, just the three heroes gathered before the credits.
@export var return_mode := false
@export var return_fade_in_time := 0.8
@export var return_fade_out_time := 1.2
@export var return_hold := 2.0
@export_multiline var return_line_1 := "The throne room, at last."
@export_multiline var return_line_2 := (
	"The dungeon is quiet. The Princess is home."
)
@export_multiline var return_line_3 := (
	"Priestess: I believe a royal celebration is in order."
)
@export_multiline var return_line_4 := (
	"Princess: Only if you two stop flirting long enough to join me."
)
@export_multiline var return_line_5 := "Hero: ...I make no promises."

@onready var _princess: AnimatedSprite2D = $Princess
@onready var _boss: AnimatedSprite2D = $Boss
@onready var _caption: Label = $Caption
@onready var _flash: ColorRect = $Flash
@onready var _fade: ColorRect = $Fade

var _boss_aura: Node2D
var _tweens: Array[Tween] = []
var _finished := false
var _skip_requested := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if return_mode:
		call_deferred("_run_return")
		return
	_setup_aura()
	_play_boss_animation(boss_idle_animation)
	_run()


func _setup_aura() -> void:
	_boss_aura = FIRE_AURA_SCRIPT.new()
	_boss_aura.name = "FireAura"
	_boss_aura.radius = aura_radius
	_boss_aura.ember_amount = ember_amount
	# Draw behind the boss sprite without dropping behind the backdrop.
	_boss_aura.show_behind_parent = true
	# Keep the aura the same on-screen size even if the Boss node is scaled.
	var boss_scale := _boss.scale
	_boss_aura.scale = Vector2(
		1.0 / maxf(absf(boss_scale.x), 0.001),
		1.0 / maxf(absf(boss_scale.y), 0.001)
	)
	_boss.add_child(_boss_aura)
	_boss.move_child(_boss_aura, 0)


func _play_boss_animation(animation: StringName) -> void:
	if _boss.sprite_frames == null:
		return
	if not _boss.sprite_frames.has_animation(animation):
		return
	_boss.play(animation)


# ---------------------------------------------------------------------------
# SEQUENCE
# ---------------------------------------------------------------------------
# ---------------------------------------------------------------------------
# RETURN MODE (throne room homecoming)
# ---------------------------------------------------------------------------
## Recycles the castle backdrop for the return: the demon is gone, the
## Princess is home, and the hero and Priestess stand beside her.
func _run_return() -> void:
	if is_instance_valid(_boss):
		_boss.visible = false
	_princess.position = Vector2(640.0, 470.0)
	if (
		_princess.sprite_frames != null
		and _princess.sprite_frames.has_animation("idle_down")
	):
		_princess.play("idle_down")
	_add_companion_sprite("Knight", Vector2(500.0, 470.0), &"idle_right")
	_add_companion_sprite("Priestess", Vector2(780.0, 470.0), &"idle_left")

	await _fade_to(0.0, return_fade_in_time)
	if _skip_requested:
		return
	for line in [
		return_line_1,
		return_line_2,
		return_line_3,
		return_line_4,
		return_line_5,
	]:
		await _say(line, return_hold)
		if _skip_requested:
			return
	await _fade_to(1.0, return_fade_out_time)
	_finish()


## Copies the hero's or Priestess' animation frames into this cutscene.
func _add_companion_sprite(
	kind: String,
	at: Vector2,
	animation: StringName
) -> void:
	var source: AnimatedSprite2D = null
	if kind == "Knight":
		var player := get_tree().get_first_node_in_group("player")
		if player != null:
			source = player.get_node_or_null("Knight") as AnimatedSprite2D
	else:
		var priestess := get_tree().get_first_node_in_group(
			"priestess_companion"
		)
		if priestess != null:
			source = priestess.get_node_or_null(
				"AnimatedSprite2D"
			) as AnimatedSprite2D
	if source == null or source.sprite_frames == null:
		return

	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = source.sprite_frames
	sprite.position = at
	sprite.scale = Vector2(4.0, 4.0)
	add_child(sprite)
	if sprite.sprite_frames.has_animation(animation):
		sprite.play(animation)
	elif sprite.sprite_frames.get_animation_names().size() > 0:
		sprite.play(sprite.sprite_frames.get_animation_names()[0])


func _run() -> void:
	await _fade_to(0.0, fade_in_time)
	if _skip_requested:
		return

	await _say(line_intro, intro_hold)
	if _skip_requested:
		return
	await _say(line_princess_plea, princess_plea_hold)
	if _skip_requested:
		return

	# The demon stalks in.
	_play_boss_animation(boss_walk_animation)
	await _move(_boss, boss_grab_position, boss_entrance_time)
	if _skip_requested:
		return
	_play_boss_animation(boss_attack_animation)
	await _wait(0.6)
	if _skip_requested:
		return
	await _say(line_boss_taunt, boss_taunt_hold)
	if _skip_requested:
		return

	# He seizes her.
	_flash_screen()
	AudioManager.play_sfx(&"hit_alt", -4.0)
	await _move(_princess, princess_captured_position, capture_pull_time)
	if _skip_requested:
		return
	_shake(_princess, 10.0, 0.35)
	await _say(line_princess_captured, princess_captured_hold)
	if _skip_requested:
		return
	await _fade_node(_princess, 0.0, princess_fade_time)
	if _skip_requested:
		return
	_play_boss_animation(boss_idle_animation)
	await _say(line_boss_final, boss_final_hold)
	if _skip_requested:
		return
	await _say(line_outro, outro_hold)
	if _skip_requested:
		return

	await _fade_to(1.0, fade_out_time)
	_finish()


# ---------------------------------------------------------------------------
# HELPERS
# ---------------------------------------------------------------------------
func _say(text: String, hold: float) -> void:
	if _skip_requested or text.strip_edges().is_empty():
		return
	_caption.text = text
	_caption.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_caption, "modulate:a", 1.0, 0.25)
	_tweens.append(tween)
	await _wait(hold)


func _move(node: Node2D, target: Vector2, duration: float) -> void:
	if _skip_requested or not is_instance_valid(node):
		return
	var tween := create_tween()
	tween.tween_property(node, "position", target, duration).set_trans(
		Tween.TRANS_SINE
	).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(tween)
	await tween.finished


func _fade_to(target_alpha: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", target_alpha, duration)
	_tweens.append(tween)
	await tween.finished


func _fade_node(node: CanvasItem, target_alpha: float, duration: float) -> void:
	if not is_instance_valid(node):
		return
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", target_alpha, duration)
	_tweens.append(tween)
	await tween.finished


func _shake(node: Node2D, strength: float, duration: float) -> void:
	if not is_instance_valid(node):
		return
	var origin := node.position
	var tween := create_tween()
	var steps := 6
	for step in steps:
		var falloff := 1.0 - float(step) / float(steps)
		var offset := Vector2(
			randf_range(-strength, strength) * falloff,
			randf_range(-strength * 0.5, strength * 0.5) * falloff
		)
		tween.tween_property(node, "position", origin + offset, duration / steps)
	tween.tween_property(node, "position", origin, duration / steps)
	_tweens.append(tween)


func _flash_screen() -> void:
	_flash.color.a = 0.85
	var tween := create_tween()
	tween.tween_property(_flash, "color:a", 0.0, 0.45)
	_tweens.append(tween)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


# ---------------------------------------------------------------------------
# SKIPPING
# ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if (
		event.is_action_pressed("ui_accept")
		or event.is_action_pressed("ui_cancel")
		or event.is_action_pressed("interact")
	):
		get_viewport().set_input_as_handled()
		_skip()


func _gui_input(event: InputEvent) -> void:
	if _finished:
		return
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		_skip()


func _skip() -> void:
	if _skip_requested or _finished:
		return
	_skip_requested = true
	for tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	cutscene_finished.emit()
