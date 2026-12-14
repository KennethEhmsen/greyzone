extends MapSpec
## Mission 4, "Casevac" (close combat): one long village street, shelled for
## weeks. Houses and two small blocks of flats close in on both sides,
## gardens and sheds behind them, rubble and burnt cars in the road. Wolf
## One's wounded lie in a yard on the west side, 90 m up the street. About
## 120 x 200 m of fighting, most of it at 10 to 40 m.

var _n := MapSpec.hills(404, 0.01, 3)
var _pock := MapSpec.hills(4040, 0.1, 2)

## The street, from our line north to the little square at its end.
const STREET := [Vector2(2, 8), Vector2(0, -40), Vector2(-3, -100), Vector2(2, -150), Vector2(8, -185)]
const SQUARE := Vector2(4, -152)


func _init() -> void:
	origin = Vector2i(-192, -320)
	size = 384
	start = Vector3(0, 0, 1)
	home = Rect2(-35, -3, 70, 7)
	map_area = Rect2(-100, -190, 200, 220)
	aid_post = Vector3(0, 0, 24)
	nav_bounds = AABB(Vector3(-70, -6, -200), Vector3(140, 40, 240))
	fog_density = 0.006
	woods_area = Rect2(-150, -260, 300, 330)
	woods_trees = 500
	woods_outer_trees = 500
	woods_depth = 80.0
	grass_area = Rect2(-110, -220, 220, 260)
	clearings = [[0.0, 8.0, 20.0], [0.0, 24.0, 10.0], [SQUARE.x, SQUARE.y, 22.0]]
	markers = {
		"Casualty": Vector3(-16, 0, -94),
		"Garrison1": Vector3(-10, 0, -74), "Garrison2": Vector3(9, 0, -80),
		"Garrison3": Vector3(11, 0, -56), "Garrison4": Vector3(4, 0, -104),
		"Garrison5": Vector3(-11, 0, -112), "MGPost": Vector3(-3, 0, -64),
		"WaveFromW": Vector3(-30, 0, -170), "WaveFromE": Vector3(20, 0, -175),
		"Square": Vector3(SQUARE.x, 0, SQUARE.y),
	}


func height(x: float, z: float) -> float:
	var h := _n.get_noise_2d(x, z) * 1.2 + 0.012 * -z   # the street climbs gently
	h -= maxf(_pock.get_noise_2d(x, z) - 0.35, 0.0) * 1.4 * smoothstep(-20.0, -40.0, z)
	return h


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, STREET), 3.5, 1.5) * 0.9
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-37, -3, 74, 6)), 1.0, 3.0))
	m = maxf(m, MapSpec.band(p.distance_to(SQUARE), 14.0, 4.0) * 0.8)
	# Yards and lanes between the houses.
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(-45, -88), Vector2(0, -90)]), 1.5, 1.5) * 0.7)
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(0, -122), Vector2(42, -126)]), 1.5, 1.5) * 0.7)
	m = maxf(m, 0.35 * smoothstep(0.2, 0.6, _pock.get_noise_2d(x * 0.4, z * 0.4)) * smoothstep(-15.0, -30.0, z))
	return m


func tree_density(x: float, z: float) -> float:
	# Gardens behind the houses: a few fruit trees; woods past the village.
	if absf(x) < 26.0 and z > -170.0 and z < 15.0:
		return 0.0
	if absf(x) < 60.0 and z > -175.0 and z < 15.0:
		return 0.12
	return 0.75


func build(b: MapBuilder) -> void:
	var ours := b.group("OurLine")
	b.trench(ours, Vector3(-35, 0, 0), Vector3(-6, 0, 0))
	b.trench(ours, Vector3(6, 0, 0), Vector3(35, 0, 0))
	b.sandbags(ours, Vector3(0, 0, -3), 0.0)   # the street gap
	b.crate(ours, Vector3(-14, 0, 2.2), 0.0)
	b.crate(ours, Vector3(16, 0, 2.2), 0.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var west := b.group("WestSide")
	var east := b.group("EastSide")
	# Houses gable-on to the street, every 13-16 m, most of them hit.
	var z := -22.0
	var i := 0
	while z > -150.0:
		if z < -58.0 and z > -72.0:
			pass   # the east block of flats stands here
		else:
			b.house(east, Vector3(16 + rng.randf_range(-1, 2), 0, z), -PI / 2.0 + rng.randf_range(-0.08, 0.08), rng.randf_range(7, 9), rng.randf_range(6, 7.5), rng.randf() < 0.7, i % 2)
		if z < -108.0 and z > -126.0:
			pass   # the west block
		elif absf(z + 92.0) < 6.0:
			# The casualty yard: a burnt-out house with its yard wall knocked through.
			b.house(west, Vector3(-22, 0, z), PI / 2.0, 9, 7, true, 1)
		else:
			b.house(west, Vector3(-16 + rng.randf_range(-2, 1), 0, z - 5), PI / 2.0 + rng.randf_range(-0.08, 0.08), rng.randf_range(7, 9), rng.randf_range(6, 7.5), rng.randf() < 0.7, (i + 1) % 2)
		z -= rng.randf_range(13.0, 16.0)
		i += 1
	b.block(east, Vector3(20, 0, -65), -PI / 2.0, 14, 10, 3, 0, 0.35, 41)
	b.block(west, Vector3(-22, 0, -117), PI / 2.0, 12, 10, 2, 1, 0.25, 42)
	# Garden fences and sheds behind.
	for side in [-1.0, 1.0]:
		var g := west if side < 0 else east
		var zz := -26.0
		while zz > -150.0:
			b.row(g, MapBuilder.FENCE, Vector3(side * 28, 0, zz), Vector3(side * 28, 0, zz - 10), 3)
			if rng.randf() < 0.35:
				b.hay(g, Vector3(side * rng.randf_range(32, 40), 0, zz - 4), rng.randf())
			zz -= 14.0

	var road := b.group("Street")
	b.wreck(road, Vector3(3, 0, -46), 0.3)
	b.wreck(road, Vector3(-4, 0, -86), 2.8)
	b.tank_wreck(road, Vector3(4, 0, -132), 2.6)
	b.sandbags(road, Vector3(-3, 0, -62), PI)   # their MG's barricade
	b.sandbags(road, Vector3(1, 0, -62.5), PI)
	b.sandbags(road, Vector3(-10, 0, -96), 0.5)  # cover in the casualty yard
	for k in 6:
		b.place(road, load("res://scenes/props/crater.tscn").instantiate(), Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-140, -30)), rng.randf() * TAU)
	for k in 5:
		b.crate(road, Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-140, -25)), rng.randf() * TAU)

	var square := b.group("Square")
	b.house(square, Vector3(SQUARE.x - 18, 0, SQUARE.y - 12), 0.3, 10, 8, true, 1)
	b.house(square, Vector3(SQUARE.x + 20, 0, SQUARE.y - 8), -0.4, 9, 7, true, 0)
	b.wreck(square, Vector3(SQUARE.x + 4, 0, SQUARE.y - 4), 1.2)

	var rear := b.group("AidPost")
	b.sandbags(rear, Vector3(-5, 0, 20), 0.0)
	b.sandbags(rear, Vector3(5, 0, 20), 0.0)
	b.crate(rear, Vector3(3, 0, 26), 0.3)
