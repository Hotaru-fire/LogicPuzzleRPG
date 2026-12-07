class_name PuzzlePressurePlates
extends PuzzleBase
## Room D: push three crates onto three plates. F at the lever resets the room.
## Uses movement only, so Knight / Mage / Thief / Archer all work.
##
## Crate positions are persisted through Session's puzzle-state entries
## (stored inside cleared_spawns, so they ride along with every save).
## Without this, Save & Quit + load — or simply leaving and re-entering
## Room D — rebuilt the room and snapped every crate back to its home.

@export var plates: Array[Area2D] = []
@export var crates: Array[CharacterBody2D] = []
@export var reset_lever: Area2D

# Swap these textures in the Inspector to reskin crates / lever.
@export var crate_texture: Texture2D
@export var lever_texture: Texture2D
@export var lever_tint := Color(1.0, 0.45, 0.4)

const PUSH_SPEED := 170.0
const PUSH_RANGE := 34.0
const PUSH_ALIGNMENT := 0.45
# A restored crate this close to a plate centre counts as pressing it.
const PLATE_PRESS_RADIUS := 30.0

var _pressed: Array[bool] = []
var _crate_homes: Array[Vector2] = []
var _player_near_lever := false
var _last_saved_crate_positions: Dictionary = {}
var reset_hint_label: Label


func _ready() -> void:
	reset_hint_label = get_node_or_null("ResetLever/Label") as Label
	_apply_visuals()
	super._ready()
	_update_reset_hint()


func complete_puzzle() -> void:
	# Persist the solved crate layout BEFORE super.complete_puzzle() saves
	# progress, so that save already contains the final positions.
	_save_crate_positions()
	super.complete_puzzle()
	_update_reset_hint()


func _apply_solved_state() -> void:
	# PuzzleBase._ready() calls this instead of _setup_puzzle() when the
	# puzzle was solved in an earlier session. Put the crates back on
	# their plates before the door-open state is applied.
	_discover_puzzle_nodes()
	_restore_crate_positions()
	_sync_pressed_from_positions()
	_paint_plate_visuals()
	super._apply_solved_state()


func _update_reset_hint() -> void:
	if reset_hint_label != null:
		reset_hint_label.visible = _player_near_lever and not solved


func _apply_visuals() -> void:
	for crate in crates:
		_set_sprite_texture(crate, "CrateVisual", crate_texture)
	if reset_lever != null:
		_set_sprite_texture(reset_lever, "LeverVisual", lever_texture)
		var visual := reset_lever.get_node_or_null("LeverVisual") as CanvasItem
		if visual != null:
			visual.modulate = lever_tint


func _set_sprite_texture(parent: Node, node_name: String, texture: Texture2D) -> void:
	if texture == null:
		return
	var sprite := parent.get_node_or_null(node_name) as Sprite2D
	if sprite != null:
		sprite.texture = texture


func _discover_puzzle_nodes() -> void:
	if plates.is_empty():
		for node in find_children("*", "Area2D", false, true):
			if node.is_in_group("plate"):
				plates.append(node as Area2D)
	if crates.is_empty():
		for node in find_children("*", "CharacterBody2D", false, true):
			if node.is_in_group("crate"):
				crates.append(node as CharacterBody2D)
	if reset_lever == null:
		for node in find_children("*", "Area2D", false, true):
			if node.is_in_group("reset_lever"):
				reset_lever = node as Area2D
				break
	# Homes are the positions the room scene placed the crates at; capture
	# them before any saved positions are restored on top.
	if _crate_homes.size() != crates.size():
		_crate_homes.clear()
		for crate in crates:
			_crate_homes.append(crate.global_position)


func _setup_puzzle() -> void:
	_apply_visuals()
	_discover_puzzle_nodes()

	_pressed.resize(plates.size())
	_pressed.fill(false)
	for i in plates.size():
		if not plates[i].body_entered.is_connected(_on_plate_body.bind(i)):
			plates[i].body_entered.connect(_on_plate_body.bind(i))
		if not plates[i].body_exited.is_connected(_on_plate_exit.bind(i)):
			plates[i].body_exited.connect(_on_plate_exit.bind(i))
	if reset_lever != null:
		if not reset_lever.body_entered.is_connected(_on_lever_body_entered):
			reset_lever.body_entered.connect(_on_lever_body_entered)
		if not reset_lever.body_exited.is_connected(_on_lever_body_exited):
			reset_lever.body_exited.connect(_on_lever_body_exited)
	# Restore wherever the player left the crates (mid-puzzle or solved),
	# then let the normal plate refresh judge that layout.
	_restore_crate_positions()
	_sync_pressed_from_positions()
	_refresh_plates()


# ---------------------------------------------------------- crate saving
func _current_crate_positions() -> Dictionary:
	var positions: Dictionary = {}
	for crate in crates:
		if is_instance_valid(crate):
			positions[crate.name] = [
				roundi(crate.global_position.x),
				roundi(crate.global_position.y)
			]
	return positions


func _save_crate_positions() -> void:
	var current := _current_crate_positions()
	if current.is_empty() or current == _last_saved_crate_positions:
		return
	_last_saved_crate_positions = current
	Session.set_puzzle_state(puzzle_id, {"crates": current})


func _restore_crate_positions() -> void:
	var saved: Dictionary = Session.get_puzzle_state(puzzle_id).get("crates", {})
	for crate in crates:
		if not is_instance_valid(crate) or not saved.has(crate.name):
			continue
		var pos: Variant = saved[crate.name]
		if pos is Array and pos.size() == 2:
			crate.global_position = Vector2(float(pos[0]), float(pos[1]))
			crate.velocity = Vector2.ZERO
	_last_saved_crate_positions = _current_crate_positions()


func _sync_pressed_from_positions() -> void:
	_pressed.resize(plates.size())
	_pressed.fill(false)
	for i in plates.size():
		for crate in crates:
			if (
				is_instance_valid(crate)
				and crate.global_position.distance_to(plates[i].global_position)
				<= PLATE_PRESS_RADIUS
			):
				_pressed[i] = true
				break


func _physics_process(delta: float) -> void:
	if solved:
		return
	# move_and_slide() zeroes velocity when the player is blocked by a crate,
	# so read the raw input direction instead.
	var input_dir := Input.get_vector(
		"move_left", "move_right", "move_up", "move_down"
	)
	if input_dir == Vector2.ZERO:
		return
	var move_dir := input_dir.normalized()
	var moved_any := false
	for player_node in get_tree().get_nodes_in_group("player"):
		var player := player_node as Node2D
		if player == null:
			continue
		var body_center := _body_center(player)
		for crate in crates:
			if not is_instance_valid(crate):
				continue
			var to_crate := crate.global_position - body_center
			var distance := to_crate.length()
			if distance > PUSH_RANGE or distance < 0.001:
				continue
			# Only push when walking into the crate from the side we are on.
			if move_dir.dot(to_crate / distance) < PUSH_ALIGNMENT:
				continue
			var before := crate.global_position
			crate.move_and_collide(
				_dominant_axis(to_crate) * PUSH_SPEED * delta
			)
			if crate.global_position.distance_squared_to(before) > 0.0001:
				moved_any = true
	if moved_any:
		# Keep the saved layout current on every push, so a Save & Quit at
		# any moment (even mid-puzzle) reloads exactly these positions.
		_save_crate_positions()


func _body_center(player: Node2D) -> Vector2:
	for child in player.get_children():
		if child is CollisionShape2D:
			return (child as CollisionShape2D).global_position
	return player.global_position


func _dominant_axis(direction: Vector2) -> Vector2:
	if absf(direction.x) >= absf(direction.y):
		return Vector2(signf(direction.x), 0.0)
	return Vector2(0.0, signf(direction.y))


func _on_plate_body(body: Node2D, index: int) -> void:
	if not crates.has(body):
		return
	_pressed[index] = true
	_refresh_plates()


func _on_plate_exit(body: Node2D, index: int) -> void:
	if not crates.has(body):
		return
	_pressed[index] = false
	_refresh_plates()


func _paint_plate_visuals() -> void:
	for i in plates.size():
		var visual := plates[i].get_node_or_null("PlateVisual") as CanvasItem
		if visual != null:
			visual.modulate = (
				Color(1.8, 1.8, 0.7) if _pressed[i] else Color.WHITE
			)


func _refresh_plates() -> void:
	var all_pressed := not _pressed.is_empty()
	_paint_plate_visuals()
	for value in _pressed:
		if not value:
			all_pressed = false
			break
	if all_pressed and not solved:
		complete_puzzle()


func _on_lever_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near_lever = true
		_update_reset_hint()


func _on_lever_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near_lever = false
		_update_reset_hint()


func _unhandled_input(event: InputEvent) -> void:
	if solved or not _player_near_lever:
		return
	if event.is_action_pressed("interact"):
		_reset_room()


func _reset_room() -> void:
	for i in crates.size():
		crates[i].global_position = _crate_homes[i]
		crates[i].velocity = Vector2.ZERO
	_pressed.fill(false)
	_refresh_plates()
	# Persist the reset layout too, so reloading keeps crates at home
	# instead of resurrecting the pre-reset positions.
	_save_crate_positions()
	AudioManager.play_sfx(&"lever")
