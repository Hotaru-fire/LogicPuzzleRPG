extends Control
## Purple segment drawn over the player's HP bar showing how much damage
## Hellfire will still deal. Sits as a child of the HP ProgressBar.

var pending_damage := 0.0


func set_pending(value: float) -> void:
	pending_damage = maxf(value, 0.0)
	queue_redraw()


func _draw() -> void:
	var bar := get_parent() as ProgressBar
	if bar == null or pending_damage <= 0.0 or bar.max_value <= 0.0:
		return

	var ratio := clampf(pending_damage / bar.max_value, 0.0, 1.0)
	var hp_ratio := clampf(bar.value / bar.max_value, 0.0, 1.0)
	var right := size.x * hp_ratio
	var left := maxf(right - size.x * ratio, 0.0)
	draw_rect(
		Rect2(left, 2.0, right - left, maxf(size.y - 4.0, 1.0)),
		Color(0.66, 0.2, 0.95, 0.9)
	)
