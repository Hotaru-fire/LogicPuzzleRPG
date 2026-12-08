extends Node


func _ready() -> void:
	var inst = (
		load("res://scenes/cutscenes/princess_kidnap.tscn") as PackedScene
	).instantiate()
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp.add_child(inst)
	await get_tree().process_frame
	await get_tree().create_timer(1.2).timeout
	vp.get_texture().get_image().save_png(
		"C:/Users/jcyem/AppData/Local/Temp/opencode/princess_shot.png"
	)
	print("saved princess_shot.png")
	get_tree().quit()
