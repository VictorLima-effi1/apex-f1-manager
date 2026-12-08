extends RefCounted
class_name RaceEngine

const QUALI_RELEASE_COOLDOWN_MIN_SECONDS: float = 2.0
const QUALI_RELEASE_COOLDOWN_MAX_SECONDS: float = 4.0
const STARTING_GRID_GAP_SECONDS: float = 0.2

var track: Dictionary
var race_drivers: Array = []
var active_quali_drivers: Array = []
var eliminated_drivers: Array = []
var full_grid: Array = []

var current_lap: int = 0
var total_laps: int = 58
var is_race_running: bool = false
var is_race_finished: bool = false
var race_elapsed_time: float = 0.0

# --- EVOLUÇÃO DA PISTA (EMBORRACHAMENTO) ---
var track_grip: float = 0.0 
var quali_total_elapsed_time: float = 0.0 
var track_condition_time_accumulator: float = 0.0
var WATER_GAIN_PER_LAP: float = randf_range(2.0, 4.0)
var WATER_DRYING_PER_LAP: float = randf_range(5.0, 8.0)
var GRIP_LOSS_PER_WET_LAP: float = randf_range(4.0, 6.0)
var GRIP_GAIN_PER_DRY_LAP: float = randf_range(1.0, 4.0)

# --- SISTEMA DE CLIMA DINÂMICO E GRADUAL ---
var is_wet_race: bool = false
var weather_state: String = "☀️ Ensolarado"
var water_level: float = 0.0     # <--- Representa a umidade/água na pista (0 a 100%)
var rain_intensity: float = 0.0  
var weather_forecast: String = "☀️ Tempo Estável"
var forecast_laps_left: int = 0
var pending_weather_change: String = "NONE"

var quali_phase: String = "Q1"
var quali_time_elapsed: float = 0.0
var quali_next_release_at: float = 0.0
var quali_durations: Dictionary = {"Q1": 1080.0, "Q2": 900.0, "Q3": 720.0}
var quali_checker_flag: bool = false

var safety_car_status: String = "NONE"
var safety_car_laps_left: int = 0
var incident_sector: int = 0 
var red_flag_active: bool = false
var pending_red_flag_modal: bool = false

var session_best_sectors: Dictionary = {"s1": 999.0, "s2": 999.0, "s3": 999.0}
var session_fastest_lap: Dictionary = {"driver": "", "time": 999.0}

var race_logs: Array = []
var pit_logs: Array = []
var penalty_logs: Array = []
var manager_tire_rule_warning_logged: bool = false

func serialize_state() -> Dictionary:
	return {
		"track": track,
		"race_drivers": race_drivers,
		"active_quali_drivers": active_quali_drivers,
		"eliminated_drivers": eliminated_drivers,
		"full_grid": full_grid,
		"current_lap": current_lap,
		"total_laps": total_laps,
		"is_race_running": is_race_running,
		"is_race_finished": is_race_finished,
		"race_elapsed_time": race_elapsed_time,
		"track_grip": track_grip,
		"quali_total_elapsed_time": quali_total_elapsed_time,
		"track_condition_time_accumulator": track_condition_time_accumulator,
		"is_wet_race": is_wet_race,
		"weather_state": weather_state,
		"water_level": water_level,
		"rain_intensity": rain_intensity,
		"weather_forecast": weather_forecast,
		"forecast_laps_left": forecast_laps_left,
		"pending_weather_change": pending_weather_change,
		"quali_phase": quali_phase,
		"quali_time_elapsed": quali_time_elapsed,
		"quali_next_release_at": quali_next_release_at,
		"quali_durations": quali_durations,
		"quali_checker_flag": quali_checker_flag,
		"safety_car_status": safety_car_status,
		"safety_car_laps_left": safety_car_laps_left,
		"incident_sector": incident_sector,
		"red_flag_active": red_flag_active,
		"pending_red_flag_modal": pending_red_flag_modal,
		"session_best_sectors": session_best_sectors,
		"session_fastest_lap": session_fastest_lap,
		"race_logs": race_logs,
		"pit_logs": pit_logs,
		"penalty_logs": penalty_logs,
		"manager_tire_rule_warning_logged": manager_tire_rule_warning_logged
	}

func restore_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	track = state.get("track", {}).duplicate(true)
	race_drivers = state.get("race_drivers", []).duplicate(true)
	active_quali_drivers = state.get("active_quali_drivers", []).duplicate(true)
	eliminated_drivers = state.get("eliminated_drivers", []).duplicate(true)
	full_grid = state.get("full_grid", []).duplicate(true)
	current_lap = int(state.get("current_lap", 0))
	total_laps = int(state.get("total_laps", track.get("Voltas", 58)))
	is_race_running = bool(state.get("is_race_running", false))
	is_race_finished = bool(state.get("is_race_finished", false))
	race_elapsed_time = float(state.get("race_elapsed_time", 0.0))
	track_grip = float(state.get("track_grip", 0.0))
	quali_total_elapsed_time = float(state.get("quali_total_elapsed_time", 0.0))
	track_condition_time_accumulator = float(state.get("track_condition_time_accumulator", 0.0))
	is_wet_race = bool(state.get("is_wet_race", false))
	weather_state = str(state.get("weather_state", ""))
	water_level = float(state.get("water_level", 0.0))
	rain_intensity = float(state.get("rain_intensity", 0.0))
	weather_forecast = str(state.get("weather_forecast", ""))
	forecast_laps_left = int(state.get("forecast_laps_left", 0))
	pending_weather_change = str(state.get("pending_weather_change", "NONE"))
	quali_phase = str(state.get("quali_phase", "FINISHED"))
	quali_time_elapsed = float(state.get("quali_time_elapsed", 0.0))
	quali_next_release_at = float(state.get("quali_next_release_at", quali_time_elapsed))
	quali_durations = state.get("quali_durations", quali_durations).duplicate(true)
	quali_checker_flag = bool(state.get("quali_checker_flag", false))
	safety_car_status = str(state.get("safety_car_status", "NONE"))
	safety_car_laps_left = int(state.get("safety_car_laps_left", 0))
	incident_sector = int(state.get("incident_sector", 0))
	red_flag_active = bool(state.get("red_flag_active", false))
	pending_red_flag_modal = bool(state.get("pending_red_flag_modal", false))
	session_best_sectors = state.get("session_best_sectors", {}).duplicate(true)
	session_fastest_lap = state.get("session_fastest_lap", {}).duplicate(true)
	race_logs = state.get("race_logs", []).duplicate(true)
	pit_logs = state.get("pit_logs", []).duplicate(true)
	penalty_logs = state.get("penalty_logs", []).duplicate(true)
	manager_tire_rule_warning_logged = bool(state.get("manager_tire_rule_warning_logged", false))

func is_quali_done() -> bool:
	return quali_phase == "FINISHED"

func is_finished() -> bool:
	return is_race_finished

func format_time_f1(time_sec: float) -> String:
	if time_sec >= 900.0:
		return "--:--.---"
	var mins = int(time_sec / 60.0)
	var secs = int(time_sec) % 60
	var msecs = int((time_sec - int(time_sec)) * 1000.0)
	return "%d:%02d.%03d" % [mins, secs, msecs]

func format_session_clock(time_sec: float) -> String:
	var mins = int(time_sec / 60.0)
	var secs = int(time_sec) % 60
	return "%02d:%02d" % [mins, secs]

func _tr(key: String) -> String:
	if Database.has_method("tr_text"):
		return Database.tr_text(key)
	return key

func _get_base_track_lap_time() -> float:
	var km = float(track.get("ComprimentoKM", 5.278))
	var kmh = float(track.get("VelocidadeMediaKMH", 220.0))
	if kmh <= 0.0:
		kmh = 220.0
	return (km / kmh) * 3600.0

func get_water_lap_time_multiplier() -> float:
	return lerpf(1.0, 1.30, clampf(water_level, 0.0, 100.0) / 100.0)

func get_grip_lap_time_multiplier() -> float:
	return lerpf(1.02, 0.98, clampf(track_grip, 0.0, 100.0) / 100.0)

func get_track_condition_lap_time_multiplier() -> float:
	return get_water_lap_time_multiplier() * get_grip_lap_time_multiplier()

func _is_manager_controlled_team(team_name: String) -> bool:
	if str(Database.game_mode) != "manager":
		return false
	var manager_team := str(Database.user_team.get("nome", Database.user_team.get("Nome", "")))
	if manager_team.is_empty():
		manager_team = str(Database.selected_manager_team.get("Nome", Database.selected_manager_team.get("nome", "")))
	if manager_team.is_empty():
		manager_team = "Ferrari"
	return team_name.strip_edges().to_lower() == manager_team.strip_edges().to_lower()

func _calculate_lap_sectors(total_lap_time: float) -> Dictionary:
	var s1 = total_lap_time * 0.30 + randf_range(-0.04, 0.04)
	var s2 = total_lap_time * 0.40 + randf_range(-0.04, 0.04)
	var s3 = total_lap_time - (s1 + s2)
	return {"s1": s1, "s2": s2, "s3": s3}

func setup_race(selected_track: Dictionary) -> void:
	track = selected_track
	if Database.has_method("record_season_car_construction_expenses"):
		Database.record_season_car_construction_expenses()
	Database.race_finished = false
	total_laps = track.get("Voltas", 58)
	current_lap = 0
	is_race_running = false
	is_race_finished = false
	race_elapsed_time = 0.0
	quali_phase = "Q1"
	quali_time_elapsed = 0.0
	quali_total_elapsed_time = 0.0
	track_condition_time_accumulator = 0.0
	track_grip = 0.0
	quali_checker_flag = false
	safety_car_status = "NONE"
	safety_car_laps_left = 0
	incident_sector = 0
	red_flag_active = false
	pending_red_flag_modal = false
	
	# TRAVA DE SEGURANÇA: Garante 22 pilotos ativos no Database antes de montar a sessão
	if Database.has_method("ensure_full_grid"):
		Database.ensure_full_grid()
	
	session_best_sectors = {"s1": 999.0, "s2": 999.0, "s3": 999.0}
	session_fastest_lap = {"driver": "", "time": 999.0}
	
	race_logs.clear()
	pit_logs.clear()
	penalty_logs.clear()
	
	is_wet_race = randf() < track.get("ChanceChuva", 0.20)
	if is_wet_race:
		rain_intensity = randf_range(1.0, 2.0)
		water_level = randf_range(15.0, 35.0)
		weather_state = _tr("RACE_WEATHER_LIGHT_RAIN")
		weather_forecast = _tr("RACE_WEATHER_LIGHT_RAIN")
		race_logs.append(_tr("RACE_LOG_START_RAIN") % str(snapped(water_level, 1.0)))
	else:
		rain_intensity = 0.0
		water_level = 0.0
		weather_state = _tr("RACE_WEATHER_SUNNY")
		weather_forecast = _tr("RACE_WEATHER_SUNNY")
		race_logs.append(_tr("RACE_LOG_START_DRY"))
	if water_level <= 0.0:
		track_grip = randf_range(0.0, 40.0)

	race_drivers.clear()
	active_quali_drivers.clear()
	eliminated_drivers.clear()
	full_grid.clear()
	
	for d in Database.drivers:
		var eq_name = str(d.get("Equipe", "")).strip_edges()
		if eq_name != "Free Agent" and eq_name != "Aposentado" and not eq_name.is_empty():
			var entry = d.duplicate()
			entry["TempoTotal"] = 0.0
			entry["Status"] = "Na Pista"
			entry["QualiStatus"] = "Na Pista"
			entry["BestQualiTime"] = 999.0
			entry["LastLapTime"] = 999.0
			entry["retired_lap"] = 999
			entry["is_in_pit"] = false
			
			entry["quali_state"] = "Box"
			entry["timer_state"] = 0.0
			entry["map_progress_origin"] = 0.0
			entry["has_left_pits"] = false
			entry["quali_retry_allowed"] = true
			entry["force_in_lap"] = true
			entry["quali_lap_duration"] = _get_base_track_lap_time() * 1.08
			entry["pending_lap_time"] = 0.0
			entry["estilo"] = str(entry.get("estilo", "Normal"))
			entry["manager_controlled"] = _is_manager_controlled_team(eq_name)
			entry["pit_requested"] = false
			entry["pit_requested_tire"] = ""
			entry["pit_requested_driving_style"] = ""
			entry["red_flag_strategy_confirmed"] = false
			entry["pre_race_strategy_confirmed"] = false
			
			entry["last_sectors"] = {"s1": 0.0, "s2": 0.0, "s3": 0.0}
			entry["best_personal_sectors"] = {"s1": 999.0, "s2": 999.0, "s3": 999.0}
			entry["sector_colors"] = {"s1": "⬜", "s2": "⬜", "s3": "⬜"}
			
			entry["tire_compound"] = _get_ideal_compound_for_water(water_level)
			entry["used_compounds"] = []
			_record_used_compound(entry, str(entry["tire_compound"]))
			entry["tire_wear"] = 100.0
			entry["tire_degradation_per_5pct"] = randf_range(0.01, 0.07)
			entry["stint_lap"] = 0
			entry["pit_stops"] = 0
			entry["map_pit_exit_lap"] = -1
			entry["map_pit_lap"] = -1
			entry["map_pit_started_at"] = -1.0
			entry["map_pit_stop_duration"] = 0.0
			entry["map_pit_lap_duration"] = 0.0
			entry["map_pit_normal_lap_duration"] = 0.0
			entry["track_limits"] = 0
			entry["penalties"] = []
			entry["grid_start_pos"] = 0
			entry["pit_window_offset"] = randi_range(-2, 2)
			
			var team_info = Database._get_team_by_name(eq_name)
			entry["Confiabilidade"] = float(team_info.get("Confiabilidade", 80.0)) if not team_info.is_empty() else 80.0
			
			race_drivers.append(entry)
			active_quali_drivers.append(entry)

	active_quali_drivers.sort_custom(func(a, b): return a["Nome"] < b["Nome"])
	_queue_quali_drivers_for_phase()

func _queue_quali_drivers_for_phase() -> void:
	quali_next_release_at = quali_time_elapsed
	for index in range(active_quali_drivers.size()):
		var driver: Dictionary = active_quali_drivers[index]
		driver["quali_queue_pending"] = not bool(driver.get("manager_controlled", false))
		if bool(driver.get("manager_controlled", false)):
			driver.erase("quali_release_at")
			driver.erase("quali_requested_tire")
			driver.erase("quali_requested_pace")
			continue
		driver["quali_release_at"] = quali_next_release_at
		quali_next_release_at += randf_range(
			QUALI_RELEASE_COOLDOWN_MIN_SECONDS,
			QUALI_RELEASE_COOLDOWN_MAX_SECONDS
		)

func request_quali_driver_release(driver: Dictionary, tire_compound: String, driving_style: String) -> bool:
	if str(driver.get("quali_state", "Box")) != "Box" \
	or bool(driver.get("quali_queue_pending", false)) \
	or not bool(driver.get("quali_retry_allowed", true)) \
	or quali_checker_flag \
	or float(driver.get("timer_state", 0.0)) > 0.0:
		return false
	var current_limit := float(quali_durations.get(quali_phase, 1080.0))
	var release_at := maxf(quali_time_elapsed, quali_next_release_at)
	if release_at >= current_limit:
		return false
	driver["quali_requested_tire"] = _canonical_tire_compound(tire_compound)
	driver["quali_requested_pace"] = driving_style
	driver["quali_queue_pending"] = true
	driver["quali_release_at"] = release_at
	quali_next_release_at = release_at + randf_range(
		QUALI_RELEASE_COOLDOWN_MIN_SECONDS,
		QUALI_RELEASE_COOLDOWN_MAX_SECONDS
	)
	return true

func _reset_session_sectors_for_race() -> void:
	session_best_sectors = {"s1": 999.0, "s2": 999.0, "s3": 999.0}
	session_fastest_lap = {"driver": "", "time": 999.0}
	for d in race_drivers:
		d["best_personal_sectors"] = {"s1": 999.0, "s2": 999.0, "s3": 999.0}
		d["sector_colors"] = {"s1": "⬜", "s2": "⬜", "s3": "⬜"}

# --- ORDEM CORRETA DE PNEUS CONFORME A UMIDADE ---
func _get_ideal_compound_for_water(w_level: float) -> String:
	var wet_threshold := 50.0
	if rain_intensity >= 2.0:
		wet_threshold = 48.0
	elif rain_intensity > 0.0:
		wet_threshold = 53.0
	if w_level >= wet_threshold:
		return "Wet"
	elif w_level >= 16.0:
		return "Inter"
	return "Soft"

func _canonical_tire_compound(compound: String) -> String:
	match compound.strip_edges().to_lower():
		"soft", "macio":
			return "Soft"
		"medium", "médio", "medio":
			return "Medium"
		"hard", "duro":
			return "Hard"
		"inter", "intermediário", "intermediario":
			return "Inter"
		"wet", "chuva":
			return "Wet"
		_:
			return compound

func _is_dry_tire_compound(compound: String) -> bool:
	return _canonical_tire_compound(compound) in ["Soft", "Medium", "Hard"]

func _get_used_dry_compounds(driver: Dictionary) -> Array:
	var used_dry_compounds: Array = []
	for used_compound in driver.get("used_compounds", []):
		var compound := _canonical_tire_compound(str(used_compound))
		if _is_dry_tire_compound(compound) and not used_dry_compounds.has(compound):
			used_dry_compounds.append(compound)
	return used_dry_compounds

func _record_used_compound(driver: Dictionary, compound: String) -> void:
	var used_dry_compounds := _get_used_dry_compounds(driver)
	var canonical_compound := _canonical_tire_compound(compound)
	if canonical_compound in ["Inter", "Wet"]:
		driver["used_rain_tire"] = true
	if _is_dry_tire_compound(canonical_compound) and not used_dry_compounds.has(canonical_compound):
		used_dry_compounds.append(canonical_compound)
	driver["used_compounds"] = used_dry_compounds

func _calculate_tire_lap_delta(compound: String, stint_lap: int) -> float:
	var lap = float(clamp(stint_lap, 1, 60))
	match compound.to_upper():
		"SOFT", "MACIO", "S":
			if lap <= 8.0: return 0.0 + (lap - 1.0) * 0.035
			elif lap <= 15.0: return 0.25 + (lap - 8.0) * 0.07
			else: return 0.74 + pow(lap - 15.0, 1.28) * 0.125
		"MEDIUM", "MÉDIO", "M", "INTER", "INTERMEDIÁRIO", "I", "WET", "CHUVA", "W":
			if lap <= 15.0: return 0.70 + (lap - 1.0) * 0.022
			else: return 1.01 + pow(lap - 15.0, 1.15) * 0.031
		"HARD", "DURO", "H":
			return 1.50 + (lap - 1.0) * 0.023
		_:
			return 0.70 + (lap - 1.0) * 0.025

func _process_driver_sectors(driver: Dictionary, total_lap_time: float) -> void:
	var sectors = _calculate_lap_sectors(total_lap_time)
	driver["last_sectors"] = sectors
	if not driver.has("best_personal_sectors"):
		driver["best_personal_sectors"] = {"s1": 999.0, "s2": 999.0, "s3": 999.0}
	if not driver.has("sector_colors"):
		driver["sector_colors"] = {"s1": "🟨", "s2": "🟨", "s3": "🟨"}
	
	for sec_key in ["s1", "s2", "s3"]:
		var sec_time = sectors[sec_key]
		var best_personal = float(driver["best_personal_sectors"].get(sec_key, 999.0))
		var best_session = float(session_best_sectors.get(sec_key, 999.0))
		
		if sec_time < best_session:
			session_best_sectors[sec_key] = sec_time
			driver["best_personal_sectors"][sec_key] = sec_time
			driver["sector_colors"][sec_key] = "🟪"
		elif sec_time < best_personal:
			driver["best_personal_sectors"][sec_key] = sec_time
			driver["sector_colors"][sec_key] = "🟩"
		else:
			driver["sector_colors"][sec_key] = "🟨"

func _update_single_sector_color(driver: Dictionary, sec_key: String, sec_time: float) -> void:
	var best_personal = float(driver["best_personal_sectors"].get(sec_key, 999.0))
	var best_session = float(session_best_sectors.get(sec_key, 999.0))
	
	if sec_time < best_session:
		session_best_sectors[sec_key] = sec_time
		driver["best_personal_sectors"][sec_key] = sec_time
		driver["sector_colors"][sec_key] = "🟪"
	elif sec_time < best_personal:
		driver["best_personal_sectors"][sec_key] = sec_time
		driver["sector_colors"][sec_key] = "🟩"
	else:
		driver["sector_colors"][sec_key] = "🟨"

func skip_to_end_of_quali_session() -> void:
	if is_quali_done():
		return
	var current_target_phase = quali_phase
	while quali_phase == current_target_phase and not is_quali_done():
		process_quali_tick(5.0)

func _advance_quali_session() -> void:
	quali_time_elapsed = 0.0
	quali_checker_flag = false
	
	if quali_phase == "Q1":
		active_quali_drivers.sort_custom(func(a, b):
			return _compare_lap_times(
				float(a.get("BestQualiTime", 999.0)),
				float(b.get("BestQualiTime", 999.0)),
				str(a.get("Nome", "")),
				str(b.get("Nome", ""))
			)
		)
		var cutoff = max(0, active_quali_drivers.size() - 7)
		var next_drivers: Array = []
		var q1_elim_this_phase: Array = []
		
		for i in range(active_quali_drivers.size()):
			if i >= cutoff:
				var elim = active_quali_drivers[i]
				elim["QualiStatus"] = "ELIMINADO Q1"
				elim["quali_state"] = "Box"
				q1_elim_this_phase.append(elim)
			else:
				active_quali_drivers[i]["BestQualiTime"] = 999.0
				active_quali_drivers[i]["LastLapTime"] = 999.0
				active_quali_drivers[i]["quali_state"] = "Box"
				active_quali_drivers[i]["timer_state"] = 0.0
				active_quali_drivers[i]["quali_retry_allowed"] = true
				active_quali_drivers[i]["progress"] = 0.0
				active_quali_drivers[i]["is_in_pit"] = true
				active_quali_drivers[i]["force_in_lap"] = true
				active_quali_drivers[i]["quali_lap_duration"] = _get_base_track_lap_time() * 1.08
				next_drivers.append(active_quali_drivers[i])
				
		q1_elim_this_phase.sort_custom(func(a, b):
			return _compare_lap_times(a["BestQualiTime"], b["BestQualiTime"], a["Nome"], b["Nome"])
		)
		for e in q1_elim_this_phase:
			eliminated_drivers.append(e)

		active_quali_drivers = next_drivers
		active_quali_drivers.sort_custom(func(a, b): return a["Nome"] < b["Nome"])
		quali_phase = "Q2"
		_queue_quali_drivers_for_phase()
		race_logs.append(_tr("RACE_LOG_Q1_END"))
		
	elif quali_phase == "Q2":
		active_quali_drivers.sort_custom(func(a, b):
			return _compare_lap_times(
				float(a.get("BestQualiTime", 999.0)),
				float(b.get("BestQualiTime", 999.0)),
				str(a.get("Nome", "")),
				str(b.get("Nome", ""))
			)
		)
		var cutoff = max(0, active_quali_drivers.size() - 7)
		var next_drivers: Array = []
		var q2_elim_this_phase: Array = []
		
		for i in range(active_quali_drivers.size()):
			if i >= cutoff:
				var elim = active_quali_drivers[i]
				elim["QualiStatus"] = "ELIMINADO Q2"
				elim["quali_state"] = "Box"
				q2_elim_this_phase.append(elim)
			else:
				active_quali_drivers[i]["BestQualiTime"] = 999.0
				active_quali_drivers[i]["LastLapTime"] = 999.0
				active_quali_drivers[i]["quali_state"] = "Box"
				active_quali_drivers[i]["timer_state"] = 0.0
				active_quali_drivers[i]["quali_retry_allowed"] = true
				active_quali_drivers[i]["progress"] = 0.0
				active_quali_drivers[i]["is_in_pit"] = true
				active_quali_drivers[i]["force_in_lap"] = true
				active_quali_drivers[i]["quali_lap_duration"] = _get_base_track_lap_time() * 1.08
				next_drivers.append(active_quali_drivers[i])
				
		q2_elim_this_phase.sort_custom(func(a, b):
			return _compare_lap_times(a["BestQualiTime"], b["BestQualiTime"], a["Nome"], b["Nome"])
		)
		
		var updated_elim: Array = []
		for e in q2_elim_this_phase:
			updated_elim.append(e)
		for e in eliminated_drivers:
			updated_elim.append(e)
		eliminated_drivers = updated_elim

		active_quali_drivers = next_drivers
		active_quali_drivers.sort_custom(func(a, b): return a["Nome"] < b["Nome"])
		quali_phase = "Q3"
		_queue_quali_drivers_for_phase()
		race_logs.append(_tr("RACE_LOG_Q2_END"))
		
	elif quali_phase == "Q3":
		full_grid.clear()
		active_quali_drivers.sort_custom(func(a, b):
			return _compare_lap_times(a["BestQualiTime"], b["BestQualiTime"], a["Nome"], b["Nome"])
		)
		
		for d in active_quali_drivers:
			d["QualiStatus"] = "CLASSIFICADO"
			full_grid.append(d)
			
		for d in eliminated_drivers:
			full_grid.append(d)
		
		var pos_idx = 1
		for d in full_grid:
			d["grid_start_pos"] = pos_idx
			d["TempoTotal"] = float(pos_idx - 1) * STARTING_GRID_GAP_SECONDS
			if bool(d.get("manager_controlled", false)):
				d["is_in_pit"] = true
				d["pre_race_strategy_confirmed"] = false
			_initialize_driver_race_strategy(d, pos_idx)
			pos_idx += 1
			
		quali_phase = "FINISHED"
		race_drivers = full_grid.duplicate()
		race_elapsed_time = 0.0
		_reset_session_sectors_for_race()
		# --- ZERA A ADERÊNCIA PARA O INÍCIO DA CORRIDA ---
		if water_level <= 0.0:
			track_grip = randf_range(0.0, 40.0)
		race_logs.append(_tr("RACE_LOG_QUALI_COMPLETE"))

func _compare_lap_times(time_a: float, time_b: float, name_a: String, name_b: String) -> bool:
	if time_a >= 900.0 and time_b >= 900.0: return name_a < name_b
	if time_a < 900.0 and time_b >= 900.0: return true
	if time_a >= 900.0 and time_b < 900.0: return false
	if time_a == time_b: return name_a < name_b
	return time_a < time_b

func _initialize_driver_race_strategy(driver: Dictionary, start_pos: int) -> void:
	var first_compound = _get_ideal_compound_for_water(water_level)
	if first_compound not in ["Wet", "Inter"]:
		var strategy_roll = randf()
		if total_laps >= 60:
			first_compound = "Medium" if strategy_roll < 0.55 else ("Soft" if strategy_roll < 0.80 else "Hard")
		else:
			first_compound = "Medium" if start_pos <= 10 else ("Hard" if strategy_roll < 0.70 else "Soft")
			
	driver["tire_compound"] = first_compound
	driver["used_compounds"] = []
	driver["used_rain_tire"] = false
	_record_used_compound(driver, first_compound)
	driver["stint_lap"] = 0
	driver["pit_window_offset"] = randi_range(-2, 2)
	driver["tire_degradation_per_5pct"] = randf_range(0.01, 0.07)

func process_lap() -> Dictionary:
	if current_lap >= total_laps:
		return {"finished": is_race_finished, "awaiting_finishers": not is_race_finished}
		
	if pending_red_flag_modal:
		return {"finished": false, "red_flag": true}

	if current_lap == 0 and str(Database.game_mode) == "manager" \
	and not are_manager_pre_race_strategies_confirmed():
		return {"finished": false, "awaiting_manager_strategy": true}

	is_race_running = true
	if current_lap >= total_laps - 2:
		var missing_manager_compound := false
		for driver in race_drivers:
			var requested_compound := _canonical_tire_compound(str(driver.get("pit_requested_tire", "")))
			var has_valid_compound_stop := bool(driver.get("pit_requested", false)) \
				and _is_dry_tire_compound(requested_compound) \
				and not _get_used_dry_compounds(driver).has(requested_compound)
			if str(driver.get("Status", "")) == "Na Pista" \
			and bool(driver.get("manager_controlled", false)) \
			and _get_ideal_compound_for_water(water_level) not in ["Wet", "Inter"] \
			and not bool(driver.get("used_rain_tire", false)) \
			and _get_used_dry_compounds(driver).size() < 2 \
			and not has_valid_compound_stop:
				missing_manager_compound = true
				break
		if missing_manager_compound:
			if not manager_tire_rule_warning_logged:
				race_logs.append(_tr("RACE_LOG_TIRE_RULE"))
				manager_tire_rule_warning_logged = true
			return {"finished": false, "awaiting_manager_pit": true}
		manager_tire_rule_warning_logged = false

	var starting_positions: Dictionary = {}
	var starting_position := 0
	for driver in race_drivers:
		if str(driver.get("Status", "")) == "Na Pista":
			starting_positions[str(driver.get("Nome", ""))] = starting_position
			starting_position += 1

	current_lap += 1
	var lap_events: Array = []
	var lap_pit_events: Array = []
	var pit_stop_log_events: Array[Dictionary] = []
	var flag_at_lap_start := safety_car_status
	
	_process_weather_and_water_accumulation(lap_events)

	var accident_this_lap = false
	var accident_sector = 0
	var base_track_lap = _get_base_track_lap_time()

	for d in race_drivers:
		if d["Status"] != "Na Pista":
			continue
			
		var was_in_pit := bool(d.get("is_in_pit", false))
		d["is_in_pit"] = false
		if was_in_pit and current_lap > 1:
			d["map_pit_exit_lap"] = current_lap
		elif int(d.get("map_pit_exit_lap", -1)) != current_lap:
			d["map_pit_exit_lap"] = -1
		var stint_lap = int(d.get("stint_lap", 0)) + 1
		d["stint_lap"] = stint_lap
		
		# --- CHECAGEM DE DNF MECÂNICO BALANCEADO ---
		var rel_val = float(d.get("Confiabilidade", 80.0))
		if calculate_mechanical_dnf_chance(rel_val, str(d.get("Equipe", ""))):
			d["Status"] = "Abandonou (Quebra)"
			d["retired_lap"] = current_lap
			d["is_in_pit"] = false
			d["dnf"] = true
			d["abandonou"] = true
			lap_events.append(_tr("RACE_LOG_MECHANICAL_DNF") % [d["Nome"], d["Equipe"], current_lap])
			continue

		var pending_drive_through := _get_pending_drive_through(d)
		if not pending_drive_through.is_empty() and current_lap < total_laps:
			d["is_in_pit"] = true
			d["map_pit_lap"] = current_lap
			d["map_pit_started_at"] = race_elapsed_time
			d["map_pit_stop_duration"] = 0.0
			d["map_pit_normal_lap_duration"] = _get_driver_lap_duration_for_map(d, base_track_lap)
			var drive_through_loss := float(track.get("pit_loss_time", randf_range(20.0, 25.0)))
			match safety_car_status:
				"SC":
					drive_through_loss *= 0.4
				"VSC":
					drive_through_loss *= 0.7
				"YELLOW":
					drive_through_loss *= 0.85
			var drive_through_lap_time: float = base_track_lap * get_track_condition_lap_time_multiplier()
			match safety_car_status:
				"SC":
					drive_through_lap_time *= 1.45
				"VSC":
					drive_through_lap_time *= 1.25
				"YELLOW":
					drive_through_lap_time *= 1.15
			drive_through_lap_time += drive_through_loss
			d["map_pit_lap_duration"] = drive_through_lap_time
			d["map_pit_stop_duration"] = drive_through_loss
			d["TempoTotal"] += drive_through_lap_time
			d["LastLapTime"] = drive_through_lap_time
			_process_driver_sectors(d, drive_through_lap_time - drive_through_loss)
			pending_drive_through["status"] = "served"
			pending_drive_through["served_lap"] = current_lap
			penalty_logs.append(_tr("RACE_PENALTY_DRIVE_THROUGH_SERVED") % [current_lap, d["Nome"]])
			continue

		var compound = str(d.get("tire_compound", "Medium"))
		var tire_durability_before_lap := clampf(float(d.get("tire_wear", 100.0)), 0.0, 100.0)
		var wear_rate = 3.3 if compound in ["Soft", "Macio"] else (2.0 if compound in ["Medium", "Médio"] else (1.8 if compound in ["Inter", "Wet"] else 1.2))
		if safety_car_status in ["SC", "VSC"]:
			wear_rate *= 0.35
		elif safety_car_status == "YELLOW":
			wear_rate *= 0.7
		var pace_time_modifier := 0.0
		if bool(d.get("manager_controlled", false)) and bool(d.get("pit_requested", false)):
			var pit_strategy_style := str(d.get("pit_requested_driving_style", ""))
			if not pit_strategy_style.is_empty():
				d["estilo"] = pit_strategy_style
		match str(d.get("estilo", "Normal")):
			"Conservador":
				pace_time_modifier = 0.35
				wear_rate *= 0.75
			"Agressivo", "Ataque Máximo":
				pace_time_modifier = -0.25
				wear_rate *= 1.25
		d["tire_wear"] = max(0.0, float(d.get("tire_wear", 100.0)) - wear_rate)
		
		var ideal_compound = _get_ideal_compound_for_water(water_level)
		var needs_pit = false
		var target_compound = compound
		var remaining_laps = total_laps - current_lap
		var pit_count = int(d.get("pit_stops", 0))
		var offset = int(d.get("pit_window_offset", 0))
		
		var wear_pit_chance := 0.0
		if tire_durability_before_lap <= 70.0:
			wear_pit_chance = clampf(0.01 + ((70.0 - tire_durability_before_lap) / 60.0) * 0.99, 0.01, 1.0)
		var pit_for_wear := randf() < wear_pit_chance
		
		if bool(d.get("manager_controlled", false)):
			var manager_requested_pit := bool(d.get("pit_requested", false))
			needs_pit = remaining_laps > 0 and manager_requested_pit
			if needs_pit:
				var requested_compound := str(d.get("planned_pit_tire", d.get("pit_requested_tire", "")))
				target_compound = requested_compound if not requested_compound.is_empty() else compound
				d["pit_requested"] = false
				d["pit_requested_tire"] = ""
				d["pit_requested_driving_style"] = ""
		elif remaining_laps > 0:
			if ideal_compound in ["Wet", "Inter"] and compound != ideal_compound:
				needs_pit = true
				target_compound = ideal_compound
			elif ideal_compound not in ["Wet", "Inter"] and compound in ["Wet", "Inter"]:
				needs_pit = true
				target_compound = _select_next_dry_compound(d, remaining_laps)
			elif pit_count == 0 and remaining_laps <= max(2, 6 + offset):
				needs_pit = true
				target_compound = ideal_compound if ideal_compound in ["Wet", "Inter"] else _select_next_dry_compound(d, remaining_laps)
			elif pit_for_wear:
				needs_pit = true
				target_compound = ideal_compound if ideal_compound in ["Wet", "Inter"] else _select_next_dry_compound(d, remaining_laps)

			if needs_pit and _is_dry_tire_compound(target_compound) and target_compound == compound \
			and pit_count == 0 and not bool(d.get("used_rain_tire", false)) \
			and _get_used_dry_compounds(d).size() < 2:
				target_compound = _select_next_dry_compound(d, remaining_laps)
			
		if needs_pit:
			d["is_in_pit"] = true
			d["map_pit_lap"] = current_lap
			d["map_pit_started_at"] = race_elapsed_time
			d["map_pit_normal_lap_duration"] = _get_driver_lap_duration_for_map(d, base_track_lap)
			d["map_pit_previous_tire_compound"] = str(d.get("tire_compound", compound))
			d["map_pit_previous_tire_wear"] = float(d.get("tire_wear", 100.0))
			d["pit_stops"] += 1
			d["tire_wear"] = 100.0
			d["stint_lap"] = 1
			d["tire_compound"] = target_compound
			_record_used_compound(d, target_compound)
				
			var track_pit_lane_loss: float = float(track.get("pit_loss_time", randf_range(20.0, 25.0)))
			var team_name = str(d.get("Equipe", ""))
			var team = Database._get_team_by_name(team_name)
			
			var car_power = float(team.get("Motor", 80)) * 0.35 + float(team.get("Aero", 80)) * 0.40 + float(team.get("Chassi", 80)) * 0.25
			var normalized_power = clamp((car_power - 60.0) / 40.0, 0.0, 1.0)
			var base_stop_duration = lerp(3.0, 1.8, normalized_power) + randf_range(-0.1, 0.1)
			base_stop_duration = clamp(base_stop_duration, 1.8, 3.0)
			
			var team_morale = float(d.get("Moral", 75.0))
			var error_chance = clamp(0.12 - (team_morale * 0.001), 0.01, 0.18)
			var pit_error_msg = ""
			
			if randf() < error_chance:
				var extra_time = randf_range(2.5, 5.0)
				base_stop_duration += extra_time
				pit_error_msg = _tr("RACE_LOG_PIT_ERROR") % str(snapped(extra_time, 0.1))
				
			var pit_lap_neutralization_multiplier: float = 1.0
			var pit_lane_loss_multiplier: float = 1.0
			match safety_car_status:
				"SC":
					pit_lap_neutralization_multiplier = 1.45
					pit_lane_loss_multiplier = 0.4
				"VSC":
					pit_lap_neutralization_multiplier = 1.25
					pit_lane_loss_multiplier = 0.7
				"YELLOW":
					pit_lap_neutralization_multiplier = 1.15
					pit_lane_loss_multiplier = 0.85
			var effective_pit_lane_loss: float = track_pit_lane_loss * pit_lane_loss_multiplier
			var served_penalty_seconds := _serve_pending_time_penalties(d)
			var total_pit_time_loss: float = effective_pit_lane_loss + base_stop_duration + served_penalty_seconds
			
			# Penalidades de aderência e chuva aplicadas no pit lap base
			var pit_lap_base: float = (base_track_lap + _calculate_tire_lap_delta(target_compound, 1)) * get_track_condition_lap_time_multiplier() * pit_lap_neutralization_multiplier
			var lap_time: float = pit_lap_base + total_pit_time_loss + randf_range(-0.2, 0.2)
			d["map_pit_stop_duration"] = total_pit_time_loss
			d["map_pit_lap_duration"] = lap_time
			
			d["TempoTotal"] += lap_time
			d["LastLapTime"] = lap_time
			_process_driver_sectors(d, pit_lap_base)
			
			pit_stop_log_events.append({
				"lap": current_lap,
				"driver": str(d["Nome"]),
				"team": str(d["Equipe"]),
				"stop_duration": str(snapped(base_stop_duration, 0.1)),
				"pit_loss": str(snapped(total_pit_time_loss, 0.1)),
				"error": pit_error_msg
			})
		else:
			var team_name = str(d.get("Equipe", ""))
			var team = Database._get_team_by_name(team_name)
			
			var car_power = float(team.get("Motor", 80)) * 0.35 + float(team.get("Aero", 80)) * 0.40 + float(team.get("Chassi", 80)) * 0.25
			var car_time_bonus = (car_power - 50.0) * 0.060
			
			var driver_skill = _get_effective_driver_skill(d, "Corrida")
			var driver_time_bonus = (driver_skill - 50.0) * 0.013
			
			var tire_delta = _calculate_tire_lap_delta(compound, stint_lap)
			var tire_wear_percent := 100.0 - float(d.get("tire_wear", 100.0))
			var degradation_step := float(d.get("tire_degradation_per_5pct", 0.07))
			var tire_degradation: float = floorf(tire_wear_percent / 5.0) * degradation_step
			
			var compound_weather_penalty = 0.0
			#Muita chuva
			if water_level >= 50.0:
				if compound == "Wet":
					compound_weather_penalty = 0.0
				elif compound == "Inter":
					compound_weather_penalty = 3.0
				else:
					compound_weather_penalty = 15.0
			#Chuva fraca
			elif water_level >= 16.0 and water_level < 50.0:
				if compound == "inter":
					compound_weather_penalty = 0.0
				elif compound == "Wet":
					compound_weather_penalty = 3.0
				else:
					compound_weather_penalty = 7.0
			#Pista seca
			else:
				if compound == "Inter":
					compound_weather_penalty = 6.0
				elif compound == "Wet":
					compound_weather_penalty = 8.5
				else:
					compound_weather_penalty = 0.0
				
			var morale_time_modifier = (50.0 - float(d.get("Moral", 75))) * 0.003
			
			var lap_time = base_track_lap - car_time_bonus - driver_time_bonus + tire_delta + tire_degradation + compound_weather_penalty + morale_time_modifier + pace_time_modifier + randf_range(-0.10, 0.10)
			
			lap_time *= get_track_condition_lap_time_multiplier()
			
			if safety_car_status == "SC":
				lap_time *= 1.45
			elif safety_car_status == "VSC":
				lap_time *= 1.25
			elif safety_car_status == "YELLOW":
				lap_time *= 1.15
				
			d["TempoTotal"] += lap_time
			d["LastLapTime"] = lap_time
			_process_driver_sectors(d, lap_time)
			
			if lap_time < float(session_fastest_lap.get("time", 999.0)):
				session_fastest_lap = {"driver": d["Nome"], "time": lap_time}
			
		_check_track_limits(d)
		if bool(d.get("race_finished", false)):
			continue

		var morale_val = float(d.get("Moral", 75))
		var crash_chance = 0.005 if morale_val < 40 else 0.002
		if water_level > 15.0 and _check_wet_race_dnf_risk(d):
			crash_chance += 0.004
			
		if randf() < crash_chance:
			var is_crash = randf() >= 0.6
			accident_sector = randi_range(1, 3)
			d["Status"] = "Abandonou (Acidente)" if is_crash else "Abandonou (Quebra)"
			d["retired_lap"] = current_lap
			d["is_in_pit"] = false
			d["dnf"] = true
			d["abandonou"] = true
			accident_this_lap = is_crash or accident_this_lap
			lap_events.append(_tr("RACE_LOG_DNF") % [d["Nome"], d["Equipe"], accident_sector, current_lap])

	_process_close_dnf_penalties()

	# Executa os duelos roda a roda em carros com gap < 0.3s
	if current_lap > 0:
		_process_wheel_to_wheel_battles()

	if accident_this_lap and safety_car_status == "NONE":
		incident_sector = accident_sector
		var roll = randf()
		if roll < 0.35:
			safety_car_status = "SC"
			safety_car_laps_left = randi_range(2, 3)
			lap_events.append(_tr("RACE_EVENT_SC") + " (" + str(incident_sector) + ")")
		elif roll < 0.60:
			safety_car_status = "VSC"
			safety_car_laps_left = randi_range(1, 2)
			lap_events.append(_tr("RACE_EVENT_VSC") + " (" + str(incident_sector) + ")")
		elif roll < 0.85:
			safety_car_status = "YELLOW"
			safety_car_laps_left = randi_range(1, 2)
			lap_events.append(_tr("RACE_EVENT_YELLOW") % incident_sector)
		else:
			safety_car_status = "RED_FLAG"
			red_flag_active = true
			pending_red_flag_modal = true
			for driver in race_drivers:
				if bool(driver.get("manager_controlled", false)) and str(driver.get("Status", "")) == "Na Pista":
					driver["red_flag_strategy_confirmed"] = false
					driver["red_flag_tire_compound"] = str(driver.get("tire_compound", "Medium"))
			lap_events.append(_tr("RACE_EVENT_RED") % incident_sector)

	_sort_race_drivers()

	if safety_car_status == "SC":
		var active_order: Array = []
		var retired_order: Array = []
		for driver in race_drivers:
			if str(driver.get("Status", "")) == "Na Pista":
				active_order.append(driver)
			else:
				retired_order.append(driver)

		for driver in active_order.duplicate():
			if not bool(driver.get("is_in_pit", false)):
				continue
			var driver_name := str(driver.get("Nome", ""))
			var old_position := int(starting_positions.get(driver_name, active_order.find(driver)))
			var current_position := active_order.find(driver)
			var minimum_position := mini(old_position + 1, active_order.size() - 1)
			if current_position < minimum_position:
				active_order.erase(driver)
				active_order.insert(minimum_position, driver)

		race_drivers = active_order + retired_order
		var current_accumulated_gap = 0.00
		for i in range(race_drivers.size()):
			if race_drivers[i]["Status"] == "Na Pista":
				if i == 0:
					race_drivers[i]["TempoTotal"] = race_drivers[0]["TempoTotal"]
				else:
					var delta = randf_range(0.150, 0.380)
					current_accumulated_gap += delta
					race_drivers[i]["TempoTotal"] = race_drivers[0]["TempoTotal"] + current_accumulated_gap

	if flag_at_lap_start in ["SC", "VSC", "YELLOW"] and safety_car_status == flag_at_lap_start:
		safety_car_laps_left -= 1
		if safety_car_laps_left <= 0:
			safety_car_status = "NONE"
			incident_sector = 0
			lap_events.append(_tr("RACE_EVENT_GREEN"))

	for pit_event in pit_stop_log_events:
		var reenter_pos := race_drivers.size()
		for index in range(race_drivers.size()):
			if str(race_drivers[index].get("Nome", "")) == str(pit_event["driver"]):
				reenter_pos = index + 1
				break
		pit_logs.append(_tr("RACE_LOG_PIT_STOP") % [
			int(pit_event["lap"]),
			str(pit_event["driver"]),
			str(pit_event["team"]),
			str(pit_event["stop_duration"]),
			str(pit_event["pit_loss"]),
			reenter_pos,
			str(pit_event["error"])
		])

	race_logs.append_array(lap_events)
	pit_logs.append_array(lap_pit_events)
	
	return {
		"finished": is_race_finished,
		"lap": current_lap,
		"events": lap_events,
		"standings": race_drivers,
		"red_flag": pending_red_flag_modal
	}

func finish_race() -> void:
	if is_race_finished:
		return
	_apply_unserved_penalties_at_finish()
	race_logs.append_array(_disqualify_finishers_without_pit_stops())
	for driver in race_drivers:
		if str(driver.get("Status", "")) != "Na Pista":
			continue
		driver["Status"] = "Finalizou"
		driver["race_finished"] = true
		driver["race_finish_progress"] = float(driver.get(
			"race_progress_total",
			float(driver.get("completed_laps", current_lap))
		))
		driver["finish_time"] = float(driver.get("finish_time", driver.get("TempoTotal", 0.0)))
		driver["retired_lap"] = total_laps
	current_lap = total_laps
	_sort_race_drivers()
	is_race_finished = true
	is_race_running = false

func _check_track_limits(driver: Dictionary) -> void:
	var ovr := float(driver.get("ovr", driver.get("OVR", 75.0)))
	var base_risk := (95 - ovr) / 12.0
	var track_limit_chance := base_risk / 90.0
	match str(driver.get("estilo", "Normal")):
		"Conservador":
			track_limit_chance = (base_risk - 0.3) / 90.0
		"Agressivo", "Ataque Máximo":
			track_limit_chance = (base_risk + 0.3) / 90.0
	track_limit_chance = clampf(track_limit_chance, 0.0, 1.0)
	if randf() >= track_limit_chance:
		return

	var track_limits := int(driver.get("track_limits", 0)) + 1
	driver["track_limits"] = track_limits
	if track_limits % 3 == 0:
		_issue_time_penalty(driver, 5, "track_limits")

func _issue_time_penalty(driver: Dictionary, seconds: int, reason: String) -> void:
	var penalties: Array = driver.get("penalties", [])
	var description := ""
	var notification := ""
	if reason == "track_limits":
		var count := int(driver.get("track_limits", 0))
		description = _tr("RACE_PENALTY_TOOLTIP_TRACK_LIMIT") % [seconds]
		notification = _tr("RACE_PENALTY_TRACK_LIMIT") % [current_lap, driver.get("Nome", "Piloto"), count, seconds]
	else:
		description = _tr("RACE_PENALTY_TOOLTIP_COLLISION_TIME")
		notification = _tr("RACE_PENALTY_COLLISION_TIME") % [current_lap, driver.get("Nome", "Piloto")]
	penalties.append({
		"type": "time",
		"seconds": seconds,
		"description": description,
		"status": "pending",
		"issued_lap": current_lap
	})
	driver["penalties"] = penalties
	penalty_logs.append(notification)

func _issue_drive_through_penalty(driver: Dictionary) -> void:
	var penalties: Array = driver.get("penalties", [])
	penalties.append({
		"type": "drive_through",
		"seconds": 0,
		"description": _tr("RACE_PENALTY_TOOLTIP_DRIVE_THROUGH"),
		"status": "pending",
		"issued_lap": current_lap
	})
	driver["penalties"] = penalties
	penalty_logs.append(_tr("RACE_PENALTY_COLLISION_DRIVE_THROUGH") % [current_lap, driver.get("Nome", "Piloto")])

func _process_close_dnf_penalties() -> void:
	var handled_drivers: Dictionary = {}
	for retired_driver in race_drivers:
		if int(retired_driver.get("retired_lap", -1)) != current_lap:
			continue
		for active_driver in race_drivers:
			if str(active_driver.get("Status", "")) != "Na Pista":
				continue
			var active_name := str(active_driver.get("Nome", ""))
			if handled_drivers.has(active_name):
				continue
			var time_gap := absf(float(active_driver.get("TempoTotal", 0.0)) - float(retired_driver.get("TempoTotal", 0.0)))
			if time_gap >= 0.1:
				continue

			handled_drivers[active_name] = true
			var penalty_roll := randf()
			if penalty_roll < 0.6:
				break
			if penalty_roll < 0.9:
				_issue_time_penalty(active_driver, 10, "close_dnf")
			else:
				_issue_drive_through_penalty(active_driver)
			break

func _get_pending_drive_through(driver: Dictionary) -> Dictionary:
	for penalty in driver.get("penalties", []):
		if str(penalty.get("type", "")) == "drive_through" and str(penalty.get("status", "")) == "pending":
			return penalty
	return {}

func _serve_pending_time_penalties(driver: Dictionary) -> float:
	var served_seconds := 0.0
	for penalty in driver.get("penalties", []):
		if str(penalty.get("type", "")) != "time" or str(penalty.get("status", "")) != "pending":
			continue
		var seconds := int(penalty.get("seconds", 0))
		served_seconds += seconds
		penalty["status"] = "served"
		penalty["served_lap"] = current_lap
		penalty_logs.append(_tr("RACE_PENALTY_TIME_SERVED") % [current_lap, driver.get("Nome", "Piloto"), seconds])
	return served_seconds

func _apply_unserved_penalties_at_finish() -> void:
	for driver in race_drivers:
		if str(driver.get("Status", "")) != "Na Pista":
			continue
		for penalty in driver.get("penalties", []):
			if str(penalty.get("status", "")) != "pending":
				continue
			if str(penalty.get("type", "")) == "drive_through":
				driver["TempoTotal"] += 20.0
				penalty["status"] = "time_added"
				penalty_logs.append(_tr("RACE_PENALTY_DRIVE_THROUGH_TIME") % driver.get("Nome", "Piloto"))
			else:
				var seconds := int(penalty.get("seconds", 0))
				driver["TempoTotal"] += seconds
				penalty["status"] = "time_added"
				penalty_logs.append(_tr("RACE_PENALTY_TIME_ADDED") % [seconds, driver.get("Nome", "Piloto")])

func _disqualify_finishers_without_pit_stops() -> Array:
	var disqualification_events: Array = []
	for driver in race_drivers:
		if str(driver.get("Status", "")) != "Na Pista" or int(driver.get("pit_stops", 0)) > 0:
			continue
		driver["Status"] = "Desclassificado"
		driver["dnf"] = true
		driver["abandonou"] = true
		driver["disqualified"] = true
		driver["retired_lap"] = 0
		disqualification_events.append(_tr("RACE_LOG_DQ_NO_PIT") % str(driver.get("Nome", "")))
	return disqualification_events

func _sort_race_drivers() -> void:
	race_drivers.sort_custom(func(a, b):
		var a_finished := str(a.get("Status", "")) == "Finalizou"
		var b_finished := str(b.get("Status", "")) == "Finalizou"
		if a_finished != b_finished:
			return a_finished
		if a_finished:
			var a_finish_progress := float(a.get("race_finish_progress", a.get("race_progress_total", 0.0)))
			var b_finish_progress := float(b.get("race_finish_progress", b.get("race_progress_total", 0.0)))
			if not is_equal_approx(a_finish_progress, b_finish_progress):
				return a_finish_progress > b_finish_progress
			return float(a.get("finish_time", a.get("TempoTotal", 0.0))) \
				< float(b.get("finish_time", b.get("TempoTotal", 0.0)))
		var a_active := str(a.get("Status", "")) == "Na Pista"
		var b_active := str(b.get("Status", "")) == "Na Pista"
		if a_active != b_active:
			return a_active
		var a_disqualified := bool(a.get("disqualified", false))
		var b_disqualified := bool(b.get("disqualified", false))
		if a_disqualified != b_disqualified:
			return not a_disqualified
		if a_active:
			return float(a.get("TempoTotal", 0.0)) < float(b.get("TempoTotal", 0.0))
		return int(a.get("retired_lap", 0)) > int(b.get("retired_lap", 0))
	)

var quali_weather_timer: float = 0.0

func _calculate_driver_lap_pace(driver_data: Dictionary, base_track_time: float, is_wet_flag: bool) -> float:
	var overall = _get_effective_driver_skill(driver_data, "Corrida")
	var rain_skill = _get_effective_driver_skill(driver_data, "HabilidadeChuva")
	
	var effective_skill = rain_skill if is_wet_flag else overall
	var skill_time_bonus = (effective_skill - 50.0) * 0.015
	
	return base_track_time - skill_time_bonus

func _check_wet_race_dnf_risk(driver_data: Dictionary) -> bool:
	var rain_skill = _get_effective_driver_skill(driver_data, "HabilidadeChuva")
	var wet_mistake_risk = (100.0 - rain_skill) * 0.0001
	return randf() < wet_mistake_risk

func _process_wheel_to_wheel_battles() -> void:
	if safety_car_status != "NONE":
		return

	var active_drivers: Array = []
	for d in race_drivers:
		if d.get("Status", "Na Pista") == "Na Pista" \
		and not bool(d.get("race_finished", false)):
			active_drivers.append(d)
			
	if active_drivers.size() < 2:
		return
		
	for i in range(1, active_drivers.size()):
		var attacker = active_drivers[i]
		var defender = active_drivers[i - 1]
		
		var gap = float(attacker.get("TempoTotal", 0.0)) - float(defender.get("TempoTotal", 0.0))
		
		if gap > 0.0 and gap <= 0.3:
			var ovt_skill = _get_effective_driver_skill(attacker, "Ultrapassagem")
			var def_skill = _get_effective_driver_skill(defender, "Defesa")
			
			var success_rate = 0.50 + ((ovt_skill - def_skill) / 200.0)
			success_rate = clampf(success_rate, 0.15, 0.85)
			
			if randf() < success_rate:
				var swap_time = float(defender["TempoTotal"]) - 0.05
				attacker["TempoTotal"] = swap_time
				

# Processa o ciclo de voltas e avanço de cada piloto na qualificação
func process_quali_tick(delta: float) -> void:
	if is_quali_done(): return
	
	var tick_start_time := quali_time_elapsed
	quali_time_elapsed += delta
	quali_total_elapsed_time += delta
	track_condition_time_accumulator += delta
	while track_condition_time_accumulator >= 90.0:
		var condition_events: Array = []
		_process_weather_and_water_accumulation(condition_events)
		race_logs.append_array(condition_events)
		track_condition_time_accumulator -= 90.0
	var current_limit = quali_durations.get(quali_phase, 1080.0)
	_accumulate_quali_traffic(delta)
	
	if quali_time_elapsed >= current_limit and not quali_checker_flag:
		quali_checker_flag = true
		for d in active_quali_drivers:
			var state := str(d.get("quali_state", "Box"))
			if state == "Hot Lap":
				d["force_in_lap"] = true
			elif state != "Box":
				d["quali_state"] = "Box"
				d["is_in_pit"] = true
				d["progress"] = 0.0
				d["quali_retry_allowed"] = false

	for d in active_quali_drivers:
		var st = str(d.get("quali_state", "Box"))
		if st == "Box":
			var is_manager_driver := bool(d.get("manager_controlled", false))
			if quali_checker_flag or not bool(d.get("quali_retry_allowed", true)):
				continue
			if is_manager_driver and not bool(d.get("quali_queue_pending", false)):
				d["timer_state"] = maxf(0.0, float(d.get("timer_state", 0.0)) - delta)
				continue
			if not is_manager_driver and not bool(d.get("quali_queue_pending", false)):
				d["timer_state"] = float(d.get("timer_state", 0.0)) - delta
				if float(d["timer_state"]) > 0.0:
					continue
				d["quali_queue_pending"] = true
				d["quali_release_at"] = maxf(tick_start_time, quali_next_release_at)
				quali_next_release_at = float(d["quali_release_at"]) + randf_range(
					QUALI_RELEASE_COOLDOWN_MIN_SECONDS,
					QUALI_RELEASE_COOLDOWN_MAX_SECONDS
				)
			var progress_delta := delta
			if bool(d.get("quali_queue_pending", false)):
				var release_at := float(d.get("quali_release_at", tick_start_time))
				if quali_time_elapsed < release_at:
					continue
				progress_delta = maxf(0.0, quali_time_elapsed - maxf(tick_start_time, release_at))
				d["quali_queue_pending"] = false
			else:
				d["timer_state"] = float(d.get("timer_state", 0.0)) - delta
				if float(d["timer_state"]) > 0.0:
					continue
				progress_delta = maxf(0.0, -float(d["timer_state"]))

			d["quali_state"] = "Em pista"
			d["tire_compound"] = str(d.get(
				"quali_requested_tire",
				_get_ideal_compound_for_water(water_level)
			))
			d["estilo"] = str(d.get("quali_requested_pace", d.get("estilo", "Normal")))
			d.erase("quali_requested_tire")
			d.erase("quali_requested_pace")
			d["is_in_pit"] = false
			d["has_left_pits"] = true
			d["progress"] = progress_delta
			d["map_progress_origin"] = progress_delta
			d["quali_retry_allowed"] = false
			d["force_in_lap"] = true
			d["quali_lap_duration"] = _get_base_track_lap_time() * 1.08
			race_logs.append(_tr("RACE_LOG_QUALI_LEAVE_PIT") % str(d.get("Nome", "Piloto")))
			continue
			
		d["progress"] = float(d.get("progress", 0.0)) + delta
		
		# Concluiu uma volta na pista
		while str(d.get("quali_state", "Box")) != "Box":
			var lap_duration := maxf(1.0, float(d.get("quali_lap_duration", _get_base_track_lap_time())))
			if float(d["progress"]) < lap_duration:
				break
			d["progress"] = float(d["progress"]) - lap_duration
			st = str(d.get("quali_state", "Box"))
			if st == "Em pista":
				# Transiciona da volta de saída para a volta rápida oficial (Hot Lap)
				d["quali_state"] = "Hot Lap"
				d["map_progress_origin"] = float(d["progress"])
				d["pending_lap_time"] = _calculate_simulated_lap_time(d)
				d["quali_lap_duration"] = d["pending_lap_time"]
				d["quali_traffic_delay"] = 0.0
			elif st == "Hot Lap":
				# Simula o tempo de volta com base no OVR e no Power Index
				var lap_time = float(d.get("pending_lap_time", 0.0))
				if lap_time <= 0.0:
					lap_time = _calculate_simulated_lap_time(d)
				lap_time += float(d.get("quali_traffic_delay", 0.0))
				d["quali_traffic_delay"] = 0.0
				record_driver_quali_lap(d, lap_time)
				_process_driver_sectors(d, lap_time)
				
				# Se o jogador marcou para recolher ou se é IA, entra no box após o Hot Lap
				if d.get("force_in_lap", true):
					d["quali_state"] = "Em Entrada"
					d["map_progress_origin"] = float(d["progress"])
					d["quali_lap_duration"] = _get_base_track_lap_time() * 1.08
				else:
					d["quali_state"] = "Hot Lap" # Permite continuar para outra volta rápida
					d["map_progress_origin"] = float(d["progress"])
					d["pending_lap_time"] = _calculate_simulated_lap_time(d)
					d["quali_lap_duration"] = d["pending_lap_time"]
			elif st == "Em Entrada":
				d["quali_state"] = "Box"
				d["is_in_pit"] = true
				d["progress"] = 0.0
				d["timer_state"] = randf_range(30.0, 120.0)
				d["quali_retry_allowed"] = quali_time_elapsed + float(d["timer_state"]) < float(current_limit)
				d["force_in_lap"] = true
				race_logs.append(_tr("RACE_LOG_QUALI_RETURN_PIT") % str(d.get("Nome", "Piloto")))

	if quali_checker_flag:
		var drivers_finished_lap := true
		for d in active_quali_drivers:
			if str(d.get("quali_state", "Box")) != "Box":
				drivers_finished_lap = false
				break
		if drivers_finished_lap:
			_advance_quali_session()

func _accumulate_quali_traffic(delta: float) -> void:
	if delta <= 0.0:
		return
	var hot_lap_drivers: Array = []
	var slow_drivers: Array = []
	for driver in active_quali_drivers:
		var state := str(driver.get("quali_state", "Box"))
		if state == "Hot Lap":
			hot_lap_drivers.append(driver)
		elif state in ["Em pista", "Em Entrada"]:
			slow_drivers.append(driver)
	for hot_driver in hot_lap_drivers:
		var hot_progress := _get_quali_traffic_progress(hot_driver)
		for slow_driver in slow_drivers:
			if str(hot_driver.get("Nome", "")) == str(slow_driver.get("Nome", "")):
				continue
			var distance_ahead := fposmod(
				(_get_quali_traffic_progress(slow_driver) - hot_progress) * _get_track_direction_sign(),
				1.0
			)
			var distance_seconds := distance_ahead * _get_base_track_lap_time()
			if distance_seconds <= 0.01 or distance_seconds > 1.0:
				continue
			var traffic_multiplier := maxf(0.0, float(track.get("traffic_penalty_multiplier", 1.0)))
			var traffic_delay := randf_range(0.05, 0.1) * delta * traffic_multiplier
			hot_driver["quali_traffic_delay"] = float(
				hot_driver.get("quali_traffic_delay", 0.0)
			) + traffic_delay
			break

func _get_quali_traffic_progress(driver: Dictionary) -> float:
	var state := str(driver.get("quali_state", "Box"))
	var lap_duration := maxf(
		1.0,
		float(driver.get("quali_lap_duration", _get_base_track_lap_time()))
	)
	var fraction := clampf(float(driver.get("progress", 0.0)) / lap_duration, 0.0, 1.0)
	var start_finish := fposmod(float(track.get("PontoLargada", 0.0)), 1.0)
	var direction_sign := _get_track_direction_sign()
	var start_progress := start_finish
	var segment_fraction := 1.0
	if state == "Em pista":
		start_progress = fposmod(float(track.get("SaidaBox", start_finish)), 1.0)
		segment_fraction = fposmod((start_finish - start_progress) * direction_sign, 1.0)
	elif state == "Em Entrada":
		var entry_progress := float(track.get("EntradaBox", -1.0))
		if entry_progress >= 0.0:
			segment_fraction = fposmod((entry_progress - start_finish) * direction_sign, 1.0)
	return fposmod(start_progress + direction_sign * segment_fraction * fraction, 1.0)

func _get_track_direction_sign() -> float:
	return -1.0 if bool(track.get("SentidoInverso", false)) else 1.0

# Calcula o tempo de volta em segundos de forma coerente com o desempenho do carro
func _calculate_simulated_lap_time(driver_dict: Dictionary) -> float:
	var base_track_time = _get_base_track_lap_time()
	var driver_ovr = float(driver_dict.get("ovr", driver_dict.get("OVR", 75.0)))
	var team_power = float(Database.get_team_power_index(driver_dict.get("Equipe", ""))["overall"])
	
	var time_modifier = (100.0 - driver_ovr) * 0.05 + (100.0 - team_power) * 0.08
	match str(driver_dict.get("estilo", "Normal")):
		"Conservador":
			time_modifier += 0.2
		"Agressivo", "Ataque Máximo":
			time_modifier -= 0.2
	var random_variance = randf_range(-0.25, 0.25)
	
	return (base_track_time + time_modifier + random_variance) * get_track_condition_lap_time_multiplier()

# Atualiza os tempos de volta do piloto na classificação
func record_driver_quali_lap(driver_dict: Dictionary, lap_time: float) -> void:
	# 1. Atualiza sempre a última volta realizada
	driver_dict["LastLapTime"] = lap_time
	driver_dict["last_lap"] = lap_time
	
	# 2. Pega o tempo atual registrado como melhor volta
	var current_best = float(driver_dict.get("BestQualiTime", driver_dict.get("best_lap", 999.0)))
	
	# Se current_best for 0.0, menor que 10.0 ou 999.0, significa que não tinha tempo válido ainda
	if current_best <= 10.0 or current_best >= 900.0:
		current_best = 999.0
		
	# Se a nova volta for mais rápida que a anterior (ou for a primeira volta válida)
	if lap_time < current_best and lap_time > 30.0:
		driver_dict["BestQualiTime"] = lap_time
		driver_dict["best_lap"] = lap_time

func _process_weather_and_water_accumulation(lap_events: Array, elapsed_time_factor: float = 1.0) -> void:
	if forecast_laps_left > 0:
		forecast_laps_left = max(0, forecast_laps_left - int(ceil(elapsed_time_factor)))
		if forecast_laps_left == 0 and pending_weather_change != "NONE":
			match pending_weather_change:
				"RAIN_START":
					rain_intensity = randf_range(1.0, 1.5)
					weather_state = _tr("RACE_WEATHER_LIGHT_RAIN")
					weather_forecast = _tr("RACE_WEATHER_LIGHT_RAIN")
					lap_events.append(_tr("RACE_EVENT_STARTED_LIGHT_RAIN"))
				"RAIN_HEAVY":
					rain_intensity = randf_range(2.0, 3.0)
					weather_state = _tr("RACE_WEATHER_HEAVY_RAIN")
					weather_forecast = _tr("RACE_WEATHER_HEAVY_RAIN")
					lap_events.append(_tr("RACE_EVENT_HEAVY_RAIN"))
				"RAIN_STOP":
					rain_intensity = 0.0
					weather_state = _tr("RACE_WEATHER_CLOUDY")
					weather_forecast = _tr("RACE_WEATHER_SUNNY")
					lap_events.append(_tr("RACE_EVENT_RAIN_STOPPED"))
			pending_weather_change = "NONE"
	else:
		var chance = track.get("ChanceChuva", 0.20)
		if rain_intensity == 0.0 and randf() < (chance * 0.005 * elapsed_time_factor):
			forecast_laps_left = randi_range(3, 6)
			pending_weather_change = "RAIN_START"
			weather_forecast = _tr("RACE_FORECAST_RAIN")
			lap_events.append(_tr("RACE_LOG_RADAR_RAIN"))
		elif rain_intensity > 0.0 and randf() < (0.01 * elapsed_time_factor):
			forecast_laps_left = randi_range(3, 5)
			if rain_intensity < 2.0 and randf() < 0.4:
				pending_weather_change = "RAIN_HEAVY"
				weather_forecast = _tr("RACE_FORECAST_STORM")
				lap_events.append(_tr("RACE_LOG_RADAR_STORM"))
			else:
				pending_weather_change = "RAIN_STOP"
				weather_forecast = _tr("RACE_FORECAST_DRY")
				lap_events.append(_tr("RACE_LOG_RADAR_STOP"))

	# One completed lap represents 90 seconds of track evolution.
	if rain_intensity > 0.0:
		water_level = minf(100.0, water_level + WATER_GAIN_PER_LAP * elapsed_time_factor)
		track_grip = maxf(0.0, track_grip - GRIP_LOSS_PER_WET_LAP * elapsed_time_factor)
	else:
		track_grip = minf(100.0, track_grip + GRIP_GAIN_PER_DRY_LAP * elapsed_time_factor)
		if water_level > 0.0:
			water_level = maxf(0.0, water_level - WATER_DRYING_PER_LAP * elapsed_time_factor)
			if water_level == 0.0 and weather_state != _tr("RACE_WEATHER_SUNNY"):
				weather_state = _tr("RACE_WEATHER_SUNNY")
				weather_forecast = _tr("RACE_WEATHER_SUNNY")
				lap_events.append(_tr("RACE_EVENT_TRACK_DRY"))

func are_manager_red_flag_strategies_confirmed() -> bool:
	for driver in race_drivers:
		if str(driver.get("Status", "")) == "Na Pista" \
		and bool(driver.get("manager_controlled", false)) \
		and not bool(driver.get("red_flag_strategy_confirmed", false)):
			return false
	return true

func resolve_red_flag_restart() -> bool:
	if not pending_red_flag_modal:
		return false
	if str(Database.game_mode) == "manager" and not are_manager_red_flag_strategies_confirmed():
		return false

	pending_red_flag_modal = false
	red_flag_active = false
	safety_car_status = "NONE"
	incident_sector = 0
	
	for d in race_drivers:
		if d["Status"] == "Na Pista":
			var choice: String
			if bool(d.get("manager_controlled", false)):
				choice = _canonical_tire_compound(str(d.get("red_flag_tire_compound", d.get("tire_compound", "Medium"))))
			else:
				choice = _get_ideal_compound_for_water(water_level)
				if choice not in ["Wet", "Inter"]:
					choice = _select_next_dry_compound(d, total_laps - current_lap)
			d["tire_compound"] = choice
			d["tire_wear"] = 100.0
			d["stint_lap"] = 1
			_record_used_compound(d, choice)
			d["red_flag_strategy_confirmed"] = false

	var accumulated_start_gap = 0.0
	for i in range(race_drivers.size()):
		if race_drivers[i]["Status"] == "Na Pista":
			race_drivers[i]["TempoTotal"] = accumulated_start_gap
			accumulated_start_gap += 0.200

	race_logs.append(_tr("RACE_LOG_RESTART") % current_lap)
	return true

func _select_next_dry_compound(driver: Dictionary, remaining_laps: int) -> String:
	var used := _get_used_dry_compounds(driver)
	var candidates: Array = []
	
	if remaining_laps <= 14: candidates = ["Soft", "Medium", "Hard"]
	elif remaining_laps <= 28: candidates = ["Medium", "Soft", "Hard"]
	else: candidates = ["Hard", "Medium", "Soft"]
		
	for c in candidates:
		if not used.has(c):
			return c
			
	return candidates[0]

func calculate_mechanical_dnf_chance(team_reliability: float, team_name: String = "") -> bool:
	var total_team_failure_chance = maxf(100.0 - team_reliability, 0.4) 
	var driver_failure_chance_gp = (total_team_failure_chance / 100.0) / 4.0 
	if Database.is_player_team(team_name):
		var difficulty_adjustment := Database.get_manager_difficulty_modifier("dnf_chance")
		if difficulty_adjustment < 0.0:
			driver_failure_chance_gp *= 1.0 + difficulty_adjustment
		else:
			driver_failure_chance_gp += difficulty_adjustment
		driver_failure_chance_gp = clampf(driver_failure_chance_gp, 0.0, 1.0)
	var lap_failure_chance = driver_failure_chance_gp / float(max(total_laps, 1))
	return randf() < lap_failure_chance

func _get_effective_driver_skill(driver_data: Dictionary, skill_name: String) -> float:
	var base_val = float(driver_data.get(skill_name, driver_data.get("Overall", 75)))
	var has_temp_bonus = int(driver_data.get("bonus_temporario_laps", 0)) > 0
	
	if has_temp_bonus:
		return base_val + 2.0
	return base_val

func _get_driver_lap_duration_for_map(driver: Dictionary, fallback: float) -> float:
	var duration := float(driver.get("LastLapTime", 0.0))
	if duration <= 0.0 or duration >= 900.0:
		duration = fallback
	return maxf(1.0, duration)

func request_manager_pit_stop(driver_name: String, tire_compound: String = "", driving_style: String = "") -> bool:
	for driver in race_drivers:
		if str(driver.get("Nome", "")).strip_edges().to_lower() != driver_name.strip_edges().to_lower():
			continue
		if not bool(driver.get("manager_controlled", false)) or str(driver.get("Status", "")) != "Na Pista":
			pit_logs.append(_tr("RACE_LOG_PIT_UNAVAILABLE") % driver_name)
			return false
		if bool(driver.get("race_finished", false)):
			pit_logs.append(_tr("RACE_LOG_PIT_UNAVAILABLE") % driver_name)
			return false
		if current_lap == 0:
			return confirm_manager_pre_race_strategy(driver_name, tire_compound, driving_style)
		if pending_red_flag_modal:
			return confirm_manager_pre_race_strategy(driver_name, tire_compound, driving_style)
		if bool(driver.get("is_in_pit", false)):
			pit_logs.append(_tr("RACE_LOG_PIT_ALREADY") % driver_name)
			return false
		if current_lap >= total_laps - 1:
			pit_logs.append(_tr("RACE_LOG_PIT_LAST_LAP") % driver_name)
			return false
		var requested_compound := _canonical_tire_compound(tire_compound) if not tire_compound.is_empty() else str(driver.get("tire_compound", "Medium"))
		if not ["Soft", "Medium", "Hard", "Inter", "Wet"].has(requested_compound):
			pit_logs.append(_tr("RACE_LOG_PIT_INVALID_TIRE") % driver_name)
			return false
		var used_dry_compounds := _get_used_dry_compounds(driver)
		if current_lap >= total_laps - 2 \
		and _get_ideal_compound_for_water(water_level) not in ["Wet", "Inter"] \
		and not bool(driver.get("used_rain_tire", false)) \
		and used_dry_compounds.size() < 2 \
		and (not _is_dry_tire_compound(requested_compound) or used_dry_compounds.has(requested_compound)):
			pit_logs.append(_tr("RACE_LOG_PIT_TWO_COMPOUNDS"))
			return false
		driver["pit_requested"] = true
		driver["pit_requested_tire"] = requested_compound
		driver["planned_pit_tire"] = driver["pit_requested_tire"]
		if not driving_style.is_empty():
			driver["pit_requested_driving_style"] = driving_style
		return true
	pit_logs.append(_tr("RACE_LOG_PIT_DRIVER_MISSING") % driver_name)
	return false

func confirm_manager_pre_race_strategy(driver_name: String, tire_compound: String, driving_style: String) -> bool:
	if current_lap != 0 and not pending_red_flag_modal:
		return false
	var selected_compound := _canonical_tire_compound(tire_compound)
	if not ["Soft", "Medium", "Hard", "Inter", "Wet"].has(selected_compound):
		return false

	for driver in race_drivers:
		if str(driver.get("Nome", "")).strip_edges().to_lower() != driver_name.strip_edges().to_lower():
			continue
		if not bool(driver.get("manager_controlled", false)) or str(driver.get("Status", "")) != "Na Pista":
			return false

		if pending_red_flag_modal:
			driver["red_flag_tire_compound"] = selected_compound
			driver["red_flag_strategy_confirmed"] = true
		else:
			driver["tire_compound"] = selected_compound
			driver["used_compounds"] = []
			driver["used_rain_tire"] = false
			_record_used_compound(driver, selected_compound)
			driver["tire_wear"] = 100.0
			driver["stint_lap"] = 0
			driver["planned_pit_tire"] = ""
			driver["pit_requested"] = false
			driver["pit_requested_tire"] = ""
			driver["pre_race_strategy_confirmed"] = true
		if not driving_style.is_empty():
			driver["estilo"] = driving_style
		return true
	return false

func are_manager_pre_race_strategies_confirmed() -> bool:
	for driver in race_drivers:
		if bool(driver.get("manager_controlled", false)) \
		and str(driver.get("Status", "")) == "Na Pista" \
		and not bool(driver.get("pre_race_strategy_confirmed", false)):
			return false
	return true

# Exemplo de verificação dentro da simulação da corrida por volta
func _check_manager_planned_pit_stop(car: Dictionary, current_lap: int) -> void:
	if not car.get("is_player", false): return
	
	var p_idx = int(car.get("driver_idx", -1))
	var strategies = Database.user_team.get("race_strategies", {})
	
	if strategies.has(p_idx):
		var strat = strategies[p_idx]
		var pit_stops = strat.get("pit_stops", [])
		
		for stop in pit_stops:
			# Se a volta atual for a volta planejada para a parada
			if int(stop["lap"]) == current_lap:
				car["status"] = "Volta de Entrada"
				car["next_pneu"] = stop["tire"] # Agenda o pneu escolhido pelo jogador!

func _setup_quali_driver_entry(driver_dict: Dictionary) -> Dictionary:
	var entry = driver_dict.duplicate(true)
	
	# Garante que o tempo inicial de classificação seja 999.0 para não travar na P1 com 0:00.000
	entry["BestQualiTime"] = 999.0
	entry["LastLapTime"] = 999.0
	entry["quali_state"] = "Box"
	entry["is_in_pit"] = true
	entry["progress"] = 0.0
	entry["map_progress_origin"] = 0.0
	entry["has_left_pits"] = false
	
	return entry
