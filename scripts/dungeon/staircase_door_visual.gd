class_name StaircaseDoorVisual
extends Node2D

## Decorative staircase that sits under a dungeon door Area2D.
## It adds aligned torches, warm point lights, and a hover outline that the
## door script fades in while the player is close enough to interact.

const STAIRS_TEXTURE: Texture2D = preload("res://assets/map tileset/dungeon/mainlevbuild.png")
const TORCH_TEXTURE: Texture2D = preload("res://assets/map tileset/dungeon/torch_4.png")
const STAIRS_REGION := Rect2(775.5405, 32.7604, 88.68463, 94.843636)
const DEFAULT_ACCENT := Color(1.0, 0.82, 0.42, 1.0)
const WARM_LIGHT := Color(1.0, 0.72, 0.34, 1.0)
const LOCKED_LIGHT := Color(1.0, 0.38, 0.3, 1.0)

static var _shared_glow: Texture2D

var accent := DEFAULT_ACCENT
var _stairs: Sprite2D
var _outline_core: Line2D
var _outline_glow: Line2D
var _lights: Array[PointLight2D] = []
var _hovered := false
var _locked := false
var _hover_tween: Tween


func _ready() -> void:
	_build_staircase()
	_build_torches()
	_build_outline()
	_apply_accent()


func setup(accent_color: Color, locked := false) -> void:
	accent = accent_color
	_locked = locked
	if is_node_ready():
		_apply_accent()


func set_locked(locked: bool) -> void:
	if _locked == locked:
		return
	_locked = locked
	_apply_accent()


func set_hover(hovered: bool) -> void:
	if _hovered == hovered:
		return
	_hovered = hovered
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	if _outline_core == null or _outline_glow == null:
		return
	_hover_tween = create_tween().set_parallel()
	_hover_tween.tween_property(_outline_core, "modulate:a", 1.0 if hovered else 0.0, 0.18)
	_hover_tween.tween_property(_outline_glow, "modulate:a", 0.9 if hovered else 0.0, 0.22)
	for light in _lights:
		_hover_tween.tween_property(light, "energy", 1.05 if hovered else 0.7, 0.22)


func _build_staircase() -> void:
	_stairs = Sprite2D.new()
	_stairs.name = "Staircase"
	_stairs.texture = STAIRS_TEXTURE
	_stairs.region_enabled = true
	_stairs.region_rect = STAIRS_REGION
	_stairs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Drawn above the floor tiles, but still behind the player and torches.
	_stairs.offset = Vector2(0, -4)
	_stairs.z_index = 1
	add_child(_stairs)


func _build_torches() -> void:
	for side in [-1, 1]:
		var torch := Sprite2D.new()
		torch.name = "Torch%s" % ("L" if side < 0 else "R")
		torch.texture = TORCH_TEXTURE
		torch.position = Vector2(side * 54, -20)
		torch.scale = Vector2(1.35, 1.35)
		torch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		torch.z_index = 2
		add_child(torch)

		var light := PointLight2D.new()
		light.name = "TorchLight%s" % ("L" if side < 0 else "R")
		light.texture = _glow_texture()
		light.position = torch.position + Vector2(0, -6)
		light.color = WARM_LIGHT
		light.energy = 0.7
		light.texture_scale = 1.5
		light.shadow_enabled = false
		light.z_index = 2
		add_child(light)
		_lights.append(light)

		var flicker := create_tween().set_loops()
		flicker.tween_property(light, "texture_scale", 1.66, 0.85).set_trans(Tween.TRANS_SINE)
		flicker.tween_property(light, "texture_scale", 1.44, 0.65).set_trans(Tween.TRANS_SINE)


func _build_outline() -> void:
	var points := _outline_points()
	_outline_glow = Line2D.new()
	_outline_glow.name = "HoverGlow"
	_outline_glow.points = points
	_outline_glow.width = 9.0
	_outline_glow.closed = true
	_outline_glow.antialiased = true
	_outline_glow.z_index = 3
	_outline_glow.modulate.a = 0.0
	add_child(_outline_glow)

	_outline_core = Line2D.new()
	_outline_core.name = "HoverOutline"
	_outline_core.points = points
	_outline_core.width = 2.4
	_outline_core.closed = true
	_outline_core.antialiased = true
	_outline_core.z_index = 4
	_outline_core.modulate.a = 0.0
	add_child(_outline_core)


func _outline_points() -> PackedVector2Array:
	var w := 49.0
	var h := 45.0
	var r := 10.0
	return PackedVector2Array([
		Vector2(-w + r, -h),
		Vector2(w - r, -h),
		Vector2(w, -h + r),
		Vector2(w, h - r),
		Vector2(w - r, h),
		Vector2(-w + r, h),
		Vector2(-w, h - r),
		Vector2(-w, -h + r),
	])


func _apply_accent() -> void:
	var line_color := Color(1.0, 0.42, 0.32, 1.0) if _locked else Color(accent.r, accent.g, accent.b, 1.0)
	if _outline_core != null:
		_outline_core.default_color = line_color
	if _outline_glow != null:
		_outline_glow.default_color = Color(line_color.r, line_color.g, line_color.b, 0.28)
	for light in _lights:
		light.color = LOCKED_LIGHT if _locked else WARM_LIGHT


static func _glow_texture() -> Texture2D:
	if _shared_glow != null:
		return _shared_glow
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1),
		Color(1, 0.9, 0.62, 0.5),
		Color(1, 0.55, 0.18, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_shared_glow = texture
	return _shared_glow
