extends Node
## Marks a dungeon room as a themed map: plays its music and shows a title banner.
## Add one RoomZone node to a room scene and fill in the exports.

const MapBanner := preload("res://scripts/ui/map_banner.gd")

@export var map_title := ""
@export var map_subtitle := ""
@export var music_id: StringName = &"dungeon"
@export var accent_color := Color(0.91, 0.78, 0.45)


func _ready() -> void:
	add_to_group("room_zone")
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_music"):
		audio.call("play_music", music_id)
	if not map_title.is_empty():
		# Wait a frame so the fade-in / spawn guard has finished.
		await get_tree().create_timer(0.35).timeout
		if is_inside_tree():
			MapBanner.show_banner(self, map_title, map_subtitle, accent_color)
