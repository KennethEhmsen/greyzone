extends MapSpec
## Mission 2, "Hold the Line" (close combat): a trench network on open
## ground. Our fire trench with a support trench and communication trenches
## behind it, a shell-torn no man's land with wire pickets, wrecks and
## craters, their forward trench 75 m out and a ruined hamlet behind it on a
## low rise. About 220 x 200 m of fighting.

var _n := MapSpec.hills(202, 0.012, 3)
var _pock := MapSpec.hills(2020, 0.09, 2)


func _init() -> void:
	origin = Vector2i(-256, -384)
	size = 512
	start = Vector3(0, 0, 1)
	home = Rect2(-45, -3, 90, 7)
	map_area = Rect2(-130, -165, 260, 260)
	aid_post = Vector3(0, 0, 36)
	nav_bounds = AABB(Vector3(-110, -8, -150), Vector3(220, 40, 210))
	fog_density = 0.004
	woods_area = Rect2(-180, -230, 360, 340)
	woods_trees = 700
	woods_outer_trees = 900
	woods_depth = 120.0
	grass_area = Rect2(-150, -200, 300, 300)
	clearings = [[0.0, 10.0, 30.0], [0.0, 36.0, 12.0]]
	markers = {
		"WaveFrom1": Vector3(-45, 0, -122), "WaveFrom2": Vector3(45, 0, -100),
		"WaveTo1": Vector3(-30, 0, -14), "WaveTo2": Vector3(30, 0, -7),
		"WaveMG": Vector3(0, 0, -74),
		"IFVStart": Vector3(2, 0, -128), "IFVGoal": Vector3(0, 0, -6),
		"EnemyTrench": Vector3(0, 0, -75), "Hamlet": Vector3(0, 0, -112),
	}


func height(x: float, z: float) -> float:
	var h := _n.get_noise_2d(x, z) * 1.6
	# The hamlet stands on a low rise.
	h += 2.2 * smoothstep(-80.0, -115.0, z)
	# Shell holes all over no man's land.
	var torn := smoothstep(-8.0, -20.0, z) * smoothstep(-80.0, -62.0, z)
	h -= maxf(_pock.get_noise_2d(x, z) - 0.25, 0.0) * 2.2 * torn
	# Flat where the trenches run.
	var flat := maxf(MapSpec.band(absf(z), 6.0, 6.0), MapSpec.band(absf(z + 75.0), 6.0, 6.0))
	return lerpf(h, 0.3 * _n.get_noise_2d(x, z) + (2.2 * smoothstep(-80.0, -115.0, z) if z < -60.0 else 0.0), flat * MapSpec.band(absf(x), 60.0, 20.0))


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := 0.0
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-48, -3, 96, 6)), 1.0, 3.0))
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-32, 19, 64, 6)), 1.0, 3.0))
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(-20, 2), Vector2(-20, 20)]), 1.5, 2.0))
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(20, 2), Vector2(20, 20)]), 1.5, 2.0))
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-52, -78, 104, 6)), 1.0, 3.0))
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(2, -135), Vector2(0, -78), Vector2(0, -6)]), 2.5, 2.0) * 0.8)
	m = maxf(m, 0.55 * smoothstep(-6.0, -16.0, z) * smoothstep(-82.0, -68.0, z) * (0.6 + 0.4 * _pock.get_noise_2d(x * 0.5, z * 0.5)))
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-40, -128, 80, 30)), 2.0, 6.0) * 0.6)
	return m


func tree_density(x: float, z: float) -> float:
	# Bare between the lines; tree belts to the sides and at the back.
	if absf(x) < 85.0 and z > -140.0 and z < 55.0:
		return 0.0
	return 0.85


func build(b: MapBuilder) -> void:
	var ours := b.group("OurLines")
	b.trench(ours, Vector3(-45, 0, 0), Vector3(45, 0, 0))
	b.trench(ours, Vector3(-30, 0, 22), Vector3(30, 0, 22))
	b.trench(ours, Vector3(-20, 0, 18), Vector3(-20, 0, 4), false)
	b.trench(ours, Vector3(20, 0, 18), Vector3(20, 0, 4), false)
	for x in [-36.0, -8.0, 14.0, 38.0]:
		b.crate(ours, Vector3(x, 0, 2.2), 0.0)
	b.sandbags(ours, Vector3(0, 0, -22), 0.0)   # listening post
	b.sandbags(ours, Vector3(-3, 0, -20), 0.6)

	var nml := b.group("NoMansLand")
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	for i in 9:   # wire pickets: rows of posts
		var x := -55.0 + i * 13.0 + rng.randf_range(-3, 3)
		b.row(nml, MapBuilder.FENCE, Vector3(x, 0, -30 + rng.randf_range(-4, 4)), Vector3(x + 8, 0, -32 + rng.randf_range(-4, 4)), 2)
	for i in 7:
		b.place(nml, load("res://scenes/props/crater.tscn").instantiate(), Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(-62, -14)), rng.randf() * TAU)
	b.tank_wreck(nml, Vector3(-28, 0, -44), 0.7)
	b.wreck(nml, Vector3(31, 0, -52), 2.1)
	b.wreck(nml, Vector3(8, 0, -38), -0.4)

	var theirs := b.group("EnemyLines")
	b.trench(theirs, Vector3(50, 0, -75), Vector3(-50, 0, -75))
	b.sandbags(theirs, Vector3(0, 0, -71), PI)
	b.sandbags(theirs, Vector3(-30, 0, -71), PI)
	b.sandbags(theirs, Vector3(26, 0, -71), PI)

	var hamlet := b.group("Hamlet")
	b.house(hamlet, Vector3(-32, 0, -108), 0.2, 8, 6, true, 0)
	b.house(hamlet, Vector3(-12, 0, -118), -0.1, 9, 7, true, 1)
	b.house(hamlet, Vector3(16, 0, -112), 0.15, 8, 6, true, 0)
	b.house(hamlet, Vector3(34, 0, -122), -0.3, 7, 6, false, 1)
	b.house(hamlet, Vector3(-40, 0, -128), 1.4, 6, 5, true, 0)
	for i in 4:
		b.hay(hamlet, Vector3(24 + i * 1.7, 0, -100), 0.2)
	b.row(hamlet, MapBuilder.FENCE, Vector3(-24, 0, -98), Vector3(4, 0, -97), 5)

	var rear := b.group("AidPost")
	b.sandbags(rear, Vector3(-6, 0, 32), 0.0)
	b.sandbags(rear, Vector3(6, 0, 32), 0.0)
	b.crate(rear, Vector3(3, 0, 38), 0.3)
