extends Node

const OUT := "C:/Users/jcyem/AppData/Local/Temp/opencode/room_g_map.txt"
const ROOM_G := preload("res://scenes/maps/levels/Floor 2/rooms/room_g.tscn")


func _ready() -> void:
	var room := ROOM_G.instantiate()
	add_child(room)
	await get_tree().process_frame
	await get_tree().process_frame
	var wall := room.get_node("Layout/WallLayer") as TileMapLayer
	var cells := wall.get_used_cells()
	var min_x := 999999
	var max_x := -999999
	var min_y := 999999
	var max_y := -999999
	var used := {}
	for cell in cells:
		used[cell] = true
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		min_y = mini(min_y, cell.y)
		max_y = maxi(max_y, cell.y)

	var lines: PackedStringArray = []
	lines.append("bounds x %d..%d  y %d..%d  cells=%d" % [min_x, max_x, min_y, max_y, cells.size()])
	lines.append("tile size: %s" % [wall.tile_set.tile_size])
	for y in range(min_y, max_y + 1):
		var row := ""
		for x in range(min_x, max_x + 1):
			row += "#" if used.has(Vector2i(x, y)) else "."
		lines.append("%3d %s" % [y, row])
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(lines))
		file.close()
	get_tree().quit(0)
