extends VBoxContainer
## Equipment section inside the U stats panel. Its layout lives in
## canvas_layer.tscn; this script fills it from the saved data and handles
## equipping / unequipping.

const FONT = preload("res://assets/fonts/Nunito/static/Nunito-Black.ttf")
const CATALOG = preload("res://scripts/equipment/equipment_catalog.gd")
const ICON_SCRIPT = preload("res://scripts/equipment/equipment_icon.gd")
const CARD_TEXT_COLOR := Color(0.9, 0.86, 0.95, 1.0)
const CARD_MUTED_COLOR := Color(0.66, 0.62, 0.7, 1.0)
const PASSIVE_COLOR := Color(0.78, 0.62, 1.0, 1.0)

@onready var _slot_labels: Array[Label] = [
	$SlotCard1/Row/Info/SlotLabel1,
	$SlotCard2/Row/Info/SlotLabel2,
	$SlotCard3/Row/Info/SlotLabel3,
	$SlotCard4/Row/Info/SlotLabel4,
]
@onready var _slot_passive_labels: Array[Label] = [
	$SlotCard1/Row/Info/PassiveLabel1,
	$SlotCard2/Row/Info/PassiveLabel2,
	$SlotCard3/Row/Info/PassiveLabel3,
	$SlotCard4/Row/Info/PassiveLabel4,
]
@onready var _slot_icons: Array[Control] = [
	$SlotCard1/Row/Icon1,
	$SlotCard2/Row/Icon2,
	$SlotCard3/Row/Icon3,
	$SlotCard4/Row/Icon4,
]
@onready var _slot_buttons: Array[Button] = [
	$SlotCard1/Row/UnequipButton1,
	$SlotCard2/Row/UnequipButton2,
	$SlotCard3/Row/UnequipButton3,
	$SlotCard4/Row/UnequipButton4,
]
@onready var _total_label: Label = $TotalLabel
@onready var _inventory_box: VBoxContainer = $InventoryScroll/InventoryBox


func _ready() -> void:
	for index in _slot_buttons.size():
		_slot_buttons[index].pressed.connect(_on_unequip_pressed.bind(index))
	refresh()


func refresh() -> void:
	if not is_instance_valid(_inventory_box):
		return
	var equipment := PlayerData.get_equipment()

	for index in PlayerData.ACCESSORY_SLOTS.size():
		var slot: String = PlayerData.ACCESSORY_SLOTS[index]
		var entry: Variant = equipment.get(slot)
		if entry == null:
			_slot_labels[index].text = "ACC %d: Empty" % (index + 1)
			_slot_labels[index].add_theme_color_override(
				"font_color", CARD_MUTED_COLOR
			)
			_slot_passive_labels[index].text = ""
			_slot_icons[index].visible = false
			_slot_buttons[index].disabled = true
			continue
		var item_id := _item_id(entry)
		var item := CATALOG.get_item(item_id)
		_slot_labels[index].text = "ACC %d: %s   %s" % [
			index + 1,
			str(item.get("name", item_id)),
			CATALOG.describe_bonus(item.get("bonus", {})),
		]
		_slot_labels[index].add_theme_color_override(
			"font_color", CARD_TEXT_COLOR
		)
		_slot_passive_labels[index].text = CATALOG.passive_text(item_id)
		_slot_icons[index].visible = true
		_slot_icons[index].call(
			"setup",
			str(item.get("icon", "ring")),
			item.get("color", Color.WHITE)
		)
		_slot_buttons[index].disabled = false

	_total_label.text = (
		"TOTAL BONUS: "
		+ CATALOG.describe_bonus(PlayerData.equipment_bonus(equipment))
	)

	for child in _inventory_box.get_children():
		_inventory_box.remove_child(child)
		child.queue_free()

	var inventory := PlayerData.get_inventory()
	if inventory.is_empty():
		var empty := Label.new()
		empty.text = "No accessories yet - visit the Wandering Merchant."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_override("font", FONT)
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", CARD_MUTED_COLOR)
		_inventory_box.add_child(empty)
		return

	for entry in inventory:
		var item_id := _item_id(entry)
		var item := CATALOG.get_item(item_id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_card_style())
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var icon = ICON_SCRIPT.new()
		icon.setup(
			str(item.get("icon", "ring")),
			item.get("color", Color.WHITE)
		)
		row.add_child(icon)

		# Name and passive share one column so the passive gets full width.
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		row.add_child(info)

		var label := Label.new()
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", CARD_TEXT_COLOR)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = "%s   %s" % [
			str(item.get("name", item_id)),
			CATALOG.describe_bonus(item.get("bonus", {})),
		]
		info.add_child(label)

		var passive_text := CATALOG.passive_text(item_id)
		if not passive_text.is_empty():
			var passive_label := Label.new()
			passive_label.add_theme_font_override("font", FONT)
			passive_label.add_theme_font_size_override("font_size", 10)
			passive_label.add_theme_color_override(
				"font_color", PASSIVE_COLOR
			)
			passive_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			passive_label.text = passive_text
			info.add_child(passive_label)

		var equip := Button.new()
		equip.text = "EQUIP"
		equip.custom_minimum_size = Vector2(72, 0)
		equip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		equip.add_theme_font_size_override("font_size", 11)
		equip.pressed.connect(_on_equip_pressed.bind(item_id))
		row.add_child(equip)
		_inventory_box.add_child(card)


func _make_card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09019608, 0.09411765, 0.15294118, 1.0)
	style.border_color = Color(0.27058825, 0.2509804, 0.32156864, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


func _item_id(entry: Variant) -> String:
	if entry is Dictionary:
		return str(entry.get("item_id", ""))
	return str(entry)


func _on_equip_pressed(item_id: String) -> void:
	if PlayerData.equip_accessory(item_id):
		_after_change()


func _on_unequip_pressed(index: int) -> void:
	if PlayerData.unequip_accessory(PlayerData.ACCESSORY_SLOTS[index]):
		_after_change()


func _after_change() -> void:
	refresh()
	AudioManager.play_sfx(&"ui_confirm", -4.0, 0.03)
	Session.stats_changed.emit()
	# Persist equipment + inventory to the database.
	if Session.is_logged_in():
		GameAPI.save_progress()
