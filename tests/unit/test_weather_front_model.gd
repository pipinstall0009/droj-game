class_name TestWeatherFrontModel
extends GdUnitTestSuite
## Модульные тесты детерминированной модели погодных фронтов.


func test_weather_front_determinism_and_ranges() -> void:
	var w1 := WeatherFrontModel.new()
	var w2 := WeatherFrontModel.new()
	w1.setup(12345)
	w2.setup(12345)

	for i: int in range(20):
		var c1: bool = w1.tick(10.0, i % 2 == 0)
		var c2: bool = w2.tick(10.0, i % 2 == 0)
		assert_bool(c1).is_equal(c2)
		assert_int(w1.target_state).is_equal(w2.target_state)
		assert_float(w1.get_snow_intensity()).is_greater(0.0)
		assert_float(w1.get_fog_density_multiplier()).is_greater(0.0)
