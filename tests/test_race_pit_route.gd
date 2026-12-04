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
	var route := race_view._get_driver_map_pit_route(driver, "Driver", 0.07)
	var route_duration := float(route["route_duration"])
	var normal_lap_duration := float(route["normal_lap_duration"])
	var elapsed := route_duration + 0.25
	var race_progress := race_view._get_driver_map_pit_progress(route, elapsed)
	var exit_position := race_view._get_driver_map_pit_progress(route, route_duration)
	var one_second_after_exit := race_view._get_driver_map_pit_progress(route, route_duration + 1.0)
	assert_true(
		absf(exit_position - 0.1) < 0.0001,
		"Pit route should end at the configured pit exit"
	)
	assert_true(
		absf(one_second_after_exit - exit_position - 1.0 / normal_lap_duration) < 0.0001,
		"Post-exit movement should use normal lap pace, not the remaining pit-lap time"
	)

	var first_position := race_view._get_driver_map_progress_after_pit(
		route,
		elapsed,
		race_progress
	)
	var expected_route_position := race_view._get_driver_map_pit_progress(route, elapsed)
	assert_true(
		absf(first_position - expected_route_position) < 0.0001,
		"Position should remain continuous at the pit-route handoff"
	)

	var next_position := race_view._get_driver_map_progress_after_pit(
		route,
		elapsed + 1.0,
		race_progress + 1.0 / normal_lap_duration
	)
	assert_true(
		absf(fposmod(next_position - first_position, 1.0) - 1.0 / normal_lap_duration) < 0.0001,
		"After pit service, map position should remain synchronized with live race progress"
	)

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

func test_track_map_data_is_available_for_every_circuit() -> void:
	var race_view = track(RaceViewScript.new())
	race_view.track_map_path_data = race_view._load_track_map_path_data()

	assert_eq(race_view.track_map_path_data.size(), 24, "Track path data should include every circuit")
	for track_key in race_view.track_map_path_data:
		var points: PackedVector2Array = race_view._parse_svg_track_path(
			str(race_view.track_map_path_data[track_key])
		)
		assert_true(points.size() > 1, "Track path should parse for %s" % track_key)
