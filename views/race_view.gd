extends Control

const DEFAULT_TRACK_MAP_TEAM_COLORS: Dictionary = {
	"red bull racing": "#1600a0",
	"ferrari": "#f30008",
	"mclaren": "#ff4e0a",
	"mercedes": "#63baed",
	"aston martin": "#097f10",
	"alpine": "#ff47a1",
	"haas": "#ffffff",
	"racing bulls": "#5350ff",
	"williams": "#2b28ff",
	"audi": "#ff2621",
	"cadillac": "#000000",
	"apex grand prix": "#38bdf8"
}
const SIMULATION_SPEED_MODES: Array[float] = [1.0, 2.0, 5.0, 10.0, 30.0]
const RED_FLAG_ICON: Texture2D = preload("res://assets/icons/bandeira_vermelha.png")
const YELLOW_FLAGS_ICON: Texture2D = preload("res://assets/icons/bandeiras_amarelas.png")

class TrackMapRenderer extends Control:
	var track_points: PackedVector2Array = PackedVector2Array()
	var screen_track_points: PackedVector2Array = PackedVector2Array()
	var cached_control_size: Vector2 = Vector2.ZERO
	var cumulative_distances: PackedFloat32Array = PackedFloat32Array()
	var total_track_length: float = 0.0
	var car_markers: Array[Dictionary] = []
	var reference_points: Dictionary = {}
	var flag_texture: Texture2D
	var has_blinking_markers: bool = false
	var pit_markers_visible: bool = true

	func set_track_points(points: PackedVector2Array) -> void:
		track_points = points
		cumulative_distances = PackedFloat32Array()
		cumulative_distances.append(0.0)
		total_track_length = 0.0
		for i in range(1, track_points.size()):
			total_track_length += track_points[i - 1].distance_to(track_points[i])
			cumulative_distances.append(total_track_length)
		_refresh_screen_track_points()
		queue_redraw()

	func set_car_markers(markers: Array[Dictionary]) -> void:
		car_markers = markers
		has_blinking_markers = false
		for marker in car_markers:
			if marker.get("is_in_pit", false) == true:
				has_blinking_markers = true
				break
		queue_redraw()

	func _process(_delta: float) -> void:
		if not has_blinking_markers:
			return
		var should_show_pit_markers := fposmod(float(Time.get_ticks_msec()) / 1000.0 * 2.5, 1.0) < 0.5
		if should_show_pit_markers != pit_markers_visible:
			pit_markers_visible = should_show_pit_markers
			queue_redraw()

	func set_reference_points(points: Dictionary) -> void:
		reference_points = points.duplicate()
		queue_redraw()

	func set_flag_texture(texture: Texture2D) -> void:
		flag_texture = texture
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			_refresh_screen_track_points()

	func _refresh_screen_track_points() -> void:
		screen_track_points = PackedVector2Array()
		cached_control_size = size
		if track_points.size() < 2 or size.x <= 0.0 or size.y <= 0.0:
			return
		var drawing_size := Vector2(size.x - 16.0, size.y - 16.0)
		var scale_factor := minf(drawing_size.x, drawing_size.y) / 500.0
		if scale_factor <= 0.0:
			return
		var offset := (size - Vector2(500.0, 500.0) * scale_factor) * 0.5
		for point in track_points:
			screen_track_points.append(offset + point * scale_factor)

	func _get_track_point(progress: float) -> Vector2:
		if track_points.is_empty() or total_track_length <= 0.0:
			return Vector2.ZERO
		var target_distance := fposmod(progress, 1.0) * total_track_length
		var lower := 1
		var upper := cumulative_distances.size() - 1
		while lower < upper:
			var middle := floori(float(lower + upper) * 0.5)
			if target_distance <= cumulative_distances[middle]:
				upper = middle
			else:
				lower = middle + 1
		var segment_length := cumulative_distances[lower] - cumulative_distances[lower - 1]
		var segment_progress := 0.0
		if segment_length > 0.0:
			segment_progress = (target_distance - cumulative_distances[lower - 1]) / segment_length
		return track_points[lower - 1].lerp(track_points[lower], segment_progress)

	func _draw() -> void:
		if track_points.size() < 2 or size.x <= 0.0 or size.y <= 0.0:
			return
		if cached_control_size != size or screen_track_points.size() != track_points.size():
			_refresh_screen_track_points()
		if screen_track_points.size() < 2:
			return
		var drawing_size := Vector2(size.x - 16.0, size.y - 16.0)
		var scale_factor := minf(drawing_size.x, drawing_size.y) / 500.0
		var offset := (size - Vector2(500.0, 500.0) * scale_factor) * 0.5
		draw_polyline(screen_track_points, Color.WHITE, 4.0, true)

		_draw_reference_point("start_finish", "S/F", Color("#facc15"), offset, scale_factor, true)
		if Database.developer_debug_mode:
			_draw_reference_point("pit_entry", "PIT IN", Color("#38bdf8"), offset, scale_factor)
			_draw_reference_point("pit_exit", "PIT OUT", Color("#34d399"), offset, scale_factor)

		for marker in car_markers:
			if marker.get("is_in_pit", false) == true and not pit_markers_visible:
				continue
			var progress := float(marker.get("progress", 0.0))
			var marker_position := offset + _get_track_point(progress) * scale_factor
			var marker_color_value: Variant = marker.get("color", Color("#94a3b8"))
			var marker_color: Color = Color("#94a3b8")
			if typeof(marker_color_value) == TYPE_COLOR:
				marker_color = marker_color_value
			var is_player_team: bool = marker.get("is_player_team", false) == true
			if marker.get("is_safety_car", false) == true:
				var standard_marker_radius := 6.8
				var safety_car_radius := standard_marker_radius * 1.3
				draw_circle(marker_position, safety_car_radius + 1.0, Color("#f8fafc"))
				draw_circle(marker_position, safety_car_radius, Color("#facc15"))
				continue
			var marker_scale: float = 0.5 if marker.get("is_dnf", false) == true else 1.0
			var marker_radius := (6.8 if is_player_team else 6.0) * marker_scale
			if marker.get("is_dnf", false) == true:
				draw_circle(marker_position, marker_radius, Color("#475569"))
			elif marker.get("is_in_pit", false) == true:
				draw_circle(marker_position, marker_radius, marker_color)
			else:
				draw_circle(marker_position, marker_radius + marker_scale, Color("#f8fafc"))
				draw_circle(marker_position, marker_radius, marker_color)
				draw_arc(marker_position, marker_radius, 0.0, TAU, 20, Color("#0f172a"), marker_scale, true)
		if flag_texture != null:
			var icon_max_size := Vector2(36.0, 36.0)
			var icon_scale := minf(
				icon_max_size.x / float(flag_texture.get_width()),
				icon_max_size.y / float(flag_texture.get_height())
			)
			var icon_size := Vector2(
				float(flag_texture.get_width()),
				float(flag_texture.get_height())
			) * icon_scale
			draw_texture_rect(
				flag_texture,
				Rect2(Vector2(8.0, 8.0), icon_size),
				false
			)

	func _draw_reference_point(key: String, label: String, color: Color, offset: Vector2, scale_factor: float, is_line: bool = false) -> void:
		if not reference_points.has(key):
			return
		var configured_progress := float(reference_points[key])
		if configured_progress < 0.0:
			return
		var progress := fposmod(configured_progress, 1.0)
		var point := offset + _get_track_point(progress) * scale_factor
		if is_line:
			var tangent := (_get_track_point(progress + 0.002) - _get_track_point(progress - 0.002)).normalized()
			var normal := Vector2(-tangent.y, tangent.x)
			draw_line(point - normal * 12.0 * scale_factor, point + normal * 12.0 * scale_factor, color, 3.0, true)
		else:
			draw_circle(point, 5.0, color)
		if ThemeDB.fallback_font != null:
			draw_string(ThemeDB.fallback_font, point + Vector2(7.0, -7.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, color)

var engine: RaceEngine
var player_race_strategies: Dictionary = {}
var manager_panel_container: VBoxContainer
var track_map_panel: PanelContainer
var track_map_renderer: TrackMapRenderer
var track_map_team_colors: Dictionary = {}
var retired_track_positions: Dictionary = {}
var last_track_map_positions: Dictionary = {}
var race_driver_map_pit_routes: Dictionary = {}

@onready var top_title: Label
@onready var weather_lbl: Label
@onready var water_bar: ProgressBar
@onready var grip_bar: ProgressBar
var water_value_label: Label
var grip_value_label: Label
@onready var btn_start: Button
@onready var btn_speed_1x: Button
@onready var btn_speed_2x: Button
@onready var btn_speed_5x: Button
@onready var btn_speed_10x: Button
@onready var btn_speed_30x: Button
@onready var btn_speed_skip: Button
@onready var race_grid_node: GridContainer
@onready var log_text_node: RichTextLabel
@onready var pit_log_text_node: RichTextLabel
@onready var penalty_log_text_node: RichTextLabel

var is_hovering_penalty_marker: bool = false
var left_vbox: VBoxContainer
var banner_container: PanelContainer
var banner_label: Label
var tutorial_speed_controls: Control
var tutorial_track_conditions: Control
var tutorial_incident_feed: Control

func _translate_race_status(status: String) -> String:
	match status:
		"Na Pista": return Database.tr_text("RACE_STATUS_ON_TRACK")
		"Finalizou": return Database.tr_text("RACE_STATUS_FINISHED")
		"Nos Boxes": return Database.tr_text("RACE_STATUS_IN_PITS")
		"Nos boxes": return Database.tr_text("RACE_STATUS_IN_PITS")
		"Volta de Entrada": return Database.tr_text("RACE_STATUS_ENTRY_LAP")
		"Volta de Saída": return Database.tr_text("RACE_STATUS_EXIT_LAP")
		"Abandonou (Acidente)": return Database.tr_text("RACE_STATUS_RETIRED_ACCIDENT")
		"Abandonou (Quebra)": return Database.tr_text("RACE_STATUS_RETIRED_MECHANICAL")
		"Desclassificado": return Database.tr_text("RACE_STATUS_DISQUALIFIED")
	return status

func _translate_quali_status(status: String) -> String:
	match status:
		"Box": return Database.tr_text("RACE_STATUS_IN_PITS")
		"Em pista": return Database.tr_text("RACE_STATUS_ON_TRACK")
		"Hot Lap": return Database.tr_text("RACE_HOT_LAP")
		"Em Entrada": return Database.tr_text("RACE_STATUS_ENTRY_LAP")
		"Box (sessão encerrada)": return Database.tr_text("RACE_QUALI_SESSION_ENDED")
		"Box (sem tempo para nova volta)": return Database.tr_text("RACE_QUALI_NO_RETRY")
	if status.begins_with("Box (aguardando "):
		var wait_seconds := status.trim_prefix("Box (aguardando ").trim_suffix(" s)")
		return Database.tr_text("RACE_QUALI_WAITING") % wait_seconds
	if status.begins_with("ELIMINADO"):
		return Database.tr_text("RACE_ELIMINATED") + status.trim_prefix("ELIMINADO")
	return status

func _translate_tire_compound(compound: String) -> String:
	match compound:
		"Soft", "Macio": return Database.tr_text("TIRE_SOFT")
		"Medium", "Médio": return Database.tr_text("TIRE_MEDIUM")
		"Hard", "Duro": return Database.tr_text("TIRE_HARD")
		"Inter", "Intermediário": return Database.tr_text("RACE_TIRE_INTER")
		"Wet", "Chuva Extrema": return Database.tr_text("TIRE_WET")
	return compound

var simulation_speed: float = 1.0
var simulation_running: bool = false
var simulation_tick_accumulator: float = 0.0
var race_lap_elapsed: float = 0.0
var race_lap_duration: float = 0.0
var race_grid_refresh_pending: bool = true
var race_grid_driver_snapshots: Dictionary = {}
var safety_car_marker_progress: float = -1.0
var race_driver_next_crossing_times: Dictionary = {}
var race_driver_snapshot_laps: Dictionary = {}
var ui_refresh_elapsed: float = 0.0
var race_finish_handled: bool = false
var red_flag_window: Window
var displayed_race_log_count: int = 0
var displayed_pit_log_count: int = 0
var displayed_penalty_log_count: int = 0
var track_map_path_data: Dictionary = {}

func _ready() -> void:
	Database.process_due_user_team_upgrades()
	if Database.active_engine == null:
		var engine_path := "res://race_engine.gd"
		if not ResourceLoader.exists(engine_path):
			engine_path = "res://views/race_engine.gd"
		var race_engine_script = load(engine_path)
		if race_engine_script != null:
			engine = race_engine_script.new()
			Database.active_engine = engine
	else:
		engine = Database.active_engine
	var current_gp_idx = clamp(Database.current_gp - 1, 0, Database.tracks.size() - 1)
	var track_info = Database.tracks[current_gp_idx]
	var restored_engine_state := false
	if Database.active_engine_state is Dictionary and not Database.active_engine_state.is_empty():
		var saved_engine_track: Variant = Database.active_engine_state.get("track", {})
		if _tracks_match(saved_engine_track, track_info):
			engine.restore_state(Database.active_engine_state)
			restored_engine_state = true
		else:
			Database.active_engine_state.clear()

	if engine != null and not restored_engine_state \
	and (not _tracks_match(engine.track, track_info) or engine.active_quali_drivers.is_empty()):
		engine.setup_race(track_info)
	Database.active_engine_state.clear()

	if engine != null and engine.is_quali_done() and race_lap_duration <= 0.0:
		race_lap_duration = engine._get_base_track_lap_time()

	_build_track_map_team_colors()
	track_map_path_data = _load_track_map_path_data()
	build_ui()

	_update_ui()
	_update_track_map_positions()

func _tracks_match(candidate: Variant, current_track: Dictionary) -> bool:
	if not candidate is Dictionary or candidate.is_empty() or current_track.is_empty():
		return false
	var candidate_name := str(candidate.get("Nome", candidate.get("name", ""))).strip_edges()
	var current_name := str(current_track.get("Nome", current_track.get("name", ""))).strip_edges()
	if not candidate_name.is_empty() and not current_name.is_empty():
		return candidate_name.to_lower() == current_name.to_lower()
	return candidate == current_track

func build_ui() -> void:
	for c in get_children():
		c.queue_free()
		
	var main_vbox = VBoxContainer.new()
	main_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_vbox.add_theme_constant_override("separation", 8)
	add_child(main_vbox)

	var current_gp_idx = clamp(Database.current_gp - 1, 0, Database.tracks.size() - 1)
	var track_info = Database.tracks[current_gp_idx]

	top_title = Label.new()
	top_title.text = Database.tr_text("RACE_TITLE_QUALI") % [Database.current_gp, str(track_info.get("Nome", ""))]
	top_title.add_theme_font_size_override("font_size", 18)
	top_title.add_theme_color_override("font_color", Color("#ef4444"))
	main_vbox.add_child(top_title)

	weather_lbl = Label.new()
	weather_lbl.add_theme_font_size_override("font_size", 13)
	weather_lbl.add_theme_color_override("font_color", Color("#22c55e"))
	main_vbox.add_child(weather_lbl)

	var track_conditions := HBoxContainer.new()
	tutorial_track_conditions = track_conditions
	track_conditions.add_theme_constant_override("separation", 14)
	var water_row := _create_track_condition_bar(Database.tr_text("TRACK_WATER"), Color("#38bdf8"))
	water_bar = water_row.get("bar")
	water_value_label = water_row.get("value")
	track_conditions.add_child(water_row.get("container"))
	var grip_row := _create_track_condition_bar(Database.tr_text("TRACK_GRIP"), Color("#f97316"))
	grip_bar = grip_row.get("bar")
	grip_value_label = grip_row.get("value")
	track_conditions.add_child(grip_row.get("container"))
	main_vbox.add_child(track_conditions)

	var ctrl_hbox = HBoxContainer.new()
	tutorial_speed_controls = ctrl_hbox
	ctrl_hbox.add_theme_constant_override("separation", 8)

	btn_start = Button.new()
	btn_start.text = Database.tr_text("RACE_CONTINUE")
	btn_start.custom_minimum_size = Vector2(130, 32)
	btn_start.pressed.connect(_on_btn_start_pressed)
	ctrl_hbox.add_child(btn_start)

	btn_speed_1x = Button.new()
	btn_speed_1x.text = Database.tr_text("RACE_REAL_TIME")
	btn_speed_1x.pressed.connect(func(): _set_speed_mode(1.0))
	ctrl_hbox.add_child(btn_speed_1x)

	btn_speed_2x = Button.new()
	btn_speed_2x.text = "2x"
	btn_speed_2x.pressed.connect(func(): _set_speed_mode(2.0))
	ctrl_hbox.add_child(btn_speed_2x)

	btn_speed_5x = Button.new()
	btn_speed_5x.text = "5x"
	btn_speed_5x.pressed.connect(func(): _set_speed_mode(5.0))
	ctrl_hbox.add_child(btn_speed_5x)

	btn_speed_10x = Button.new()
	btn_speed_10x.text = "10x"
	btn_speed_10x.pressed.connect(func(): _set_speed_mode(10.0))
	ctrl_hbox.add_child(btn_speed_10x)

	btn_speed_30x = Button.new()
	btn_speed_30x.text = "30x"
	btn_speed_30x.pressed.connect(func(): _set_speed_mode(30.0))
	ctrl_hbox.add_child(btn_speed_30x)

	btn_speed_skip = Button.new()
	btn_speed_skip.text = Database.tr_text("RACE_SKIP_SESSION")
	btn_speed_skip.pressed.connect(_skip_to_end_of_session)
	ctrl_hbox.add_child(btn_speed_skip)

	main_vbox.add_child(ctrl_hbox)
	
	var game_mode = "manager"
	if "game_mode" in Database:
		game_mode = str(Database.game_mode)

	var is_manager_mode = (game_mode == "manager")
	if "is_manager_mode" in Database:
		is_manager_mode = is_manager_mode or (Database.is_manager_mode == true)

	var main_hbox = HBoxContainer.new()
	main_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_hbox.add_theme_constant_override("separation", 12)
	
	var left_panel = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 2.0
	
	left_vbox = VBoxContainer.new()
	left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	race_grid_node = GridContainer.new()
	race_grid_node.columns = 9
	race_grid_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	race_grid_node.add_theme_constant_override("h_separation", 10)
	race_grid_node.add_theme_constant_override("v_separation", 6)
	scroll.add_child(race_grid_node)
	left_vbox.add_child(scroll)

	banner_container = PanelContainer.new()
	banner_container.visible = false
	banner_container.custom_minimum_size.y = 48

	var margin_b = MarginContainer.new()
	margin_b.add_theme_constant_override("margin_left", 12)
	margin_b.add_theme_constant_override("margin_right", 12)
	margin_b.add_theme_constant_override("margin_top", 10)
	margin_b.add_theme_constant_override("margin_bottom", 10)

	banner_label = Label.new()
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 16)
	margin_b.add_child(banner_label)
	banner_container.add_child(margin_b)

	left_vbox.add_child(banner_container)

	track_map_panel = PanelContainer.new()
	track_map_panel.custom_minimum_size.y = 235
	track_map_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	track_map_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	var map_panel_style := StyleBoxFlat.new()
	map_panel_style.bg_color = Color("#101317")
	map_panel_style.set_border_width_all(1)
	map_panel_style.border_color = Color("#334155")
	map_panel_style.set_corner_radius_all(4)
	map_panel_style.content_margin_left = 8
	map_panel_style.content_margin_right = 8
	map_panel_style.content_margin_top = 6
	map_panel_style.content_margin_bottom = 6
	track_map_panel.add_theme_stylebox_override("panel", map_panel_style)

	var map_vbox := VBoxContainer.new()
	map_vbox.add_theme_constant_override("separation", 4)
	var map_title := Label.new()
	map_title.text = Database.tr_text("RACE_TRACK_MAP")
	map_title.add_theme_font_size_override("font_size", 13)
	map_title.add_theme_color_override("font_color", Color("#ef4444"))
	map_vbox.add_child(map_title)

	track_map_renderer = TrackMapRenderer.new()
	track_map_renderer.custom_minimum_size = Vector2(235, 200)
	track_map_renderer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	track_map_renderer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var track_image_path := str(track_info.get("imagem", track_info.get("image", "")))
	track_map_renderer.set_track_points(_load_track_points(track_image_path))
	var map_points: Dictionary = {
		"start_finish": track_info.get("PontoLargada", 0.0),
		"pit_entry": track_info.get("EntradaBox", -1.0),
		"pit_exit": track_info.get("SaidaBox", -1.0)
	}
	track_map_renderer.set_reference_points(map_points)
	map_vbox.add_child(track_map_renderer)
	track_map_panel.add_child(map_vbox)
	left_vbox.add_child(track_map_panel)

	left_panel.add_child(left_vbox)
	main_hbox.add_child(left_panel)
	
	var right_panel = PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	var right_vbox = VBoxContainer.new()
	right_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 8)
	
	var tab_container = TabContainer.new()
	tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.add_theme_font_size_override("font_size", 12)
	
	var tab_events = VBoxContainer.new()
	tutorial_incident_feed = tab_events
	tab_events.name = Database.tr_text("RACE_EVENTS_TAB")
	log_text_node = RichTextLabel.new()
	log_text_node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_text_node.scroll_following = true
	tab_events.add_child(log_text_node)
	tab_container.add_child(tab_events)
	
	var tab_pits = VBoxContainer.new()
	tab_pits.name = Database.tr_text("RACE_PIT_STOPS_TAB")
	pit_log_text_node = RichTextLabel.new()
	pit_log_text_node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pit_log_text_node.scroll_following = true
	tab_pits.add_child(pit_log_text_node)
	tab_container.add_child(tab_pits)

	var tab_penalties = VBoxContainer.new()
	tab_penalties.name = Database.tr_text("RACE_PENALTIES_TAB")
	penalty_log_text_node = RichTextLabel.new()
	penalty_log_text_node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	penalty_log_text_node.scroll_following = true
	tab_penalties.add_child(penalty_log_text_node)
	tab_container.add_child(tab_penalties)
	
	right_vbox.add_child(tab_container)

	if is_manager_mode:
		manager_panel_container = VBoxContainer.new()
		manager_panel_container.name = "ManagerPanelContainer"
		manager_panel_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		manager_panel_container.size_flags_vertical = Control.SIZE_SHRINK_END
		manager_panel_container.add_theme_constant_override("separation", 6)
		right_vbox.add_child(manager_panel_container)
		_build_manager_qualifying_controls(manager_panel_container)

	right_panel.add_child(right_vbox)
	main_hbox.add_child(right_panel)
	main_vbox.add_child(main_hbox)

	
	_update_ui()

func _load_track_map_path_data() -> Dictionary:
	const TRACK_MAP_PATH_DATA_FILE := "res://data/track_map_paths.json"
	if not FileAccess.file_exists(TRACK_MAP_PATH_DATA_FILE):
		push_error("Arquivo com os traçados das pistas não encontrado: %s" % TRACK_MAP_PATH_DATA_FILE)
		return {}
	var path_file := FileAccess.open(TRACK_MAP_PATH_DATA_FILE, FileAccess.READ)
	if path_file == null:
		push_error("Não foi possível ler os traçados das pistas: %s" % TRACK_MAP_PATH_DATA_FILE)
		return {}
	var parsed_json := JSON.new()
	var parse_error := parsed_json.parse(path_file.get_as_text())
	if parse_error != OK or not parsed_json.data is Dictionary:
		push_error("Arquivo de traçados das pistas inválido: %s" % parsed_json.get_error_message())
		return {}
	return parsed_json.data

func _load_track_points(track_image_path: String) -> PackedVector2Array:
	if track_image_path.is_empty():
		push_error("Imagem da pista não configurada.")
		return PackedVector2Array()
	var track_key := track_image_path.get_file().get_basename()
	var path_data := str(track_map_path_data.get(track_key, ""))
	if path_data.is_empty() and FileAccess.file_exists(track_image_path):
		var svg_file := FileAccess.open(track_image_path, FileAccess.READ)
		if svg_file != null:
			var path_regex := RegEx.new()
			path_regex.compile("<path[^>]*\\bd=\"([^\"]+)\"")
			var path_match := path_regex.search(svg_file.get_as_text())
			if path_match != null:
				path_data = path_match.get_string(1)
	if path_data.is_empty():
		push_error("Traçado vetorial não encontrado para a pista: %s" % track_key)
		return PackedVector2Array()
	return _parse_svg_track_path(path_data)

func _parse_svg_track_path(path_data: String) -> PackedVector2Array:
	var token_regex := RegEx.new()
	token_regex.compile("[A-Za-z]|[-+]?(?:\\d*\\.\\d+|\\d+\\.?\\d*)(?:[eE][-+]?\\d+)?")
	var tokens: Array[String] = []
	for token_match in token_regex.search_all(path_data):
		tokens.append(token_match.get_string())

	var points: Array[Vector2] = []
	var command := ""
	var previous_command := ""
	var current_point := Vector2.ZERO
	var subpath_start := Vector2.ZERO
	var previous_control := Vector2.ZERO
	var token_index := 0

	while token_index < tokens.size():
		if _is_svg_path_command(tokens[token_index]):
			command = tokens[token_index]
			token_index += 1
			if command.to_upper() == "Z":
				_append_track_point(points, subpath_start)
				current_point = subpath_start
				previous_command = "Z"
				command = ""
				continue
		elif command.is_empty():
			push_error("Comando inesperado no traçado SVG da pista.")
			return PackedVector2Array()

		var command_type := command.to_upper()
		var is_relative := command != command_type
		match command_type:
			"M":
				if token_index + 1 >= tokens.size():
					break
				var move_point := Vector2(float(tokens[token_index]), float(tokens[token_index + 1]))
				token_index += 2
				current_point = current_point + move_point if is_relative else move_point
				subpath_start = current_point
				_append_track_point(points, current_point)
				previous_command = "M"
				command = "l" if is_relative else "L"
			"L":
				if token_index + 1 >= tokens.size():
					break
				var line_point := Vector2(float(tokens[token_index]), float(tokens[token_index + 1]))
				token_index += 2
				current_point = current_point + line_point if is_relative else line_point
				_append_track_point(points, current_point)
				previous_command = "L"
			"H":
				var horizontal_value := float(tokens[token_index])
				token_index += 1
				if is_relative:
					current_point.x += horizontal_value
				else:
					current_point.x = horizontal_value
				_append_track_point(points, current_point)
				previous_command = "H"
			"V":
				var vertical_value := float(tokens[token_index])
				token_index += 1
				if is_relative:
					current_point.y += vertical_value
				else:
					current_point.y = vertical_value
				_append_track_point(points, current_point)
				previous_command = "V"
			"C":
				if token_index + 5 >= tokens.size():
					break
				var control_one := Vector2(float(tokens[token_index]), float(tokens[token_index + 1]))
				var control_two := Vector2(float(tokens[token_index + 2]), float(tokens[token_index + 3]))
				var curve_end := Vector2(float(tokens[token_index + 4]), float(tokens[token_index + 5]))
				token_index += 6
				if is_relative:
					control_one += current_point
					control_two += current_point
					curve_end += current_point
				_append_cubic_track_points(points, current_point, control_one, control_two, curve_end)
				current_point = curve_end
				previous_control = control_two
				previous_command = "C"
			"S":
				if token_index + 3 >= tokens.size():
					break
				var smooth_control_one := current_point
				if previous_command in ["C", "S"]:
					smooth_control_one = current_point * 2.0 - previous_control
				var smooth_control_two := Vector2(float(tokens[token_index]), float(tokens[token_index + 1]))
				var smooth_end := Vector2(float(tokens[token_index + 2]), float(tokens[token_index + 3]))
				token_index += 4
				if is_relative:
					smooth_control_two += current_point
					smooth_end += current_point
				_append_cubic_track_points(points, current_point, smooth_control_one, smooth_control_two, smooth_end)
				current_point = smooth_end
				previous_control = smooth_control_two
				previous_command = "S"
			"A":
				if token_index + 6 >= tokens.size():
					break
				var radius_x := absf(float(tokens[token_index]))
				var radius_y := absf(float(tokens[token_index + 1]))
				var axis_rotation := float(tokens[token_index + 2])
				var large_arc := not is_zero_approx(float(tokens[token_index + 3]))
				var sweep := not is_zero_approx(float(tokens[token_index + 4]))
				var arc_end := Vector2(float(tokens[token_index + 5]), float(tokens[token_index + 6]))
				token_index += 7
				if is_relative:
					arc_end += current_point
				for arc_point in _sample_svg_arc(current_point, arc_end, radius_x, radius_y, axis_rotation, large_arc, sweep):
					_append_track_point(points, arc_point)
				current_point = arc_end
				previous_command = "A"
			_:
				push_error("Comando SVG não suportado no traçado da pista: %s" % command)
				return PackedVector2Array()

	if points.size() < 2:
		push_error("Não foi possível interpretar o traçado SVG da pista.")
		return PackedVector2Array()
	var packed_points := PackedVector2Array()
	for point in points:
		packed_points.append(point)
	return packed_points

func _is_svg_path_command(token: String) -> bool:
	return token.length() == 1 and token.to_upper() in ["M", "L", "H", "V", "C", "S", "A", "Z"]

func _append_track_point(points: Array[Vector2], point: Vector2) -> void:
	if points.is_empty() or points[points.size() - 1].distance_to(point) > 0.01:
		points.append(point)

func _append_cubic_track_points(points: Array[Vector2], start: Vector2, control_one: Vector2, control_two: Vector2, finish: Vector2) -> void:
	for step in range(1, 13):
		var t := float(step) / 12.0
		var inverse_t := 1.0 - t
		var point := start * pow(inverse_t, 3.0) \
			+ control_one * (3.0 * pow(inverse_t, 2.0) * t) \
			+ control_two * (3.0 * inverse_t * pow(t, 2.0)) \
			+ finish * pow(t, 3.0)
		_append_track_point(points, point)

func _sample_svg_arc(start: Vector2, finish: Vector2, radius_x: float, radius_y: float, rotation_degrees: float, large_arc: bool, sweep: bool) -> Array[Vector2]:
	var sampled_points: Array[Vector2] = []
	if is_zero_approx(radius_x) or is_zero_approx(radius_y) or start.is_equal_approx(finish):
		sampled_points.append(finish)
		return sampled_points

	var phi := deg_to_rad(rotation_degrees)
	var cosine_phi := cos(phi)
	var sine_phi := sin(phi)
	var half_delta := (start - finish) * 0.5
	var start_x_prime := cosine_phi * half_delta.x + sine_phi * half_delta.y
	var start_y_prime := -sine_phi * half_delta.x + cosine_phi * half_delta.y
	var radius_x_squared := radius_x * radius_x
	var radius_y_squared := radius_y * radius_y
	var scale_ratio := (start_x_prime * start_x_prime / radius_x_squared) + (start_y_prime * start_y_prime / radius_y_squared)
	if scale_ratio > 1.0:
		var radius_scale := sqrt(scale_ratio)
		radius_x *= radius_scale
		radius_y *= radius_scale
		radius_x_squared = radius_x * radius_x
		radius_y_squared = radius_y * radius_y

	var numerator := maxf(0.0, radius_x_squared * radius_y_squared - radius_x_squared * start_y_prime * start_y_prime - radius_y_squared * start_x_prime * start_x_prime)
	var denominator := radius_x_squared * start_y_prime * start_y_prime + radius_y_squared * start_x_prime * start_x_prime
	if denominator <= 0.0:
		sampled_points.append(finish)
		return sampled_points
	var center_scale := sqrt(numerator / denominator)
	if large_arc == sweep:
		center_scale = -center_scale
	var center_x_prime := center_scale * radius_x * start_y_prime / radius_y
	var center_y_prime := center_scale * -radius_y * start_x_prime / radius_x
	var center := Vector2(
		cosine_phi * center_x_prime - sine_phi * center_y_prime + (start.x + finish.x) * 0.5,
		sine_phi * center_x_prime + cosine_phi * center_y_prime + (start.y + finish.y) * 0.5
	)
	var start_vector := Vector2((start_x_prime - center_x_prime) / radius_x, (start_y_prime - center_y_prime) / radius_y)
	var finish_vector := Vector2((-start_x_prime - center_x_prime) / radius_x, (-start_y_prime - center_y_prime) / radius_y)
	var start_angle := atan2(start_vector.y, start_vector.x)
	var angle_delta := atan2(start_vector.cross(finish_vector), start_vector.dot(finish_vector))
	if not sweep and angle_delta > 0.0:
		angle_delta -= TAU
	elif sweep and angle_delta < 0.0:
		angle_delta += TAU

	var segment_count := maxi(4, ceili(absf(angle_delta) / (PI / 12.0)))
	for step in range(1, segment_count + 1):
		var angle := start_angle + angle_delta * float(step) / float(segment_count)
		var rotated_point := Vector2(
			radius_x * cos(angle),
			radius_y * sin(angle)
		)
		sampled_points.append(Vector2(
			cosine_phi * rotated_point.x - sine_phi * rotated_point.y + center.x,
			sine_phi * rotated_point.x + cosine_phi * rotated_point.y + center.y
		))
	return sampled_points

func _update_track_map_positions() -> void:
	if not is_instance_valid(track_map_renderer) or engine == null:
		return
	if engine.is_practice_session():
		_update_practice_track_map_positions()
		return
	if not engine.is_quali_done():
		_update_qualifying_track_map_positions()
		return

	var marker_data: Array[Dictionary] = []
	for index in range(engine.race_drivers.size()):
		var driver: Dictionary = engine.race_drivers[index]
		var driver_name := str(driver.get("Nome", "Piloto"))
		if driver.get("race_finished", false) == true:
			continue
		var is_dnf := str(driver.get("Status", "")).begins_with("Abandonou")
		var is_disqualified := str(driver.get("Status", "")) == "Desclassificado"
		var progress := _get_driver_map_position(driver, index)
		if is_dnf or is_disqualified:
			if not retired_track_positions.has(driver_name):
				retired_track_positions[driver_name] = progress
			progress = float(retired_track_positions[driver_name])
		else:
			last_track_map_positions[driver_name] = progress

		var retired_lap := int(driver.get("retired_lap", engine.current_lap))
		var show_retired_marker := is_dnf or is_disqualified
		if show_retired_marker and engine.current_lap - retired_lap > 3:
			continue
		marker_data.append({
			"progress": progress,
			"color": Color("#475569") if show_retired_marker else _get_driver_team_color(driver),
			"is_player_team": _is_manager_team_driver(driver),
			"is_dnf": show_retired_marker,
			"is_in_pit": not show_retired_marker and _is_driver_in_active_pit_stop(driver)
		})
	if engine.safety_car_status == "SC" \
	and engine.safety_car_phase in ["REGROUPING", "BOXING"] \
	and engine.safety_car_progress_total >= 0.0:
		var target_safety_progress := fposmod(
			_get_start_finish_progress()
			+ _get_track_direction_sign()
			* fposmod(engine.safety_car_progress_total, 1.0),
			1.0
		)
		if safety_car_marker_progress < 0.0:
			safety_car_marker_progress = target_safety_progress
		else:
			var direction_sign := _get_track_direction_sign()
			var difference := fposmod(
				(target_safety_progress - safety_car_marker_progress)
				* direction_sign,
				1.0
			)
			var step := minf(difference, 0.02)
			safety_car_marker_progress = fposmod(
				safety_car_marker_progress + direction_sign * step,
				1.0
			)
		marker_data.append({
			"progress": safety_car_marker_progress,
			"is_safety_car": true
		})
	track_map_renderer.set_car_markers(marker_data)

func _update_practice_track_map_positions() -> void:
	var marker_data: Array[Dictionary] = []
	for driver in engine.active_quali_drivers:
		var is_retired: bool = driver.get("practice_retired", false) == true
		var practice_state := str(driver.get("practice_state", "Box"))
		if practice_state not in ["Em pista", "Volta de Saída", "Volta de Entrada"] and not is_retired:
			continue
		var lap_duration := maxf(
			1.0,
			float(driver.get("practice_live_lap_duration", driver.get("practice_lap_duration", 1.0)))
		)
		var progress := float(driver.get("practice_progress", 0.0))
		if simulation_running and not is_retired:
			progress += simulation_tick_accumulator \
				* engine.get_practice_speed_multiplier() / lap_duration
		var start_finish := _get_start_finish_progress()
		var direction_sign := _get_track_direction_sign()
		var map_progress := progress
		if practice_state == "Volta de Saída":
			var exit_progress := fposmod(
				engine._get_practice_pit_exit_progress(),
				1.0
			)
			map_progress = exit_progress + minf(
				progress,
				engine._get_practice_outlap_distance()
			)
		else:
			if practice_state == "Volta de Entrada":
				map_progress = minf(progress, engine._get_practice_inlap_distance())
		marker_data.append({
			"progress": fposmod(start_finish + direction_sign * map_progress, 1.0),
			"color": Color("#475569") if is_retired else _get_driver_team_color(driver),
			"is_player_team": _is_manager_team_driver(driver),
			"is_in_pit": false,
			"is_dnf": is_retired
		})
	track_map_renderer.set_car_markers(marker_data)

func _get_driver_map_position(driver: Dictionary, _grid_index: int = 0) -> float:
	var current_progress := _get_driver_live_progress(driver)
	var race_position := fposmod(
		_get_start_finish_progress() + _get_track_direction_sign() * fposmod(current_progress, 1.0),
		1.0
	)
	if driver.has("red_flag_restart_progress_origin"):
		var restart_progress := maxf(
			0.0,
			current_progress - float(driver["red_flag_restart_progress_origin"])
		)
		race_position = fposmod(
			_get_start_finish_progress() + _get_track_direction_sign() * (
				restart_progress + float(driver.get("red_flag_restart_grid_offset", 0.0))
			),
			1.0
		)
	return race_position

func _has_driver_map_pit_route(driver: Dictionary) -> bool:
	var pit_lap := int(driver.get("map_pit_lap", -1))
	if pit_lap < 0 or engine.current_lap < pit_lap:
		return false
	return float(driver.get("map_pit_started_at", -1.0)) >= 0.0 \
		and float(driver.get("map_pit_lap_duration", 0.0)) > 0.0

func _get_driver_map_pit_route(driver: Dictionary, driver_name: String, start_progress: float) -> Dictionary:
	var pit_lap := int(driver.get("map_pit_lap", -1))
	var route_id := int(driver.get("map_pit_route_id", pit_lap))
	var existing_route: Dictionary = race_driver_map_pit_routes.get(driver_name, {})
	if int(existing_route.get("route_id", existing_route.get("lap", -1))) == route_id:
		var previous_entry_duration := float(existing_route.get("entry_duration", 0.0))
		var previous_stop_duration := float(existing_route.get("stop_duration", 0.0))
		var previous_route_duration := float(existing_route.get("route_duration", 0.0))
		var existing_entry_duration := float(existing_route.get("entry_fraction", 0.0)) \
			* float(existing_route.get("normal_lap_duration", 1.0)) \
			* _get_neutralization_lap_time_multiplier()
		var existing_lane_duration := maxf(
			float(driver.get("map_pit_stop_duration", 0.0)),
			float(existing_route.get("pit_lane_fraction", 0.0))
				* float(existing_route.get("normal_lap_duration", 1.0))
				* _get_neutralization_lap_time_multiplier()
		)
		var existing_route_duration := existing_entry_duration + existing_lane_duration
		if not is_equal_approx(previous_entry_duration, existing_entry_duration) \
		or not is_equal_approx(previous_stop_duration, existing_lane_duration):
			var route_elapsed := engine.race_elapsed_time + simulation_tick_accumulator \
				- float(driver.get("map_pit_started_at", engine.race_elapsed_time))
			var adjusted_elapsed := route_elapsed
			if route_elapsed <= previous_entry_duration:
				if previous_entry_duration > 0.0:
					adjusted_elapsed = route_elapsed / previous_entry_duration \
						* existing_entry_duration
			elif route_elapsed < previous_route_duration and previous_stop_duration > 0.0:
				adjusted_elapsed = existing_entry_duration \
					+ (route_elapsed - previous_entry_duration) \
					/ previous_stop_duration * existing_lane_duration
			else:
				adjusted_elapsed = existing_route_duration \
					+ route_elapsed - previous_route_duration
			driver["map_pit_started_at"] = engine.race_elapsed_time \
				+ simulation_tick_accumulator - adjusted_elapsed
		existing_route["entry_duration"] = existing_entry_duration
		existing_route["stop_duration"] = existing_lane_duration
		existing_route["route_duration"] = existing_route_duration
		race_driver_map_pit_routes[driver_name] = existing_route
		return existing_route

	var direction_sign := _get_track_direction_sign()
	var entry_progress := _get_track_anchor("EntradaBox", _get_start_finish_progress())
	var exit_progress := _get_track_anchor("SaidaBox", _get_start_finish_progress())
	var recorded_entry_progress := float(driver.get("map_pit_entry_progress", -1.0))
	var start_to_entry := fposmod((entry_progress - start_progress) * direction_sign, 1.0)
	if recorded_entry_progress >= 0.0:
		entry_progress = fposmod(recorded_entry_progress, 1.0)
		start_progress = entry_progress
		start_to_entry = 0.0
	var track_lap_duration := engine._get_base_track_lap_time()
	var normal_lap_duration := float(driver.get("map_pit_normal_lap_duration", track_lap_duration))
	if normal_lap_duration <= 0.0 or normal_lap_duration >= 900.0:
		normal_lap_duration = track_lap_duration
	var neutralization_multiplier := _get_neutralization_lap_time_multiplier()
	var entry_duration := start_to_entry * normal_lap_duration \
		* neutralization_multiplier
	var stop_duration := float(driver.get("map_pit_stop_duration", 0.0))
	var pit_lane_fraction := fposmod(
		(exit_progress - entry_progress) * direction_sign,
		1.0
	)
	stop_duration = maxf(
		stop_duration,
		pit_lane_fraction * normal_lap_duration \
			* _get_neutralization_lap_time_multiplier()
	)
	var route := {
		"lap": pit_lap,
		"route_id": route_id,
		"start_progress": fposmod(start_progress, 1.0),
		"entry_progress": entry_progress,
		"exit_progress": exit_progress,
		"entry_fraction": start_to_entry,
		"pit_lane_fraction": pit_lane_fraction,
		"entry_duration": entry_duration,
		"stop_duration": stop_duration,
		"route_duration": entry_duration + stop_duration,
		"normal_lap_duration": maxf(1.0, normal_lap_duration)
	}
	race_driver_map_pit_routes[driver_name] = route
	return route

func _get_driver_map_pit_progress(route: Dictionary, elapsed: float) -> float:
	var direction_sign := _get_track_direction_sign()
	var entry_duration := float(route.get("entry_duration", 0.0))
	var stop_duration := float(route.get("stop_duration", 0.0))
	if elapsed < entry_duration and entry_duration > 0.0:
		var entry_fraction := float(route.get("entry_fraction", 0.0))
		return fposmod(
			float(route.get("start_progress", 0.0))
			+ direction_sign * entry_fraction * elapsed / entry_duration,
			1.0
		)
	if elapsed < entry_duration + stop_duration and stop_duration > 0.0:
		var pit_lane_fraction := fposmod(
			(
				float(route.get("exit_progress", _get_start_finish_progress()))
				- float(route.get("entry_progress", _get_start_finish_progress()))
			) * direction_sign,
			1.0
		)
		var pit_lane_progress := clampf((elapsed - entry_duration) / stop_duration, 0.0, 1.0)
		return fposmod(
			float(route.get("entry_progress", _get_start_finish_progress()))
			+ direction_sign * pit_lane_fraction * pit_lane_progress,
			1.0
		)

	var post_pit_elapsed := maxf(0.0, elapsed - entry_duration - stop_duration)
	var normal_lap_duration := maxf(
		1.0,
		float(route.get("normal_lap_duration", 1.0))
			* _get_neutralization_lap_time_multiplier()
	)
	return fposmod(
		float(route.get("exit_progress", _get_start_finish_progress()))
		+ direction_sign * post_pit_elapsed / normal_lap_duration,
		1.0
	)

func _get_driver_map_progress_after_pit(route: Dictionary, elapsed: float, race_progress: float) -> float:
	if elapsed <= float(route.get("route_duration", 0.0)):
		return _get_driver_map_pit_progress(route, elapsed)
	return fposmod(race_progress, 1.0)

func _is_driver_in_active_pit_stop(driver: Dictionary) -> bool:
	var pit_started_at := float(driver.get("map_pit_started_at", -1.0))
	if pit_started_at < 0.0 or not _has_driver_map_pit_route(driver):
		return false
	var pit_elapsed := engine.race_elapsed_time + simulation_tick_accumulator - pit_started_at
	if pit_elapsed < 0.0:
		return false
	var driver_name := str(driver.get("Nome", ""))
	var route: Dictionary = race_driver_map_pit_routes.get(driver_name, {})
	if route.is_empty():
		var progress := float(driver.get("race_progress_total", 0.0))
		var route_start_progress := fposmod(
			_get_start_finish_progress()
			+ _get_track_direction_sign() * fposmod(progress, 1.0),
			1.0
		)
		route = _get_driver_map_pit_route(
			driver,
			driver_name,
			route_start_progress
		)
	var entry_duration := float(route.get("entry_duration", 0.0))
	var stop_duration := float(route.get("stop_duration", 0.0))
	return pit_elapsed >= entry_duration \
		and pit_elapsed < entry_duration + stop_duration

func _update_qualifying_track_map_positions() -> void:
	var marker_data: Array[Dictionary] = []
	var default_lap_duration := engine._get_base_track_lap_time() * 1.08
	for driver in engine.active_quali_drivers:
		var quali_state := str(driver.get("quali_state", "Box"))
		if quali_state == "Box":
			continue
		if quali_state not in ["Em pista", "Hot Lap", "Em Entrada"]:
			continue
		var lap_duration := float(driver.get("quali_lap_duration", default_lap_duration))
		if lap_duration <= 0.0 or lap_duration >= 900.0:
			lap_duration = default_lap_duration
		var elapsed := maxf(
			0.0,
			float(driver.get("progress", 0.0)) + simulation_tick_accumulator
			- float(driver.get("map_progress_origin", 0.0))
		)
		var fraction := clampf(elapsed / lap_duration, 0.0, 1.0)
		var start_finish := _get_start_finish_progress()
		var progress := start_finish
		match quali_state:
			"Em pista":
				if _has_track_anchor("SaidaBox"):
					progress = _get_segment_track_progress(_get_track_anchor("SaidaBox", start_finish), start_finish, fraction)
				else:
					progress = fposmod(start_finish + _get_track_direction_sign() * fraction, 1.0)
			"Hot Lap":
				progress = fposmod(start_finish + _get_track_direction_sign() * fraction, 1.0)
			"Em Entrada":
				if _has_track_anchor("EntradaBox"):
					progress = _get_segment_track_progress(start_finish, _get_track_anchor("EntradaBox", start_finish), fraction)
				else:
					progress = fposmod(start_finish + _get_track_direction_sign() * fraction, 1.0)
		marker_data.append({
			"progress": progress,
			"color": _get_driver_team_color(driver),
			"is_player_team": _is_manager_team_driver(driver),
			"is_in_pit": false,
			"is_dnf": false
		})
	track_map_renderer.set_car_markers(marker_data)

func _calculate_track_progress(driver: Dictionary, _leader_time: float, _elapsed_seconds: float, lap_duration: float, grid_index: int) -> float:
	var start_finish_progress := _get_start_finish_progress()
	var direction_sign := _get_track_direction_sign()
	if not driver.has("race_progress_total"):
		var grid_position := maxi(1, int(driver.get("grid_start_pos", grid_index + 1)))
		var grid_gap := float(grid_position - 1) * RaceEngine.STARTING_GRID_GAP_SECONDS
		var driver_lap_duration := _get_driver_lap_duration(driver, lap_duration)
		return fposmod(start_finish_progress - direction_sign * grid_gap / driver_lap_duration, 1.0)
	return fposmod(
		start_finish_progress + direction_sign * fposmod(_get_driver_live_progress(driver), 1.0),
		1.0
	)

func _get_driver_lap_duration(driver: Dictionary, fallback: float) -> float:
	var duration := float(
		driver.get("normal_lap_time", driver.get("safety_car_release_lap_duration", 0.0))
	)
	if duration <= 0.0 or duration >= 900.0:
		duration = float(driver.get("LastLapTime", 0.0))
	if duration <= 0.0 or duration >= 900.0:
		duration = float(driver.get("BestQualiTime", 0.0))
	if duration <= 0.0 or duration >= 900.0:
		duration = fallback
	return maxf(1.0, duration)

func _get_driver_live_gap(driver: Dictionary, leader: Dictionary) -> float:
	var progress_gap := _get_driver_live_progress(leader) - _get_driver_live_progress(driver)
	return progress_gap * _get_driver_lap_duration(leader, race_lap_duration)

func _get_driver_progress_rate(driver: Dictionary) -> float:
	var driver_name := str(driver.get("Nome", ""))
	var snapshot: Dictionary = race_grid_driver_snapshots.get(driver_name, driver)
	var lap_duration := maxf(
		1.0,
		float(driver.get(
			"race_lap_duration_current",
			snapshot.get("race_lap_duration_current", _get_driver_lap_duration(snapshot, race_lap_duration))
		))
	)
	if _has_driver_map_pit_route(driver):
		var progress := float(driver.get("race_progress_total", 0.0))
		var route_start_progress := fposmod(
			_get_start_finish_progress()
			+ _get_track_direction_sign() * fposmod(progress, 1.0),
			1.0
		)
		var route := _get_driver_map_pit_route(
			driver,
			driver_name,
			route_start_progress
		)
		var pit_elapsed := engine.race_elapsed_time + simulation_tick_accumulator \
			- float(driver.get("map_pit_started_at", engine.race_elapsed_time))
		var entry_duration := float(route.get("entry_duration", 0.0))
		var stop_duration := float(route.get("stop_duration", 0.0))
		if pit_elapsed >= entry_duration and pit_elapsed < entry_duration + stop_duration:
			var route_lap_duration := maxf(
				1.0,
				float(route.get("normal_lap_duration", lap_duration))
			)
			var pit_lane_rate := float(route.get("pit_lane_fraction", 0.0)) \
				/ maxf(1.0, stop_duration)
			return minf(
				pit_lane_rate,
				1.0 / (route_lap_duration * _get_neutralization_lap_time_multiplier())
			)
	var neutralization_multiplier := _get_neutralization_lap_time_multiplier()
	lap_duration *= neutralization_multiplier
	return 1.0 / lap_duration

func _get_neutralization_lap_time_multiplier() -> float:
	match engine.safety_car_status:
		"SC":
			return 1.45
		"VSC":
			return 1.25
		"YELLOW":
			return 1.15
	return 1.0

func _get_pit_entry_crossing_progress(
	previous_progress: float,
	next_progress: float
) -> float:
	var entry_anchor := float(engine.track.get("EntradaBox", -1.0))
	if entry_anchor < 0.0:
		return -1.0
	var entry_fraction := fposmod(
		(entry_anchor - _get_start_finish_progress()) * _get_track_direction_sign(),
		1.0
	)
	var entry_lap := floori(previous_progress - entry_fraction) + 1
	var entry_progress := float(entry_lap) + entry_fraction
	if entry_progress <= previous_progress or entry_progress > next_progress:
		return -1.0
	return entry_progress

func _get_driver_live_progress(driver: Dictionary) -> float:
	var driver_name := str(driver.get("Nome", ""))
	var progress := float(driver.get("race_progress_total", 0.0))
	if not driver.has("race_progress_total"):
		var grid_position := maxi(1, int(driver.get("grid_start_pos", 1)))
		var grid_gap := float(grid_position - 1) * RaceEngine.STARTING_GRID_GAP_SECONDS
		progress = -grid_gap / _get_driver_lap_duration(driver, race_lap_duration)
	if driver.get("race_finished", false) == true:
		return minf(progress, float(engine.total_laps))
	if engine.is_race_running and not engine.is_finished() and simulation_tick_accumulator > 0.0:
		progress += simulation_tick_accumulator * _get_driver_progress_rate(driver)
	return progress

func _advance_race_driver_progress() -> void:
	if engine.safety_car_status == "SC":
		_advance_safety_car_driver_progress()
		return

	_advance_normal_race_driver_progress()

func _queue_race_lap_timings(lap_number: int, leader_name: String) -> void:
	var leader_lap_time := 0.0
	for driver in engine.race_drivers:
		if str(driver.get("Nome", "")) == leader_name:
			leader_lap_time = float(driver.get("LastLapTime", 0.0))
			break
	if leader_lap_time <= 0.0 or leader_lap_time >= 900.0:
		leader_lap_time = _get_driver_lap_duration(
			engine.race_drivers[0] if not engine.race_drivers.is_empty() else {},
			race_lap_duration
		)

	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) != "Na Pista" \
		or bool(driver.get("race_finished", false)):
			continue
		var lap_time := float(driver.get("LastLapTime", 999.0))
		if lap_time <= 0.0 or lap_time >= 900.0:
			continue
		var driver_lap := mini(
			lap_number,
			floori(float(driver.get("race_progress_total", 0.0))) + 1
		)
		var pending: Array = driver.get("race_pending_lap_times", [])
		var timing_sample := {
			"lap": driver_lap,
			"lap_time": lap_time,
			"normal_lap_time": float(driver.get(
				"normal_lap_time",
				driver.get("race_lap_duration_current", race_lap_duration)
			)),
			"leader_lap_time": leader_lap_time
		}
		var replaced_sample := false
		for pending_index in range(pending.size()):
			if int(pending[pending_index].get("lap", 0)) == driver_lap:
				pending[pending_index] = timing_sample
				replaced_sample = true
				break
		if not replaced_sample:
			pending.append(timing_sample)
		pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("lap", 0)) < int(b.get("lap", 0))
		)
		driver["race_pending_lap_times"] = pending

func _apply_completed_race_lap_timings() -> void:
	for driver in engine.race_drivers:
		var completed_laps := maxi(
			0,
			floori(float(driver.get("race_progress_total", 0.0)))
		)
		var last_applied_lap := int(driver.get("race_timing_laps_applied", 0))
		var pending: Array = driver.get("race_pending_lap_times", [])
		while not pending.is_empty():
			var lap_result: Dictionary = pending[0]
			var lap_number := int(lap_result.get("lap", 0))
			if lap_number > completed_laps:
				break
			pending.pop_front()
			if lap_number <= last_applied_lap:
				continue
			var lap_time := float(lap_result.get("lap_time", 0.0))
			var leader_lap_time := float(lap_result.get("leader_lap_time", 0.0))
			if lap_time > 0.0 and leader_lap_time > 0.0:
				driver["race_gap_seconds"] = float(
					driver.get("race_gap_seconds", 0.0)
				) + lap_time - leader_lap_time
				driver["race_last_lap_time"] = lap_time
			var normal_lap_time := float(lap_result.get("normal_lap_time", 0.0))
			if normal_lap_time > 0.0 and normal_lap_time < 900.0:
				driver["race_lap_duration_current"] = normal_lap_time
			last_applied_lap = lap_number
		driver["race_timing_laps_applied"] = last_applied_lap
		driver["race_pending_lap_times"] = pending

func _advance_normal_race_driver_progress() -> void:
	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) != "Na Pista":
			continue
		if driver.get("race_finished", false) == true:
			continue
		var driver_name := str(driver.get("Nome", ""))
		var previous_progress := float(driver.get("race_progress_total", 0.0))
		var next_progress := previous_progress + _get_driver_progress_rate(driver)
		var pit_entry_progress := _get_pit_entry_crossing_progress(
			previous_progress,
			next_progress
		)
		if pit_entry_progress >= 0.0:
			var progress_step := next_progress - previous_progress
			var crossing_fraction := clampf(
				(pit_entry_progress - previous_progress) / progress_step,
				0.0,
				1.0
			) if progress_step > 0.0 else 0.0
			var crossing_time := engine.race_elapsed_time + crossing_fraction
			if engine.register_manager_pit_entry(
				driver,
				pit_entry_progress,
				crossing_time
			):
				next_progress = pit_entry_progress
				race_grid_refresh_pending = true
		driver["race_progress_total"] = next_progress
		driver["progress_acumulado"] = next_progress
		var previous_lap := floori(previous_progress)
		var next_lap := floori(next_progress)
		if next_lap > previous_lap:
			driver["completed_laps"] = maxi(
				int(driver.get("completed_laps", 0)),
				maxi(0, next_lap)
			)
			if next_lap > 0:
				race_grid_refresh_pending = true

func _advance_safety_car_driver_progress() -> void:
	if engine.safety_car_phase == "NONE":
		engine.initialize_safety_car_state()
	if engine.safety_car_leader_lap_duration <= 0.0:
		engine.initialize_safety_car_state()

	var active_by_name: Dictionary = {}
	var previous_progress: Dictionary = {}
	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) != "Na Pista" \
		or bool(driver.get("race_finished", false)):
			continue
		var driver_name := str(driver.get("Nome", ""))
		active_by_name[driver_name] = driver
		previous_progress[driver_name] = float(driver.get("race_progress_total", 0.0))
		if not engine.safety_car_order.has(driver_name):
			engine.safety_car_order.append(driver_name)

	if active_by_name.is_empty():
		engine.safety_car_progress_total = -1.0
		return

	var previous_leader_name := ""
	var previous_leader_progress := -INF
	for driver_name in active_by_name:
		var progress := float(previous_progress[driver_name])
		if progress > previous_leader_progress:
			previous_leader_name = str(driver_name)
			previous_leader_progress = progress

	for driver_name in active_by_name:
		var driver: Dictionary = active_by_name[driver_name]
		if bool(driver.get("is_in_pit", false)) \
		or engine.safety_car_unlapping_drivers.has(str(driver_name)):
			continue
		if previous_leader_progress - float(previous_progress[driver_name]) >= 1.0:
			engine.safety_car_unlapping_drivers.append(str(driver_name))
			if not engine.safety_car_target_gaps.has(str(driver_name)):
				engine.safety_car_target_gaps[str(driver_name)] = randf_range(
					RaceEngine.SAFETY_CAR_MIN_GAP_SECONDS,
					RaceEngine.SAFETY_CAR_MAX_GAP_SECONDS
				)

	var lap_duration := maxf(1.0, engine.safety_car_leader_lap_duration)
	var leader_rate := 1.0 / lap_duration
	var regroup_duration := maxf(1.0, engine.safety_car_regroup_duration_seconds)
	var regroup_remaining := maxf(
		1.0,
		regroup_duration - engine.safety_car_regroup_elapsed_seconds
	)
	var convergence_fraction := clampf(1.0 / regroup_remaining, 0.0, 1.0)
	if engine.safety_car_regroup_elapsed_seconds >= regroup_duration:
		convergence_fraction = 0.1

	var unlapping_names: Array = engine.safety_car_unlapping_drivers.duplicate()
	unlapping_names.sort_custom(func(a: String, b: String) -> bool:
		return float(previous_progress.get(a, -INF)) \
			> float(previous_progress.get(b, -INF))
	)
	var pack_order: Array[String] = []
	for driver_name in active_by_name:
		if bool(active_by_name[driver_name].get("is_in_pit", false)) \
		or unlapping_names.has(str(driver_name)):
			continue
		pack_order.append(str(driver_name))
	pack_order.sort_custom(func(a: String, b: String) -> bool:
		return float(previous_progress[a]) > float(previous_progress[b])
	)

	var next_progress: Dictionary = {}
	var leader_name := ""
	var leader_next_progress := previous_leader_progress + leader_rate
	if not pack_order.is_empty():
		leader_name = pack_order[0]
		leader_next_progress = float(previous_progress[leader_name]) + leader_rate
		next_progress[leader_name] = leader_next_progress

	var previous_in_pack := leader_name
	for index in range(1, pack_order.size()):
		var driver_name := pack_order[index]
		var driver: Dictionary = active_by_name[driver_name]
		var current_progress := float(previous_progress[driver_name])
		var ahead_progress := float(previous_progress[previous_in_pack])
		var ahead_next_progress := float(next_progress[previous_in_pack])
		var current_gap := maxf(0.0, ahead_progress - current_progress)
		var target_gap_seconds := _get_safety_car_target_gap(driver_name)
		var target_gap_progress := target_gap_seconds / lap_duration
		var next_gap := lerpf(current_gap, target_gap_progress, convergence_fraction)
		var driver_next_progress := maxf(
			current_progress,
			ahead_next_progress - next_gap
		)
		next_progress[driver_name] = driver_next_progress
		previous_in_pack = driver_name

	var removed_unlapping: Array[String] = []
	var rejoin_progress := leader_next_progress
	if not pack_order.is_empty():
		rejoin_progress = float(next_progress[pack_order[pack_order.size() - 1]])
	for driver_name in unlapping_names:
		if not active_by_name.has(driver_name):
			removed_unlapping.append(str(driver_name))
			continue
		if bool(active_by_name[driver_name].get("is_in_pit", false)):
			removed_unlapping.append(str(driver_name))
			continue
		var target_gap_seconds := float(engine.safety_car_target_gaps.get(
			driver_name,
			_get_safety_car_target_gap(driver_name)
		))
		engine.safety_car_target_gaps[driver_name] = target_gap_seconds
		rejoin_progress -= target_gap_seconds / lap_duration
		var current_progress := float(previous_progress[driver_name])
		var normal_lap_duration := maxf(
			1.0,
			float(engine.safety_car_normal_lap_durations.get(
				driver_name,
				lap_duration / RaceEngine.SAFETY_CAR_SPEED_FACTOR
			))
		)
		var normal_progress := current_progress + 1.0 / normal_lap_duration
		var driver_next_progress := minf(normal_progress, rejoin_progress)
		next_progress[driver_name] = maxf(current_progress, driver_next_progress)
		if driver_next_progress >= rejoin_progress - 0.000001:
			removed_unlapping.append(str(driver_name))
			rejoin_progress = driver_next_progress
	for driver_name in removed_unlapping:
		engine.safety_car_unlapping_drivers.erase(driver_name)

	for driver_name in active_by_name:
		if next_progress.has(driver_name):
			continue
		var driver: Dictionary = active_by_name[driver_name]
		var current_progress := float(previous_progress[driver_name])
		next_progress[driver_name] = current_progress + _get_driver_progress_rate(driver)

	for driver_name in active_by_name:
		var driver: Dictionary = active_by_name[driver_name]
		if not bool(driver.get("pit_requested", false)) \
		or bool(driver.get("is_in_pit", false)) \
		or bool(driver.get("race_finished", false)):
			continue
		var previous := float(previous_progress[driver_name])
		var next := float(next_progress.get(driver_name, previous))
		var pit_entry_progress := _get_pit_entry_crossing_progress(previous, next)
		if pit_entry_progress >= 0.0:
			var progress_step := next - previous
			var crossing_fraction := clampf(
				(pit_entry_progress - previous) / progress_step,
				0.0,
				1.0
			) if progress_step > 0.0 else 0.0
			if engine.register_manager_pit_entry(
				driver,
				pit_entry_progress,
				engine.race_elapsed_time + crossing_fraction
			):
				next_progress[driver_name] = pit_entry_progress
				race_grid_refresh_pending = true

	engine.safety_car_regroup_elapsed_seconds += 1.0
	for driver_name in active_by_name:
		var driver: Dictionary = active_by_name[driver_name]
		var previous := float(previous_progress[driver_name])
		var next := minf(float(next_progress[driver_name]), float(engine.total_laps))
		driver["race_progress_total"] = next
		driver["progress_acumulado"] = next
		var previous_lap := floori(previous)
		var next_lap := floori(next)
		if next_lap > previous_lap:
			driver["completed_laps"] = maxi(
				int(driver.get("completed_laps", 0)),
				maxi(0, next_lap)
			)
			if next_lap > 0:
				race_grid_refresh_pending = true

	var updated_order: Array[String] = []
	for driver_name in active_by_name:
		if not bool(active_by_name[driver_name].get("race_finished", false)):
			updated_order.append(str(driver_name))
	updated_order.sort_custom(func(a: String, b: String) -> bool:
		return float(next_progress.get(a, -INF)) > float(next_progress.get(b, -INF))
	)
	engine.safety_car_order = updated_order

	var leader_after_name := ""
	var leader_after_progress := -INF
	for driver_name in updated_order:
		var progress := float(next_progress.get(driver_name, -INF))
		if progress > leader_after_progress:
			leader_after_name = driver_name
			leader_after_progress = progress

	if engine.safety_car_phase == "REGROUPING" \
	and _is_safety_car_grid_regrouped(next_progress):
		engine.safety_car_phase = "BOXING"

	if engine.safety_car_phase in ["REGROUPING", "BOXING"] \
	and leader_after_progress > -INF:
		var previous_safety_car_progress := engine.safety_car_progress_total
		engine.safety_car_progress_total = leader_after_progress + 0.5 / lap_duration
		if engine.safety_car_phase == "BOXING" \
		and previous_safety_car_progress >= 0.0 \
		and _get_pit_entry_crossing_progress(
			previous_safety_car_progress,
			engine.safety_car_progress_total
		) >= 0.0:
			engine.safety_car_phase = "RESTART_PENDING"
			engine.safety_car_progress_total = -1.0

	if engine.safety_car_phase == "RESTART_PENDING" \
	and not leader_after_name.is_empty():
		var leader_previous_progress := float(previous_progress.get(
			leader_after_name,
			leader_after_progress
		))
		if floori(leader_previous_progress) < floori(leader_after_progress):
			engine.clear_safety_car()

func _get_safety_car_target_gap(driver_name: String) -> float:
	if not engine.safety_car_target_gaps.has(driver_name):
		engine.safety_car_target_gaps[driver_name] = randf_range(
			RaceEngine.SAFETY_CAR_MIN_GAP_SECONDS,
			RaceEngine.SAFETY_CAR_MAX_GAP_SECONDS
		)
	return clampf(
		float(engine.safety_car_target_gaps[driver_name]),
		RaceEngine.SAFETY_CAR_MIN_GAP_SECONDS,
		RaceEngine.SAFETY_CAR_MAX_GAP_SECONDS
	)

func _is_safety_car_grid_regrouped(next_progress: Dictionary) -> bool:
	if engine.safety_car_regroup_elapsed_seconds \
	< engine.safety_car_regroup_duration_seconds \
	or not engine.safety_car_unlapping_drivers.is_empty():
		return false

	var active_names: Array[String] = []
	var leader_progress := -INF
	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) != "Na Pista" \
		or bool(driver.get("race_finished", false)):
			continue
		var driver_name := str(driver.get("Nome", ""))
		var progress := float(next_progress.get(
			driver_name,
			driver.get("race_progress_total", 0.0)
		))
		leader_progress = maxf(leader_progress, progress)
		if not bool(driver.get("is_in_pit", false)):
			active_names.append(driver_name)

	if active_names.is_empty():
		return false
	var leader_lap := maxi(0, floori(leader_progress))
	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) != "Na Pista" \
		or bool(driver.get("race_finished", false)):
			continue
		var driver_name := str(driver.get("Nome", ""))
		var progress := float(next_progress.get(
			driver_name,
			driver.get("race_progress_total", 0.0)
		))
		if maxi(0, floori(progress)) != leader_lap:
			return false
	active_names.sort_custom(func(a: String, b: String) -> bool:
		return float(next_progress.get(a, 0.0)) > float(next_progress.get(b, 0.0))
	)
	for index in range(1, active_names.size()):
		var ahead_progress := float(next_progress[active_names[index - 1]])
		var driver_progress := float(next_progress[active_names[index]])
		var gap_seconds := (ahead_progress - driver_progress) \
			* maxf(1.0, engine.safety_car_leader_lap_duration)
		if gap_seconds < RaceEngine.SAFETY_CAR_MIN_GAP_SECONDS \
		or gap_seconds > RaceEngine.SAFETY_CAR_MAX_GAP_SECONDS:
			return false
	return true

func _finish_race_on_leader_crossing(
	progress_before_tick: Dictionary = {}
) -> bool:
	var started_checkered_this_tick := false
	var leader_crossing_fraction := 1.0
	var leader_name := ""
	if not engine.race_checkered_flag_active:
		for driver in engine.race_drivers:
			if str(driver.get("Status", "")) != "Na Pista" \
			or bool(driver.get("race_finished", false)):
				continue
			var driver_name := str(driver.get("Nome", ""))
			var progress := _get_driver_live_progress(driver)
			var previous := float(progress_before_tick.get(driver_name, progress))
			if progress < float(engine.total_laps):
				continue
			var crossing_fraction := 1.0
			if not progress_before_tick.is_empty() and progress > previous:
				crossing_fraction = clampf(
					(float(engine.total_laps) - previous) / (progress - previous),
					0.0,
					1.0
				)
			if leader_name.is_empty() or crossing_fraction < leader_crossing_fraction:
				leader_name = driver_name
				leader_crossing_fraction = crossing_fraction
		if leader_name.is_empty():
			return false
		engine.race_checkered_flag_active = not engine.pending_red_flag_modal
		engine.current_lap = maxi(engine.current_lap, engine.total_laps)
		started_checkered_this_tick = true
		for driver in engine.race_drivers:
			if str(driver.get("Status", "")) != "Na Pista" \
			or bool(driver.get("race_finished", false)):
				continue
			var driver_name := str(driver.get("Nome", ""))
			var progress := _get_driver_live_progress(driver)
			var previous := float(progress_before_tick.get(driver_name, progress))
			driver["race_checkered_classification_progress"] = previous \
				+ (progress - previous) * leader_crossing_fraction

	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) != "Na Pista" \
		or bool(driver.get("race_finished", false)):
			continue
		var driver_name := str(driver.get("Nome", ""))
		var progress := _get_driver_live_progress(driver)
		var previous := float(progress_before_tick.get(driver_name, progress))
		var finish_target := float(driver.get(
			"race_finish_target_progress",
			float(floori(previous)) + 1.0
		))
		if started_checkered_this_tick:
			if driver_name == leader_name:
				finish_target = float(engine.total_laps)
			else:
				var next_line := float(floori(previous)) + 1.0
				if progress >= next_line and not progress_before_tick.is_empty() \
				and progress > previous:
					var crossing_fraction := (next_line - previous) / (progress - previous)
					if crossing_fraction < leader_crossing_fraction:
						next_line += 1.0
				finish_target = next_line
			driver["race_finish_target_progress"] = finish_target
		if progress + 0.0000001 < finish_target:
			continue

		var crossing_fraction := 1.0
		if not progress_before_tick.is_empty() and progress > previous:
			crossing_fraction = clampf(
				(finish_target - previous) / (progress - previous),
				0.0,
				1.0
			)
		if started_checkered_this_tick and driver_name != leader_name \
		and crossing_fraction < leader_crossing_fraction:
			continue
		var crossing_time := engine.race_elapsed_time
		if not progress_before_tick.is_empty():
			crossing_time = maxf(
				0.0,
				engine.race_elapsed_time - 1.0 + crossing_fraction
			)
		driver["race_progress_total"] = finish_target
		driver["progress_acumulado"] = finish_target
		var classification_progress := float(driver.get(
			"race_checkered_classification_progress",
			finish_target
		))
		driver["race_finish_progress"] = classification_progress
		driver["completed_laps"] = mini(floori(classification_progress), engine.total_laps)
		driver["race_finished"] = true
		driver["Status"] = "Finalizou"
		driver["finish_time"] = crossing_time
		driver["TempoTotal"] = crossing_time
		engine._apply_unserved_penalties_to_driver(driver)

	var unfinished_drivers := false
	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) == "Na Pista" \
		and not bool(driver.get("race_finished", false)):
			unfinished_drivers = true
			break
	race_grid_refresh_pending = true
	if unfinished_drivers:
		return false
	engine.finish_race()
	return true

func _initialize_race_grid_driver_snapshots() -> void:
	race_grid_driver_snapshots.clear()
	race_driver_next_crossing_times.clear()
	race_driver_snapshot_laps.clear()
	var leader_total_time := INF
	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) == "Na Pista":
			leader_total_time = minf(leader_total_time, float(driver.get("TempoTotal", 0.0)))
	if is_inf(leader_total_time):
		leader_total_time = 0.0
	for driver in engine.race_drivers:
		var driver_name := str(driver.get("Nome", ""))
		var lap_duration := _get_driver_lap_duration(driver, race_lap_duration)
		var start_gap := float(driver.get("TempoTotal", 0.0)) - leader_total_time
		var progress_total := float(driver.get("race_progress_total", -start_gap / lap_duration))
		if not driver.has("race_progress_total") and engine.current_lap > 0:
			progress_total = float(engine.current_lap) - start_gap / lap_duration
		if not driver.has("race_gap_seconds"):
			var grid_position := maxi(
				1,
				int(driver.get("grid_start_pos", race_driver_next_crossing_times.size() + 1))
			)
			driver["race_gap_seconds"] = float(grid_position - 1) \
				* RaceEngine.STARTING_GRID_GAP_SECONDS
		if float(driver.get("race_lap_duration_current", 0.0)) <= 0.0:
			driver["race_lap_duration_current"] = lap_duration
		if not driver.has("race_last_lap_time"):
			driver["race_last_lap_time"] = float(driver.get("LastLapTime", 999.0))
		if not driver.has("race_pending_lap_times"):
			driver["race_pending_lap_times"] = []
		if not driver.has("race_timing_laps_applied"):
			driver["race_timing_laps_applied"] = maxi(0, floori(progress_total))
		driver["race_progress_total"] = progress_total
		driver["progress_acumulado"] = progress_total
		driver["completed_laps"] = maxi(
			int(driver.get("completed_laps", 0)),
			maxi(0, floori(progress_total))
		)
		race_driver_snapshot_laps[driver_name] = int(driver["completed_laps"])
		race_grid_driver_snapshots[driver_name] = driver.duplicate(true)
		race_driver_next_crossing_times[driver_name] = floori(progress_total) + 1

func _refresh_race_grid_driver_snapshots(timing_updated: bool = false) -> void:
	if race_driver_next_crossing_times.is_empty():
		_initialize_race_grid_driver_snapshots()
	_apply_completed_race_lap_timings()
	if timing_updated:
		for driver in engine.race_drivers:
			if str(driver.get("Status", "")) == "Na Pista" \
			and not bool(driver.get("race_finished", false)):
				driver.erase("red_flag_restart_progress_origin")
				driver.erase("red_flag_restart_grid_offset")
			var driver_name := str(driver.get("Nome", ""))
			var completed_laps := maxi(
				0,
				floori(float(driver.get("race_progress_total", 0.0)))
			)
			race_grid_driver_snapshots[driver_name] = driver.duplicate(true)
			race_driver_snapshot_laps[driver_name] = completed_laps
			race_driver_next_crossing_times[driver_name] = completed_laps + 1
		return
	for driver in engine.race_drivers:
		var driver_name := str(driver.get("Nome", ""))
		var completed_laps := maxi(0, floori(float(driver.get("race_progress_total", 0.0))))
		var snapshot_laps := int(race_driver_snapshot_laps.get(driver_name, completed_laps))
		if completed_laps <= snapshot_laps:
			continue
		race_grid_driver_snapshots[driver_name] = driver.duplicate(true)
		race_driver_snapshot_laps[driver_name] = completed_laps
		race_driver_next_crossing_times[driver_name] = completed_laps + 1
		if str(driver.get("Status", "")) != "Na Pista":
			race_driver_next_crossing_times.erase(driver_name)

func _format_driver_live_gap(gap: float, leader_lap_duration: float) -> String:
	var laps_behind := int(floor(gap / maxf(1.0, leader_lap_duration)))
	if laps_behind > 0:
		var key := "RACE_LAPS_BEHIND" if laps_behind == 1 else "RACE_LAPS_BEHIND_PLURAL"
		return Database.tr_text(key) % laps_behind
	if gap < 0.0:
		return "-%.3fs" % absf(gap)
	return "+%.3fs" % gap

func _get_start_finish_progress() -> float:
	if engine == null:
		return 0.0
	return fposmod(float(engine.track.get("PontoLargada", 0.0)), 1.0)

func _get_track_direction_sign() -> float:
	if engine != null and engine.track.get("SentidoInverso", false) == true:
		return -1.0
	return 1.0

func _has_track_anchor(key: String) -> bool:
	if engine == null:
		return false
	var field := "SaidaBox" if key == "SaidaBox" else "EntradaBox"
	return float(engine.track.get(field, -1.0)) >= 0.0

func _get_track_anchor(key: String, fallback: float) -> float:
	if engine == null:
		return fposmod(fallback, 1.0)
	var field := "SaidaBox" if key == "SaidaBox" else "EntradaBox"
	var anchor := float(engine.track.get(field, -1.0))
	return fposmod(anchor, 1.0) if anchor >= 0.0 else fposmod(fallback, 1.0)

func _get_segment_track_progress(start: float, end: float, fraction: float) -> float:
	var direction_sign := _get_track_direction_sign()
	var segment_length := fposmod((end - start) * direction_sign, 1.0)
	return fposmod(start + direction_sign * segment_length * clampf(fraction, 0.0, 1.0), 1.0)

func _get_driver_team_color(driver: Dictionary) -> Color:
	var team_name := str(driver.get("Equipe", driver.get("equipe", ""))).strip_edges()
	var team_key := team_name.to_lower()
	if track_map_team_colors.has(team_key):
		return track_map_team_colors[team_key]
	var team := Database._get_team_by_name(team_name)
	if team.is_empty() and _is_manager_team_driver(driver):
		return _get_manager_team_color()
	return _parse_team_color(team.get("cor", team.get("Cor", null)), Color("#94a3b8"))

func _build_track_map_team_colors() -> void:
	track_map_team_colors.clear()
	for team_key in DEFAULT_TRACK_MAP_TEAM_COLORS:
		track_map_team_colors[team_key] = Color.from_string(
			str(DEFAULT_TRACK_MAP_TEAM_COLORS[team_key]),
			Color("#94a3b8")
		)
	for team in Database.teams:
		if team is Dictionary:
			_register_track_map_team_color(team)
	for team in [Database.selected_manager_team, Database.custom_team_data, Database.user_team]:
		if team is Dictionary:
			_register_track_map_team_color(team)

func _register_track_map_team_color(team: Dictionary) -> void:
	var team_name := str(team.get("Nome", team.get("nome", ""))).strip_edges()
	var raw_color: Variant = team.get("cor", team.get("Cor", null))
	if team_name.is_empty() or raw_color == null:
		return
	var team_key := team_name.to_lower()
	var fallback_color: Color = track_map_team_colors.get(team_key, Color("#94a3b8"))
	track_map_team_colors[team_key] = _parse_team_color(raw_color, fallback_color)

func _parse_team_color(raw_color: Variant, fallback: Color) -> Color:
	if typeof(raw_color) == TYPE_COLOR:
		return raw_color
	if typeof(raw_color) == TYPE_ARRAY:
		return _parse_team_color_components(raw_color, fallback)
	if typeof(raw_color) == TYPE_DICTIONARY:
		var color_components: Array = [
			raw_color.get("r", null),
			raw_color.get("g", null),
			raw_color.get("b", null)
		]
		if raw_color.has("a"):
			color_components.append(raw_color["a"])
		return _parse_team_color_components(color_components, fallback)
	if typeof(raw_color) != TYPE_STRING and typeof(raw_color) != TYPE_STRING_NAME:
		return fallback

	var color_text := str(raw_color).strip_edges()
	var invalid_color := Color(-1.0, -1.0, -1.0, -1.0)
	var parsed_color := Color.from_string(color_text, invalid_color)
	if parsed_color != invalid_color:
		return parsed_color

	if color_text.begins_with("Color(") and color_text.ends_with(")"):
		color_text = color_text.trim_prefix("Color").trim_prefix("(").trim_suffix(")")
	elif color_text.begins_with("(") and color_text.ends_with(")"):
		color_text = color_text.trim_prefix("(").trim_suffix(")")
	return _parse_team_color_components(color_text.split(",", false), fallback)

func _parse_team_color_components(components: Array, fallback: Color) -> Color:
	if components.size() < 3 or components.size() > 4:
		return fallback
	var values: Array[float] = []
	for component in components:
		var component_text := str(component).strip_edges()
		if not component_text.is_valid_float():
			return fallback
		values.append(float(component_text))
	return Color(values[0], values[1], values[2], values[3] if values.size() == 4 else 1.0)

func _capture_retired_track_positions() -> void:
	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) == "Na Pista":
			continue
		var driver_name := str(driver.get("Nome", "Piloto"))
		if retired_track_positions.has(driver_name):
			continue
		retired_track_positions[driver_name] = _get_driver_map_position(driver)

func get_tutorial_steps() -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	if is_instance_valid(tutorial_speed_controls):
		steps.append({
			"target": tutorial_speed_controls,
			"text": Database.tr_text("TUTORIAL_RACE_SPEED") if Database.has_method("tr_text") else "Aqui está o controle da simulação, pause, dê continuidade, acelere ou pule a sessão como preferir."
		})
	if is_instance_valid(tutorial_track_conditions):
		steps.append({
			"target": tutorial_track_conditions,
			"text": Database.tr_text("TUTORIAL_RACE_TRACK") if Database.has_method("tr_text") else "Por aqui é possível ver como está a situação da pista. Esta área é essencial para gerir a sua estratégia se você for um manager."
		})
	if is_instance_valid(tutorial_incident_feed):
		steps.append({
			"target": tutorial_incident_feed,
			"text": Database.tr_text("TUTORIAL_RACE_EVENTS") if Database.has_method("tr_text") else "Por aqui você pode acompanhar tudo que acontece em tempo real na pista, acidentes, pitstops, bandeiras amarelas e vermelhas, Safety Cars e etc."
		})
	if is_instance_valid(manager_panel_container):
		steps.append({
			"target": manager_panel_container,
			"text": Database.tr_text("TUTORIAL_RACE_TEAM") if Database.has_method("tr_text") else "Chegamos a melhor parte! Por aqui você controla seus pilotos, pneus, ritmo e quando devem ir a pista ou voltar aos Boxes."
		})
	return steps

func _build_manager_qualifying_controls(parent_container: Control) -> void:
	if not is_instance_valid(parent_container):
		return
	parent_container.visible = true
	var race_session := engine != null and engine.is_quali_done()
	var team_orders_available := parent_container == manager_panel_container \
		and race_session and not engine.is_finished()
	parent_container.set_meta("manager_race_session", race_session)
	parent_container.set_meta("manager_pre_race_session", race_session and engine.current_lap == 0)
	parent_container.set_meta("manager_team_orders_available", team_orders_available)
	
	for child in parent_container.get_children():
		parent_container.remove_child(child)
		child.queue_free()
	if parent_container == manager_panel_container:
		var old_team_orders_menu := find_child("TeamOrdersMenu", true, false)
		if is_instance_valid(old_team_orders_menu):
			old_team_orders_menu.queue_free()
	var user_drivers = _get_user_drivers()
	if user_drivers.is_empty():
		return
	
	var manager_panel = PanelContainer.new()
	manager_panel.name = "ManagerQualiPanel"
	manager_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	var st = StyleBoxFlat.new()
	st.bg_color = Color("#0f172a")
	st.border_width_top = 3
	st.border_color = Color("#38bdf8")
	st.set_corner_radius_all(6)
	manager_panel.add_theme_stylebox_override("panel", st)
	
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	
	var vbox_main = VBoxContainer.new()
	vbox_main.add_theme_constant_override("separation", 12)
	
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	var lbl_title = Label.new()
	lbl_title.text = Database.tr_text("RACE_TEAM_STRATEGY")
	lbl_title.add_theme_font_size_override("font_size", 14)
	lbl_title.add_theme_color_override("font_color", Color("#38bdf8"))
	lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(lbl_title)

	var show_team_orders := team_orders_available
	if show_team_orders:
		var orders_toggle := Button.new()
		orders_toggle.name = "BtnTeamOrdersToggle"
		orders_toggle.text = Database.tr_text("RACE_TEAM_ORDERS") + "  ▼"
		orders_toggle.custom_minimum_size = Vector2(138, 28)
		orders_toggle.add_theme_font_size_override("font_size", 10)
		orders_toggle.add_theme_color_override("font_color", Color("#f8fafc"))
		var toggle_style := StyleBoxFlat.new()
		toggle_style.bg_color = Color("#0f172a")
		toggle_style.border_color = _get_manager_team_color()
		toggle_style.set_border_width_all(2)
		toggle_style.set_corner_radius_all(7)
		orders_toggle.add_theme_stylebox_override("normal", toggle_style)
		var toggle_hover := toggle_style.duplicate()
		toggle_hover.bg_color = Color("#1e293b")
		orders_toggle.add_theme_stylebox_override("hover", toggle_hover)
		title_row.add_child(orders_toggle)

		var orders_panel := PanelContainer.new()
		orders_panel.name = "TeamOrdersMenu"
		orders_panel.custom_minimum_size = Vector2(160, 120)
		orders_panel.visible = false
		orders_panel.z_index = 100
		orders_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		var orders_style := StyleBoxFlat.new()
		orders_style.bg_color = Color("#0f172a")
		orders_style.border_color = _get_manager_team_color()
		orders_style.set_border_width_all(2)
		orders_style.set_corner_radius_all(8)
		orders_panel.add_theme_stylebox_override("panel", orders_style)

		var orders_options := VBoxContainer.new()
		orders_options.add_theme_constant_override("separation", 3)
		var orders_group := ButtonGroup.new()
		var team_order_names: Array[String] = []
		for team_driver in user_drivers:
			team_order_names.append(str(team_driver.get(
				"Nome",
				team_driver.get("nome", "")
			)))
		var selected_order := engine.team_order_driver_name
		var order_choices: Array[String] = []
		if not team_order_names.is_empty():
			order_choices.append(team_order_names[0])
		order_choices.append("")
		if team_order_names.size() > 1:
			order_choices.append(team_order_names[1])
		for order_name in order_choices:
			var order_button := Button.new()
			order_button.text = Database.tr_text("RACE_TEAM_ORDERS_NEUTRAL") \
				if order_name.is_empty() else order_name
			order_button.custom_minimum_size.y = 25
			order_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			order_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			order_button.toggle_mode = true
			order_button.button_group = orders_group
			order_button.set_pressed_no_signal(order_name == selected_order)
			order_button.add_theme_font_size_override("font_size", 10)
			order_button.add_theme_color_override("font_color", Color("#f8fafc"))
			var order_style := StyleBoxFlat.new()
			order_style.bg_color = Color("#1e293b")
			order_style.set_corner_radius_all(3)
			order_button.add_theme_stylebox_override("normal", order_style)
			var order_hover := order_style.duplicate()
			order_hover.bg_color = Color("#334155")
			order_button.add_theme_stylebox_override("hover", order_hover)
			var order_pressed := order_style.duplicate()
			order_pressed.bg_color = _get_manager_team_color().darkened(0.35)
			order_pressed.border_color = _get_manager_team_color()
			order_pressed.set_border_width_all(1)
			order_button.add_theme_stylebox_override("pressed", order_pressed)
			order_button.pressed.connect(
				_set_team_order.bind(order_name, orders_panel, orders_toggle)
			)
			orders_options.add_child(order_button)
		orders_panel.add_child(orders_options)
		add_child(orders_panel)
		orders_toggle.pressed.connect(func():
			_toggle_team_orders_menu(orders_panel, orders_toggle)
		)
		vbox_main.add_child(title_row)
	else:
		vbox_main.add_child(title_row)
	vbox_main.add_child(HSeparator.new())
	
	for i in range(min(2, user_drivers.size())):
		var driver_data = user_drivers[i]
		var card = _create_single_driver_quali_card(i, driver_data)
		vbox_main.add_child(card)
		
	margin.add_child(vbox_main)
	manager_panel.add_child(margin)
	parent_container.add_child(manager_panel)

func _toggle_team_orders_menu(
	menu_panel: Control,
	toggle_button: Button
) -> void:
	var opening := not menu_panel.visible
	if not opening:
		var close_tween := create_tween()
		close_tween.set_parallel(true)
		close_tween.tween_property(menu_panel, "modulate:a", 0.0, 0.12)
		close_tween.tween_property(menu_panel, "scale:y", 0.92, 0.12)
		close_tween.finished.connect(func():
			if is_instance_valid(menu_panel):
				menu_panel.visible = false
		)
	else:
		var menu_size := menu_panel.get_combined_minimum_size()
		menu_panel.size = menu_size
		var button_position: Vector2 = toggle_button.global_position - global_position
		var popup_position := Vector2(
			button_position.x + toggle_button.size.x - menu_size.x,
			button_position.y - menu_size.y
		)
		if popup_position.y < 0.0:
			popup_position.y = button_position.y + toggle_button.size.y
		popup_position.x = clampf(popup_position.x, 0.0, maxf(0.0, size.x - menu_size.x))
		popup_position.y = clampf(popup_position.y, 0.0, maxf(0.0, size.y - menu_size.y))
		menu_panel.position = popup_position
		menu_panel.visible = true
		menu_panel.pivot_offset = Vector2(menu_panel.size.x, menu_panel.size.y)
		menu_panel.modulate.a = 0.0
		menu_panel.scale = Vector2(1.0, 0.92)
		var open_tween := create_tween()
		open_tween.set_parallel(true)
		open_tween.tween_property(menu_panel, "modulate:a", 1.0, 0.16)
		open_tween.tween_property(menu_panel, "scale:y", 1.0, 0.16)
	toggle_button.text = Database.tr_text("RACE_TEAM_ORDERS") \
		+ ("  ▲" if opening else "  ▼")

func _set_team_order(
	driver_name: String,
	menu_panel: Control,
	toggle_button: Button
) -> void:
	if engine == null or not engine.set_team_order_driver(driver_name):
		push_warning("Could not set team order for driver: %s" % driver_name)
		return
	_toggle_team_orders_menu(menu_panel, toggle_button)

func _create_single_driver_quali_card(driver_index: int, driver_data: Dictionary) -> Control:
	var card = PanelContainer.new()
	card.name = "DriverCard_%d" % driver_index
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	var st_c = StyleBoxFlat.new()
	st_c.bg_color = Color("#1e293b")
	st_c.border_width_left = 1
	st_c.border_width_top = 1
	st_c.border_width_right = 1
	st_c.border_width_bottom = 1
	st_c.border_color = _get_manager_team_color().lerp(Color("#1e293b"), 0.35)
	st_c.set_corner_radius_all(4)
	card.add_theme_stylebox_override("panel", st_c)
	
	var cm = MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 10)
	cm.add_theme_constant_override("margin_right", 10)
	cm.add_theme_constant_override("margin_top", 8)
	cm.add_theme_constant_override("margin_bottom", 8)
	
	var cv = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	
	var d_name = str(driver_data.get("Nome", driver_data.get("nome", "Piloto")))
	var l_name = Label.new()
	l_name.text = "🏎️ " + d_name
	l_name.add_theme_font_size_override("font_size", 13)
	cv.add_child(l_name)
	
	var current_status = _get_driver_status(driver_data)
	var l_status = Label.new()
	l_status.name = "LblStatus_%d" % driver_index
	var translated_status := _translate_race_status(current_status) \
		if engine != null and engine.is_quali_done() else _translate_quali_status(current_status)
	l_status.text = Database.tr_text("TEXT_STATUS") + ": " + translated_status
	l_status.add_theme_font_size_override("font_size", 11)
	l_status.add_theme_color_override("font_color", Color("#34d399") if ("Pista" in current_status or "Em pista" in current_status or "Hot Lap" in current_status) else Color("#f87171"))
	cv.add_child(l_status)
	var position_label := Label.new()
	position_label.name = "LblPosition_%d" % driver_index
	position_label.text = Database.tr_text("RACE_POSITION") + ": P%d" % _get_driver_position(driver_data)
	position_label.add_theme_font_size_override("font_size", 11)
	position_label.add_theme_color_override("font_color", Color("#cbd5e1"))
	cv.add_child(position_label)

	var is_race_session := engine != null and engine.is_quali_done()
	var is_practice_session := engine != null and engine.is_practice_session()
	var is_pre_race_session := is_race_session and engine.current_lap == 0 \
		and not engine.is_race_running
	var is_red_flag_strategy := engine != null and engine.pending_red_flag_modal
	
	var ch = HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	
	var opt_tire = OptionButton.new()
	opt_tire.name = "OptTire_%d" % driver_index
	opt_tire.add_item(Database.tr_text("TIRE_SOFT"), 0)
	opt_tire.add_item(Database.tr_text("TIRE_MEDIUM"), 1)
	opt_tire.add_item(Database.tr_text("TIRE_HARD"), 2)
	opt_tire.add_item(Database.tr_text("RACE_TIRE_INTER"), 3)
	opt_tire.add_item(Database.tr_text("TIRE_WET"), 4)
	
	var tire_options := ["Soft", "Medium", "Hard", "Inter", "Wet"]
	var current_tire := str(driver_data.get("tire_compound", ""))
	if is_red_flag_strategy:
		current_tire = str(driver_data.get("red_flag_tire_compound", current_tire))
	elif is_pre_race_session:
		current_tire = str(driver_data.get("tire_compound", current_tire))
	elif is_race_session:
		current_tire = str(driver_data.get("pit_requested_tire", ""))
		if current_tire.is_empty():
			current_tire = str(driver_data.get("planned_pit_tire", driver_data.get("tire_compound", "")))
	var current_tire_index := tire_options.find(current_tire)
	if current_tire_index < 0:
		current_tire_index = 3 if engine != null and engine.water_level > 10.0 else 0
	opt_tire.select(current_tire_index)
	opt_tire.item_selected.connect(func(selected_index: int):
		if selected_index < tire_options.size():
			if is_red_flag_strategy:
				driver_data["red_flag_tire_compound"] = tire_options[selected_index]
				driver_data["red_flag_strategy_confirmed"] = false
				_refresh_manager_strategy_confirmation_state()
			elif is_pre_race_session:
				driver_data["tire_compound"] = tire_options[selected_index]
				driver_data["pre_race_strategy_confirmed"] = false
				_refresh_manager_strategy_confirmation_state()
			elif is_race_session:
				driver_data["planned_pit_tire"] = tire_options[selected_index]
				if driver_data.get("pit_requested", false) == true:
					driver_data["pit_requested_tire"] = tire_options[selected_index]
				_refresh_manager_strategy_confirmation_state()
			else:
				driver_data["tire_compound"] = tire_options[selected_index]
				if is_practice_session and driver_data.get("practice_queue_pending", false) == true:
					driver_data["practice_requested_tire"] = tire_options[selected_index]
				_refresh_manager_strategy_confirmation_state()
	)
	ch.add_child(opt_tire)
	
	var opt_pace = OptionButton.new()
	opt_pace.name = "OptPace_%d" % driver_index
	opt_pace.add_item(Database.tr_text("RACE_PACE_CONSERVATIVE"), 0)
	opt_pace.add_item(Database.tr_text("RACE_PACE_NORMAL"), 1)
	opt_pace.add_item(Database.tr_text("RACE_PACE_MAX_ATTACK"), 2)
	var current_style := str(driver_data.get("pit_requested_driving_style", driver_data.get("estilo", "Normal"))) \
		if driver_data.get("pit_requested", false) == true else str(driver_data.get("estilo", "Normal"))
	opt_pace.select(0 if current_style == "Conservador" else (2 if current_style in ["Agressivo", "Ataque Máximo"] else 1))
	opt_pace.item_selected.connect(func(selected_index: int):
		var paces := ["Conservador", "Normal", "Agressivo"]
		if selected_index < paces.size():
			if is_race_session and driver_data.get("pit_requested", false) == true:
				driver_data["pit_requested_driving_style"] = paces[selected_index]
			else:
				driver_data["estilo"] = paces[selected_index]
				if is_practice_session and driver_data.get("practice_queue_pending", false) == true:
					driver_data["practice_requested_pace"] = paces[selected_index]
			if is_red_flag_strategy:
				driver_data["red_flag_strategy_confirmed"] = false
				_refresh_manager_strategy_confirmation_state()
			elif is_pre_race_session:
				driver_data["pre_race_strategy_confirmed"] = false
				_refresh_manager_strategy_confirmation_state()
			elif is_race_session:
				_refresh_manager_strategy_confirmation_state()
			elif is_practice_session:
				_refresh_manager_strategy_confirmation_state()
	)
	ch.add_child(opt_pace)
	
	var btn_action = Button.new()
	btn_action.name = "BtnAction_%d" % driver_index
	var is_on_track = ("Pista" in current_status or "Em pista" in current_status or "Hot Lap" in current_status or "Entrada" in current_status)
	var pit_requested: bool = driver_data.get("pit_requested", false) == true
	var driver_in_pit: bool = driver_data.get("is_in_pit", false) == true
	var eliminated := str(driver_data.get("QualiStatus", "")).begins_with("ELIMINADO")
	if is_race_session:
		if is_red_flag_strategy:
			var strategy_confirmed: bool = driver_data.get("red_flag_strategy_confirmed", false) == true
			btn_action.text = Database.tr_text("RACE_STRATEGY_CONFIRMED") if strategy_confirmed else Database.tr_text("RACE_CONFIRM_STRATEGY")
			btn_action.disabled = strategy_confirmed
		elif is_pre_race_session:
			var strategy_confirmed: bool = driver_data.get("pre_race_strategy_confirmed", false) == true
			btn_action.text = Database.tr_text("RACE_CONFIRMED") if strategy_confirmed else Database.tr_text("RACE_CONFIRM_STRATEGY")
			btn_action.disabled = strategy_confirmed
		else:
			btn_action.text = Database.tr_text("RACE_PIT_REQUESTED") if pit_requested else Database.tr_text("RACE_CALL_PIT")
			btn_action.disabled = not is_on_track or driver_in_pit or pit_requested or engine.is_finished() or engine.current_lap >= engine.total_laps - 1
	elif is_practice_session:
		var practice_queued: bool = driver_data.get("practice_queue_pending", false) == true
		btn_action.text = Database.tr_text("RACE_PRACTICE_QUEUED") if practice_queued \
			else (Database.tr_text("RACE_RECALL") if is_on_track else Database.tr_text("RACE_SEND_OUT"))
		btn_action.disabled = practice_queued or driver_data.get("practice_retired", false) == true \
			or engine.is_practice_session_complete()
	else:
		btn_action.text = Database.tr_text("RACE_RECALL") if is_on_track else Database.tr_text("RACE_SEND_OUT")
		var waiting_for_quali_release: bool = not is_on_track and (
			engine.quali_checker_flag
			or driver_data.get("quali_retry_allowed", true) != true
			or float(driver_data.get("timer_state", 0.0)) > 0.0
			or _is_quali_release_queued(driver_data)
		)
		btn_action.disabled = eliminated or waiting_for_quali_release
	btn_action.custom_minimum_size.x = 150
	btn_action.add_theme_font_size_override("font_size", 11)
	var uses_pit_stop_sound := is_on_track and (
		(not is_race_session)
		or (not is_pre_race_session and not is_red_flag_strategy)
	)
	if uses_pit_stop_sound:
		MusicManager.set_pit_stop_button(btn_action)
	
	var idx = driver_index
	btn_action.pressed.connect(func():
		_on_manager_quali_action_pressed(idx, opt_tire.selected, opt_pace.selected)
	)
	ch.add_child(btn_action)
	
	cv.add_child(ch)
	cm.add_child(cv)
	card.add_child(cm)
	return card

func _on_manager_quali_action_pressed(driver_idx: int, tire_sel_idx: int, pace_sel_idx: int) -> void:
	var user_drivers = _get_user_drivers()
	if driver_idx >= user_drivers.size():
		return
	
	var target_driver = user_drivers[driver_idx]
	var target_name = str(target_driver.get("Nome", target_driver.get("nome", "")))
	
	var tires = ["Soft", "Medium", "Hard", "Inter", "Wet"]
	var paces = ["Conservador", "Normal", "Agressivo"]
	
	var chosen_tire = tires[tire_sel_idx] if tire_sel_idx < tires.size() else "Soft"
	var chosen_pace = paces[pace_sel_idx] if pace_sel_idx < paces.size() else "Normal"
	
	if engine != null and engine.pending_red_flag_modal:
		engine.confirm_manager_pre_race_strategy(target_name, chosen_tire, chosen_pace)
		_update_manager_quali_ui_state()
		_update_red_flag_modal_state()
		_update_ui()
	elif engine != null and engine.is_practice_session():
		for driver in engine.active_quali_drivers:
			if str(driver.get("Nome", driver.get("nome", ""))) != target_name:
				continue
			if str(driver.get("practice_state", "Box")) == "Box":
				if not engine.request_practice_driver_release(driver, chosen_tire, chosen_pace):
					engine.race_logs.append(Database.tr_text("RACE_LOG_PRACTICE_RELEASE_UNAVAILABLE"))
			elif engine.request_practice_driver_recall(driver):
				MusicManager.play_pit_stop_sound()
			break
		_update_manager_quali_ui_state()
		_update_ui()
	elif engine != null and engine.is_quali_done():
		if engine.request_manager_pit_stop(target_name, chosen_tire, chosen_pace):
			MusicManager.play_pit_stop_sound()
			_update_manager_quali_ui_state()
			_update_ui()
		else:
			_update_ui()
	elif engine != null and engine.active_quali_drivers != null:
		for d in engine.active_quali_drivers:
			var d_n = str(d.get("Nome", d.get("nome", "")))
			if d_n == target_name:
				var curr_state = str(d.get("quali_state", "Box"))
				if curr_state == "Box":
					if engine.quali_checker_flag or d.get("quali_retry_allowed", true) != true or float(d.get("timer_state", 0.0)) > 0.0 or _is_quali_release_queued(d):
						return
					if not engine.request_quali_driver_release(d, chosen_tire, chosen_pace):
						engine.race_logs.append(Database.tr_text("RACE_LOG_QUALI_RELEASE_UNAVAILABLE"))
				else:
					d["force_in_lap"] = true
					d["estilo"] = chosen_pace
					MusicManager.play_pit_stop_sound()
				break
				
	_update_manager_quali_ui_state()
	_update_ui()

func _get_driver_quali_status(driver_idx: int) -> String:
	var user_drivers = _get_user_drivers()
	if driver_idx >= user_drivers.size():
		return "Box"
	
	var driver_data = user_drivers[driver_idx]
	var driver_name = str(driver_data.get("Nome", driver_data.get("nome", "")))
	
	if engine != null:
		var session_drivers: Array = engine.race_drivers if engine.is_quali_done() else engine.active_quali_drivers
		for d in session_drivers:
			var d_n = str(d.get("Nome", d.get("nome", "")))
			if d_n == driver_name:
				if engine.is_quali_done():
					if d.get("race_finished", false) == true:
						return "Finalizou"
					if _is_driver_in_active_pit_stop(d):
						return "Nos boxes"
					if engine.current_lap == 0 and d.get("is_in_pit", false) == true:
						return "Nos boxes"
					return str(d.get("Status", "Na Pista"))
				if engine.is_practice_session():
					return _get_practice_driver_status(d)
				var quali_state := str(d.get("quali_state", "Box"))
				if quali_state == "Box" and d.get("manager_controlled", false) == true:
					if d.get("quali_queue_pending", false) == true:
						var current_quali_time := engine.quali_time_elapsed + simulation_tick_accumulator
						var release_at := float(d.get("quali_release_at", current_quali_time))
						return "Box (aguardando %.0f s)" % maxf(0.0, release_at - current_quali_time)
					if engine.quali_checker_flag:
						return "Box (sessão encerrada)"
					if d.get("quali_retry_allowed", true) != true:
						return "Box (sem tempo para nova volta)"
					var wait_time := float(d.get("timer_state", 0.0))
					if wait_time > 0.0:
						return "Box (aguardando %.0f s)" % wait_time
				return quali_state
				
	return "Box"

func _get_practice_driver_status(driver: Dictionary) -> String:
	if driver.get("practice_retired", false) == true:
		return "Abandonou (Acidente)"
	var current_time := engine.practice_time_elapsed
	if simulation_running:
		current_time += simulation_tick_accumulator
	if driver.get("practice_queue_pending", false) == true:
		var release_at := float(driver.get("practice_release_at", -1.0))
		var wait_time := maxf(0.0, release_at - current_time) if release_at >= 0.0 else 0.0
		return "Box (aguardando %.0f s)" % wait_time
	if str(driver.get("practice_state", "Box")) == "Box":
		var cooldown := float(driver.get("practice_ai_pit_time_left", 0.0))
		if cooldown > 0.0:
			return "Box (liberação em %.0f s)" % maxf(0.0, cooldown - (simulation_tick_accumulator if simulation_running else 0.0))
	return str(driver.get("practice_state", "Box"))

func _get_practice_session_driver(driver_name: String) -> Dictionary:
	if engine == null or not engine.is_practice_session():
		return {}
	for session_driver in engine.active_quali_drivers:
		if str(session_driver.get("Nome", session_driver.get("nome", ""))) == driver_name:
			return session_driver
	return {}

func _get_driver_status(driver: Dictionary) -> String:
	if engine == null:
		return "Box"
	if engine.is_practice_session():
		return _get_practice_driver_status(driver)
	if engine.is_quali_done():
		if driver.get("race_finished", false) == true:
			return "Finalizou"
		if _is_driver_in_active_pit_stop(driver):
			return "Nos boxes"
		if engine.current_lap == 0 and driver.get("is_in_pit", false) == true:
			return "Nos boxes"
		return str(driver.get("Status", "Na Pista"))
	var quali_status := str(driver.get("QualiStatus", ""))
	if quali_status.begins_with("ELIMINADO"):
		return quali_status
	return str(driver.get("quali_state", "Box"))

func _get_driver_position(target_driver: Dictionary) -> int:
	if engine == null:
		return 0
	var target_name := str(target_driver.get("Nome", target_driver.get("nome", "")))
	if engine.is_practice_session():
		var practice_order := engine.active_quali_drivers.duplicate()
		practice_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var a_progress := float(a.get("practice_progress", 0.0)) \
				+ float(a.get("practice_map_progress_origin", 0.0))
			var b_progress := float(b.get("practice_progress", 0.0)) \
				+ float(b.get("practice_map_progress_origin", 0.0))
			if not is_equal_approx(a_progress, b_progress):
				return a_progress > b_progress
			var a_best := float(a.get("practice_best_lap", 999.0))
			var b_best := float(b.get("practice_best_lap", 999.0))
			if not is_equal_approx(a_best, b_best):
				return a_best < b_best
			return str(a.get("Nome", "")) < str(b.get("Nome", ""))
		)
		for i in range(practice_order.size()):
			if str(practice_order[i].get("Nome", "")) == target_name:
				return i + 1
		return 0
	if engine.is_quali_done():
		var race_order := _get_live_race_order()
		for i in range(race_order.size()):
			if str(race_order[i].get("Nome", "")) == target_name:
				return i + 1
		return 0
	var ranked_drivers: Array = engine.active_quali_drivers.duplicate()
	ranked_drivers.append_array(engine.eliminated_drivers)
	ranked_drivers.sort_custom(func(a, b):
		var time_a := float(a.get("BestQualiTime", 999.0))
		var time_b := float(b.get("BestQualiTime", 999.0))
		if time_a >= 900.0 and time_b >= 900.0:
			return str(a.get("Nome", "")) < str(b.get("Nome", ""))
		if time_a >= 900.0:
			return false
		if time_b >= 900.0:
			return true
		if is_equal_approx(time_a, time_b):
			return str(a.get("Nome", "")) < str(b.get("Nome", ""))
		return time_a < time_b
	)
	for i in range(ranked_drivers.size()):
		if str(ranked_drivers[i].get("Nome", "")) == target_name:
			return i + 1
	return 0

func _get_live_race_order() -> Array:
	var ranked_drivers := engine.race_drivers.duplicate()
	ranked_drivers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_disqualified := str(a.get("Status", "")) == "Desclassificado"
		var b_disqualified := str(b.get("Status", "")) == "Desclassificado"
		if a_disqualified != b_disqualified:
			return not a_disqualified
		var a_finished: bool = a.get("race_finished", false) == true
		var b_finished: bool = b.get("race_finished", false) == true
		if a_finished != b_finished:
			return a_finished
		if a_finished:
			var a_finish_progress := float(a.get("race_finish_progress", a.get("race_progress_total", 0.0)))
			var b_finish_progress := float(b.get("race_finish_progress", b.get("race_progress_total", 0.0)))
			var a_completed_laps := maxi(0, floori(a_finish_progress))
			var b_completed_laps := maxi(0, floori(b_finish_progress))
			if a_completed_laps != b_completed_laps:
				return a_completed_laps > b_completed_laps
			var a_finish_time := float(a.get("finish_time", a.get("TempoTotal", 0.0)))
			var b_finish_time := float(b.get("finish_time", b.get("TempoTotal", 0.0)))
			if not is_equal_approx(a_finish_time, b_finish_time):
				return a_finish_time < b_finish_time
			return a_finish_progress > b_finish_progress
		var a_running := str(a.get("Status", "")) == "Na Pista"
		var b_running := str(b.get("Status", "")) == "Na Pista"
		if a_running != b_running:
			return a_running
		if a_running:
			var a_progress := _get_driver_live_progress(a)
			var b_progress := _get_driver_live_progress(b)
			if not is_equal_approx(a_progress, b_progress):
				return a_progress > b_progress
		var a_retired_lap := int(a.get("retired_lap", 0))
		var b_retired_lap := int(b.get("retired_lap", 0))
		if a_retired_lap != b_retired_lap:
			return a_retired_lap > b_retired_lap
		return str(a.get("Nome", "")) < str(b.get("Nome", ""))
	)
	return ranked_drivers

func _refresh_manager_strategy_confirmation_state() -> void:
	_update_manager_quali_ui_state()
	_update_red_flag_modal_state()
	_update_simulation_button()

func _is_quali_release_queued(driver: Dictionary) -> bool:
	if engine == null or driver.get("quali_queue_pending", false) != true:
		return false
	var current_quali_time := engine.quali_time_elapsed + simulation_tick_accumulator
	return current_quali_time < float(driver.get("quali_release_at", current_quali_time))

func _update_manager_quali_ui_state() -> void:
	var user_drivers = _get_user_drivers()
	var control_containers: Array[Node] = [manager_panel_container, red_flag_window]
	for i in range(user_drivers.size()):
		var st = _get_driver_quali_status(i)
		var driver: Dictionary = user_drivers[i]
		var practice_driver: Dictionary = _get_practice_session_driver(
			str(driver.get("Nome", driver.get("nome", "")))
		)
		var is_on_track = ("Pista" in st or "Em pista" in st or "Hot Lap" in st or "Entrada" in st or "Saída" in st)
		for container in control_containers:
			if not is_instance_valid(container):
				continue
			var btn = container.find_child("BtnAction_%d" % i, true, false)
			var lbl = container.find_child("LblStatus_%d" % i, true, false)
			var position_lbl = container.find_child("LblPosition_%d" % i, true, false)

			if is_instance_valid(btn):
				if engine != null and engine.is_practice_session():
					var practice_queued: bool = practice_driver.get("practice_queue_pending", false) == true
					var practice_state := str(practice_driver.get("practice_state", "Box"))
					var practice_returning := practice_state \
						== "Volta de Entrada"
					var recall_requested := bool(
						practice_driver.get("practice_recall_requested", false)
					)
					if recall_requested:
						btn.text = Database.tr_text("RACE_PIT_REQUESTED")
					elif practice_queued:
						btn.text = Database.tr_text("RACE_PRACTICE_QUEUED")
					else:
						btn.text = Database.tr_text("RACE_RECALL") \
							if is_on_track else Database.tr_text("RACE_SEND_OUT")
					var cooldown_active := int(practice_driver.get("practice_release_count", 0)) > 0 \
						and float(practice_driver.get("practice_ai_pit_time_left", 0.0)) > 0.0
					btn.disabled = practice_driver.is_empty() or practice_queued \
						or practice_driver.get("practice_retired", false) == true \
						or recall_requested or practice_returning \
						or (practice_state == "Box" and cooldown_active) \
						or engine.is_practice_session_complete()
				elif engine != null and engine.is_quali_done():
					var red_flag_strategy := engine.pending_red_flag_modal
					var pre_race := engine.current_lap == 0 and not engine.is_race_running
					var pit_requested: bool = driver.get("pit_requested", false) == true
					var driver_in_pit: bool = driver.get("is_in_pit", false) == true
					if red_flag_strategy:
						var strategy_confirmed: bool = driver.get("red_flag_strategy_confirmed", false) == true
						btn.text = Database.tr_text("RACE_STRATEGY_CONFIRMED") if strategy_confirmed else Database.tr_text("RACE_CONFIRM_STRATEGY")
						btn.disabled = strategy_confirmed
					elif pre_race:
						var strategy_confirmed: bool = driver.get("pre_race_strategy_confirmed", false) == true
						btn.text = Database.tr_text("RACE_CONFIRMED") if strategy_confirmed else Database.tr_text("RACE_CONFIRM_STRATEGY")
						btn.disabled = strategy_confirmed
					else:
						btn.text = Database.tr_text("RACE_PIT_REQUESTED") if pit_requested else Database.tr_text("RACE_CALL_PIT")
						btn.disabled = not is_on_track or driver_in_pit or pit_requested or engine.is_finished() or engine.current_lap >= engine.total_laps - 1
				else:
					btn.text = Database.tr_text("RACE_RECALL") if is_on_track else Database.tr_text("RACE_SEND_OUT")
					var eliminated := str(driver.get("QualiStatus", "")).begins_with("ELIMINADO")
					var waiting_for_quali_release: bool = not is_on_track and engine != null and (
						engine.quali_checker_flag
						or driver.get("quali_retry_allowed", true) != true
						or float(driver.get("timer_state", 0.0)) > 0.0
						or _is_quali_release_queued(driver)
					)
					btn.disabled = eliminated or waiting_for_quali_release
			if is_instance_valid(lbl):
				var translated_status := _translate_race_status(st) \
					if engine != null and engine.is_quali_done() else _translate_quali_status(st)
				lbl.text = Database.tr_text("TEXT_STATUS") + ": " + translated_status
				var status_color := Color("#34d399") if is_on_track else Color("#f87171")
				if engine != null and engine.is_practice_session() \
				and practice_driver.get("practice_queue_pending", false) == true:
					status_color = Color("#f59e0b")
				lbl.add_theme_color_override("font_color", status_color)
			if is_instance_valid(position_lbl):
				position_lbl.text = Database.tr_text("RACE_POSITION") + ": P%d" % _get_driver_position(driver)

func _create_track_condition_bar(title: String, fill_color: Color) -> Dictionary:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)

	var title_label := Label.new()
	title_label.text = title
	title_label.custom_minimum_size.x = 86
	title_label.add_theme_font_size_override("font_size", 11)
	title_label.add_theme_color_override("font_color", fill_color)
	row.add_child(title_label)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 0.0
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size.y = 16
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = fill_color
	fill_style.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill_style)
	var background_style := StyleBoxFlat.new()
	background_style.bg_color = Color("#1e293b")
	background_style.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", background_style)
	row.add_child(bar)

	var value_label := Label.new()
	value_label.text = "0%"
	value_label.custom_minimum_size.x = 38
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override("font_size", 11)
	value_label.add_theme_color_override("font_color", Color("#e2e8f0"))
	row.add_child(value_label)
	return {"container": row, "bar": bar, "value": value_label}

func _get_user_drivers() -> Array:
	var user_team = str(Database.user_team.get("nome", Database.user_team.get("Nome", "")))
	if user_team.is_empty() and not Database.selected_manager_team.is_empty():
		user_team = str(Database.selected_manager_team.get("Nome", Database.selected_manager_team.get("nome", "")))
	if user_team.is_empty() and "player_team" in Database:
		user_team = str(Database.player_team)
	if user_team.is_empty():
		user_team = "Ferrari"
	if engine == null:
		return []

	var session_drivers: Array = engine.race_drivers if engine.is_quali_done() else engine.active_quali_drivers.duplicate()
	if not engine.is_quali_done():
		session_drivers.append_array(engine.eliminated_drivers)

	var drivers_by_name: Dictionary = {}
	for driver in session_drivers:
		if str(driver.get("Equipe", "")).strip_edges().to_lower() != user_team.strip_edges().to_lower():
			continue
		var driver_name := str(driver.get("Nome", driver.get("nome", ""))).strip_edges().to_lower()
		if not driver_name.is_empty():
			drivers_by_name[driver_name] = driver

	var ordered_drivers: Array = []
	var roster: Array = Database.user_team.get("pilotos", [])
	for roster_driver in roster:
		if not roster_driver is Dictionary:
			continue
		var driver_name := str(roster_driver.get("Nome", roster_driver.get("nome", ""))).strip_edges().to_lower()
		if drivers_by_name.has(driver_name):
			ordered_drivers.append(drivers_by_name[driver_name])
			drivers_by_name.erase(driver_name)

	if ordered_drivers.is_empty():
		for driver in session_drivers:
			if str(driver.get("Equipe", "")).strip_edges().to_lower() == user_team.strip_edges().to_lower():
				ordered_drivers.append(driver)
	else:
		var remaining_names: Array = drivers_by_name.keys()
		remaining_names.sort()
		for driver_name in remaining_names:
			ordered_drivers.append(drivers_by_name[driver_name])
	return ordered_drivers

func _get_manager_team_color() -> Color:
	var raw_color: Variant = Database.user_team.get("cor", Database.user_team.get("Cor", null))
	if raw_color == null:
		raw_color = Database.selected_manager_team.get("cor", Database.selected_manager_team.get("Cor", null))
	return _parse_team_color(raw_color, Color("#38bdf8"))

func _add_manager_driver_cell(
	text: String,
	highlight: bool = false,
	tooltip: String = "",
	text_color: Color = Color("#ffffff")
) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.22) if highlight else Color(0.0, 0.0, 0.0, 0.0)
	style.set_border_width_all(1)
	style.border_color = _get_manager_team_color().lerp(Color("#ffffff"), 0.12)
	style.set_corner_radius_all(3)
	style.content_margin_left = 3
	style.content_margin_right = 3
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = 150
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color("#fca5a5") if highlight else text_color)
	row.add_child(label)
	if not tooltip.is_empty():
		row.add_child(_create_penalty_marker(tooltip))
	panel.add_child(row)
	race_grid_node.add_child(panel)

func _create_penalty_marker(tooltip: String) -> Label:
	var marker := Label.new()
	marker.text = "P"
	marker.tooltip_text = tooltip
	marker.mouse_filter = Control.MOUSE_FILTER_STOP
	marker.mouse_entered.connect(_on_penalty_marker_mouse_entered)
	marker.mouse_exited.connect(_on_penalty_marker_mouse_exited)
	marker.add_theme_font_size_override("font_size", 12)
	marker.add_theme_color_override("font_color", Color("#ef4444"))
	return marker

func _on_penalty_marker_mouse_entered() -> void:
	is_hovering_penalty_marker = true

func _on_penalty_marker_mouse_exited() -> void:
	is_hovering_penalty_marker = false

func _get_driver_penalty_tooltip(driver: Dictionary) -> String:
	var descriptions: Array[String] = []
	for penalty in driver.get("penalties", []):
		if str(penalty.get("status", "pending")) != "pending":
			continue
		descriptions.append(str(penalty.get("description", "Penalidade")))
	return "\n".join(descriptions)

func _add_race_driver_cell(driver: Dictionary, text_color: Color) -> void:
	var tooltip := _get_driver_penalty_tooltip(driver)
	if tooltip.is_empty():
		_add_cell(str(driver.get("Nome", "")), text_color)
		return

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var name_label := Label.new()
	name_label.text = str(driver.get("Nome", ""))
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", text_color)
	row.add_child(name_label)
	row.add_child(_create_penalty_marker(tooltip))
	race_grid_node.add_child(row)

func _set_speed_mode(speed: float) -> void:
	simulation_speed = speed

func handle_keyboard_shortcut(event: InputEventKey) -> bool:
	if engine == null:
		return false
	if event.keycode == KEY_SPACE and event.pressed and not event.echo:
		_on_btn_start_pressed()
		return true
	if event.keycode == KEY_N:
		return _handle_manager_driver_shortcut(0)
	if event.keycode == KEY_M:
		return _handle_manager_driver_shortcut(1)
	if event.keycode == KEY_KP_ADD \
	or (event.physical_keycode == KEY_EQUAL and event.shift_pressed):
		_adjust_simulation_speed(1)
		return true
	if event.keycode == KEY_KP_SUBTRACT or event.physical_keycode == KEY_MINUS:
		_adjust_simulation_speed(-1)
		return true
	return false

func _handle_manager_driver_shortcut(driver_index: int) -> bool:
	if str(Database.game_mode) != "manager" or engine == null:
		return false
	if engine.is_quali_done() and engine.current_lap == 0 and not engine.is_race_running \
	and not engine.pending_red_flag_modal:
		return false
	var user_drivers := _get_user_drivers()
	if driver_index >= user_drivers.size():
		return false
	var tire_index := 0
	var pace_index := 1
	var tire_picker := find_child("OptTire_%d" % driver_index, true, false)
	if tire_picker is OptionButton:
		tire_index = tire_picker.selected
	var pace_picker := find_child("OptPace_%d" % driver_index, true, false)
	if pace_picker is OptionButton:
		pace_index = pace_picker.selected
	_on_manager_quali_action_pressed(driver_index, tire_index, pace_index)
	return true

func _adjust_simulation_speed(direction: int) -> void:
	var current_index := 0
	for index in range(SIMULATION_SPEED_MODES.size()):
		if is_equal_approx(simulation_speed, SIMULATION_SPEED_MODES[index]):
			current_index = index
			break
	current_index = clampi(current_index + direction, 0, SIMULATION_SPEED_MODES.size() - 1)
	_set_speed_mode(SIMULATION_SPEED_MODES[current_index])

func _get_effective_simulation_speed() -> float:
	if Database.reduce_speed_on_sc and engine != null \
	and str(engine.safety_car_status) in ["SC", "VSC"]:
		return 1.0
	return simulation_speed

func _skip_to_end_of_session() -> void:
	if engine != null and engine.is_practice_session():
		engine.start_practice_session()
		engine.process_practice_tick(
			RaceEngine.PRACTICE_SESSION_DURATION_SECONDS - engine.practice_time_elapsed
		)
		simulation_running = false
		simulation_tick_accumulator = 0.0
		_update_ui()
		_update_simulation_button()
	elif engine != null and not engine.is_quali_done():
		engine.skip_to_end_of_quali_session()
		simulation_tick_accumulator = 0.0
		race_lap_elapsed = 0.0
		simulation_running = false
		_update_simulation_button()
		_update_ui()
		_update_simulation_button()
	elif engine != null and not engine.is_finished():
		simulation_running = false
		_update_simulation_button()
		var processed_laps := 0
		var max_laps := engine.total_laps - engine.current_lap
		while not engine.is_finished() and processed_laps < max_laps:
			var lap_before := engine.current_lap
			var res = engine.process_lap()
			if res.get("red_flag", false):
				if Database.game_mode == "manager":
					_show_red_flag_modal()
					break
				if not engine.resolve_red_flag_restart():
					break
				_initialize_race_grid_driver_snapshots()
			if res.get("awaiting_manager_pit", false) or engine.current_lap == lap_before:
				break
			processed_laps += 1
			if processed_laps % 4 == 0:
				_update_ui()
				await get_tree().process_frame
		simulation_tick_accumulator = 0.0
		race_lap_elapsed = 0.0
		var leader_total_time := INF
		for driver in engine.race_drivers:
			if str(driver.get("Status", "")) == "Na Pista":
				leader_total_time = minf(
					leader_total_time,
					float(driver.get("TempoTotal", 0.0))
				)
		if is_inf(leader_total_time):
			leader_total_time = 0.0
		engine.race_checkered_flag_active = true
		for driver in engine.race_drivers:
			var driver_name := str(driver.get("Nome", ""))
			if str(driver.get("Status", "")) == "Na Pista" \
			and engine.current_lap >= engine.total_laps \
			and not engine.pending_red_flag_modal:
				var lap_duration := _get_driver_lap_duration(driver, race_lap_duration)
				var time_gap := maxf(
					0.0,
					float(driver.get("TempoTotal", 0.0)) - leader_total_time
				)
				var current_progress := maxf(
					0.0,
					float(engine.total_laps) - time_gap / lap_duration
				)
				var finish_progress := float(engine.total_laps) \
					if is_equal_approx(time_gap, 0.0) \
					else float(floori(current_progress) + 1)
				var finish_time := leader_total_time \
					+ maxf(0.0, finish_progress - current_progress) * lap_duration
				driver["race_progress_total"] = finish_progress
				driver["progress_acumulado"] = finish_progress
				var classification_progress := minf(current_progress, float(engine.total_laps))
				driver["completed_laps"] = mini(floori(classification_progress), engine.total_laps)
				driver["race_finish_progress"] = classification_progress
				driver["race_checkered_classification_progress"] = classification_progress
				driver["race_finished"] = true
				driver["Status"] = "Finalizou"
				driver["finish_time"] = finish_time
				driver["TempoTotal"] = finish_time
				engine._apply_unserved_penalties_to_driver(driver)
			race_grid_driver_snapshots[driver_name] = driver.duplicate(true)
		if engine.current_lap >= engine.total_laps and not engine.pending_red_flag_modal:
			engine.finish_race()
		race_driver_next_crossing_times.clear()
		race_grid_refresh_pending = true
		_update_simulation_button()
		_update_ui()

func _on_btn_start_pressed() -> void:
	if engine != null and engine.is_finished():
		_finish_race_and_advance()
		return

	if engine != null and engine.is_practice_session_complete():
		if engine.advance_practice_session():
			engine.start_practice_session()
			simulation_tick_accumulator = 0.0
			race_lap_elapsed = 0.0
			simulation_running = true
			_update_ui()
			_update_simulation_button()
		return

	if engine != null and engine.is_quali_done() and engine.current_lap == 0 \
	and str(Database.game_mode) == "manager" \
	and not engine.are_manager_pre_race_strategies_confirmed():
		engine.pit_logs.append("⚠️ Confirme a estratégia dos dois pilotos antes de iniciar a corrida.")
		_update_ui()
		return

	if engine != null and engine.pending_red_flag_modal:
		if Database.game_mode == "manager":
			_show_red_flag_modal()
			return
		if not engine.resolve_red_flag_restart():
			return
		_initialize_race_grid_driver_snapshots()
		race_grid_refresh_pending = true

	simulation_running = not simulation_running
	if simulation_running and engine != null and engine.is_practice_session():
		engine.start_practice_session()
	if simulation_running and engine != null and engine.is_quali_done():
		if not engine.is_race_running:
			race_lap_elapsed = 0.0
			simulation_tick_accumulator = 0.0
			race_grid_refresh_pending = true
			race_lap_duration = engine._get_base_track_lap_time()
			if engine.current_lap == 0:
				for driver in engine.race_drivers:
					if str(driver.get("Status", "")) == "Na Pista":
						driver["is_in_pit"] = false
						driver["has_left_pits"] = true
			for driver in engine.race_drivers:
				if int(driver.get("grid_start_pos", 0)) == 1 \
				and str(driver.get("Status", "")) == "Na Pista":
					race_lap_duration = _get_driver_lap_duration(driver, race_lap_duration)
					break
		if race_driver_next_crossing_times.is_empty():
			_initialize_race_grid_driver_snapshots()
		engine.is_race_running = true
	_update_simulation_button()

func _update_simulation_button() -> void:
	if not is_instance_valid(btn_start) or engine == null:
		return
	btn_start.disabled = false
	if engine.is_finished():
		btn_start.text = Database.tr_text("RACE_FINISH_ADVANCE")
	elif engine.is_practice_session_complete():
		var next_phase_index := RaceEngine.PRACTICE_PHASES.find(engine.quali_phase) + 1
		var next_key := "RACE_PRACTICE_START_QUALI" \
			if next_phase_index >= RaceEngine.PRACTICE_PHASES.size() \
			else "RACE_PRACTICE_NEXT_SESSION"
		btn_start.text = Database.tr_text(next_key)
	elif engine.pending_red_flag_modal:
		btn_start.text = Database.tr_text("RACE_RESTART_STRATEGY")
	elif engine.is_quali_done() and engine.current_lap == 0 \
	and str(Database.game_mode) == "manager" \
	and not engine.are_manager_pre_race_strategies_confirmed():
		btn_start.text = Database.tr_text("RACE_CONFIRM_REQUIRED")
		btn_start.disabled = true
	else:
		btn_start.text = Database.tr_text("RACE_PAUSE") if simulation_running else Database.tr_text("RACE_CONTINUE")
		btn_start.disabled = false

func _show_red_flag_modal() -> void:
	if Database.game_mode != "manager" or engine == null or not engine.pending_red_flag_modal:
		return
	if is_instance_valid(red_flag_window):
		return

	simulation_running = false
	_update_simulation_button()

	red_flag_window = Window.new()
	red_flag_window.name = "RedFlagStrategyWindow"
	red_flag_window.title = Database.tr_text("RACE_RED_FLAG_TITLE")
	red_flag_window.size = Vector2i(760, 560)
	red_flag_window.exclusive = true
	red_flag_window.close_requested.connect(func():
		red_flag_window.hide()
		red_flag_window.queue_free()
		red_flag_window = null
	)
	add_child(red_flag_window)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)

	var title := Label.new()
	title.text = Database.tr_text("RACE_RED_FLAG_DESC")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 16)
	content.add_child(title)
	_build_manager_qualifying_controls(content)

	var restart_button := Button.new()
	restart_button.name = "BtnRedFlagRestart"
	restart_button.text = Database.tr_text("RACE_RED_FLAG_RESTART")
	restart_button.custom_minimum_size.y = 42
	restart_button.pressed.connect(func():
		if not engine.resolve_red_flag_restart():
			return
		_initialize_race_grid_driver_snapshots()
		race_grid_refresh_pending = true
		red_flag_window.hide()
		red_flag_window.queue_free()
		red_flag_window = null
		race_lap_elapsed = 0.0
		_update_simulation_button()
		_update_ui()
	)
	content.add_child(restart_button)

	margin.add_child(content)
	red_flag_window.add_child(margin)
	red_flag_window.popup_centered()
	_update_red_flag_modal_state()

func _update_red_flag_modal_state() -> void:
	if not is_instance_valid(red_flag_window) or engine == null:
		return
	var restart_button := red_flag_window.find_child("BtnRedFlagRestart", true, false) as Button
	if is_instance_valid(restart_button):
		restart_button.disabled = not engine.are_manager_red_flag_strategies_confirmed()

func _update_ui() -> void:
	if engine == null:
		if Database.active_engine != null:
			engine = Database.active_engine
		else:
			return

	var current_gp_idx = clamp(Database.current_gp - 1, 0, Database.tracks.size() - 1)
	var current_track = Database.tracks[current_gp_idx]
	
	var flag_text = Database.tr_text("FLAG_NORMAL")
	var flag_color = Color("#22c55e")
	var has_active_flag := false

	if "safety_car_status" in engine:
		match engine.safety_car_status:
			"SC":
				flag_text = Database.tr_text("FLAG_SC")
				flag_color = Color("#ef4444")
				has_active_flag = true
			"VSC":
				flag_text = Database.tr_text("FLAG_VSC")
				flag_color = Color("#f59e0b")
				has_active_flag = true
			"YELLOW":
				flag_text = Database.tr_text("FLAG_YELLOW")
				flag_color = Color("#facc15")
				has_active_flag = true
			"RED_FLAG":
				flag_text = Database.tr_text("FLAG_RED")
				flag_color = Color("#ef4444")
				has_active_flag = true

	var weather_state = "☀️ Ensolarado"
	if engine != null and "weather_state" in engine:
		weather_state = str(engine.weather_state)
	weather_lbl.text = weather_state
	weather_lbl.add_theme_color_override("font_color", flag_color if has_active_flag else Color("#38bdf8"))
	if is_instance_valid(water_bar):
		water_bar.value = engine.water_level
		water_value_label.text = "%d%%" % int(round(engine.water_level))
	if is_instance_valid(grip_bar):
		grip_bar.value = engine.track_grip
		grip_value_label.text = "%d%%" % int(round(engine.track_grip))

	_update_safety_banner()
	if is_instance_valid(track_map_panel):
		track_map_panel.visible = true

	if engine.is_practice_session():
		race_grid_node.columns = 9
		_update_session_clock()
		_render_practice_grid()
	elif not engine.is_quali_done():
		race_grid_node.columns = 9
		_update_session_clock()
		_render_quali_grid()
	else:
		race_grid_node.columns = 10
		_update_session_clock()
		if not is_hovering_penalty_marker and race_grid_refresh_pending:
			_render_race_grid()
			race_grid_refresh_pending = false
		
	if "race_logs" in engine:
		displayed_race_log_count = _append_new_log_entries(
			log_text_node,
			engine.race_logs,
			displayed_race_log_count
		)
	if "pit_logs" in engine:
		displayed_pit_log_count = _append_new_log_entries(
			pit_log_text_node,
			engine.pit_logs,
			displayed_pit_log_count
		)
	if "penalty_logs" in engine:
		displayed_penalty_log_count = _append_new_log_entries(
			penalty_log_text_node,
			engine.penalty_logs,
			displayed_penalty_log_count
		)

	var is_mgr = true
	if "game_mode" in Database:
		is_mgr = str(Database.game_mode) == "manager"
	if "is_manager_mode" in Database:
		is_mgr = is_mgr or (Database.is_manager_mode == true)

	if is_mgr:
		var race_session := engine.is_quali_done()
		var pre_race_session := race_session and engine.current_lap == 0
		var team_orders_available := is_instance_valid(manager_panel_container) \
			and race_session and not engine.is_finished()
		for panel in [manager_panel_container]:
			if not is_instance_valid(panel):
				continue
			var panel_matches_session: bool = panel.has_meta("manager_race_session") \
			and panel.get_meta("manager_race_session") == race_session \
			and panel.get_meta("manager_pre_race_session") == pre_race_session \
			and panel.get_meta("manager_practice_session") == engine.is_practice_session() \
			and panel.has_meta("manager_team_orders_available") \
			and panel.get_meta("manager_team_orders_available") == team_orders_available
			if panel.get_child_count() == 0 \
			or not panel_matches_session:
				_build_manager_qualifying_controls(panel)
				panel.set_meta("manager_race_session", race_session)
				panel.set_meta("manager_pre_race_session", pre_race_session)
				panel.set_meta("manager_practice_session", engine.is_practice_session())
		_update_manager_quali_ui_state()
	_update_simulation_button()

func _append_new_log_entries(label: RichTextLabel, entries: Array, displayed_count: int) -> int:
	if entries.size() < displayed_count:
		label.clear()
		displayed_count = 0
	for index in range(displayed_count, entries.size()):
		label.append_text(str(entries[index]) + "\n")
	return entries.size()

func _update_safety_banner() -> void:
	if not is_instance_valid(banner_container) or not is_instance_valid(banner_label) or engine == null:
		return

	var status := str(engine.get("safety_car_status"))
	if is_instance_valid(track_map_renderer):
		var flag_texture: Texture2D
		if engine.is_quali_done() or engine.is_practice_session():
			match status:
				"RED_FLAG":
					flag_texture = RED_FLAG_ICON
				"SC", "VSC":
					flag_texture = YELLOW_FLAGS_ICON
		track_map_renderer.set_flag_texture(flag_texture)
	var banner_text := ""
	var banner_color := Color("#facc15")
	if engine.is_quali_done() or engine.is_practice_session():
		match status:
			"SC":
				banner_text = Database.tr_text("RACE_SC_BANNER")
				banner_color = Color("#ef4444")
			"VSC":
				banner_text = Database.tr_text("RACE_VSC_BANNER")
				banner_color = Color("#f59e0b")
			"YELLOW":
				banner_text = Database.tr_text("RACE_YELLOW_BANNER")
			"RED_FLAG":
				banner_text = Database.tr_text(
					"RACE_PRACTICE_RED_BANNER" if engine.is_practice_session() else "RACE_RED_BANNER"
				)
				banner_color = Color("#ef4444")
	elif status == "YELLOW":
		banner_text = Database.tr_text("RACE_YELLOW_BANNER")

	banner_container.visible = not banner_text.is_empty()
	if not banner_text.is_empty():
		banner_label.text = banner_text
		banner_label.add_theme_color_override("font_color", banner_color)

func _update_session_clock() -> void:
	if engine == null or not is_instance_valid(top_title):
		return
	var current_gp_idx := clampi(Database.current_gp - 1, 0, Database.tracks.size() - 1)
	var track_name := str(Database.tracks[current_gp_idx].get("Nome", ""))
	if engine.is_practice_session():
		var remaining_practice := maxf(
			0.0,
			RaceEngine.PRACTICE_SESSION_DURATION_SECONDS - engine.practice_time_elapsed
		)
		var practice_phase_label := Database.tr_text(
			"RACE_PRACTICE_" + engine.quali_phase
		)
		top_title.text = Database.tr_text("RACE_TITLE_PRACTICE_CLOCK") % [
			practice_phase_label,
			Database.current_gp,
			track_name,
			engine.format_session_clock(remaining_practice)
		]
	elif not engine.is_quali_done():
		var limit := float(engine.quali_durations.get(engine.quali_phase, 1080.0))
		var remaining := maxf(0.0, limit - engine.quali_time_elapsed)
		var clock_text := engine.format_session_clock(remaining)
		if engine.quali_checker_flag:
			clock_text = Database.tr_text("RACE_WAITING_FINAL_LAPS")
		top_title.text = Database.tr_text("RACE_TITLE_QUALI_CLOCK") % [
			engine.quali_phase, Database.current_gp, track_name, clock_text
		]
	else:
		top_title.text = Database.tr_text("RACE_TITLE_LAP") % [
			Database.current_gp, track_name,
			engine.total_laps if engine.is_finished() else mini(engine.total_laps, engine.current_lap + 1),
			engine.total_laps
		]

func _render_quali_grid() -> void:
	for c in race_grid_node.get_children():
		race_grid_node.remove_child(c)
		c.queue_free()

	_add_grid_header(Database.tr_text("COL_POS"), 40)
	_add_grid_header(Database.tr_text("COL_DRIVER"), 140)
	_add_grid_header(Database.tr_text("COL_TEAM"), 100)
	_add_grid_header(Database.tr_text("PRESEASON_TIRE"), 60)
	_add_grid_header(Database.tr_text("COL_STATUS"), 90)
	_add_grid_header(Database.tr_text("RACE_SECTORS"), 80)
	_add_grid_header(Database.tr_text("PRESEASON_BEST_LAP"), 100)
	_add_grid_header(Database.tr_text("PRESEASON_LAST_LAP"), 90)
	_add_grid_header(Database.tr_text("RACE_SITUATION"), 110)

	var pos = 1
	var list: Array = []
	var current_actives = engine.active_quali_drivers.duplicate()
	
	current_actives.sort_custom(func(a, b):
		var time_a = float(a.get("BestQualiTime", 999.0))
		var time_b = float(b.get("BestQualiTime", 999.0))
		if time_a >= 900.0 and time_b >= 900.0:
			return str(a.get("Nome", "")) < str(b.get("Nome", ""))
		if time_a < 900.0 and time_b >= 900.0:
			return true
		if time_a >= 900.0 and time_b < 900.0:
			return false
		if is_equal_approx(time_a, time_b):
			return str(a.get("Nome", "")) < str(b.get("Nome", ""))
		return time_a < time_b
	)

	for act in current_actives:
		list.append(act)
	for elim in engine.eliminated_drivers:
		list.append(elim)
	
	var active_sorted: Array = current_actives.duplicate()
	var elimination_zone_names: Dictionary = {}
	if engine.quali_phase in ["Q1", "Q2"]:
		for i in range(maxi(0, active_sorted.size() - 7), active_sorted.size()):
			elimination_zone_names[str(active_sorted[i].get("Nome", ""))] = true

	for d in list:
		var is_eliminated = str(d.get("QualiStatus", "")).begins_with("ELIMINADO")
		var is_in_danger_zone := not is_eliminated and elimination_zone_names.has(str(d.get("Nome", "")))

		var row_color = Color("#f87171") if (is_in_danger_zone or is_eliminated) else Color("#ffffff")

		_add_cell("P" + str(pos), row_color, is_in_danger_zone or is_eliminated)
		var driver_name := str(d.get("Nome", ""))
		if _is_manager_team_driver(d):
			_add_manager_driver_cell(driver_name, is_in_danger_zone or is_eliminated)
		else:
			_add_cell(driver_name, row_color, is_in_danger_zone or is_eliminated)
		_add_cell(str(d.get("Equipe", "")), row_color, is_in_danger_zone or is_eliminated)
		
		var compound = str(d.get("tire_compound", "Soft"))
		_add_cell(_translate_tire_compound(compound), _get_compound_color(compound), is_in_danger_zone or is_eliminated)
		
		var state_text = str(d.get("quali_state", "Box"))
		_add_cell(_translate_quali_status(state_text), Color("#94a3b8") if state_text == "Box" else Color("#eab308"), is_in_danger_zone or is_eliminated)
		
		var sec_colors = d.get("sector_colors", {"s1": "⬜", "s2": "⬜", "s3": "⬜"})
		var sectors_str = "%s %s %s" % [sec_colors.get("s1", "⬜"), sec_colors.get("s2", "⬜"), sec_colors.get("s3", "⬜")]
		_add_cell(sectors_str, Color("#ffffff"), is_in_danger_zone or is_eliminated)
		
		var best_t = float(d.get("BestQualiTime", 999.0))
		var best_str = engine.format_time_f1(best_t) if best_t < 900.0 else "--:--.---"
		_add_cell(best_str, Color("#22c55e") if best_t < 900.0 else Color("#ffffff"), is_in_danger_zone or is_eliminated)
		
		var last_t = float(d.get("LastLapTime", 999.0))
		var last_str = engine.format_time_f1(last_t) if last_t < 900.0 else "--:--.---"
		_add_cell(last_str, Color("#ffffff"), is_in_danger_zone or is_eliminated)
		
		var danger_str = Database.tr_text("RACE_ELIMINATION_ZONE") if is_in_danger_zone else (Database.tr_text("RACE_ELIMINATED") + str(d.get("QualiStatus", "")).trim_prefix("ELIMINADO") if is_eliminated else Database.tr_text("RACE_QUALIFIED"))
		var danger_color = Color("#ef4444") if (is_in_danger_zone or is_eliminated) else Color("#22c55e")
		_add_cell(danger_str, danger_color, is_in_danger_zone or is_eliminated)

		pos += 1

func _render_practice_grid() -> void:
	for child in race_grid_node.get_children():
		race_grid_node.remove_child(child)
		child.queue_free()

	_add_grid_header(Database.tr_text("COL_POS"), 40)
	_add_grid_header(Database.tr_text("COL_DRIVER"), 140)
	_add_grid_header(Database.tr_text("COL_TEAM"), 100)
	_add_grid_header(Database.tr_text("PRESEASON_TIRE"), 175)
	_add_grid_header(Database.tr_text("COL_STATUS"), 90)
	_add_grid_header(Database.tr_text("RACE_SECTORS"), 80)
	_add_grid_header(Database.tr_text("PRESEASON_BEST_LAP"), 105)
	_add_grid_header(Database.tr_text("PRESEASON_LAST_LAP"), 95)
	_add_grid_header(Database.tr_text("RACE_PRACTICE_LAPS"), 70)

	var drivers: Array = engine.active_quali_drivers.duplicate()
	drivers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_time := float(a.get("practice_best_lap", 999.0))
		var b_time := float(b.get("practice_best_lap", 999.0))
		if is_equal_approx(a_time, b_time):
			return str(a.get("Nome", "")) < str(b.get("Nome", ""))
		return a_time < b_time
	)
	var fastest_time := 999.0
	for driver in drivers:
		var best_time := float(driver.get("practice_best_lap", 999.0))
		if best_time >= 30.0:
			fastest_time = minf(fastest_time, best_time)

	for position in range(drivers.size()):
		var driver: Dictionary = drivers[position]
		var is_retired: bool = driver.get("practice_retired", false) == true
		var row_color := Color("#64748b") if is_retired else Color("#ffffff")
		var best_time := float(driver.get("practice_best_lap", 999.0))
		var last_time := float(driver.get("practice_last_lap", 999.0))
		var tire_compound := str(driver.get("tire_compound", "Medium"))
		var practice_tire_wear := clampi(
			roundi(float(driver.get("practice_tire_wear", 100.0))),
			0,
			100
		)
		_add_cell("P%d" % (position + 1), row_color)
		var driver_name := str(driver.get("Nome", ""))
		if _is_manager_team_driver(driver):
			_add_manager_driver_cell(driver_name, is_retired)
		else:
			_add_cell(driver_name, row_color)
		_add_cell(str(driver.get("Equipe", "")), row_color)
		_add_cell(
			"%s %d%%" % [_translate_tire_compound(tire_compound), practice_tire_wear],
			_get_compound_color(tire_compound)
		)
		var practice_state := str(driver.get("practice_state", "Box"))
		var status_key := "RACE_PRACTICE_RETIRED" if is_retired else (
			"RACE_PRACTICE_QUEUED" if driver.get("practice_queue_pending", false) == true
			else (
				"RACE_STATUS_EXIT_LAP" if practice_state == "Volta de Saída"
				else ("RACE_STATUS_ENTRY_LAP" if practice_state == "Volta de Entrada"
				else ("RACE_STATUS_ON_TRACK" if practice_state == "Em pista" else "RACE_STATUS_IN_PITS"))
			)
		)
		_add_cell(
			Database.tr_text(status_key),
			Color("#ef4444") if is_retired else Color("#22c55e")
		)
		var sectors: Dictionary = driver.get("practice_last_sectors", {})
		var sectors_text := "--"
		if int(driver.get("practice_laps", 0)) > 0:
			sectors_text = "%.3f  %.3f  %.3f" % [
				float(sectors.get("s1", 0.0)),
				float(sectors.get("s2", 0.0)),
				float(sectors.get("s3", 0.0))
			]
		_add_cell(sectors_text, row_color)
		_add_cell(
			engine.format_time_f1(best_time) if best_time < 900.0 else "--:--.---",
			Color("#22c55e") if best_time == fastest_time else row_color
		)
		_add_cell(
			engine.format_time_f1(last_time) if last_time < 900.0 else "--:--.---",
			row_color
		)
		_add_cell(str(int(driver.get("practice_laps", 0))), Color("#38bdf8"))

func _render_race_grid() -> void:
	for c in race_grid_node.get_children():
		race_grid_node.remove_child(c)
		c.queue_free()

	_add_grid_header(Database.tr_text("COL_POS"), 40)
	_add_grid_header(Database.tr_text("COL_DRIVER"), 150)
	_add_grid_header(Database.tr_text("COL_TEAM"), 110)
	_add_grid_header(Database.tr_text("RACE_TIRE_WEAR"), 140)
	_add_grid_header(Database.tr_text("RACE_STOPS"), 70)
	_add_grid_header(Database.tr_text("COL_STATUS"), 90)
	_add_grid_header(Database.tr_text("RACE_SECTORS"), 80)
	_add_grid_header("GAP", 70)
	_add_grid_header(Database.tr_text("PRESEASON_LAST_LAP"), 100)
	_add_grid_header(Database.tr_text("RACE_POSITIONS_GAINED"), 120)
		
	var pos = 1
	var leader: Dictionary = {}
	for driver in engine.race_drivers:
		if str(driver.get("Status", "")) == "Na Pista" and (
			leader.is_empty()
			or _get_driver_live_progress(driver) > _get_driver_live_progress(leader)
		):
			leader = driver
	if leader.is_empty() and not engine.race_drivers.is_empty():
		leader = engine.race_drivers[0]
	var leader_lap_duration := _get_driver_lap_duration(leader, race_lap_duration)

	var display_drivers := _get_live_race_order()

	for live_driver in display_drivers:
		var driver_name := str(live_driver.get("Nome", ""))
		var d: Dictionary = race_grid_driver_snapshots.get(
			driver_name,
			live_driver
		)
		var is_pit := _is_driver_in_active_pit_stop(live_driver)
		var has_finished: bool = live_driver.get("race_finished", false) == true
		var driver_status := "Finalizou" if has_finished else str(
			live_driver.get("Status", d.get("Status", "Na Pista"))
		)
		
		var text_color = Color("#ffffff")
		if is_pit:
			text_color = Color("#f97316")
		elif driver_status != "Na Pista" and not has_finished:
			text_color = Color("#ef4444")
			
		_add_cell("P" + str(pos), text_color)
		var race_driver_name := str(d["Nome"])
		if _is_manager_team_driver(d):
			_add_manager_driver_cell(
				race_driver_name,
				false,
				_get_driver_penalty_tooltip(d),
				text_color
			)
		else:
			_add_race_driver_cell(d, text_color)
		_add_cell(str(d.get("Equipe", "")), text_color)
		
		var compound := str(d.get(
			"map_pit_previous_tire_compound",
			d.get("tire_compound", "Medium")
		)) if is_pit else str(d.get("tire_compound", "Medium"))
		var wear_val := int(d.get(
			"map_pit_previous_tire_wear",
			d.get("tire_wear", 100)
		)) if is_pit else int(d.get("tire_wear", 100))
		_add_cell(_translate_tire_compound(compound) + " (" + str(wear_val) + "%)", _get_compound_color(compound) if not is_pit else Color("#f97316"))
		
		var pits = int(d.get("pit_stops", 0))
		_add_cell(Database.tr_text("RACE_PIT_COUNT") % pits, text_color)
		
		if driver_status.begins_with("Abandonou") or driver_status == "Desclassificado":
			_add_cell(Database.tr_text("RACE_OUT"), Color("#ef4444"))
		elif has_finished:
			_add_cell(Database.tr_text("RACE_STATUS_FINISHED"), Color("#94a3b8"))
		elif is_pit:
			_add_cell(Database.tr_text("RACE_IN_PIT"), Color("#f97316"))
		else:
			_add_cell("🟢 " + Database.tr_text("RACE_STATUS_ON_TRACK"), Color("#22c55e"))
			
		var sec_colors = d.get("sector_colors", {"s1": "⬜", "s2": "⬜", "s3": "⬜"})
		var sectors_str = "%s %s %s" % [sec_colors.get("s1", "⬜"), sec_colors.get("s2", "⬜"), sec_colors.get("s3", "⬜")]
		_add_cell(sectors_str, text_color)
		
		if driver_status != "Na Pista":
			_add_cell(_translate_race_status(driver_status), Color("#94a3b8") if has_finished else Color("#ef4444"))
		elif pos == 1:
			_add_cell(Database.tr_text("RACE_LEADER"), Color("#22c55e"))
		else:
			var diff := _get_driver_live_gap(live_driver, leader)
			_add_cell(_format_driver_live_gap(diff, leader_lap_duration), text_color)
			
		var last_t = float(d.get("race_last_lap_time", d.get("LastLapTime", 999.0)))
		var last_str := "--:--.---"
		if engine.current_lap > 0 and last_t < 900.0:
			last_str = engine.format_time_f1(last_t)
		_add_cell(last_str, text_color)
		
		var start_pos = int(d.get("grid_start_pos", pos))
		var pos_diff = start_pos - pos
		var diff_str = str(pos_diff) if pos_diff <= 0 else "+" + str(pos_diff)
		var diff_color = Color("#22c55e") if pos_diff > 0 else (Color("#ef4444") if pos_diff < 0 else Color("#94a3b8"))
		_add_cell(diff_str, diff_color)

		pos += 1

func _add_grid_header(text: String, min_w: float) -> void:
	var lbl = Label.new()
	lbl.text = text
	lbl.custom_minimum_size.x = min_w
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("#ef4444"))
	race_grid_node.add_child(lbl)

func _add_cell(text: String, color: Color = Color("#ffffff"), highlight: bool = false) -> void:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", color)
	if highlight:
		var panel := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.55, 0.1, 0.1, 0.24)
		style.set_corner_radius_all(2)
		panel.add_theme_stylebox_override("panel", style)
		panel.add_child(lbl)
		race_grid_node.add_child(panel)
	else:
		race_grid_node.add_child(lbl)

func _is_manager_team_driver(driver: Dictionary) -> bool:
	if str(Database.game_mode) != "manager":
		return false
	var team_name := str(Database.user_team.get("nome", Database.user_team.get("Nome", "")))
	if team_name.is_empty():
		team_name = str(Database.selected_manager_team.get("Nome", Database.selected_manager_team.get("nome", "")))
	if team_name.is_empty():
		team_name = "Ferrari"
	return str(driver.get("Equipe", "")).strip_edges().to_lower() == team_name.strip_edges().to_lower()

func _get_compound_color(compound: String) -> Color:
	match compound.to_upper():
		"SOFT", "S": return Color("#ef4444")
		"MEDIUM", "M": return Color("#facc15")
		"HARD", "H": return Color("#ffffff")
		"INTER", "I": return Color("#22c55e")
		"WET", "W": return Color("0e63c3ff")
		_: return Color("#94a3b8")

func _finish_race_and_advance() -> void:
	if race_finish_handled:
		return
	race_finish_handled = true
	if is_instance_valid(btn_start):
		btn_start.disabled = true
	if engine != null:
		var standings = engine.race_drivers.duplicate(true)
		Database.record_completed_race(standings)
		if Database.bankruptcy_alert_emitted:
			return
		Database.process_post_race_morale_and_respect(standings)
		Database.process_ai_team_upgrades()
		Database.process_mid_season_renewals()
		Database.active_engine = null
		Database.active_engine_state.clear()
		
	if Database.current_gp >= Database.tracks.size():
		var summary_view = preload("res://views/season_summary_view.gd").new()
		summary_view.open_summary(self, Database.get_season_summary(), func():
			Database.end_season_and_advance_year()
			if not Database.save_auto_save():
				push_error("Não foi possível salvar automaticamente após o fim da corrida.")
			_continue_to_next_season()
		)
	else:
		Database.current_gp += 1
		Database.race_finished = false
		if not Database.save_auto_save():
			push_error("Não foi possível salvar automaticamente após o fim da corrida.")
		_return_to_dashboard()

func _continue_to_next_season() -> void:
	Database.active_engine = null
	Database.active_engine_state.clear()
	if Database.game_mode == "manager" and Database.current_session == "manager_offseason":
		Database.current_view = "preseason"
		var scene_error := get_tree().change_scene_to_file("res://views/pre_season_view.tscn")
		if scene_error != OK:
			push_error("Não foi possível abrir a criação da equipe para a nova temporada. Erro: %d" % scene_error)
		return

	Database.current_view = "dashboard"
	var main_scene := get_tree().current_scene
	if is_instance_valid(main_scene) and main_scene.has_method("switch_view"):
		main_scene.call_deferred("switch_view", "dashboard")
	else:
		_change_to_main_menu_scene()

func _return_to_dashboard() -> void:
	simulation_running = false
	Database.active_engine = null
	Database.active_engine_state.clear()
	Database.current_view = "dashboard"
	var main_scene := get_tree().current_scene
	if is_instance_valid(main_scene) and main_scene.has_method("switch_view"):
		main_scene.call_deferred("switch_view", "dashboard")
	else:
		var scene_error := get_tree().change_scene_to_file("res://main.tscn")
		if scene_error != OK:
			push_error("Não foi possível voltar ao dashboard. Erro: %d" % scene_error)

func _change_to_main_menu_scene() -> void:
	var scene_error := get_tree().change_scene_to_file("res://views/main_menu_view.tscn")
	if scene_error != OK:
		push_error("Não foi possível voltar ao menu principal. Erro: %d" % scene_error)

func _process(delta: float) -> void:
	if engine == null:
		return
	if not simulation_running:
		return

	var refresh_ui_immediately := false
	var race_progress_before_tick: Dictionary = {}
	simulation_tick_accumulator += delta * _get_effective_simulation_speed()
	if simulation_tick_accumulator >= 1.0:
		simulation_tick_accumulator -= 1.0
		if engine.is_practice_session():
			engine.process_practice_tick(1.0)
			if engine.is_practice_session_complete():
				simulation_running = false
				refresh_ui_immediately = true
		elif not engine.is_quali_done():
			engine.process_quali_tick(1.0)
			if engine.is_quali_done():
				race_lap_elapsed = 0.0
				race_lap_duration = engine._get_base_track_lap_time()
				simulation_running = false
				refresh_ui_immediately = true
		elif engine.is_quali_done():
			for driver in engine.race_drivers:
				if str(driver.get("Status", "")) == "Na Pista" \
				and not bool(driver.get("race_finished", false)):
					race_progress_before_tick[str(driver.get("Nome", ""))] = \
						float(driver.get("race_progress_total", 0.0))
			_advance_race_driver_progress()
			engine.race_elapsed_time += 1.0
			race_lap_elapsed += 1.0
			race_grid_refresh_pending = true
			var race_timing_updated := false
			if race_lap_duration <= 0.0:
				race_lap_duration = engine._get_base_track_lap_time()
			if race_lap_elapsed >= race_lap_duration and not engine.is_finished():
				if engine.current_lap < engine.total_laps:
					race_lap_elapsed -= race_lap_duration
					var lap_before := engine.current_lap
					var timing_order := _get_live_race_order()
					var timing_leader_name := ""
					for timing_driver in timing_order:
						if str(timing_driver.get("Status", "")) == "Na Pista" \
						and not bool(timing_driver.get("race_finished", false)):
							timing_leader_name = str(timing_driver.get("Nome", ""))
							break
					var result := engine.process_lap()
					race_timing_updated = engine.current_lap > lap_before
					race_grid_refresh_pending = true
					if race_timing_updated:
						_queue_race_lap_timings(engine.current_lap, timing_leader_name)
					_capture_retired_track_positions()
					var leader_lap_time := 0.0
					for driver in engine.race_drivers:
						if str(driver.get("Status", "")) == "Na Pista":
							leader_lap_time = float(driver.get("LastLapTime", 0.0))
							break
					if leader_lap_time > 0.0:
						race_lap_duration = leader_lap_time
					if result.get("red_flag", false):
						if Database.game_mode == "manager":
							simulation_running = false
							_show_red_flag_modal()
							refresh_ui_immediately = true
						else:
							engine.resolve_red_flag_restart()
							_initialize_race_grid_driver_snapshots()
							race_grid_refresh_pending = true
					elif result.get("awaiting_manager_pit", false):
						simulation_running = false
						refresh_ui_immediately = true
				else:
					race_lap_elapsed = race_lap_duration
			_refresh_race_grid_driver_snapshots(race_timing_updated)
			if _finish_race_on_leader_crossing(race_progress_before_tick):
				simulation_running = false
				refresh_ui_immediately = true

		if engine.is_finished():
			simulation_running = false
			refresh_ui_immediately = true
		_update_session_clock()

	if refresh_ui_immediately:
		_update_simulation_button()
		_update_ui()
		_update_track_map_positions()
		return

	ui_refresh_elapsed += delta
	if ui_refresh_elapsed >= 0.25:
		ui_refresh_elapsed = 0.0
		_update_simulation_button()
		_update_ui()
	_update_track_map_positions()
