extends Node
## Global audio: crossfading music, pooled sound effects, saved volume settings,
## and automatic UI sounds for every button in the game.
##
## Usage from anywhere:
##   AudioManager.play_music(&"dungeon")
##   AudioManager.play_sfx(&"ui_confirm")
##   AudioManager.set_music_volume(0.5)   # 0.0 - 1.0

signal volumes_changed

const SETTINGS_PATH := "user://audio_settings.cfg"
const SFX_POOL_SIZE := 12
const DEFAULT_MUSIC_DB := -9.0
const DUNGEON_TRACKS: Array[StringName] = [&"dungeon", &"frost", &"venom", &"ember", &"vault", &"boss"]

# id -> [path, loop, track_db]
const MUSIC := {
	&"menu": ["res://assets/music/menu.ogg", true, -8.0],
	&"overworld": ["res://assets/music/overworld.ogg", true, -9.0],
	&"dungeon": ["res://assets/music/dungeon.ogg", true, -8.0],
	&"frost": ["res://assets/music/frost.ogg", true, -8.0],
	&"venom": ["res://assets/music/venom.ogg", true, -9.0],
	&"ember": ["res://assets/music/ember.ogg", true, -10.0],
	&"vault": ["res://assets/music/vault.ogg", true, -10.0],
	# Regular encounters use the tighter, heavier boss track at a raised pitch
	# so fights immediately feel more urgent than exploration.
	&"battle": ["res://assets/music/boss.ogg", true, -9.0],
	&"boss": ["res://assets/music/boss.ogg", true, -7.0],
	&"death": ["res://assets/music/death.ogg", false, -8.0],
}

# Optional playback pitch per track; the battle mix is the same stream as the
# boss theme but pitched up slightly so normal fights still feel distinct.
const MUSIC_PITCH := {
	&"battle": 1.05,
}

const SFX := {
	# generated UI sounds
	&"ui_hover": "res://assets/sfx_ui/ui_hover.wav",
	&"ui_click": "res://assets/sfx_ui/ui_click.wav",
	&"ui_confirm": "res://assets/sfx_ui/ui_confirm.wav",
	&"ui_back": "res://assets/sfx_ui/ui_back.wav",
	&"ui_error": "res://assets/sfx_ui/ui_error.wav",
	&"puzzle_correct": "res://assets/sfx_ui/puzzle_correct.wav",
	&"puzzle_wrong": "res://assets/sfx_ui/puzzle_wrong.wav",
	&"pause_open": "res://assets/sfx_ui/pause_open.wav",
	&"pause_close": "res://assets/sfx_ui/pause_close.wav",
	&"whoosh": "res://assets/sfx_ui/whoosh.wav",
	&"stairs": "res://assets/sfx_ui/stairs.wav",
	&"dialogue_blip": "res://assets/sfx_ui/dialogue_blip.wav",
	&"banner": "res://assets/sfx_ui/banner.wav",
	&"card_flip": "res://assets/sfx_ui/card_flip.wav",
	&"gold": "res://assets/sfx_ui/gold.wav",
	# sounds that already shipped with the project
	&"unlock_door": "res://assets/sound effects/unlock_door.wav",
	&"locked_door": "res://assets/sound effects/locked_door.wav",
	&"pickup": "res://assets/sound effects/item_pickup.wav",
	&"level_up": "res://assets/sound effects/level_up_jingle.wav",
	&"heal": "res://assets/sound effects/hp-up.wav",
	&"hit": "res://assets/sound effects/hit_00.wav",
	&"hit_alt": "res://assets/sound effects/hit_01.wav",
	&"hurt": "res://assets/sound effects/hit_player.wav",
	&"treasure": "res://assets/sound effects/treasure-open.wav",
	&"discovery": "res://assets/sound effects/dungeon_discovery.wav",
	&"lever": "res://assets/sound effects/lever-01.wav",
}

var master_volume := 0.8
var music_volume := 0.7
var sfx_volume := 0.9

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var _current_music: StringName = &""
var _music_tween: Tween
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _stream_cache := {}
var _last_scene_path := ""
var _last_puzzle_correct_msec := -1000000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_load_settings()
	_apply_volumes()

	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	_active_music = _music_a
	for i in SFX_POOL_SIZE:
		_sfx_players.append(_make_player("SFX"))

	get_tree().node_added.connect(_on_node_added)
	call_deferred("_check_scene_music")


# --------------------------------------------------------------- music
func play_music(id: StringName, fade := 1.2) -> void:
	if id == _current_music and _active_music.playing:
		return
	if not MUSIC.has(id):
		push_warning("AudioManager: unknown music id '%s'" % id)
		return
	var info: Array = MUSIC[id]
	var stream := _load_stream(info[0])
	if stream == null:
		return
	_set_loop(stream, bool(info[1]))

	var old := _active_music
	var next := _music_b if old == _music_a else _music_a
	next.stream = stream
	next.pitch_scale = float(MUSIC_PITCH.get(id, 1.0))
	next.volume_db = -60.0
	next.play()
	_active_music = next
	_current_music = id

	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(next, "volume_db", float(info[2]), fade)
	if old.playing:
		_music_tween.tween_property(old, "volume_db", -60.0, fade)
		_music_tween.chain().tween_callback(old.stop)


func stop_music(fade := 1.0) -> void:
	_current_music = &""
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_active_music, "volume_db", -60.0, fade)
	_music_tween.tween_callback(_active_music.stop)


func current_music() -> StringName:
	return _current_music


# ----------------------------------------------------------------- sfx
## Two puzzles can complete on the same frame (e.g. an NPC trial plays its
## own completion chime and then signals the host NPC, which plays one too).
## Collapse those into a single sound instead of a double chime.
const PUZZLE_COMPLETE_DEDUPE_MSEC := 300


func play_puzzle_complete() -> void:
	play_sfx(&"puzzle_correct")


func play_sfx(id: StringName, volume_db := 0.0, pitch_jitter := 0.0) -> void:
	if not SFX.has(id):
		return
	if id == &"puzzle_correct":
		var now_msec := Time.get_ticks_msec()
		if now_msec - _last_puzzle_correct_msec < PUZZLE_COMPLETE_DEDUPE_MSEC:
			return
		_last_puzzle_correct_msec = now_msec
	var stream := _load_stream(SFX[id])
	if stream == null:
		return
	var player := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()


# ------------------------------------------------------------- volumes
func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func _apply_volumes() -> void:
	_set_bus_linear("Master", master_volume)
	_set_bus_linear("Music", music_volume)
	_set_bus_linear("SFX", sfx_volume)
	volumes_changed.emit()


func _set_bus_linear(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, value <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.001)))


func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	master_volume = float(cfg.get_value("audio", "master", master_volume))
	music_volume = float(cfg.get_value("audio", "music", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(SETTINGS_PATH)


# ------------------------------------------------------------- helpers
func _make_player(bus_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	add_child(p)
	return p


func _load_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path]
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: missing audio file " + path)
		return null
	var stream := load(path) as AudioStream
	_stream_cache[path] = stream
	return stream


func _set_loop(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = (
			AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		)


# --------------------------------------------- automatic UI + scene music
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node as BaseButton)
	elif node.get_parent() == get_tree().root and node != self:
		call_deferred("_check_scene_music")


func _hook_button(button: BaseButton) -> void:
	if button.has_meta("ui_sound_hooked") or button.has_meta("no_ui_sound"):
		return
	button.set_meta("ui_sound_hooked", true)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			play_sfx(&"ui_hover", -6.0)
	)
	button.pressed.connect(func() -> void:
		play_sfx(&"ui_click")
	)


func _check_scene_music() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var path := scene.scene_file_path
	if path == _last_scene_path:
		return
	_last_scene_path = path
	var id := _music_for_scene(path)
	if id != &"":
		play_music(id)


func _music_for_scene(path: String) -> StringName:
	if path.contains("MainMenu") or path.contains("login_register") or path.contains("leaderboards"):
		return &"menu"
	if path.contains("death_screen"):
		return &"death"
	if path.contains("enemy_battle") or path.contains("dodge_battle"):
		return &"boss" if BattleData.enemy_type == "boss" else &"battle"
	if path.contains("maps/world"):
		return &"overworld"
	if path.contains("maps/levels"):
		# A room's own theme (frost, venom, ...) must not be overwritten.
		return &"" if _current_music in DUNGEON_TRACKS else &"dungeon"
	return &""
