extends MapSpec
## Mission 6, "Breakout" (medium, about 500 m deep): we go forward. A
## cobbled road runs from our line through an old apple orchard, past a
## tree line, through a second village and up onto a bare rise with their
## trenches on top. The IFV keeps to the road; you work through the rows.

var _h := MapSpec.hills(606, 0.006, 4)
var _small := MapSpec.hills(6060, 0.03, 2)

const ROAD := [Vector2(4, 14), Vector2(3, -60), Vector2(6, -118), Vector2(9, -200), Vector2(11, -248), Vector2(5, -322), Vector2(0, -400)]
const VILLAGE := Vector2(9, -200)
const RISE := Vector2(4, -330)
const TREE_LINE_Z := -118.0


func _init() -> void:
	origin = Vector2i(-384, -576)
	size = 768
	start = Vector3(-6, 0, 1)
	home = Rect2(-40, -3, 80, 7)
	map_area = Rect2(-200, -380, 400, 420)
	aid_post = Vector3(-14, 0, 24)
	nav_bounds = AABB(Vector3(-150, -15, -380), Vector3(300, 60, 410))
	fog_density = 0.0028
	woods_area = Rect2(-260, -460, 520, 540)
	woods_trees = 1900
	woods_outer_trees = 1000
	woods_depth = 130.0
	grass_area = Rect2(-220, -420, 440, 460)
	clearings = [[0.0, 6.0, 20.0], [-14.0, 24.0, 10.0], [VILLAGE.x, VILLAGE.y, 50.0], [RISE.x, RISE.y, 60.0]]
	markers = {
		"IFVStart": Vector3(4, 0, 12),
		"Route1": Vector3(6, 0, -112), "Route2": Vector3(9, 0, -195),
		"Route3": Vector3(10, 0, -250), "Route4": Vector3(5, 0, -322),
		"Field1": Vector3(-22, 0, -70), "Field2": Vector3(26, 0, -78), "Field3": Vector3(-6, 0, -98),
		"AT1": Vector3(-12, 0, -184), "AT2": Vector3(22, 0, -204), "AT3": Vector3(-20, 0, -226),
		"Village1": Vector3(-16, 0, -172), "Village2": Vector3(14, 0, -178),
		"Village3": Vector3(34, 0, -192), "Village4": Vector3(2, 0, -224),
		"VillageMG": Vector3(-2, 0, -166),
		"Rise1": Vector3(-18, 0, -328), "Rise2": Vector3(22, 0, -332), "Rise3": Vector3(36, 0, -324),
		"RiseAT": Vector3(-4, 0, -336), "RiseSniper": Vector3(34, 0, -344),
	}


func height(x: float, z: float) -> float:
	var h := _h.get_noise_2d(x, z) * 4.0 + _small.get_noise_2d(x, z) * 0.35
	h += 11.0 * MapSpec.band(Vector2(x * 0.6, z).distance_to(Vector2(RISE.x * 0.6, RISE.y)), 25.0, 70.0)
	# The road is cut level across.
	var road := MapSpec.band(MapSpec.line_distance(Vector2(x, z), ROAD), 4.0, 6.0)
	h = lerpf(h, h * 0.6, road)
	var flat := MapSpec.band(Vector2(x, z * 2.0).distance_to(Vector2.ZERO), 40.0, 40.0)
	return lerpf(h, _h.get_noise_2d(0, 0) * 4.0, flat)


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, ROAD), 3.0, 1.5) * 0.9
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-42, -3, 84, 6)), 1.0, 3.0))
	m = maxf(m, MapSpec.band(p.distance_to(VILLAGE), 26.0, 10.0) * 0.5)
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-45, -341, 90, 6)), 1.0, 3.0))
	# Bare, shelled top of the rise.
	m = maxf(m, 0.4 * MapSpec.band(p.distance_to(RISE), 30.0, 25.0))
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if MapSpec.line_distance(p, ROAD) < 9.0:
		return 0.0
	# The orchard is planted by build(); the tree line is thick; the rise bare.
	if z > -100.0 and z < 15.0 and absf(x) < 80.0:
		return 0.0
	if absf(z - TREE_LINE_Z) < 9.0:
		return 1.0
	if p.distance_to(RISE) < 90.0 or p.distance_to(VILLAGE) < 60.0:
		return 0.0
	if absf(x) < 70.0 and z > -300.0:
		return 0.05
	return 0.85


func build(b: MapBuilder) -> void:
	var line := b.group("OurLine")
	b.trench(line, Vector3(-40, 0, 0), Vector3(-6, 0, 0))
	b.trench(line, Vector3(12, 0, 0), Vector3(40, 0, 0))
	b.crate(line, Vector3(-20, 0, 2.2), 0.0)
	b.crate(line, Vector3(24, 0, 2.2), 0.0)
	b.sandbags(line, Vector3(-18, 0, 20), 0.0)

	# The orchard: rows of old apple trees either side of the road.
	var orchard := b.group("Orchard")
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	var z := -16.0
	while z > -96.0:
		for side in [-1.0, 1.0]:
			var x := 14.0
			while x < 74.0:
				if rng.randf() > 0.12:   # a few gone, shelled or cut
					b.tree(orchard, Vector3(side * x + rng.randf_range(-0.6, 0.6), 0, z + rng.randf_range(-0.6, 0.6)), rng.randf_range(4.0, 5.5), 0, rng.randi() % 99 + 1)
				x += 7.0
		z -= 8.0
	b.row(orchard, MapBuilder.FENCE, Vector3(-78, 0, -12), Vector3(-12, 0, -12), 8)
	b.row(orchard, MapBuilder.FENCE, Vector3(14, 0, -12), Vector3(78, 0, -12), 8)
	b.wreck(orchard, Vector3(-4, 0, -44), 2.9)
	for k in 5:
		b.hay(orchard, Vector3(40 + k * 1.7, 0, -102), 0.05)

	var village := b.group("Village")
	var houses := [
		[-24, -172, 0.1], [26, -168, -0.15], [-28, -196, 1.55], [30, -192, 1.6],
		[-22, -222, 0.0], [28, -222, 0.2], [44, -206, 1.4], [-46, -206, 1.5],
	]
	for i in houses.size():
		var h: Array = houses[i]
		b.house(village, Vector3(h[0], 0, h[1]), h[2], rng.randf_range(7, 10), rng.randf_range(6, 8), rng.randf() < 0.55, i % 2)
	b.sandbags(village, Vector3(-2, 0, -162), PI)
	b.wreck(village, Vector3(18, 0, -232), 0.5)
	b.row(village, MapBuilder.FENCE, Vector3(-60, 0, -238), Vector3(-14, 0, -240), 6)

	var rise := b.group("Rise")
	b.trench(rise, Vector3(45, 0, -338), Vector3(-45, 0, -338))
	b.sandbags(rise, Vector3(34, 0, -341), PI)
	b.sandbags(rise, Vector3(-4, 0, -333), PI)
	b.tank_wreck(rise, Vector3(-36, 0, -290), 0.9)
	for k in 6:
		b.place(rise, load("res://scenes/props/crater.tscn").instantiate(), Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-320, -270)), rng.randf() * TAU)
