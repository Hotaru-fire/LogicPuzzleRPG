extends Control
## Green segment over the player's HP bar showing how much was just healed.
## It drains away slowly, so the heal reads as settling in over downtime.

@export var drain_seconds := 3.0

var display_amount := 0.0
var _drain_rate := 1.0


func show_heal(amount: float) -> void:
	if amount <= 0.0:
		return
	display_amount += amount
	_drain_rate = maxf(display_amount / maxf(drain_seconds, 0.1), 1.0)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if display_amount <= 0.0:
		display_amount = 0.0
		set_process(false)
		queue_redraw()
		return
	display_amount = maxf(display_amount - _drain_rate * delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var bar := get_parent() as ProgressBar
	if bar == null or display_amount <= 0.0 or bar.max_value <= 0.0:
		return
	var ratio := clampf(display_amount / bar.max_value, 0.0, 1.0)
	var hp_ratio := clampf(bar.value / bar.max_value, 0.0, 1.0)
	var right := size.x * hp_ratio
	var left := maxf(right - size.x * ratio, 0.0)
	draw_rect(
		Rect2(left, 2.0, right - left, maxf(size.y - 4.0, 1.0)),
		Color(0.3, 1.0, 0.45, 0.8)
	)
