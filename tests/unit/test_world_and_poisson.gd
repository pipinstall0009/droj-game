class_name TestWorldAndPoisson
extends GdUnitTestSuite
## Unit-тесты детерминированной генерации мира и Poisson Disk Sampler.


func test_poisson_respects_min_distance_and_determinism() -> void:
	var rng_a: RandomNumberGenerator = DeterministicRng.create_rng(900)
	var rng_b: RandomNumberGenerator = DeterministicRng.create_rng(900)
	var pts_a: Array[Vector2] = PoissonDiskSampler.sample(56.0, 56.0, 4.0, rng_a, 48)
	var pts_b: Array[Vector2] = PoissonDiskSampler.sample(56.0, 56.0, 4.0, rng_b, 48)
	assert_int(pts_a.size()).is_equal(pts_b.size())
	for i: int in range(pts_a.size()):
		assert_vector(pts_a[i]).is_equal(pts_b[i])
		for j: int in range(i + 1, pts_a.size()):
			assert_float(pts_a[i].distance_to(pts_a[j])).is_greater_equal(3.99)
