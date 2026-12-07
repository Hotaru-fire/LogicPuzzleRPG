extends Control

@export var player_path: NodePath

@onready var hp_label: Label = $MarginContainer/HUDPanel/VBoxContainer/TitleRow/HPLabel
@onready var hp_bar: ProgressBar = $MarginContainer/HUDPanel/VBoxContainer/HPBar


func _ready() -> void:
	if not PlayerData.health_changed.is_connected(_on_health_changed):
		PlayerData.health_changed.connect(_on_health_changed)

	update_hp()


func _on_health_changed(_current_hp: int, _maximum_hp: int) -> void:
	update_hp()


func update_hp() -> void:
	if not is_instance_valid(hp_label) or not is_instance_valid(hp_bar):
		return

	hp_bar.max_value = PlayerData.current_max_hp
	# Smoothly slide the bar instead of snapping.
	var tween := create_tween()
	tween.tween_property(hp_bar, "value", float(PlayerData.current_hp), 0.25)
	# Warn the player when health is low.
	var low := PlayerData.current_hp <= PlayerData.current_max_hp * 0.25
	hp_bar.modulate = Color(1.0, 0.55, 0.55) if low else Color.WHITE
	hp_label.text = "%d / %d" % [
		PlayerData.current_hp,
		PlayerData.current_max_hp
	]
