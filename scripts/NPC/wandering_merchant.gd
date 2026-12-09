extends Node2D
## The Wandering Merchant: a hooded trader who appears at random spots in the
## dungeon and sells accessories for gold.

const SHOP_SCRIPT = preload("res://scripts/ui/merchant_shop.gd")
const INTERACTION_DISTANCE := 70.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt: Label = $Prompt

var player: Node2D
var player_nearby := false
var _shop: Control
var _shop_layer: CanvasLayer


func _ready() -> void:
	add_to_group("merchant")
	player = get_tree().get_first_node_in_group("player") as Node2D
	prompt.hide()
	if (
		sprite.sprite_frames != null
		and sprite.sprite_frames.has_animation("idle_down")
	):
		sprite.play("idle_down")


func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D
	player_nearby = (
		is_instance_valid(player)
		and global_position.distance_to(player.global_position)
		<= INTERACTION_DISTANCE
	)
	prompt.visible = player_nearby and not _shop_open()


func _shop_open() -> bool:
	return _shop != null and is_instance_valid(_shop)


func _unhandled_input(event: InputEvent) -> void:
	if not player_nearby or _shop_open():
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_open_shop()


func _open_shop() -> void:
	var host := get_tree().current_scene
	if host == null:
		return

	_shop_layer = CanvasLayer.new()
	_shop_layer.name = "MerchantShopLayer"
	_shop_layer.layer = 20
	host.add_child(_shop_layer)

	_shop = SHOP_SCRIPT.new()
	_shop_layer.add_child(_shop)
	_shop.closed.connect(_on_shop_closed)
	if is_instance_valid(player):
		player.set("can_move", false)


func _on_shop_closed() -> void:
	if is_instance_valid(_shop):
		_shop.queue_free()
	_shop = null
	if is_instance_valid(_shop_layer):
		_shop_layer.queue_free()
	_shop_layer = null
	if is_instance_valid(player):
		player.set("can_move", true)
