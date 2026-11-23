extends SceneTree
# usage: godot --path . --script res://tools/shot.gd -- <scene> <out.png>
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0]
	var out: String = args[1]
	var inst := (load(scene_path) as PackedScene).instantiate()
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(vp)
	vp.add_child(inst)
	var cam := Camera2D.new()
	vp.add_child(cam)
	var rect := Rect2()
	var first := true
	for l in inst.find_children("*", "TileMapLayer", true, false):
		var r: Rect2i = l.get_used_rect()
		if r.size == Vector2i.ZERO: continue
		var rr := Rect2(Vector2(r.position) * 16.0, Vector2(r.size) * 16.0)
		rect = rr if first else rect.merge(rr)
		first = false
	cam.position = rect.get_center()
	var z: float = minf(1280.0 / rect.size.x, 720.0 / rect.size.y)
	cam.zoom = Vector2(z, z)
	await process_frame
	cam.make_current()
	await process_frame
	await process_frame
	await process_frame
	var img := vp.get_texture().get_image()
	img.save_png(out)
	print("saved ", out, " rect=", rect)
	quit()
