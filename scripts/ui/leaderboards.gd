extends Control

const ANALYTICS_REFRESH_INTERVAL := 5.0
const ANALYTICS_REQUIRED_FIELDS := [
	"character_class",
	"level",
	"exp",
	"gold",
	"score",
	"mobs_defeated",
	"dungeon_enemies_defeated",
	"bosses_killed",
	"boss_completed",
	"total_deaths",
	"hp",
	"max_hp",
	"attack",
	"defense",
	"playtime_seconds",
	"puzzles_cleared",
	"first_puzzle_clear_time",
	"puzzle_clear_time",
	"best_puzzle_clear_time",
	"puzzle_time_improvement"
]
const ANALYTICS_VALUE_LABELS := [
	"ScoreValue",
	"LevelValue",
	"EnemiesValue",
	"GoldValue",
	"MobsDefeatedValue",
	"DungeonEnemiesValue",
	"BossesKilledValue",
	"BossesCompletedValue",
	"TotalDeathsValue",
	"HealthValue",
	"AttackValue",
	"DefenseValue",
	"DeathsValue",
	"PlaytimeValue",
	"PuzzlesClearedValue",
	"FirstClearTimeValue",
	"LatestClearTimeValue",
	"BestClearTimeValue",
	"TimeImprovementvalue"
]

@onready var analytics_scroll: ScrollContainer = $MainMargin/MainVBox/Content/AnalyticsScroll
@onready var leaderboards_scroll: ScrollContainer = $MainMargin/MainVBox/Content/LeaderboardsScroll
@onready var player_rows: VBoxContainer = $MainMargin/MainVBox/Content/LeaderboardsScroll/LeaderboardsPanel/LeaderboardsVBox/PlayerRows
@onready var total_players_value: Label = $MainMargin/MainVBox/Content/LeaderboardsScroll/LeaderboardsPanel/LeaderboardsVBox/SummaryCard/LeaderboardSummary/PlayersCard/PlayersVBox/TotalPlayersValue
@onready var my_rank_value: Label = $MainMargin/MainVBox/Content/LeaderboardsScroll/LeaderboardsPanel/LeaderboardsVBox/SummaryCard/LeaderboardSummary/RankCard/RankVBox2/MyRankValue
@onready var status_label: Label = $MainMargin/MainVBox/StatusLabel
@onready var score_graph: Control = $MainMargin/MainVBox/Content/LeaderboardsScroll/LeaderboardsPanel/LeaderboardsVBox/ScoreGraphCard/ScoreGraphVBox/LeaderboardBarChart
@onready var score_graph_empty_label: Label = $MainMargin/MainVBox/Content/LeaderboardsScroll/LeaderboardsPanel/LeaderboardsVBox/ScoreGraphCard/ScoreGraphVBox/ScoreGraphEmptyLabel

var analytics_refresh_timer: Timer
var analytics_value_labels: Dictionary = {}
var analytics_request_pending := false
var analytics_request_user_id := -1
var analytics_display_user_id := -1


func _ready() -> void:
	analytics_scroll.show()
	leaderboards_scroll.hide()
	status_label.hide()
	_cache_analytics_labels()
	_set_analytics_placeholders("--")
	_set_analytics_identity(
		Session.username if Session.is_logged_in() else "Not logged in",
		"Loading database..."
	)

	if not GameAPI.response_received.is_connected(_on_game_api_response_received):
		GameAPI.response_received.connect(_on_game_api_response_received)

	analytics_refresh_timer = Timer.new()
	analytics_refresh_timer.wait_time = ANALYTICS_REFRESH_INTERVAL
	analytics_refresh_timer.timeout.connect(_on_analytics_refresh_timeout)
	add_child(analytics_refresh_timer)
	_start_analytics_updates()


func _exit_tree() -> void:
	if GameAPI.response_received.is_connected(_on_game_api_response_received):
		GameAPI.response_received.disconnect(_on_game_api_response_received)


func _on_back_button_pressed() -> void:
	var error = get_tree().change_scene_to_file(
		"res://scenes/main/MainMenu.tscn"
	)

	if error != OK:
		push_error("Failed to return to Main Menu. Error: " + str(error))


func _on_analytics_button_pressed() -> void:
	leaderboards_scroll.hide()
	analytics_scroll.show()
	status_label.hide()
	print("Analytics panel displayed.")
	_start_analytics_updates()


func _on_leaderboards_button_pressed() -> void:
	analytics_refresh_timer.stop()
	analytics_scroll.hide()
	leaderboards_scroll.show()
	_show_status("Loading leaderboard...")

	if not GameAPI.get_leaderboard():
		_show_status("Could not start the leaderboard request.")


func _start_analytics_updates() -> void:
	if not Session.is_logged_in():
		analytics_refresh_timer.stop()
		analytics_display_user_id = -1
		_set_analytics_placeholders("--")
		_set_analytics_identity("Not logged in", "--")
		_show_status("Log in to view your user analytics.")
		return

	if analytics_display_user_id != Session.user_id:
		_set_analytics_placeholders("--")
		_set_analytics_identity(Session.username, "Loading database...")

	status_label.hide()
	analytics_refresh_timer.start()
	_request_user_analytics()


func _on_analytics_refresh_timeout() -> void:
	if not analytics_scroll.visible:
		return
	if not Session.is_logged_in():
		_start_analytics_updates()
		return
	if analytics_display_user_id != Session.user_id:
		_set_analytics_placeholders("--")
		_set_analytics_identity(Session.username, "Loading database...")
	_request_user_analytics()


func _request_user_analytics() -> void:
	if analytics_request_pending or not Session.is_logged_in():
		return

	analytics_request_user_id = Session.user_id
	analytics_request_pending = true
	if not GameAPI.load_save():
		analytics_request_pending = false
		_show_status("Could not start the database analytics request.")


func _on_game_api_response_received(
	success: bool,
	message: String,
	data: Dictionary
) -> void:
	var action := str(data.get("action", ""))
	if action == "load_save":
		_on_user_analytics_response(success, message, data)
		return

	if action != "get_leaderboard":
		return

	if not success:
		_show_status(message)
		_display_score_graph([])
		return

	var entries: Variant = data.get("leaderboard", [])
	if not (entries is Array):
		_show_status("The server returned invalid leaderboard data.")
		_display_score_graph([])
		return

	_clear_rows()
	total_players_value.text = str(int(data.get("total_players", 0)))
	my_rank_value.text = "N/A"

	var graph_entries: Array[Dictionary] = []
	for entry in entries:
		if not (entry is Dictionary):
			continue

		var entry_data: Dictionary = entry
		var rank := int(entry_data.get("rank", 0))
		var username := str(entry_data.get("username", ""))
		var score := int(entry_data.get("score", 0))
		_add_row(rank, username, score)
		graph_entries.append(entry_data)

		if username == Session.username:
			my_rank_value.text = str(rank)

	_display_score_graph(graph_entries)
	status_label.hide()


func _on_user_analytics_response(
	success: bool,
	message: String,
	data: Dictionary
) -> void:
	if not analytics_request_pending:
		return

	analytics_request_pending = false
	if (
		not Session.is_logged_in()
		or Session.user_id != analytics_request_user_id
	):
		return

	if not success:
		_show_status("Could not load user analytics: " + message)
		return

	if not bool(data.get("has_save", false)):
		analytics_display_user_id = Session.user_id
		_set_analytics_placeholders("--")
		_set_analytics_identity(Session.username, "No database save yet")
		status_label.hide()
		return

	for field in ANALYTICS_REQUIRED_FIELDS:
		if not data.has(field):
			_show_status(
				"Database analytics response is missing '%s'." % field
			)
			return

	analytics_display_user_id = Session.user_id
	_display_database_analytics(data)
	status_label.hide()


func _cache_analytics_labels() -> void:
	for label_name in ANALYTICS_VALUE_LABELS:
		var label := analytics_scroll.find_child(
			label_name,
			true,
			false
		) as Label
		if label == null:
			push_error(
				"User analytics scene is missing the '%s' label."
				% label_name
			)
			continue
		analytics_value_labels[label_name] = label


func _set_analytics_placeholders(value: String) -> void:
	for label_name in analytics_value_labels:
		var label: Label = analytics_value_labels[label_name]
		label.text = value


func _set_analytics_identity(username: String, update_text: String) -> void:
	var username_label := analytics_scroll.find_child(
		"UsernameLabel",
		true,
		false
	) as Label
	var class_label := analytics_scroll.find_child(
		"CharacterClassLabel",
		true,
		false
	) as Label
	var updated_label := analytics_scroll.find_child(
		"LastUpdatedLabel",
		true,
		false
	) as Label

	if username_label != null:
		username_label.text = username
	if class_label != null:
		class_label.text = "Class: --"
	if updated_label != null:
		updated_label.text = update_text


func _display_database_analytics(data: Dictionary) -> void:
	var health := int(data["hp"])
	var max_health := int(data["max_hp"])
	var analytics_values := {
		"ScoreValue": str(int(data["score"])),
		"LevelValue": str(int(data["level"])),
		"EnemiesValue": str(int(data["exp"])),
		"GoldValue": str(int(data["gold"])),
		"MobsDefeatedValue": str(int(data["mobs_defeated"])),
		"DungeonEnemiesValue": str(int(data["dungeon_enemies_defeated"])),
		"BossesKilledValue": str(int(data["bosses_killed"])),
		"BossesCompletedValue": (
			"Yes" if bool(data["boss_completed"]) else "No"
		),
		"TotalDeathsValue": str(int(data["total_deaths"])),
		"HealthValue": "%d / %d" % [health, max_health],
		"AttackValue": str(int(data["attack"])),
		"DefenseValue": str(int(data["defense"])),
		"DeathsValue": str(int(data["total_deaths"])),
		"PlaytimeValue": _format_playtime(int(data["playtime_seconds"])),
		"PuzzlesClearedValue": str(int(data["puzzles_cleared"])),
		"FirstClearTimeValue": _format_puzzle_time(
			float(data["first_puzzle_clear_time"])
		),
		"LatestClearTimeValue": _format_puzzle_time(
			float(data["puzzle_clear_time"])
		),
		"BestClearTimeValue": _format_puzzle_time(
			float(data["best_puzzle_clear_time"])
		),
		"TimeImprovementvalue": _format_puzzle_time(
			float(data["puzzle_time_improvement"])
		)
	}

	for label_name in analytics_values:
		if not analytics_value_labels.has(label_name):
			continue
		var label: Label = analytics_value_labels[label_name]
		label.text = str(analytics_values[label_name])

	var username_label := analytics_scroll.find_child(
		"UsernameLabel",
		true,
		false
	) as Label
	var class_label := analytics_scroll.find_child(
		"CharacterClassLabel",
		true,
		false
	) as Label
	var updated_label := analytics_scroll.find_child(
		"LastUpdatedLabel",
		true,
		false
	) as Label
	if username_label != null:
		username_label.text = Session.username
	if class_label != null:
		class_label.text = "Class: %s" % str(data["character_class"])
	if updated_label != null:
		updated_label.text = "Database updated: " + Time.get_time_string_from_system()


func _format_playtime(total_seconds: int) -> String:
	var hours := int(total_seconds / 3600)
	var minutes := int((total_seconds % 3600) / 60)
	var seconds := total_seconds % 60
	return "%02d:%02d:%02d" % [hours, minutes, seconds]


func _format_puzzle_time(seconds: float) -> String:
	return "%.2f s" % seconds


const ROW_HEIGHT := 42.0
const RANK_COLUMN_WIDTH := 160.0
const SCORE_COLUMN_WIDTH := 220.0
const ROW_COLOR_A := Color(0.10980392, 0.101960786, 0.16862746, 0.85)
const ROW_COLOR_B := Color(0.12941177, 0.11764706, 0.19607843, 0.85)
const ROW_COLOR_TOP := Color(0.2, 0.16078432, 0.2901961, 1)
const ROW_BORDER := Color(0.9098039, 0.77254903, 0.42745098, 0.45)
const ROW_TEXT := Color(0.9490196, 0.92156863, 0.8666667, 1)
const ROW_TEXT_MUTED := Color(0.77254903, 0.7137255, 0.9098039, 1)
const ROW_TEXT_GOLD := Color(0.9098039, 0.77254903, 0.42745098, 1)
const ROW_TEXT_SILVER := Color(0.81960785, 0.84705883, 0.9098039, 1)
const ROW_TEXT_BRONZE := Color(0.85882354, 0.5882353, 0.3647059, 1)


func _make_row_style(index: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if index == 0:
		style.bg_color = ROW_COLOR_TOP
	elif index % 2 == 0:
		style.bg_color = ROW_COLOR_A
	else:
		style.bg_color = ROW_COLOR_B
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_right = 12
	style.corner_radius_bottom_left = 12
	style.content_margin_left = 16.0
	style.content_margin_top = 6.0
	style.content_margin_right = 16.0
	style.content_margin_bottom = 6.0
	if index < 3:
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
		style.border_color = ROW_BORDER
	return style


func _make_row_label(
	text: String,
	width: float,
	expand: bool,
	color: Color
) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL if expand else Control.SIZE_FILL
	)
	label.custom_minimum_size = Vector2(width, ROW_HEIGHT)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 17)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


func _rank_color(rank: int) -> Color:
	if rank == 1:
		return ROW_TEXT_GOLD
	if rank == 2:
		return ROW_TEXT_SILVER
	if rank == 3:
		return ROW_TEXT_BRONZE
	return ROW_TEXT_MUTED


func _add_row(rank: int, username: String, score: int) -> void:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override(
		"panel",
		_make_row_style(player_rows.get_child_count())
	)

	var row_box := HBoxContainer.new()
	row_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_box.add_theme_constant_override("separation", 0)
	row.add_child(row_box)

	row_box.add_child(
		_make_row_label(str(rank), RANK_COLUMN_WIDTH, false, _rank_color(rank))
	)

	var name_label := _make_row_label(username, 0.0, true, ROW_TEXT)
	name_label.tooltip_text = username
	row_box.add_child(name_label)

	row_box.add_child(
		_make_row_label(
			_format_score(score),
			SCORE_COLUMN_WIDTH,
			false,
			ROW_TEXT_GOLD
		)
	)

	player_rows.add_child(row)


func _format_score(value: int) -> String:
	var digits := str(absi(value))
	var grouped := ""
	while digits.length() > 3:
		grouped = "," + digits.substr(digits.length() - 3) + grouped
		digits = digits.substr(0, digits.length() - 3)
	grouped = digits + grouped
	return ("-" + grouped) if value < 0 else grouped


func _clear_rows() -> void:
	for row in player_rows.get_children():
		row.queue_free()


func _display_score_graph(entries: Array[Dictionary]) -> void:
	if entries.is_empty():
		score_graph_empty_label.show()
		var empty_entries: Array[Dictionary] = []
		score_graph.call("set_entries", empty_entries)
		return

	score_graph_empty_label.hide()
	score_graph.call("set_entries", entries)


func _show_status(message: String) -> void:
	status_label.text = message
	status_label.show()
