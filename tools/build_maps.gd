extends SceneTree
# Generates the four dungeon wing maps in Floor 2/rooms. Run:
#   godot --headless --path . --script res://tools/build_maps.gd

# Floor 1 is still the wall/decor stamp library for the generated rooms.
const FLOOR1 := "res://scenes/maps/levels/Floor 1/dungeon_1_floor.tscn"
const SHELL := "res://scenes/maps/tile_maps.tscn"
const OUT_DIR := "res://scenes/maps/levels/Floor 2/rooms/"
const WALL_SCRIPT := "res://scripts/dungeon/wall_collision_setup.gd"
const ROOM_DOOR := "res://scripts/dungeon/room_door.gd"
const ROOM_ZONE := "res://scripts/dungeon/room_zone.gd"
const FLOOR2_PATH := "res://scenes/maps/levels/Floor 2/dungeon_2_floor.tscn"

# Stamp library: rectangles copied from Floor 1's hand-built walls (x0,y0,x1,y1 inclusive).
const S_LONG := Rect2i(4, 20, 19, 6)      # long brick wall with torches
const S_HANG := Rect2i(20, 1, 3, 11)      # pillar wall hanging from the top
const S_ALCOVE := Rect2i(4, 28, 9, 11)    # walled alcove
const S_NOOK := Rect2i(1, 12, 5, 6)       # small wall block

const MAPS := [
	{
		"id": "room_d", "name": "RoomD", "title": "Frost Crypt", "subtitle": "Breath turns to mist. Nothing here is welcoming.",
		"tint": Color(0.85, 1.1, 1.45), "accent": Color(0.6, 0.85, 1.0), "music": &"frost",
		"entry": Vector2i(6, 33), "seed": 11, "enemies": 4,
		"stamps": [[S_LONG, Vector2i(10, 12)], [S_LONG, Vector2i(42, 22)], [S_HANG, Vector2i(36, 1)], [S_ALCOVE, Vector2i(58, 27)]],
	},
	{
		"id": "room_e", "name": "RoomE", "title": "Venom Cellar", "subtitle": "The air tastes wrong. Watch every step.",
		"tint": Color(0.85, 1.35, 0.85), "accent": Color(0.55, 1.0, 0.5), "music": &"venom",
		"entry": Vector2i(64, 33), "seed": 23, "enemies": 5,
		"stamps": [[S_ALCOVE, Vector2i(4, 27)], [S_ALCOVE, Vector2i(58, 7)], [S_LONG, Vector2i(24, 16)], [S_HANG, Vector2i(50, 1)]],
	},
	{
		"id": "room_f", "name": "RoomF", "title": "Ember Forge", "subtitle": "The stone is still warm. Something is working here.",
		"tint": Color(1.5, 0.95, 0.8), "accent": Color(1.0, 0.6, 0.3), "music": &"ember",
		"entry": Vector2i(6, 8), "seed": 37, "enemies": 5,
		"stamps": [[S_LONG, Vector2i(8, 18)], [S_LONG, Vector2i(46, 10)], [S_LONG, Vector2i(30, 28)], [S_HANG, Vector2i(30, 1)]],
	},
	{
		"id": "room_g", "name": "RoomG", "title": "Gilded Vault", "subtitle": "Wealth draws guardians. Take it if you dare.",
		"tint": Color(1.45, 1.25, 0.8), "accent": Color(1.0, 0.85, 0.4), "music": &"vault",
		"entry": Vector2i(34, 34), "seed": 41, "enemies": 5,
		"stamps": [[S_ALCOVE, Vector2i(4, 8)], [S_ALCOVE, Vector2i(58, 8)], [S_LONG, Vector2i(26, 14)], [S_LONG, Vector2i(26, 24)], [S_HANG, Vector2i(22, 1)]],
	},
]


func _init() -> void:
	var f1 := (load(FLOOR1) as PackedScene).instantiate()
	var f1_wall: TileMapLayer = f1.get_node("TileMapLayers/WallLayer")
	var f1_decor: TileMapLayer = f1.get_node("TileMapLayers/DecorativeLayer2")
	var shell_probe := (load(SHELL) as PackedScene).instantiate()
	var shell_wall: TileMapLayer = shell_probe.get_node("WallLayer")
	var shell_floor: TileMapLayer = shell_probe.get_node("FloorLayer")

	var shell_walls := {}
	for c in shell_wall.get_used_cells():
		shell_walls[c] = true
	var floor_cells := {}
	for c in shell_floor.get_used_cells():
		floor_cells[c] = true

	# Top-wall torches that live in Floor 1's decor layer (y <= 5).
	var top_decor: Array = []
	for c in f1_decor.get_used_cells():
		if c.y <= 5:
			top_decor.append(c)

	for m in MAPS:
		_build(m, f1_wall, f1_decor, top_decor, shell_walls, floor_cells)

	f1.free()
	shell_probe.free()
	quit()


func _build(m: Dictionary, f1_wall: TileMapLayer, f1_decor: TileMapLayer, top_decor: Array, shell_walls: Dictionary, floor_cells: Dictionary) -> void:
	var root := Node2D.new()
	root.name = m["name"]
	root.y_sort_enabled = true

	var shell := (load(SHELL) as PackedScene).instantiate()
	shell.name = "TileMaps"
	shell.modulate = m["tint"]
	root.add_child(shell)
	shell.owner = root

	var layout := Node2D.new()
	layout.name = "Layout"
	layout.modulate = m["tint"]
	root.add_child(layout)
	layout.owner = root

	var wall := TileMapLayer.new()
	wall.name = "WallLayer"
	wall.tile_set = f1_wall.tile_set
	wall.set_script(load(WALL_SCRIPT))
	layout.add_child(wall)
	wall.owner = root

	var decor := TileMapLayer.new()
	decor.name = "DecorLayer"
	decor.tile_set = f1_decor.tile_set
	layout.add_child(decor)
	decor.owner = root

	# Torches along the top wall.
	for c in top_decor:
		decor.set_cell(c, f1_decor.get_cell_source_id(c), f1_decor.get_cell_atlas_coords(c))

	var blocked := shell_walls.duplicate()
	for s in m["stamps"]:
		var rect: Rect2i = s[0]
		var to: Vector2i = s[1]
		var delta: Vector2i = to - rect.position
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var src := Vector2i(x, y)
				var dst := src + delta
				var sid := f1_wall.get_cell_source_id(src)
				if sid != -1:
					wall.set_cell(dst, sid, f1_wall.get_cell_atlas_coords(src))
					blocked[dst] = true
				var did := f1_decor.get_cell_source_id(src)
				if did != -1:
					decor.set_cell(dst, did, f1_decor.get_cell_atlas_coords(src))

	# Free tiles = floor, not wall, with a 1-tile clearance.
	var free: Array[Vector2i] = []
	for c in floor_cells.keys():
		if blocked.has(c) or c.y < 7:
			continue
		var ok := true
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if blocked.has(c + Vector2i(dx, dy)) or not floor_cells.has(c + Vector2i(dx, dy)):
					ok = false
					break
			if not ok:
				break
		if ok:
			free.append(c)

	var entry_tile: Vector2i = m["entry"]
	var entry_pos := Vector2(entry_tile) * 16.0 + Vector2(8, 8)

	# Keep only free tiles the player can actually walk to from the entry.
	var reachable := {}
	var queue: Array[Vector2i] = [entry_tile]
	reachable[entry_tile] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = cur + d
			if reachable.has(nb) or blocked.has(nb) or not floor_cells.has(nb):
				continue
			reachable[nb] = true
			queue.append(nb)
	free = free.filter(func(t: Vector2i) -> bool: return reachable.has(t))
	if not free.has(entry_tile):
		push_warning("%s: entry tile %s is not clear!" % [m["name"], entry_tile])

	for marker_name in ["RoomEntry", "DungeonSpawn"]:
		var mk := Marker2D.new()
		mk.name = marker_name
		mk.position = entry_pos
		root.add_child(mk)
		mk.owner = root

	# Enemy spawns: seeded so the map is reproducible.
	var rng := RandomNumberGenerator.new()
	rng.seed = m["seed"]
	var spawns := Node2D.new()
	spawns.name = "EnemySpawnPoints"
	root.add_child(spawns)
	spawns.owner = root
	var chosen: Array[Vector2] = []
	var tries := 0
	while chosen.size() < int(m["enemies"]) and tries < 4000:
		tries += 1
		var t: Vector2i = free[rng.randi() % free.size()]
		var p := Vector2(t) * 16.0 + Vector2(8, 8)
		if p.distance_to(entry_pos) < 260.0:
			continue
		var too_close := false
		for q in chosen:
			if p.distance_to(q) < 200.0:
				too_close = true
				break
		if too_close:
			continue
		chosen.append(p)
	for i in chosen.size():
		var sp := Marker2D.new()
		sp.name = "EnemySpawnPoint%d" % (i + 1)
		sp.position = chosen[i]
		spawns.add_child(sp)
		sp.owner = root

	var boss_holder := Node2D.new()
	boss_holder.name = "BossSpawnPoints"
	root.add_child(boss_holder)
	boss_holder.owner = root
	var boss_point := Marker2D.new()
	boss_point.name = "BossSpawnPoint"
	boss_point.position = chosen[0] if chosen.size() > 0 else entry_pos
	boss_holder.add_child(boss_point)
	boss_point.owner = root

	# Return door (stairs back up), placed beside the entry.
	var door := Area2D.new()
	door.name = "ReturnToFloor2"
	door.collision_layer = 0
	door.position = entry_pos + Vector2(0, -20)
	door.set_script(load(ROOM_DOOR))
	door.set("target_room_path", FLOOR2_PATH)
	door.set("target_spawn_marker", NodePath("%sReturn" % m["name"]))
	root.add_child(door)
	door.owner = root
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rs := RectangleShape2D.new()
	rs.size = Vector2(36, 48)
	shape.shape = rs
	door.add_child(shape)
	shape.owner = root
	var marker := Polygon2D.new()
	marker.name = "DoorMarker"
	marker.color = Color(m["accent"], 0.28)
	marker.polygon = PackedVector2Array([Vector2(-14, -20), Vector2(14, -20), Vector2(14, 20), Vector2(-14, 20)])
	door.add_child(marker)
	marker.owner = root
	var label := Label.new()
	label.name = "Label"
	label.text = "Press F to return."
	label.offset_left = -50
	label.offset_top = -56
	label.offset_right = 70
	label.offset_bottom = -33
	door.add_child(label)
	label.owner = root

	# Candles for atmosphere (purely visual).
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 8.0)
	for i in range(1, 5):
		frames.add_frame("default", load("res://assets/map tileset/dungeon/candleA_0%d.png" % i))
	var candle_count := 0
	var cand_tries := 0
	while candle_count < 7 and cand_tries < 2000:
		cand_tries += 1
		var t2: Vector2i = free[rng.randi() % free.size()]
		var p2 := Vector2(t2) * 16.0 + Vector2(8, 8)
		if p2.distance_to(entry_pos) < 90.0:
			continue
		var near_spawn := false
		for q2 in chosen:
			if p2.distance_to(q2) < 60.0:
				near_spawn = true
				break
		if near_spawn:
			continue
		var candle := AnimatedSprite2D.new()
		candle.name = "Candle%d" % (candle_count + 1)
		candle.sprite_frames = frames
		candle.animation = &"default"
		candle.autoplay = "default"
		candle.position = p2
		root.add_child(candle)
		candle.owner = root
		candle_count += 1

	# Zone info: banner + music.
	var zone := Node.new()
	zone.name = "RoomZone"
	zone.set_script(load(ROOM_ZONE))
	zone.set("map_title", m["title"])
	zone.set("map_subtitle", m["subtitle"])
	zone.set("music_id", m["music"])
	zone.set("accent_color", m["accent"])
	root.add_child(zone)
	zone.owner = root

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("pack failed for %s: %s" % [m["name"], err])
		return
	var path: String = OUT_DIR + str(m["id"]) + ".tscn"
	err = ResourceSaver.save(packed, path)
	print("saved ", path, " err=", err, " spawns=", chosen.size(), " candles=", candle_count, " entry_clear=", free.has(entry_tile))
	root.free()
