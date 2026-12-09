extends Node2D
## Fire aura for Nick Beelzebub, matching Antichristos Petros Kapunis' aura:
## one breathing radial glow plus a ring of drifting wisps, recolored to fire.
##
## Use: var aura = FIRE_AURA_SCRIPT.new(); aura.radius = 42.0; add_child(aura)

@export var radius := 42.0
@export var ember_amount := 26
## Recolors the aura (fire orange by default).
@export var tint := Color(1.0, 0.45, 0.12, 0.55)

var _aura: Sprite2D
var _wisps: CPUParticles2D


func _ready() -> void:
	var aura_texture := _make_aura_texture()
	_build_aura(aura_texture)
	_build_wisps(aura_texture)


func _build_aura(aura_texture: GradientTexture2D) -> void:
	_aura = Sprite2D.new()
	_aura.texture = aura_texture
	_aura.modulate = tint
	_aura.scale = Vector2(2.0, 2.0)
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aura.material = material
	add_child(_aura)

	var pulse := create_tween().set_loops()
	pulse.tween_property(
		_aura, "scale", Vector2(2.7, 2.7), 1.25
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.parallel().tween_property(_aura, "modulate:a", 0.85, 1.25)
	pulse.tween_property(
		_aura, "scale", Vector2(1.9, 1.9), 1.45
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.parallel().tween_property(_aura, "modulate:a", 0.32, 1.45)


func _build_wisps(aura_texture: GradientTexture2D) -> void:
	_wisps = CPUParticles2D.new()
	_wisps.name = "FireWisps"
	_wisps.amount = maxi(ember_amount, 4)
	_wisps.lifetime = 1.8
	_wisps.preprocess = 2.0
	_wisps.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_wisps.emission_sphere_radius = radius
	_wisps.direction = Vector2.UP
	_wisps.spread = 40.0
	_wisps.gravity = Vector2(0.0, -40.0)
	_wisps.initial_velocity_min = 6.0
	_wisps.initial_velocity_max = 26.0
	_wisps.scale_amount_min = 0.12
	_wisps.scale_amount_max = 0.35
	_wisps.color = Color(tint.r, tint.g, tint.b, 0.75)
	_wisps.texture = aura_texture
	_wisps.z_index = 1
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_wisps.material = material
	add_child(_wisps)


func _make_aura_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.75, 0.25, 0.85))
	gradient.set_color(1, Color(0.1, 0.0, 0.0, 0.0))
	gradient.add_point(0.45, Color(0.85, 0.25, 0.05, 0.5))
	gradient.add_point(0.75, Color(0.35, 0.03, 0.0, 0.22))

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
