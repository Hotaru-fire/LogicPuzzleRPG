extends CharacterBody2D

@export var speed := 250.0

var _slow_time_left := 0.0
var _slow_factor := 1.0


func apply_slow(duration := 2.0, factor := 0.5) -> void:
	if _slow_time_left > 0.0:
		_slow_factor = minf(_slow_factor, factor)
	else:
		_slow_factor = factor
	_slow_time_left = maxf(_slow_time_left, duration)
	modulate = Color(0.75, 0.75, 1.0)


func _physics_process(delta):
	if _slow_time_left > 0.0:
		_slow_time_left -= delta
		if _slow_time_left <= 0.0:
			_slow_time_left = 0.0
			_slow_factor = 1.0
			modulate = Color.WHITE

	var direction := Vector2.ZERO

	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.y -= 1

	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.y += 1

	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1

	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1

	if direction.length() > 0:
		direction = direction.normalized()

	velocity = direction * speed * _slow_factor
	move_and_slide()
