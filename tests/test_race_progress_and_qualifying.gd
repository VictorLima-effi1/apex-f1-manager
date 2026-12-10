extends "res://addons/godot_ai/testing/test_suite.gd"

const RaceEngineScript = preload("res://race_engine.gd")
const RaceViewScript = preload("res://views/race_view.gd")

func suite_name() -> String:
	return "race_progress_and_qualifying"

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
	race_engine.process_practice_tick(3599.0)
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
		str(restored_manager_driver["practice_state"]) == "Em pista"
		and str(restored_ai_driver["practice_state"]) == "Box",
		"The queued Manager driver should leave immediately without relying on the AI draw"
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
		restored_engine.request_practice_driver_recall(restored_manager_driver),
		"The Manager should be able to recall a driver from practice"
	)
	restored_manager_driver["practice_progress"] = 0.99
	restored_engine.process_practice_tick(20.0)
	assert_true(
		str(restored_manager_driver["practice_state"]) == "Box"
		and not bool(restored_manager_driver["practice_recall_requested"]),
		"A recalled driver should return to the pits after completing its lap"
	)
	assert_true(
		float(restored_manager_driver["practice_tire_wear"]) < 100.0
		and float(restored_manager_driver["tire_wear"]) == 100.0,
		"Practice laps should consume separate tire wear without changing race tire state"
	)
	restored_engine._release_practice_driver(restored_ai_driver)
	restored_ai_driver["practice_progress"] = 0.99
	restored_ai_driver["practice_lap_duration"] = 100.0
	restored_ai_driver["practice_ai_laps_remaining"] = 1
	restored_engine.water_level = 8.0
	restored_engine.rain_intensity = 1.0
	restored_engine.process_practice_tick(2.0)
	var updated_ai_stints: Array = restored_ai_driver["practice_ai_stints"]
	assert_true(
		str(restored_ai_driver["practice_state"]) == "Box"
		and int(restored_ai_driver["practice_ai_stint_index"]) == 0
		and float(restored_ai_driver["practice_ai_pit_time_left"]) > 0.0
		and str(updated_ai_stints[0]["compound"]) == "Inter",
		"AI drivers should select a new stint based on current rain conditions"
	)
	var ai_release_attempts := 0
	while str(restored_ai_driver["practice_state"]) == "Box" \
	and ai_release_attempts < 100:
		restored_engine.process_practice_tick(3.14)
		ai_release_attempts += 1
	assert_true(
		str(restored_ai_driver["practice_state"]) == "Em pista"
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
		"LastLapTime": 100.0
	}
	var follower := {
		"Nome": "Follower",
		"Status": "Na Pista",
		"race_progress_total": 1.24,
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

	assert_true(bool(first_ai["quali_queue_pending"]), "AI release should be queued")
	assert_true(not bool(manager_driver["quali_queue_pending"]), "Manager driver waits for a release order")
	assert_true(
		race_engine.request_quali_driver_release(manager_driver, "Medium", "Normal"),
		"Manager release request should enter the queue"
	)
	var cooldown := float(manager_driver["quali_release_at"]) - float(first_ai["quali_release_at"])
	assert_true(
		cooldown >= 2.0 and cooldown <= 4.0,
		"Queued releases should be separated by 2 to 4 seconds"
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
	race_engine.race_drivers = [
		{
			"Nome": "Leader",
			"Status": "Na Pista",
			"race_progress_total": 10.0,
			"race_finished": true,
			"finish_time": 1000.0,
			"pit_stops": 1,
			"completed_laps": 10,
			"TempoTotal": 1000.0
		},
		{
			"Nome": "One lap back",
			"Status": "Na Pista",
			"race_progress_total": 9.0,
			"completed_laps": 9,
			"pit_stops": 1,
			"TempoTotal": 1100.0
		},
		{
			"Nome": "Two laps back",
			"Status": "Na Pista",
			"race_progress_total": 8.0,
			"completed_laps": 8,
			"pit_stops": 1,
			"TempoTotal": 1050.0
		}
	]
	race_view.engine = race_engine

	assert_true(
		race_view._finish_race_on_leader_crossing(),
		"Leader crossing the finish line should end the race"
	)
	assert_true(race_engine.is_finished(), "Race should finish at the leader's line crossing")
	assert_true(race_engine.current_lap == race_engine.total_laps, "Winner should complete the final lap")
	assert_true(
		float(race_engine.race_drivers[1]["race_finish_progress"])
		> float(race_engine.race_drivers[2]["race_finish_progress"]),
		"Race order should follow distance, keeping the one-lap-back driver ahead"
	)
	assert_true(
		int(race_engine.race_drivers[1]["completed_laps"]) == 9,
		"Trailing drivers should not receive extra completed laps at race finish"
	)
