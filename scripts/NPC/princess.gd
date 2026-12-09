extends Node2D
## The Princess, held captive at the top of Nick Bielzabub's catwalk.
## Talking to her is optional flavor; the ending frees her for good.

const INTERACTION_DISTANCE := 70.0
const DIALOGUE_BOX_SCENE = preload("res://scenes/dialogue/DialogueBox.tscn")

@export var captive := true

var player: Node2D
var player_nearby := false
var dialogue_open := false
var _intro_box: Control = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt: Label = $Prompt

var _chain: Node2D
var _chain_pulse: Tween


func _ready() -> void:
	add_to_group("princess")
	player = get_tree().get_first_node_in_group("player") as Node2D
	prompt.hide()
	_setup_hellfire_chain()
	_refresh_state()


func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as Node2D

	# The chain is only removed by the rescue cutscene, which records this.
	if Session.cleared_spawns.has("princess_rescued"):
		captive = false
	_refresh_state()

	if not is_instance_valid(player):
		player_nearby = false
	else:
		player_nearby = (
			global_position.distance_to(player.global_position)
			<= INTERACTION_DISTANCE
		)
	prompt.visible = (
		player_nearby and not dialogue_open and not _player_busy()
	)


## How close the hero must be for the burning chain to show.
const CHAIN_VISIBLE_RADIUS := 320.0


func _refresh_state() -> void:
	if is_instance_valid(sprite):
		sprite.modulate = (
			Color.WHITE
			if not captive
			else Color(0.85, 0.8, 1.0)
		)
	if is_instance_valid(_chain):
		var hero_near := true
		if is_instance_valid(player):
			hero_near = (
				global_position.distance_to(player.global_position)
				<= CHAIN_VISIBLE_RADIUS
			)
		_chain.visible = captive and hero_near
	if is_instance_valid(prompt):
		prompt.text = (
			"Press F: speak with the captive Princess"
			if captive
			else "Press F: speak with the Princess"
		)


## Breaks the chain for good. Called from the rescue cutscene.
func free_from_chain() -> void:
	captive = false
	if _chain_pulse != null and _chain_pulse.is_valid():
		# Stop the looping tween before its target is freed.
		_chain_pulse.kill()
		_chain_pulse = null
	if is_instance_valid(_chain):
		_chain.visible = false
		_chain.queue_free()
	_chain = null
	_refresh_state()


## A burning chain bound across her body while Nick keeps her imprisoned.
func _setup_hellfire_chain() -> void:
	_chain = Node2D.new()
	_chain.name = "HellfireChain"
	_chain.z_index = 5
	add_child(_chain)

	var glow := Sprite2D.new()
	glow.texture = _make_chain_glow_texture()
	glow.modulate = Color(1.0, 0.32, 0.05, 0.4)
	glow.scale = Vector2(1.7, 1.7)
	var glow_material := CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = glow_material
	_chain.add_child(glow)

	# Two diagonal bands crossing over her, like she is bound hand and foot.
	var bands := [
		[Vector2(-23.0, -31.0), Vector2(23.0, 31.0)],
		[Vector2(-23.0, 31.0), Vector2(23.0, -31.0)],
	]
	var link_index := 0
	for band in bands:
		var from_position: Vector2 = band[0]
		var to_position: Vector2 = band[1]
		var band_angle := (to_position - from_position).angle()
		var links_per_band := 5
		for index in links_per_band:
			var t := (float(index) + 0.5) / float(links_per_band)
			_add_chain_link(
				from_position.lerp(to_position, t),
				band_angle + (0.0 if link_index % 2 == 0 else PI * 0.5)
			)
			link_index += 1

	var embers := CPUParticles2D.new()
	embers.amount = 14
	embers.lifetime = 1.2
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 26.0
	embers.direction = Vector2.UP
	embers.spread = 35.0
	embers.gravity = Vector2(0.0, -25.0)
	embers.initial_velocity_min = 4.0
	embers.initial_velocity_max = 16.0
	embers.scale_amount_min = 0.1
	embers.scale_amount_max = 0.24
	embers.color = Color(1.0, 0.4, 0.05, 0.7)
	embers.texture = _make_chain_glow_texture()
	_chain.add_child(embers)

	_chain_pulse = create_tween().set_loops()
	_chain_pulse.tween_property(_chain, "modulate:a", 0.7, 0.8)
	_chain_pulse.tween_property(_chain, "modulate:a", 1.0, 1.0)


## One capsule-shaped chain link: dark iron backing plus a glowing rim.
func _add_chain_link(link_position: Vector2, link_rotation: float) -> void:
	var points := PackedVector2Array()
	var half_width := 3.2
	var half_length := 5.5
	for step in 16:
		var angle := TAU * float(step) / 16.0
		var cap_offset := half_length if sin(angle) >= 0.0 else -half_length
		points.append(Vector2(
			cos(angle) * half_width,
			sin(angle) * half_width + cap_offset
		))

	var backing := Line2D.new()
	backing.width = 4.2
	backing.closed = true
	backing.default_color = Color(0.12, 0.02, 0.01, 0.95)
	backing.points = points
	backing.position = link_position
	backing.rotation = link_rotation
	_chain.add_child(backing)

	var rim := Line2D.new()
	rim.width = 2.2
	rim.closed = true
	rim.default_color = Color(1.0, 0.5, 0.1)
	rim.points = points
	rim.position = link_position
	rim.rotation = link_rotation
	var rim_material := CanvasItemMaterial.new()
	rim_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	rim.material = rim_material
	_chain.add_child(rim)


func _make_chain_glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.8, 0.35, 0.9))
	gradient.add_point(0.4, Color(1.0, 0.35, 0.05, 0.5))
	gradient.set_color(1, Color(0.2, 0.0, 0.0, 0.0))

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Do not steal F from doors (or the Priestess) while she is nearby.
func _player_busy() -> bool:
	for door in get_tree().get_nodes_in_group("room_door"):
		if door.get("player_nearby"):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not player_nearby or dialogue_open:
		return
	if not event.is_action_pressed("interact"):
		return
	if _player_busy():
		return
	_open_dialogue()


func _open_dialogue() -> void:
	var box := _get_dialogue_box()
	if (
		box == null
		or not box.has_method("start")
		or not box.has_signal("dialogue_finished")
	):
		return

	dialogue_open = true
	var lines: Array
	if captive:
		lines = [
			{"speaker": "Princess", "text": "Hero! You came..."},
			{
				"speaker": "Princess",
				"text": "Nick Bielzabub keeps me on this catwalk like a trophy. He is vain, but he is cruel."
			},
			{
				"speaker": "Princess",
				"text": "Please... end this. I want to go home."
			},
		]
	else:
		lines = [
			{
				"speaker": "Princess",
				"text": "You did it! The catwalk is quiet at last."
			},
			{"speaker": "Princess", "text": "Take me home, hero."},
		]

	box.call("start", lines)
	await Signal(box, "dialogue_finished")
	dialogue_open = false


func _get_dialogue_box() -> Control:
	var companion := get_tree().get_first_node_in_group("priestess_companion")
	if companion != null:
		var existing := companion.get("dialogue_box") as Control
		if is_instance_valid(existing):
			return existing

	_intro_box = DIALOGUE_BOX_SCENE.instantiate() as Control
	var host := get_tree().current_scene
	if _intro_box == null or host == null:
		if is_instance_valid(_intro_box):
			_intro_box.queue_free()
			_intro_box = null
		return null

	host.add_child(_intro_box)
	return _intro_box
