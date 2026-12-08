extends "res://addons/godot_ai/testing/test_suite.gd"

const RaceEngineScript = preload("res://race_engine.gd")
const RaceViewScript = preload("res://views/race_view.gd")

func suite_name() -> String:
	return "race_progress_and_qualifying"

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
