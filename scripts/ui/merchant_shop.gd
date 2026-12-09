extends Control
## "Wares for sale" panel of the Wandering Merchant.

signal closed

const FONT = preload("res://assets/fonts/Nunito/static/Nunito-Black.ttf")
const CATALOG = preload("res://scripts/equipment/equipment_catalog.gd")
const ICON_SCRIPT = preload("res://scripts/equipment/equipment_icon.gd")

var _gold_label: Label
var _wares_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -390.0
	panel.offset_top = -240.0
	panel.offset_right = 390.0
	panel.offset_bottom = 240.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.06, 0.08, 0.98)
	style.border_color = Color(0.85, 0.6, 0.25, 1)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.content_margin_left = 22.0
	style.content_margin_top = 16.0
	style.content_margin_right = 22.0
	style.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "WANDERING MERCHANT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	vbox.add_child(title)

	var flavor := Label.new()
	flavor.text = "\"Wares for sale, hero. Gold first, questions never.\""
	flavor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flavor.add_theme_font_override("font", FONT)
	flavor.add_theme_font_size_override("font_size", 13)
	flavor.add_theme_color_override("font_color", Color(0.85, 0.75, 0.65))
	vbox.add_child(flavor)

	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.add_theme_font_override("font", FONT)
	_gold_label.add_theme_font_size_override("font_size", 16)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	vbox.add_child(_gold_label)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 280)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_wares_box = VBoxContainer.new()
	_wares_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wares_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_wares_box)

	var close := Button.new()
	close.text = "LEAVE"
	close.custom_minimum_size = Vector2(0, 38)
	close.pressed.connect(_on_close_pressed)
	vbox.add_child(close)


func _refresh() -> void:
	_gold_label.text = "GOLD: %d" % Session.gold

	for child in _wares_box.get_children():
		_wares_box.remove_child(child)
		child.queue_free()

	for item_id in CATALOG.shop_stock():
		var item := CATALOG.get_item(item_id)
		var price := int(item.get("price", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var icon = ICON_SCRIPT.new()
		icon.setup(
			str(item.get("icon", "ring")),
			item.get("color", Color.WHITE)
		)
		row.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_label := Label.new()
		name_label.text = "%s   %s" % [
			str(item.get("name", item_id)),
			CATALOG.describe_bonus(item.get("bonus", {})),
		]
		name_label.add_theme_font_override("font", FONT)
		name_label.add_theme_font_size_override("font_size", 15)
		name_label.add_theme_color_override(
			"font_color", Color(0.95, 0.9, 0.82)
		)
		info.add_child(name_label)
		var description := Label.new()
		description.text = str(item.get("description", ""))
		description.add_theme_font_override("font", FONT)
		description.add_theme_font_size_override("font_size", 11)
		description.add_theme_color_override(
			"font_color", Color(0.7, 0.65, 0.6)
		)
		info.add_child(description)
		var passive_text := CATALOG.passive_text(item_id)
		if not passive_text.is_empty():
			var passive_label := Label.new()
			passive_label.text = passive_text
			passive_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			passive_label.add_theme_font_override("font", FONT)
			passive_label.add_theme_font_size_override("font_size", 11)
			passive_label.add_theme_color_override(
				"font_color", Color(0.8, 0.65, 1.0)
			)
			info.add_child(passive_label)
		row.add_child(info)

		var price_label := Label.new()
		price_label.text = "%d G" % price
		price_label.add_theme_font_override("font", FONT)
		price_label.add_theme_font_size_override("font_size", 14)
		price_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.85, 0.35)
			if Session.gold >= price
			else Color(0.75, 0.4, 0.4)
		)
		row.add_child(price_label)

		var buy := Button.new()
		buy.text = "BUY"
		buy.disabled = Session.gold < price
		buy.pressed.connect(_on_buy_pressed.bind(item_id))
		row.add_child(buy)

		_wares_box.add_child(row)


func _on_buy_pressed(item_id: String) -> void:
	var item := CATALOG.get_item(item_id)
	var price := int(item.get("price", 0))
	if Session.gold < price:
		AudioManager.play_sfx(&"ui_error", -4.0)
		return

	Session.gold = maxi(Session.gold - price, 0)
	PlayerData.add_to_inventory(item_id)
	AudioManager.play_sfx(&"gold", -2.0)
	Session.stats_changed.emit()
	# Persist the purchase (gold + inventory) to the database.
	if Session.is_logged_in():
		GameAPI.save_progress()
	_refresh()


func _on_close_pressed() -> void:
	AudioManager.play_sfx(&"ui_back", -6.0, 0.03)
	closed.emit()
