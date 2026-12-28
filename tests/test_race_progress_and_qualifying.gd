extends "res://addons/godot_ai/testing/test_suite.gd"

const RaceEngineScript = preload("res://race_engine.gd")
const RaceViewScript = preload("res://views/race_view.gd")
const PreSeasonViewScript = preload("res://views/pre_season_view.gd")

func suite_name() -> String:
	return "race_progress_and_qualifying"

func test_practice_outlap_follows_reverse_track_direction() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.2,
		"SaidaBox": 0.1,
		"SentidoInverso": true
	}
	race_engine.quali_phase = "FP1"
	race_engine.active_quali_drivers = [{
		"Nome": "Practice Driver",
		"Equipe": "Ferrari",
		"manager_controlled": false,
		"practice_state": "Volta de Saída",
		"practice_progress": 0.05,
		"practice_live_lap_duration": 100.0
	}]
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.track_map_renderer = RaceViewScript.TrackMapRenderer.new()
	race_view.add_child(race_view.track_map_renderer)

	race_view._update_practice_track_map_positions()

	assert_true(
		absf(float(race_view.track_map_renderer.car_markers[0]["progress"]) - 0.05) < 0.0001,
		"Practice out-laps should move from pit exit in the configured reverse direction"
	)
	race_view.free()

func test_preseason_upgrade_frequency_is_equal_for_player_and_ai_teams() -> void:
	var preseason_view = PreSeasonViewScript.new()
	preseason_view.team_testing_upgrades.clear()
	preseason_view.team_testing_lap_counts.clear()

	for _lap in range(80):
		preseason_view._record_testing_lap("Player Team")
		preseason_view._record_testing_lap("AI Team")

	assert_true(
		preseason_view.team_testing_upgrades.has("Player Team")
		and preseason_view.team_testing_upgrades.has("AI Team")
		and int(preseason_view.team_testing_lap_counts["Player Team"]) == 0
		and int(preseason_view.team_testing_lap_counts["AI Team"]) == 0,
		"Each team should receive the same number of upgrades per 80 completed team laps"
	)
	preseason_view.free()

func test_lap_timing_refresh_does_not_rewrite_live_race_gaps() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.current_lap = 3
	race_engine.race_drivers = [
		{
			"Nome": "Leader",
			"Status": "Na Pista",
			"race_progress_total": 2.8,
			"TempoTotal": 300.0,
			"LastLapTime": 100.0
		},
		{
			"Nome": "Follower",
			"Status": "Na Pista",
			"race_progress_total": 2.6,
			"TempoTotal": 305.0,
			"LastLapTime": 101.0
		}
	]
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0

	race_view._refresh_race_grid_driver_snapshots(true)

	assert_true(
		is_equal_approx(float(race_engine.race_drivers[0]["race_progress_total"]), 2.8)
		and is_equal_approx(float(race_engine.race_drivers[1]["race_progress_total"]), 2.6),
		"Official lap timing updates should not reset positions to pre-neutralization gaps"
	)
	race_view.free()

func test_team_order_yields_to_selected_teammate_without_driver_attributes() -> void:
	var race_engine = RaceEngineScript.new()
	var defender := {
		"Nome": "Team Leader",
		"Equipe": "Ferrari",
		"Status": "Na Pista",
		"TempoTotal": 100.0,
		"LastLapTime": 100.0,
		"normal_lap_time": 100.0,
		"race_lap_duration_current": 100.0,
		"race_progress_total": 1.5,
		"Defesa": 99
	}
	var attacker := {
		"Nome": "Second Driver",
		"Equipe": "Ferrari",
		"Status": "Na Pista",
		"TempoTotal": 99.95,
		"LastLapTime": 100.0,
		"normal_lap_time": 100.0,
		"race_lap_duration_current": 100.0,
		"race_progress_total": 1.499,
		"Ultrapassagem": 0,
		"manager_controlled": true
	}
	race_engine.race_drivers = [defender, attacker]

	assert_true(
		race_engine.set_team_order_driver("Second Driver"),
		"Team orders should accept a manager-controlled driver"
	)
	race_engine._process_wheel_to_wheel_battles()
	assert_true(
		is_equal_approx(float(defender["TempoTotal"]), 100.2)
		and is_equal_approx(float(defender["LastLapTime"]), 100.2)
		and is_equal_approx(float(defender["normal_lap_time"]), 100.2)
		and is_equal_approx(float(defender["race_lap_duration_current"]), 100.2)
		and float(attacker["race_progress_total"]) > float(defender["race_progress_total"])
		and is_equal_approx(
			float(attacker["progress_acumulado"]),
			float(attacker["race_progress_total"])
		)
		and float(attacker["TempoTotal"]) < float(defender["TempoTotal"]),
		"The teammate should yield by 0.2 seconds and let the selected driver pass on track"
	)

	var restored_engine = RaceEngineScript.new()
	restored_engine.restore_state(race_engine.serialize_state())
	assert_true(
		restored_engine.team_order_driver_name == "Second Driver",
		"Team-order selection should survive saving and restoring a race"
	)

	assert_true(
		race_engine.set_team_order_driver(""),
		"Neutral should clear the active team order"
	)
	defender["TempoTotal"] = 100.0
	defender["LastLapTime"] = 100.0
	defender["normal_lap_time"] = 100.0
	defender["race_lap_duration_current"] = 100.0
	attacker["TempoTotal"] = 100.1
	race_engine._process_wheel_to_wheel_battles()
	assert_true(
		is_equal_approx(float(defender["TempoTotal"]), 100.0)
		and is_equal_approx(float(defender["LastLapTime"]), 100.0)
		and is_equal_approx(float(defender["normal_lap_time"]), 100.0)
		and is_equal_approx(float(defender["race_lap_duration_current"]), 100.0),
		"Neutral should leave the default overtake logic in control"
	)

	race_engine.set_team_order_driver("Second Driver")
	var interloper := {
		"Nome": "Other Team Driver",
		"Equipe": "McLaren",
		"Status": "Na Pista",
		"TempoTotal": 100.05
	}
	defender["TempoTotal"] = 100.0
	attacker["TempoTotal"] = 100.1
	race_engine.race_drivers = [defender, attacker, interloper]
	race_engine._process_wheel_to_wheel_battles()
	assert_true(
		is_equal_approx(float(defender["TempoTotal"]), 100.0)
		and is_equal_approx(float(defender["LastLapTime"]), 100.0),
		"Team orders should not apply when another car is between the teammates"
	)

func test_safety_car_unlapping_uses_normal_pace_until_rejoining_pack() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {"PontoLargada": 0.0}
	race_engine.total_laps = 20
	race_engine.current_lap = 5
	race_engine.safety_car_status = "SC"
	race_engine.safety_car_laps_left = 2
	race_engine.race_drivers = [
		{
			"Nome": "Leader",
			"Status": "Na Pista",
			"race_progress_total": 5.2,
			"LastLapTime": 100.0,
			"normal_lap_time": 100.0
		},
		{
			"Nome": "Lapped Driver",
			"Status": "Na Pista",
			"race_progress_total": 4.2,
			"LastLapTime": 100.0,
			"normal_lap_time": 100.0
		},
		{
			"Nome": "Unlapped Driver",
			"Status": "Na Pista",
			"race_progress_total": 4.6,
			"LastLapTime": 100.0,
			"normal_lap_time": 100.0
		}
	]
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0
	race_engine.initialize_safety_car_state()
	var progress_before := float(race_engine.race_drivers[1]["race_progress_total"])

	race_view._advance_safety_car_driver_progress()

	var progress_delta := float(
		race_engine.race_drivers[1]["race_progress_total"]
	) - progress_before
	assert_true(
		absf(progress_delta - 0.01) < 0.0001
		and race_engine.safety_car_unlapping_drivers.has("Lapped Driver")
		and not race_engine.safety_car_unlapping_drivers.has("Unlapped Driver"),
		"Lapped cars should move at normal lap pace instead of accelerating to the pack"
	)
	race_view.free()

func test_free_practice_sessions_run_for_one_hour_and_advance_to_qualifying() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.0,
		"ComprimentoKM": 5.0,
		"VelocidadeMediaKMH": 180.0
	}
	race_engine.quali_phase = "FP1"
	race_engine.active_quali_drivers = [{
		"Nome": "Practice Driver",
		"Equipe": "Ferrari",
		"ovr": 80.0,
		"manager_controlled": false,
		"practice_state": "Box",
		"practice_lap_duration": 100.0,
		"practice_best_lap": 999.0,
		"practice_progress": 0.0,
		"practice_laps": 0,
		"practice_retired": false,
		"BestQualiTime": 999.0
	}]

	race_engine.process_practice_tick(1.0)
	assert_true(
		str(race_engine.active_quali_drivers[0]["practice_state"]) == "Box"
		and int(race_engine.active_quali_drivers[0]["practice_laps"]) == 0,
		"Drivers should remain in the pits until the practice session starts"
	)
	assert_true(race_engine.start_practice_session(), "Practice should start")
	for _second in range(3599):
		race_engine.process_practice_tick(1.0)
	assert_true(
		not race_engine.is_practice_session_complete(),
		"Practice should remain active until one full simulation hour passes"
	)
	race_engine.process_practice_tick(1.0)
	assert_true(
		race_engine.is_practice_session_complete(),
		"Practice should end after exactly 3600 simulation seconds"
	)
	assert_true(
		int(race_engine.active_quali_drivers[0]["practice_laps"]) > 0,
		"Practice laps should be recorded"
	)
	assert_true(
		float(race_engine.active_quali_drivers[0]["BestQualiTime"]) == 999.0,
		"Practice results must not populate qualifying lap times"
	)

	race_engine.track_grip = 73.0
	assert_true(race_engine.advance_practice_session(), "FP1 should advance to FP2")
	assert_true(race_engine.quali_phase == "FP2", "The next session should be FP2")
	assert_true(
		int(race_engine.active_quali_drivers[0]["practice_laps"]) == 0,
		"Each practice session should have an independent lap count"
	)
	assert_true(
		str(race_engine.active_quali_drivers[0]["practice_state"]) == "Box",
		"The next practice session should put drivers back in the pits"
	)
	assert_true(
		is_equal_approx(race_engine.track_grip, 73.0),
		"Grip should carry over from FP1 to FP2"
	)
	race_engine.practice_session_complete = true
	assert_true(race_engine.advance_practice_session(), "FP2 should advance to FP3")
	assert_true(
		is_equal_approx(race_engine.track_grip, 73.0),
		"Grip should carry over from FP2 to FP3"
	)
	race_engine.track_grip = 75.0
	race_engine.practice_session_complete = true
	assert_true(race_engine.advance_practice_session(), "FP3 should advance to Q1")
	assert_true(race_engine.quali_phase == "Q1", "Qualifying should begin after FP3")
	assert_true(
		race_engine.track_grip >= 0.0 and race_engine.track_grip <= 40.0,
		"Grip should reset to its session baseline when qualifying starts"
	)

func test_track_grip_resets_again_when_race_starts() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.quali_phase = "Q3"
	race_engine.track_grip = 75.0
	race_engine.water_level = 10.0

	race_engine._advance_quali_session()

	assert_true(
		race_engine.quali_phase == "FINISHED"
		and is_equal_approx(race_engine.track_grip, 0.0),
		"Grip should reset again for the race, including on a wet track"
	)

func test_manager_practice_release_is_preserved_when_session_starts() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.0,
		"SaidaBox": 0.1,
		"EntradaBox": 0.1,
		"ComprimentoKM": 5.0,
		"VelocidadeMediaKMH": 180.0
	}
	race_engine.quali_phase = "FP1"
	var ai_driver := {
		"Nome": "AI Driver",
		"Equipe": "McLaren",
		"manager_controlled": false,
		"practice_state": "Box",
		"practice_lap_duration": 1000.0,
		"practice_progress": 0.0,
		"practice_laps": 0,
		"practice_retired": false
	}
	var manager_driver := {
		"Nome": "Manager Driver",
		"Equipe": "Ferrari",
		"manager_controlled": true,
		"practice_state": "Box",
		"practice_lap_duration": 1000.0,
		"practice_progress": 0.0,
		"practice_laps": 0,
		"practice_retired": false,
		"tire_wear": 100.0
	}
	race_engine.active_quali_drivers = [ai_driver, manager_driver]

	assert_true(
		race_engine.request_practice_driver_release(manager_driver, "Hard", "Agressivo"),
		"The Manager should be able to queue a driver before the session starts"
	)
	assert_true(
		bool(manager_driver["practice_queue_pending"])
		and float(manager_driver["practice_release_at"]) >= 0.0,
		"A manual release request should receive a valid queue time immediately"
	)
	assert_true(race_engine.start_practice_session(), "Practice should start")
	var manager_release_at := float(manager_driver["practice_release_at"])
	var restored_engine = RaceEngineScript.new()
	restored_engine.restore_state(race_engine.serialize_state())
	var restored_ai_driver: Dictionary = restored_engine.active_quali_drivers[0]
	var restored_manager_driver: Dictionary = restored_engine.active_quali_drivers[1]
	assert_true(
		restored_engine.practice_session_started
		and bool(restored_manager_driver["practice_queue_pending"])
		and not bool(restored_ai_driver.get("practice_queue_pending", false)),
		"Starting practice should preserve the player request and leave AI release to its own draw"
	)
	restored_engine.process_practice_tick(manager_release_at + 1.0)

	assert_true(
		str(restored_manager_driver["practice_state"]) in ["Volta de Saída", "Em pista"]
		and str(restored_ai_driver["practice_state"]) in ["Box", "Volta de Saída", "Em pista"],
		"The Manager release should respect its cooldown, and AI release should remain randomized"
	)
	var ai_stints: Array = restored_ai_driver["practice_ai_stints"]
	assert_true(
		ai_stints.size() >= 2,
		"Each AI driver should have an internal multi-stint plan"
	)
	assert_true(
		str(restored_manager_driver["tire_compound"]) == "Hard"
		and str(restored_manager_driver["estilo"]) == "Agressivo",
		"The selected practice tire and pace should be applied on pit release"
	)
	assert_true(float(restored_manager_driver["practice_progress"]) > 0.0,
		"A queued Manager release should begin making track progress")
	assert_true(
	float(restored_manager_driver["practice_ai_pit_time_left"]) == 0.0,
	"The Manager cooldown should be consumed when leaving the garage"
	)
	assert_true(
		restored_engine.request_practice_driver_recall(restored_manager_driver),
		"The Manager should be able to recall a driver from practice"
	)
	restored_manager_driver["practice_state"] = "Em pista"
	restored_manager_driver["practice_progress"] = 0.99
	restored_manager_driver["practice_lap_duration"] = 1000.0
	restored_engine.process_practice_tick(20.0)
	assert_true(
		str(restored_manager_driver["practice_state"]) == "Volta de Entrada"
		and not bool(restored_manager_driver["practice_recall_requested"]),
		"A recalled driver should start an in-lap after completing its circuit"
	)
	restored_engine.process_practice_tick(10.0)
	assert_true(
		str(restored_manager_driver["practice_state"]) == "Box"
		and float(restored_manager_driver["practice_ai_pit_time_left"]) >= 300.0,
		"The in-lap should enter the box and start the randomized release cooldown"
	)
	assert_true(
		float(restored_manager_driver["practice_tire_wear"]) < 100.0
		and float(restored_manager_driver["tire_wear"]) == 100.0,
		"Practice laps should consume separate tire wear without changing race tire state"
	)
	restored_engine._release_practice_driver(restored_ai_driver)
	restored_ai_driver["practice_state"] = "Em pista"
	restored_ai_driver["practice_progress"] = 0.99
	restored_ai_driver["practice_lap_duration"] = 100.0
	restored_ai_driver["practice_ai_laps_remaining"] = 1
	restored_engine.water_level = 8.0
	restored_engine.rain_intensity = 1.0
	restored_engine.process_practice_tick(2.0)
	restored_engine.process_practice_tick(10.0)
	var updated_ai_stints: Array = restored_ai_driver["practice_ai_stints"]
	assert_true(
		str(restored_ai_driver["practice_state"]) == "Box"
		and int(restored_ai_driver["practice_ai_stint_index"]) == 0
		and float(restored_ai_driver["practice_ai_pit_time_left"]) > 0.0
		and str(updated_ai_stints[0]["compound"]) == "Inter",
		"AI drivers should select a new stint based on current rain conditions"
	)
	restored_ai_driver["practice_ai_pit_time_left"] = 0.0
	var ai_release_attempts := 0
	while str(restored_ai_driver["practice_state"]) == "Box" \
	and ai_release_attempts < 100:
		restored_engine.process_practice_tick(3.14)
		ai_release_attempts += 1
	assert_true(
		str(restored_ai_driver["practice_state"]) in ["Volta de Saída", "Em pista"]
		and ai_release_attempts > 0
		and float(restored_ai_driver["practice_tire_wear"]) == 100.0
		and str(restored_ai_driver["tire_compound"]) == str(updated_ai_stints[0]["compound"]),
		"AI drivers should wait for their randomized release after cooldown, then start a fresh stint"
	)

func test_practice_tire_wear_matches_preseason_style_factors() -> void:
	var race_engine = RaceEngineScript.new()
	var normal_driver := {"estilo": "Normal", "practice_tire_wear": 100.0}
	var conservative_driver := {
		"estilo": "Conservador",
		"practice_tire_wear": 100.0
	}
	var aggressive_driver := {
		"estilo": "Agressivo",
		"practice_tire_wear": 100.0
	}

	var normal_wear := race_engine._apply_practice_tire_wear(normal_driver)
	var conservative_wear := race_engine._apply_practice_tire_wear(conservative_driver)
	var aggressive_wear := race_engine._apply_practice_tire_wear(aggressive_driver)
	assert_true(
		normal_wear >= 95.5 and normal_wear <= 97.5
		and conservative_wear >= 97.3 and conservative_wear <= 98.5
		and aggressive_wear >= 92.8 and aggressive_wear <= 96.0,
		"Practice tire degradation should use the same pace multipliers as preseason"
	)
	race_engine.water_level = 25.0
	assert_true(
		race_engine._get_compound_weather_penalty("Inter") == 0.0,
		"Intermediate tires should have no weather penalty on a damp track"
	)

func test_practice_ai_strategy_considers_track_and_weather_conditions() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.water_level = 8.0
	race_engine.rain_intensity = 1.0
	assert_true(
		race_engine._get_practice_ai_weather_compound() == "Inter",
		"Active light rain should favor intermediate tires even at low water levels"
	)
	race_engine.rain_intensity = 2.2
	assert_true(
		race_engine._get_practice_ai_weather_compound() == "Wet",
		"Heavy rain should favor wet tires before the water level reaches 50 percent"
	)
	race_engine.rain_intensity = 0.0
	race_engine.pending_weather_change = "RAIN_START"
	assert_true(
		race_engine._get_practice_ai_weather_compound() == "Inter",
		"An incoming rain forecast should influence the next stint"
	)
	race_engine.pending_weather_change = "NONE"
	race_engine.track_grip = 20.0
	var low_grip_plan := race_engine._create_ai_practice_stint_plan()
	assert_true(
		str(low_grip_plan[0]["style"]) == "Conservador",
		"Low track grip should make the AI choose a more conservative stint"
	)

func test_practice_tire_column_displays_remaining_wear() -> void:
	var race_view = RaceViewScript.new()
	var race_engine = RaceEngineScript.new()
	var race_grid := GridContainer.new()
	race_view.engine = race_engine
	race_view.race_grid_node = race_grid
	race_engine.active_quali_drivers = [{
		"Nome": "Practice Driver",
		"Equipe": "Williams",
		"tire_compound": "Medium",
		"practice_tire_wear": 63.6,
		"practice_best_lap": 999.0,
		"practice_last_lap": 999.0,
		"practice_laps": 0,
		"practice_state": "Box",
		"practice_queue_pending": false,
		"practice_retired": false
	}]

	race_view._render_practice_grid()
	var tire_cell := race_grid.get_child(12) as Label
	var tire_cell_text := tire_cell.text if tire_cell != null else "<missing>"
	assert_true(
		tire_cell != null and tire_cell.text.ends_with("64%"),
		"The practice tire column should show the rounded remaining wear; got %s"
			% tire_cell_text
	)
	race_view.free()
	race_grid.free()

func test_practice_grid_penalties_change_the_starting_order() -> void:
	var race_engine = RaceEngineScript.new()
	var first := {"Nome": "First", "practice_grid_penalty": 0}
	var second := {"Nome": "Second", "practice_grid_penalty": 1}
	var third := {"Nome": "Third", "practice_grid_penalty": 0}
	var fourth := {"Nome": "Fourth", "practice_grid_penalty": 0}

	var penalized_grid: Array = race_engine._apply_practice_grid_penalties(
		[first, second, third, fourth]
	)
	assert_true(
		str(penalized_grid[1]["Nome"]) == "Third"
		and str(penalized_grid[2]["Nome"]) == "Second",
		"A one-place penalty should move a driver behind the next unpenalized qualifier"
	)

func test_saved_race_state_is_only_reused_for_its_track() -> void:
	var race_view = RaceViewScript.new()
	var current_track := {"Nome": "Current GP", "PontoLargada": 0.1}
	var saved_track := {"Nome": "Current GP", "PontoLargada": 0.1}
	var previous_track := {"Nome": "Previous GP", "PontoLargada": 0.4}

	assert_true(
		race_view._tracks_match(saved_track, current_track),
		"A save from the current track should be resumable"
	)
	assert_true(
		not race_view._tracks_match(previous_track, current_track),
		"A previous GP state must not replace the new weekend's FP1 setup"
	)

func test_live_gap_uses_continuous_accumulated_progress() -> void:
	var race_view = RaceViewScript.new()
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.0,
		"ComprimentoKM": 5.0,
		"VelocidadeMediaKMH": 180.0
	}
	race_engine.is_race_running = true
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0
	race_view.simulation_tick_accumulator = 0.5

	var leader := {
		"Nome": "Leader",
		"Status": "Na Pista",
		"race_progress_total": 1.25,
		"race_gap_seconds": 0.0,
		"LastLapTime": 100.0
	}
	var follower := {
		"Nome": "Follower",
		"Status": "Na Pista",
		"race_progress_total": 1.24,
		"race_gap_seconds": -5.396,
		"LastLapTime": 100.0
	}
	race_view.race_grid_driver_snapshots["Leader"] = leader.duplicate(true)
	race_view.race_grid_driver_snapshots["Follower"] = follower.duplicate(true)

	assert_true(
		absf(race_view._get_driver_live_progress(leader) - 1.255) < 0.0001,
		"Map/table progress should interpolate at the current simulation fraction"
	)
	assert_true(
		absf(race_view._get_driver_live_gap(follower, leader) - 1.0) < 0.0001,
		"Gap should be derived from accumulated track progress"
	)

func test_qualifying_release_queue_uses_randomized_cooldown() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {"PontoLargada": 0.0}
	var first_ai := {
		"Nome": "AI",
		"manager_controlled": false,
		"quali_state": "Box",
		"quali_retry_allowed": true
	}
	var manager_driver := {
		"Nome": "Manager",
		"manager_controlled": true,
		"quali_state": "Box",
		"quali_retry_allowed": true
	}
	race_engine.active_quali_drivers = [first_ai, manager_driver]
	race_engine._queue_quali_drivers_for_phase()

	assert_true(
		not bool(first_ai["quali_queue_pending"])
		and float(first_ai["timer_state"]) >= 2.0
		and float(first_ai["timer_state"]) <= 4.0,
		"AI drivers should wait for a randomized cooldown before their first release draw"
	)
	assert_true(not bool(manager_driver["quali_queue_pending"]), "Manager driver waits for a release order")
	manager_driver["timer_state"] = 0.0
	assert_true(
		race_engine.request_quali_driver_release(manager_driver, "Medium", "Normal"),
		"Manager release request should enter the queue"
	)
	assert_true(
		bool(manager_driver["quali_queue_pending"])
		and float(manager_driver["quali_release_at"]) == 0.0
		and float(first_ai["timer_state"]) > 0.0,
		"Manual release requests should not bypass or inherit the AI cooldown"
	)

func test_manager_qualifying_release_starts_from_the_queue() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.0,
		"ComprimentoKM": 5.0,
		"VelocidadeMediaKMH": 180.0
	}
	var manager_driver := {
		"Nome": "Manager",
		"manager_controlled": true,
		"quali_state": "Box",
		"quali_retry_allowed": true,
		"quali_lap_duration": 108.0,
		"progress": 0.0
	}
	race_engine.active_quali_drivers = [manager_driver]

	assert_true(
		race_engine.request_quali_driver_release(manager_driver, "Medium", "Normal"),
		"Manager release order should be accepted"
	)
	assert_true(
		str(manager_driver["quali_state"]) == "Box",
		"Queued driver should remain hidden in the garage until release"
	)
	race_engine.process_quali_tick(1.0)
	assert_true(
		str(manager_driver["quali_state"]) == "Em pista",
		"Driver should enter the out-lap when the queued release time arrives"
	)

func test_qualifying_release_is_rejected_when_session_time_is_insufficient() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.quali_time_elapsed = 1079.0
	race_engine.quali_next_release_at = 1080.0
	var manager_driver := {
		"Nome": "Manager",
		"manager_controlled": true,
		"quali_state": "Box",
		"quali_retry_allowed": true
	}

	assert_true(
		not race_engine.request_quali_driver_release(manager_driver, "Medium", "Normal"),
		"Release should be rejected when cooldown reaches the session limit"
	)
	assert_true(
		not bool(manager_driver.get("quali_queue_pending", false)),
		"Rejected release should not leave the driver queued"
	)

func test_only_hot_lap_driver_gets_traffic_delay() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.0,
		"EntradaBox": 0.9,
		"SaidaBox": 0.1,
		"ComprimentoKM": 100.0,
		"VelocidadeMediaKMH": 360.0
	}
	var hot_driver := {
		"Nome": "Hot",
		"quali_state": "Hot Lap",
		"progress": 516.1,
		"quali_lap_duration": 1000.0,
		"quali_traffic_delay": 0.0
	}
	var out_lap_driver := {
		"Nome": "Out Lap",
		"quali_state": "Em pista",
		"progress": 500.0,
		"quali_lap_duration": 1080.0
	}
	race_engine.active_quali_drivers = [hot_driver, out_lap_driver]
	race_engine._accumulate_quali_traffic(1.0)

	assert_true(
		float(hot_driver["quali_traffic_delay"]) >= 0.05
		and float(hot_driver["quali_traffic_delay"]) <= 0.1,
		"Hot lap should accumulate traffic delay when a slow car is just ahead"
	)
	assert_true(
		not out_lap_driver.has("quali_traffic_delay"),
		"Out lap driver should not receive a hot-lap traffic penalty"
	)

func test_grid_line_crossing_does_not_count_as_completed_lap() -> void:
	var race_view = RaceViewScript.new()
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.0,
		"ComprimentoKM": 5.0,
		"VelocidadeMediaKMH": 180.0
	}
	race_engine.is_race_running = true
	var driver := {
		"Nome": "Driver",
		"Status": "Na Pista",
		"race_progress_total": -0.005,
		"completed_laps": 0,
		"LastLapTime": 100.0
	}
	race_engine.race_drivers = [driver]
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0
	race_view.race_grid_driver_snapshots["Driver"] = driver.duplicate(true)
	race_view.race_driver_snapshot_laps["Driver"] = 0

	race_view._advance_race_driver_progress()
	assert_true(
		int(driver["completed_laps"]) == 0,
		"Crossing the start line from the grid should not count as a completed lap"
	)

func test_leader_crossing_finishes_race_without_extra_laps_for_lapped_drivers() -> void:
	var race_view = RaceViewScript.new()
	var race_engine = RaceEngineScript.new()
	race_engine.total_laps = 10
	race_engine.current_lap = 9
	race_engine.race_elapsed_time = 100.0
	race_engine.race_drivers = [
		{
			"Nome": "Leader",
			"Status": "Na Pista",
			"race_progress_total": 9.9,
			"pit_stops": 1,
			"normal_lap_time": 100.0,
			"TempoTotal": 1000.0
		},
		{
			"Nome": "One lap back",
			"Status": "Na Pista",
			"race_progress_total": 9.0,
			"pit_stops": 1,
			"normal_lap_time": 100.0,
			"TempoTotal": 1100.0
		},
		{
			"Nome": "Two laps back",
			"Status": "Na Pista",
			"race_progress_total": 8.0,
			"pit_stops": 1,
			"normal_lap_time": 100.0,
			"TempoTotal": 1050.0
		}
	]
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0
	race_engine.race_drivers[0]["race_progress_total"] = 10.0

	assert_true(
		not race_view._finish_race_on_leader_crossing({
			"Leader": 9.9,
			"One lap back": 9.0,
			"Two laps back": 8.0
		}),
		"Leader crossing should start the checkered flag without ending the race"
	)
	assert_true(not race_engine.is_finished(), "Other cars must finish at their own crossings")
	assert_true(
		race_engine.race_checkered_flag_active,
		"The checkered flag should begin when the leader completes the race distance"
	)
	assert_true(
		str(race_engine.race_drivers[0]["Status"]) == "Finalizou",
		"Leader should be finished at its own crossing"
	)
	assert_true(
		int(race_engine.race_drivers[0]["completed_laps"]) == 10,
		"Winner should complete the final lap"
	)

	race_engine.race_elapsed_time = 200.0
	race_engine.race_drivers[1]["race_progress_total"] = 10.0
	race_engine.race_drivers[2]["race_progress_total"] = 9.0
	assert_true(
		race_view._finish_race_on_leader_crossing(),
		"Race should finish after the remaining cars cross the line"
	)
	assert_true(race_engine.is_finished(), "All individual finishers should complete the race")
	assert_true(
		float(race_engine.race_drivers[1]["race_finish_progress"])
		> float(race_engine.race_drivers[2]["race_finish_progress"]),
		"Race order should follow distance, keeping the one-lap-back driver ahead"
	)
	assert_true(
		int(race_engine.race_drivers[1]["completed_laps"]) == 9
		and int(race_engine.race_drivers[2]["completed_laps"]) == 8,
		"Lapped cars should retain their distance when they finish after the leader"
	)
	assert_true(
		str(race_engine.race_drivers[1]["Status"]) == "Finalizou"
		and str(race_engine.race_drivers[2]["Status"]) == "Finalizou"
		and float(race_engine.race_drivers[1]["finish_time"])
			>= float(race_engine.race_drivers[0]["finish_time"]),
		"Trailing cars should finish after the leader, without extra classified laps"
	)

func test_unserved_finish_penalty_changes_order_at_individual_crossing() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.total_laps = 10
	race_engine.current_lap = 9
	race_engine.race_elapsed_time = 100.0
	race_engine.race_drivers = [
		{
			"Nome": "Leader",
			"Status": "Na Pista",
			"race_progress_total": 9.9,
			"normal_lap_time": 100.0,
			"pit_stops": 1
		},
		{
			"Nome": "Penalized",
			"Status": "Na Pista",
			"race_progress_total": 9.8,
			"normal_lap_time": 100.0,
			"pit_stops": 1,
			"penalties": [{"type": "time", "seconds": 5, "status": "pending"}]
		},
		{
			"Nome": "Clean",
			"Status": "Na Pista",
			"race_progress_total": 9.7,
			"normal_lap_time": 100.0,
			"pit_stops": 1,
			"penalties": []
		}
	]
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0
	race_engine.race_drivers[0]["race_progress_total"] = 10.0

	race_view._finish_race_on_leader_crossing({
		"Leader": 9.9,
		"Penalized": 9.8,
		"Clean": 9.7
	})
	race_engine.race_elapsed_time = 101.0
	race_engine.race_drivers[2]["race_progress_total"] = 10.0
	race_view._finish_race_on_leader_crossing()
	race_engine.race_elapsed_time = 102.0
	race_engine.race_drivers[1]["race_progress_total"] = 10.0
	race_view._finish_race_on_leader_crossing()

	assert_true(
		str(race_engine.race_drivers[1]["Nome"]) == "Clean"
		and float(race_engine.race_drivers[1]["finish_time"])
			< float(race_engine.race_drivers[2]["finish_time"]),
		"An unserved five-second penalty should put a one-second-behind finisher behind"
	)
	assert_true(
		str(race_engine.race_drivers[2]["penalties"][0]["status"]) == "time_added",
		"Pending penalty should be applied as the driver crosses after the flag"
	)

func test_finish_applies_pending_penalties_after_drivers_are_marked_finished() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.total_laps = 10
	race_engine.race_drivers = [
		{
			"Nome": "Time penalty",
			"Status": "Finalizou",
			"TempoTotal": 100.0,
			"race_finish_progress": 10.0,
			"pit_stops": 1,
			"penalties": [{"type": "time", "seconds": 5, "status": "pending"}]
		},
		{
			"Nome": "Drive through",
			"Status": "Finalizou",
			"TempoTotal": 110.0,
			"race_finish_progress": 9.0,
			"pit_stops": 1,
			"penalties": [{"type": "drive_through", "seconds": 0, "status": "pending"}]
		},
		{
			"Nome": "Clean finisher",
			"Status": "Finalizou",
			"TempoTotal": 102.0,
			"race_finish_progress": 9.8,
			"pit_stops": 1,
			"penalties": []
		}
	]

	race_engine.finish_race()

	var time_penalty_driver: Dictionary = {}
	var drive_through_driver: Dictionary = {}
	for driver in race_engine.race_drivers:
		if str(driver.get("Nome", "")) == "Time penalty":
			time_penalty_driver = driver
		elif str(driver.get("Nome", "")) == "Drive through":
			drive_through_driver = driver

	assert_true(
		is_equal_approx(float(time_penalty_driver["TempoTotal"]), 105.0)
		and str(time_penalty_driver["penalties"][0]["status"]) == "time_added",
		"Pending time penalties should be applied to finishers"
	)
	assert_true(
		is_equal_approx(float(drive_through_driver["TempoTotal"]), 130.0)
		and str(drive_through_driver["penalties"][0]["status"]) == "time_added",
		"Unserved drive-throughs should add their finish-time penalty"
	)
	assert_true(
		str(race_engine.race_drivers[1]["Nome"]) == "Clean finisher",
		"Time penalties should affect order among drivers on the same lap"
	)

func test_red_flag_restart_aligns_active_drivers_on_the_start_line() -> void:
	var race_engine = RaceEngineScript.new()
	var previous_game_mode := Database.game_mode
	Database.game_mode = "observer"
	race_engine.track = {
		"PontoLargada": 0.2,
		"ComprimentoKM": 5.0,
		"VelocidadeMediaKMH": 180.0
	}
	race_engine.current_lap = 5
	race_engine.pending_red_flag_modal = true
	race_engine.race_drivers = [
		{
			"Nome": "Leader",
			"Status": "Na Pista",
			"race_progress_total": 4.8,
			"TempoTotal": 120.0,
			"tire_compound": "Medium",
			"used_compounds": ["Medium"],
			"pit_stops": 1
		},
		{
			"Nome": "Chaser",
			"Status": "Na Pista",
			"race_progress_total": 4.4,
			"TempoTotal": 125.0,
			"tire_compound": "Hard",
			"used_compounds": ["Hard"],
			"pit_stops": 1
		},
		{
			"Nome": "Lapped",
			"Status": "Na Pista",
			"race_progress_total": 3.4,
			"TempoTotal": 130.0,
			"tire_compound": "Hard",
			"used_compounds": ["Hard"],
			"pit_stops": 1
		}
	]

	assert_true(race_engine.resolve_red_flag_restart(), "The restart should resolve")
	Database.game_mode = previous_game_mode
	var leader_progress := float(race_engine.race_drivers[0]["race_progress_total"])
	var chaser_progress := float(race_engine.race_drivers[1]["race_progress_total"])
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	assert_true(
		absf(leader_progress - 5.0) < 0.0001
		and absf(chaser_progress - (5.0 - 0.2 / 100.0)) < 0.0001
		and absf(float(race_engine.race_drivers[2]["race_progress_total"]) - (4.0 - 0.4 / 100.0)) < 0.0001
		and is_equal_approx(float(race_engine.race_drivers[0]["race_gap_seconds"]), 0.0)
		and is_equal_approx(float(race_engine.race_drivers[1]["race_gap_seconds"]), 0.2)
		and is_equal_approx(float(race_engine.race_drivers[2]["race_gap_seconds"]), 100.4),
		"Restarting should reset progress and timing gaps to the restart grid"
	)
	assert_true(
		absf(
			race_view._get_driver_map_position(race_engine.race_drivers[0])
			- race_view._get_driver_map_position(race_engine.race_drivers[1])
		) < 0.003,
		"Active cars should be visually aligned at the restart grid"
	)

func test_race_gap_closes_when_the_trailing_driver_is_faster() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.is_race_running = true
	var leader := {
		"Nome": "Leader",
		"Status": "Na Pista",
		"race_progress_total": 0.0,
		"normal_lap_time": 90.0
	}
	var trailing := {
		"Nome": "Trailing",
		"Status": "Na Pista",
		"race_progress_total": -0.067 / 90.0,
		"normal_lap_time": 89.843
	}
	race_engine.race_drivers = [leader, trailing]
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.race_lap_duration = 90.0
	var initial_gap := race_view._get_driver_live_gap(trailing, leader)
	leader["race_progress_total"] = 1.0
	trailing["race_progress_total"] = -0.067 / 90.0 + 90.0 / 89.843
	var updated_gap := race_view._get_driver_live_gap(trailing, leader)

	assert_true(
		updated_gap < initial_gap and updated_gap < 0.0
		and absf(updated_gap + 0.09) < 0.01,
		"A 0.157s faster lap should turn a 0.067s deficit into a 0.09s lead"
	)

func test_race_lap_timing_and_gap_apply_when_each_driver_crosses() -> void:
	var race_engine = RaceEngineScript.new()
	var leader := {
		"Nome": "Leader",
		"Status": "Na Pista",
		"race_progress_total": 1.0,
		"race_gap_seconds": 0.0,
		"race_timing_laps_applied": 0,
		"race_last_lap_time": 999.0,
		"LastLapTime": 90.0
	}
	var trailing := {
		"Nome": "Trailing",
		"Status": "Na Pista",
		"race_progress_total": 0.99,
		"race_gap_seconds": 2.0,
		"race_timing_laps_applied": 0,
		"race_last_lap_time": 999.0,
		"LastLapTime": 92.0
	}
	race_engine.race_drivers = [leader, trailing]
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view._queue_race_lap_timings(1, "Leader")
	race_view._apply_completed_race_lap_timings()

	assert_true(
		is_equal_approx(float(trailing["race_gap_seconds"]), 2.0)
		and is_equal_approx(float(trailing["race_last_lap_time"]), 999.0),
		"Lap results must remain pending until the individual driver crosses the line"
	)
	trailing["race_progress_total"] = 1.0
	race_view._apply_completed_race_lap_timings()
	assert_true(
		is_equal_approx(float(trailing["race_gap_seconds"]), 4.0)
		and is_equal_approx(float(trailing["race_last_lap_time"]), 92.0),
		"The driver's gap should accumulate its lap-time delta at its own crossing"
	)

func test_normal_race_pace_restores_after_vsc() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.safety_car_status = "VSC"
	var driver := {
		"Nome": "Driver",
		"normal_lap_time": 90.0,
		"LastLapTime": 112.5
	}
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.race_lap_duration = 90.0
	var vsc_rate := race_view._get_driver_progress_rate(driver)
	race_engine.safety_car_status = "NONE"
	var green_rate := race_view._get_driver_progress_rate(driver)

	assert_true(
		absf(vsc_rate - 1.0 / 112.5) < 0.00001
		and absf(green_rate - 1.0 / 90.0) < 0.00001,
		"Normal pace should be restored as soon as VSC ends"
	)

func test_practice_routes_use_pit_exit_and_entry_anchors() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.2,
		"SaidaBox": 0.1,
		"EntradaBox": 0.5
	}
	assert_true(
		absf(race_engine._get_practice_outlap_distance() - 0.1) < 0.0001,
		"The out-lap should run from the pit exit to the start-finish line"
	)
	assert_true(
		absf(race_engine._get_practice_inlap_distance() - 0.3) < 0.0001,
		"The in-lap should run from the start-finish line to pit entry"
	)

func test_practice_first_release_has_no_cooldown_but_releases_afterwards_do() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.quali_phase = "FP1"
	race_engine.practice_session_started = true
	var driver := {
		"Nome": "Manager Driver",
		"manager_controlled": true,
		"practice_state": "Box",
		"practice_release_count": 0,
		"practice_ai_pit_time_left": 0.0,
		"practice_lap_duration": 100.0,
		"practice_progress": 0.0
	}
	race_engine.active_quali_drivers = [driver]

	assert_true(
		race_engine.request_practice_driver_release(driver, "Hard", "Normal"),
		"The initial session release should not wait for a cooldown"
	)
	race_engine.process_practice_tick(0.1)
	assert_true(
		str(driver["practice_state"]) == "Volta de Saída"
		and float(driver["practice_ai_pit_time_left"]) == 0.0
		and int(driver["practice_release_count"]) == 1,
		"The first release should begin immediately without starting a cooldown"
	)
	assert_true(
		race_engine.request_practice_driver_recall(driver)
		and bool(driver["practice_recall_requested"]),
		"A driver should be recallable while still on the out-lap"
	)

	driver["practice_state"] = "Box"
	driver["practice_release_at"] = -1.0
	driver["practice_queue_pending"] = false
	driver["practice_recall_requested"] = false
	driver["practice_ai_pit_time_left"] = 10.0
	assert_true(
		not race_engine.request_practice_driver_release(driver, "Medium", "Normal"),
		"A second release should wait until the cooldown expires"
	)
	race_engine.process_practice_tick(10.0)
	assert_true(
		race_engine.request_practice_driver_release(driver, "Medium", "Normal"),
		"A second release should be allowed once the cooldown reaches zero"
	)

func test_practice_strategy_status_shows_remaining_box_cooldown() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.quali_phase = "FP1"
	race_engine.practice_time_elapsed = 100.0
	var driver := {
		"Nome": "Manager Driver",
		"manager_controlled": true,
		"practice_state": "Box",
		"practice_ai_pit_time_left": 65.0
	}
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine

	assert_true(
		"65 s" in race_view._get_practice_driver_status(driver),
		"The strategy status should show the cooldown without a progress bar"
	)

func test_custom_team_cash_breakdown_matches_the_calculated_balance() -> void:
	var preseason_view = PreSeasonViewScript.new()
	preseason_view.is_manager_offseason = false
	preseason_view.is_existing_team_mode = false
	preseason_view.budget_breakdown_label = Label.new()
	preseason_view._recalculate_budget()
	assert_true(
		is_equal_approx(preseason_view.initial_budget, 100.0)
		and is_equal_approx(preseason_view.remaining_budget, 100.0),
		"Custom teams should start with the same $100M cash shown by the calculation"
	)

	preseason_view.selected_drivers = [
		{"salario": 19.9},
		{"salario": 23.3}
	]
	preseason_view.selected_sponsors = [{"valor_temporada": 34.2}]
	preseason_view.selected_engine = {"preco": 22.5}
	preseason_view.selected_chassis = {"preco": 22.4}
	preseason_view._recalculate_budget()

	assert_true(
		absf(preseason_view.remaining_budget - 46.1) < 0.001,
		"Cash should reconcile sponsors, salaries, engine, and chassis costs"
	)
	for amount in ["100.0", "34.2", "43.2", "22.5", "22.4"]:
		assert_true(
			amount in preseason_view.budget_breakdown_label.text,
			"Budget breakdown should expose the $%sM component in '%s'"
				% [amount, preseason_view.budget_breakdown_label.text]
		)
	preseason_view.budget_breakdown_label.free()
	preseason_view.free()

func test_preseason_release_request_has_consistent_status_and_action_labels() -> void:
	var preseason_view = PreSeasonViewScript.new()
	var queued_driver := {
		"status": "Nos Boxes",
		"release_requested": true
	}

	assert_true(
		preseason_view._get_preseason_display_status(queued_driver)
			== Database.tr_text("PRESEASON_RELEASE_QUEUED")
		and preseason_view._get_preseason_driver_action_label(queued_driver)
			== Database.tr_text("PRESEASON_CANCEL_RELEASE"),
		"A queued release should be visible and cancellable while the simulation is paused"
	)
	queued_driver["release_requested"] = false
	assert_true(
		preseason_view._get_preseason_display_status(queued_driver)
			== Database.tr_text("RACE_STATUS_IN_PITS")
		and preseason_view._get_preseason_driver_action_label(queued_driver)
			== Database.tr_text("RACE_SEND_OUT"),
		"Canceling a queued release should immediately restore the in-pit state"
	)
	queued_driver["status"] = "Volta de Saída"
	assert_true(
		preseason_view._get_preseason_display_status(queued_driver)
			== Database.tr_text("RACE_STATUS_EXIT_LAP")
		and preseason_view._get_preseason_driver_action_label(queued_driver)
			== Database.tr_text("RACE_RECALL"),
		"An out-lap driver should immediately offer the recall action"
	)
	preseason_view.free()

func test_safety_car_limits_progress_through_the_pit_lane() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.current_lap = 3
	race_engine.race_elapsed_time = 12.0
	race_engine.safety_car_status = "SC"
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0
	race_view.race_driver_map_pit_routes["Pitting Driver"] = {
		"route_id": 1,
		"normal_lap_duration": 100.0,
		"entry_duration": 2.0,
		"stop_duration": 20.0,
		"pit_lane_fraction": 0.5
	}
	var driver := {
		"Nome": "Pitting Driver",
		"map_pit_lap": 3,
		"map_pit_route_id": 1,
		"map_pit_started_at": 0.0,
		"map_pit_lap_duration": 120.0,
		"map_pit_normal_lap_duration": 100.0
	}

	var progress_rate := race_view._get_driver_progress_rate(driver)

	assert_true(
		absf(progress_rate - 1.0 / 145.0) < 0.00001,
		"A pit stop during SC must not advance the driver faster than SC pace"
	)

	var leader := {
		"Nome": "Leader",
		"Status": "Na Pista",
		"race_progress_total": 1.0,
		"normal_lap_time": 100.0,
		"LastLapTime": 100.0
	}
	driver["Status"] = "Na Pista"
	driver["race_progress_total"] = 0.99
	driver["is_in_pit"] = true
	driver["normal_lap_time"] = 100.0
	driver["LastLapTime"] = 100.0
	race_engine.safety_car_phase = "BOXING"
	race_engine.safety_car_leader_lap_duration = 145.0
	race_engine.safety_car_regroup_duration_seconds = 100.0
	race_engine.safety_car_regroup_elapsed_seconds = 100.0
	var safety_car_order: Array[String] = ["Leader", "Pitting Driver"]
	race_engine.safety_car_order = safety_car_order
	race_engine.race_drivers = [leader, driver]
	race_view._advance_safety_car_driver_progress()
	assert_true(
		float(driver["race_progress_total"]) < float(leader["race_progress_total"]),
		"A pitting car should not jump ahead of the SC pack and then lose places"
	)
