extends "res://scripts/enemies/boss/boss.gd"
## Nick Beelzebub: the trident-wielding demon prince who guards the Sanctum
## of the Stolen Princess in Room H. Approaching him forces a taunting
## dialogue and then a boss battle. He burns with a permanent fire aura.

const DIALOGUE_BOX_SCENE = preload("res://scenes/dialogue/DialogueBox.tscn")
## Cleared-spawn key written by the battle when he is defeated.
const DEFEATED_SPAWN_ID := "beelzebub_defeated"

var _intro_started := false
var _intro_box: Control = null
var _aura_sprite: Sprite2D
var _aura_particles: CPUParticles2D


func _ready() -> void:
	super._ready()
	if Session.cleared_spawns.has(DEFEATED_SPAWN_ID):
		# He stays dead once the hero has beaten him in this save.
		passive = true
		battle_started = true
		queue_free()
		return
	set_dungeon_level(Session.dungeon_level)
	_setup_fire_aura()


func _try_start_battle(body: Node2D) -> void:
	if _intro_started or battle_started or passive:
		return
	if not body.is_in_group("player"):
		return
	if Time.get_ticks_msec() < BattleData.battle_return_grace_until_msec:
		return
	_intro_started = true
	call_deferred("_play_forced_intro", body)


func _play_forced_intro(body: Node2D) -> void:
	if not is_instance_valid(body) or battle_started:
		return

	passive = true
	var was_physics := body.is_physics_processing()
	var was_input := body.is_processing_unhandled_input()
	body.set_physics_process(false)
	body.set_process_unhandled_input(false)
	if body.has_method("face_toward"):
		body.call("face_toward", global_position)

	await _run_intro_dialogue()

	if is_instance_valid(body):
		body.set_physics_process(was_physics)
		body.set_process_unhandled_input(was_input)

	if not battle_started and is_instance_valid(body):
		start_battle(body)


func _run_intro_dialogue() -> void:
	var box := _get_dialogue_box()
	if (
		box == null
		or not box.has_method("start")
		or not box.has_signal("dialogue_finished")
	):
		push_warning("Beelzebub intro: no usable DialogueBox found.")
		await get_tree().create_timer(1.0).timeout
		return

	var lines: Array = []
	for line in intro_lines:
		lines.append({"speaker": boss_name, "text": line})

	if lines.is_empty():
		if is_instance_valid(_intro_box):
			_intro_box.queue_free()
			_intro_box = null
		return

	box.call("start", lines)
	await Signal(box, "dialogue_finished")

	if is_instance_valid(_intro_box):
		_intro_box.queue_free()
		_intro_box = null


func _get_dialogue_box() -> Control:
	var companion := get_tree().get_first_node_in_group("priestess_companion")
	if companion != null:
		var existing := companion.get("dialogue_box") as Control
		if is_instance_valid(existing):
			return existing

	_intro_box = DIALOGUE_BOX_SCENE.instantiate() as Control
	if _intro_box == null:
		return null

	var host := get_tree().current_scene
	if host == null:
		_intro_box.queue_free()
		_intro_box = null
		return null

	var layer := host.get_node_or_null("MinotaurTrialsLayer") as CanvasLayer
	if layer != null:
		layer.add_child(_intro_box)
	else:
		host.add_child(_intro_box)
	return _intro_box


## Permanent fire aura in the dungeon: a breathing ember shroud plus rising
## sparks, so he reads as a burning demon even before the battle starts.
func _setup_fire_aura() -> void:
	var aura_texture := _make_fire_aura_texture()

	_aura_sprite = Sprite2D.new()
	_aura_sprite.name = "FireAura"
	_aura_sprite.texture = aura_texture
	_aura_sprite.z_index = -1
	_aura_sprite.modulate = Color(1.0, 0.45, 0.12, 0.55)
	_aura_sprite.scale = Vector2(2.0, 2.0)
	var sprite_material := CanvasItemMaterial.new()
	sprite_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aura_sprite.material = sprite_material
	add_child(_aura_sprite)
	move_child(_aura_sprite, 0)

	_aura_particles = CPUParticles2D.new()
	_aura_particles.name = "FireAuraEmbers"
	_aura_particles.amount = 28
	_aura_particles.lifetime = 1.4
	_aura_particles.preprocess = 2.0
	_aura_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_aura_particles.emission_sphere_radius = 26.0
	_aura_particles.direction = Vector2.UP
	_aura_particles.spread = 30.0
	_aura_particles.gravity = Vector2(0.0, -60.0)
	_aura_particles.initial_velocity_min = 10.0
	_aura_particles.initial_velocity_max = 40.0
	_aura_particles.scale_amount_min = 0.1
	_aura_particles.scale_amount_max = 0.3
	_aura_particles.color = Color(1.0, 0.5, 0.15, 0.7)
	_aura_particles.texture = aura_texture
	_aura_particles.z_index = 0
	var particle_material := CanvasItemMaterial.new()
	particle_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aura_particles.material = particle_material
	add_child(_aura_particles)

	var pulse := create_tween().set_loops()
	pulse.tween_property(
		_aura_sprite, "scale", Vector2(2.7, 2.7), 0.9
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.parallel().tween_property(_aura_sprite, "modulate:a", 0.9, 0.9)
	pulse.tween_property(
		_aura_sprite, "scale", Vector2(1.8, 1.8), 1.1
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.parallel().tween_property(_aura_sprite, "modulate:a", 0.35, 1.1)


func _make_fire_aura_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.92, 0.45, 0.95))
	gradient.add_point(0.3, Color(1.0, 0.45, 0.1, 0.65))
	gradient.add_point(0.65, Color(0.8, 0.12, 0.02, 0.28))
	gradient.set_color(1, Color(0.15, 0.0, 0.0, 0.0))

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
