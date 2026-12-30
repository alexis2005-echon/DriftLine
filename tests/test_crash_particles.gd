extends GutTest
## A light hit makes fewer sparks and puffs than a crash. The emitters are CPUParticles3D, which have no amount_ratio.


func test_a_light_hit_lowers_the_sparks_and_a_full_one_brings_them_back() -> void:
	var car := CarController.new()
	add_child_autofree(car)
	if car._sparks == null:
		car._sparks = CPUParticles3D.new()
		car.add_child(car._sparks)
	car._sparks.material_override = ShaderMaterial.new()
	car._crash_spark_cap = 22
	car._spark_full = 22
	for c: Array in [[5, 5], [99, 22], [1, 1], [-1, 22]]:
		car.spark_burst(Color.WHITE, c[0])
		assert_eq(car._sparks.amount, c[1], "asked for %d" % c[0])


func test_impact_smoke_takes_its_number_of_puffs() -> void:
	var fb := RaceFeedback.new(null)
	var p := CPUParticles3D.new()
	add_child_autofree(p)
	fb._impact_smoke.append(p)
	for c: Array in [[3, 3], [99, RaceFeedback.SMOKE_PUFFS]]:
		fb._burst_smoke(Vector3.ZERO, c[0])
		assert_eq(p.amount, c[1])
		assert_true(p.visible)
