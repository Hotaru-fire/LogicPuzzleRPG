extends RefCounted
## Shows a short "location name" banner when the player enters a map.
## Built entirely in code so any scene can call MapBanner.show_banner(...).

const BANNER_FONT := preload("res://assets/fonts/Nunito/static/Nunito-Black.ttf")


static func show_banner(owner_node: Node, title: String, subtitle := "", accent := Color(0.91, 0.78, 0.45)) -> void:
	if owner_node == null or not owner_node.is_inside_tree():
		return

	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.name = "MapBanner"
	owner_node.get_tree().root.add_child(layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.position = Vector2(-300, 70)
	box.custom_minimum_size = Vector2(600, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate.a = 0.0
	root.add_child(box)

	var title_label := Label.new()
	title_label.text = title.to_upper()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_override("font", BANNER_FONT)
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.add_theme_color_override("font_color", accent)
	title_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 1))
	title_label.add_theme_constant_override("outline_size", 8)
	box.add_child(title_label)

	var rule := ColorRect.new()
	rule.color = accent
	rule.custom_minimum_size = Vector2(260, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)

	if not subtitle.is_empty():
		var sub_label := Label.new()
		sub_label.text = subtitle
		sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_label.add_theme_font_size_override("font_size", 16)
		sub_label.add_theme_color_override("font_color", Color(0.9, 0.88, 0.8, 1))
		sub_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 1))
		sub_label.add_theme_constant_override("outline_size", 5)
		box.add_child(sub_label)

	var tween := layer.create_tween()
	tween.tween_property(box, "modulate:a", 1.0, 0.6)
	tween.tween_interval(2.2)
	tween.tween_property(box, "modulate:a", 0.0, 0.9)
	tween.tween_callback(layer.queue_free)
