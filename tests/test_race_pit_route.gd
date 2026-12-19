extends "res://addons/godot_ai/testing/test_suite.gd"

const RaceEngineScript = preload("res://race_engine.gd")
const RaceViewScript = preload("res://views/race_view.gd")

func suite_name() -> String:
	return "race_pit_route"

func test_post_pit_handoff_preserves_position_and_normal_speed() -> void:
	var race_view = track(RaceViewScript.new())
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.07,
		"EntradaBox": 0.97,
		"SaidaBox": 0.1,
		"ComprimentoKM": 5.278,
		"VelocidadeMediaKMH": 235.0
	}
	race_view.engine = race_engine

	var driver := {
		"map_pit_lap": 4,
		"map_pit_lap_duration": 109.0,
		"map_pit_stop_duration": 28.0,
		"map_pit_normal_lap_duration": race_engine._get_base_track_lap_time()
	}
	var route: Dictionary = race_view._get_driver_map_pit_route(driver, "Driver", 0.07)
	var route_duration := float(route["route_duration"])
	var normal_lap_duration := float(route["normal_lap_duration"])
	var elapsed := route_duration + 0.25
	var race_progress: float = race_view._get_driver_map_pit_progress(route, elapsed)
	var exit_position: float = race_view._get_driver_map_pit_progress(route, route_duration)
	var one_second_after_exit: float = race_view._get_driver_map_pit_progress(route, route_duration + 1.0)
	assert_true(
		absf(exit_position - 0.1) < 0.0001,
		"Pit route should end at the configured pit exit"
	)
	assert_true(
		absf(one_second_after_exit - exit_position - 1.0 / normal_lap_duration) < 0.0001,
		"Post-exit movement should use normal lap pace, not the remaining pit-lap time"
	)

	var first_position: float = race_view._get_driver_map_progress_after_pit(
		route,
		elapsed,
		race_progress
	)
	var expected_route_position: float = race_view._get_driver_map_pit_progress(route, elapsed)
	assert_true(
		absf(first_position - expected_route_position) < 0.0001,
		"Position should remain continuous at the pit-route handoff"
	)

	var next_position: float = race_view._get_driver_map_progress_after_pit(
		route,
		elapsed + 1.0,
		race_progress + 1.0 / normal_lap_duration
	)
	assert_true(
		absf(fposmod(next_position - first_position, 1.0) - 1.0 / normal_lap_duration) < 0.0001,
		"After pit service, map position should remain synchronized with live race progress"
	)

func test_pit_lane_progress_matches_the_map_route() -> void:
	var race_view = RaceViewScript.new()
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.0,
		"EntradaBox": 0.5,
		"SaidaBox": 0.8
	}
	race_engine.current_lap = 4
	race_engine.race_elapsed_time = 105.0
	race_engine.safety_car_status = "SC"
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0
	var driver := {
		"Nome": "Driver",
		"map_pit_lap": 4,
		"map_pit_route_id": 1,
		"map_pit_entry_progress": 0.5,
		"map_pit_started_at": 100.0,
		"map_pit_stop_duration": 10.0,
		"map_pit_lap_duration": 110.0,
		"map_pit_normal_lap_duration": 100.0,
		"race_lap_duration_current": 90.0
	}

	var route: Dictionary = race_view._get_driver_map_pit_route(
		driver,
		"Driver",
		0.0
	)
	assert_true(
		absf(
			float(route["pit_lane_fraction"]) / float(route["stop_duration"])
			- race_view._get_driver_progress_rate(driver)
		) < 0.0001,
		"Race progress and the map route should use the same pit-lane speed"
	)
	assert_true(
		float(route["stop_duration"]) >= 43.5,
		"The route should extend so the driver reaches the pit exit without exceeding SC pace"
	)
	var exit_position := race_view._get_driver_map_pit_progress(
		route,
		float(route["route_duration"])
	)
	var one_second_after_exit := race_view._get_driver_map_pit_progress(
		route,
		float(route["route_duration"]) + 1.0
	)
	assert_true(
		absf(fposmod(one_second_after_exit - exit_position, 1.0) - 1.0 / 145.0) < 0.0001,
		"Map progress after a pit stop should use the current SC pace"
	)
	var progress_before_neutralization_ends := race_view._get_driver_map_pit_progress(
		route,
		5.0
	)
	race_engine.safety_car_status = "NONE"
	var green_rate := race_view._get_driver_progress_rate(driver)
	var adjusted_elapsed := race_engine.race_elapsed_time \
		- float(driver["map_pit_started_at"])
	var progress_after_neutralization_ends := race_view._get_driver_map_pit_progress(
		route,
		adjusted_elapsed
	)
	assert_true(
		is_equal_approx(float(route["stop_duration"]), 30.0)
		and absf(progress_after_neutralization_ends - progress_before_neutralization_ends) < 0.0001
		and absf(green_rate - 0.01) < 0.0001,
		"Ending the SC should restore pit-lane pace without teleporting the car"
	)
	race_engine.race_elapsed_time = 200.0
	assert_true(
		absf(race_view._get_driver_progress_rate(driver) - 1.0 / 90.0) < 0.0001,
		"After leaving the pit lane, the car should resume its current normal lap pace"
	)
	race_view.free()

func test_pit_marker_stays_on_continuous_race_progress() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.1,
		"EntradaBox": 0.5,
		"SaidaBox": 0.8
	}
	race_engine.current_lap = 3
	race_engine.race_elapsed_time = 5.0
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0
	race_view.race_driver_map_pit_routes["Driver"] = {
		"route_id": 1,
		"start_progress": 0.2,
		"entry_fraction": 0.4,
		"entry_duration": 40.0,
		"stop_duration": 30.0,
		"route_duration": 70.0,
		"normal_lap_duration": 100.0
	}
	var driver := {
		"Nome": "Driver",
		"race_progress_total": 1.2,
		"map_pit_lap": 3,
		"map_pit_route_id": 1,
		"map_pit_started_at": 0.0,
		"map_pit_lap_duration": 110.0
	}

	assert_true(
		absf(race_view._get_driver_map_position(driver) - 0.3) < 0.0001,
		"Pit markers should use the same continuous race progress as the timing gaps"
	)
	race_view.free()

func test_pit_status_clears_after_service_and_pit_lap() -> void:
	var race_view = track(RaceViewScript.new())
	var race_engine = RaceEngineScript.new()
	race_engine.track = {"PontoLargada": 0.07}
	race_engine.current_lap = 4
	race_view.engine = race_engine
	var route := {
		"lap": 4,
		"entry_duration": 10.0,
		"stop_duration": 25.0,
		"route_duration": 35.0
	}
	race_view.race_driver_map_pit_routes["Driver"] = route
	var driver := {
		"Nome": "Driver",
		"map_pit_lap": 4,
		"map_pit_started_at": 100.0,
		"map_pit_stop_duration": 25.0,
		"map_pit_lap_duration": 110.0
	}

	race_engine.race_elapsed_time = 115.0
	assert_true(race_view._is_driver_in_active_pit_stop(driver))
	race_engine.race_elapsed_time = 136.0
	assert_false(race_view._is_driver_in_active_pit_stop(driver))
	race_engine.race_elapsed_time = 211.0
	assert_false(race_view._is_driver_in_active_pit_stop(driver))

func test_manager_pit_order_is_taken_only_at_pit_entry() -> void:
	var race_engine = RaceEngineScript.new()
	race_engine.track = {
		"PontoLargada": 0.0,
		"EntradaBox": 0.5,
		"SaidaBox": 0.6,
		"ComprimentoKM": 5.0,
		"VelocidadeMediaKMH": 180.0,
		"pit_loss_time": 22.0
	}
	race_engine.total_laps = 10
	race_engine.is_race_running = true
	var called_driver := {
		"Nome": "Called Driver",
		"Equipe": "Ferrari",
		"Status": "Na Pista",
		"manager_controlled": true,
		"race_progress_total": 0.495,
		"LastLapTime": 100.0,
		"tire_compound": "Medium",
		"tire_wear": 80.0,
		"used_compounds": ["Medium"],
		"pit_stops": 0
	}
	race_engine.race_drivers = [called_driver]
	var race_view = RaceViewScript.new()
	race_view.engine = race_engine
	race_view.race_lap_duration = 100.0

	assert_true(
		race_engine.request_manager_pit_stop("Called Driver", "Hard", "Normal"),
		"A pit order should be accepted during the first race lap"
	)
	assert_true(
		not bool(called_driver.get("manager_pit_entry_pending", false)),
		"The pit order should wait until the driver reaches pit entry"
	)
	race_view._advance_race_driver_progress()
	assert_true(
		bool(called_driver.get("manager_pit_entry_pending", false))
		and is_equal_approx(float(called_driver["map_pit_entry_progress"]), 0.5)
		and is_equal_approx(float(called_driver["race_progress_total"]), 0.5)
		and is_equal_approx(float(called_driver["map_pit_started_at"]), 0.5),
		"A called driver should enter the pits at the configured checkpoint"
	)
	var pit_route := race_view._get_driver_map_pit_route(
		called_driver,
		"Called Driver",
		0.51
	)
	assert_true(
		is_equal_approx(float(pit_route["start_progress"]), 0.5)
		and is_equal_approx(float(pit_route["entry_duration"]), 0.0),
		"The pit route should start at entry instead of making another circuit"
	)
	race_view.free()

	var uncalled_engine = RaceEngineScript.new()
	uncalled_engine.track = race_engine.track.duplicate(true)
	uncalled_engine.total_laps = 10
	uncalled_engine.is_race_running = true
	var uncalled_driver := {
		"Nome": "Uncalled Driver",
		"Equipe": "Ferrari",
		"Status": "Na Pista",
		"manager_controlled": true,
		"race_progress_total": 0.495,
		"LastLapTime": 100.0,
		"tire_compound": "Medium",
		"tire_wear": 80.0,
		"used_compounds": ["Medium"],
		"pit_stops": 0
	}
	uncalled_engine.race_drivers = [uncalled_driver]
	var uncalled_view = RaceViewScript.new()
	uncalled_view.engine = uncalled_engine
	uncalled_view.race_lap_duration = 100.0
	uncalled_view._advance_race_driver_progress()
	assert_true(
		not bool(uncalled_driver.get("manager_pit_entry_pending", false))
		and float(uncalled_driver["race_progress_total"]) > 0.5,
		"A driver without a pit order should pass the pit entry"
	)
	uncalled_view.free()

func test_track_map_data_is_available_for_every_circuit() -> void:
	var race_view = track(RaceViewScript.new())
	race_view.track_map_path_data = race_view._load_track_map_path_data()

	assert_eq(race_view.track_map_path_data.size(), 24, "Track path data should include every circuit")
	for track_key in race_view.track_map_path_data:
		var points: PackedVector2Array = race_view._parse_svg_track_path(
			str(race_view.track_map_path_data[track_key])
		)
		assert_true(points.size() > 1, "Track path should parse for %s" % track_key)
