extends "res://addons/godot_ai/testing/test_suite.gd"

const RaceEngineScript = preload("res://race_engine.gd")
const RaceViewScript = preload("res://views/race_view.gd")

func suite_name() -> String:
	return "simulation_hotkeys"

func test_safety_car_forces_one_x_and_restores_selected_speed() -> void:
	var race_view = track(RaceViewScript.new())
	var race_engine = RaceEngineScript.new()
	var previous_reduce_setting := Database.reduce_speed_on_sc
	Database.reduce_speed_on_sc = true
	race_view.engine = race_engine
	race_view.simulation_speed = 10.0

	race_engine.safety_car_status = "SC"
	assert_true(
		is_equal_approx(race_view._get_effective_simulation_speed(), 1.0),
		"Safety Car should temporarily force simulation to 1x"
	)
	race_engine.safety_car_status = "VSC"
	assert_true(
		is_equal_approx(race_view._get_effective_simulation_speed(), 1.0),
		"Virtual Safety Car should temporarily force simulation to 1x"
	)
	race_engine.safety_car_status = "NONE"
	assert_true(
		is_equal_approx(race_view._get_effective_simulation_speed(), 10.0),
		"Selected simulation speed should be restored after the neutralization"
	)
	Database.reduce_speed_on_sc = previous_reduce_setting

func test_speed_adjustment_stays_within_available_modes() -> void:
	var race_view = track(RaceViewScript.new())
	race_view.simulation_speed = 1.0
	race_view._adjust_simulation_speed(1)
	assert_true(is_equal_approx(race_view.simulation_speed, 2.0), "Plus should increase simulation speed")

	race_view.simulation_speed = 30.0
	race_view._adjust_simulation_speed(1)
	assert_true(is_equal_approx(race_view.simulation_speed, 30.0), "Plus should not exceed the fastest mode")

	race_view._adjust_simulation_speed(-1)
	assert_true(is_equal_approx(race_view.simulation_speed, 10.0), "Minus should decrease simulation speed")
