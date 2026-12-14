extends MapSpec
## Mission 5, "Counterbattery" (big, about 1 km): rolling farmland at dawn.
## Sunflower fields run up to a village in the dip, a long ridge rises
## behind it and the mortar teams sit on its reverse slope, 400 m out,
## where you can't see them from the line. A second, wooded ridge closes
## the horizon. The fields hide you; nothing out there stops a bullet.

var _h := MapSpec.hills(505, 0.004, 4)
var _small := MapSpec.hills(5050, 0.03, 2)

const RIDGE_Z := -330.0
const VILLAGE := Vector2(10, -225)
const TRACK := [Vector2(4, 10), Vector2(-10, -110), Vector2(10, -225), Vector2(40, -330), Vector2(30, -480)]
const LANE := [Vector2(-260, -200), Vector2(-60, -230), Vector2(10, -225), Vector2(200, -250), Vector2(320, -190)]
const TEAMS := [Vector3(-150, 0, -395), Vector3(20, 0, -412), Vector3(170, 0, -390)]


func _init() -> void:
	origin = Vector2i(-512, -832)
	size = 1024
	start = Vector3(0, 0, 1)
	home = Rect2(-45, -3, 90, 7)
	map_area = Rect2(-360, -620, 720, 720)
	aid_post = Vector3(0, 0, 24)
	nav_bounds = AABB(Vector3(-300, -25, -500), Vector3(600, 80, 540))
	nav_cell = 0.5
	fog_density = 0.0022
	woods_area = Rect2(-420, -700, 840, 780)
	woods_trees = 2600
	woods_outer_trees = 1400
	woods_depth = 140.0
	grass_area = Rect2(-400, -650, 800, 730)
	clearings = [[0.0, 0.0, 22.0], [0.0, 24.0, 10.0], [VILLAGE.x, VILLAGE.y, 55.0]]
	for t: Vector3 in TEAMS:
		clearings.append([t.x, t.z, 22.0])
	crops = [
		Rect2(-230, -170, 190, 130), Rect2(30, -180, 210, 140),
		Rect2(-300, -320, 170, 90),
		Rect2(90, -320, 180, 70),
	]
	markers = {
		"Team1": TEAMS[0], "Team2": TEAMS[1], "Team3": TEAMS[2],
		"Garrison1": Vector3(-14, 0, -205), "Garrison2": Vector3(26, 0, -212),
		"Garrison3": Vector3(-30, 0, -238), "Garrison4": Vector3(18, 0, -246),
		"MGPost": Vector3(4, 0, -196),
		"Sniper": Vector3(60, 0, -332), "IFV": Vector3(-40, 0, -322),
		"Village": Vector3(VILLAGE.x, 0, VILLAGE.y),
	}


func height(x: float, z: float) -> float:
	var h := _h.get_noise_2d(x, z) * 7.0 + _small.get_noise_2d(x, z) * 0.4
	# The long ridge, a dip for the village in front of it, the wooded ridge behind.
	h += 16.0 * MapSpec.band(absf(z - RIDGE_Z + 12.0 * sin(x * 0.006)), 25.0, 90.0)
	h -= 4.0 * MapSpec.band(Vector2(x, z).distance_to(VILLAGE), 40.0, 70.0)
	h += 22.0 * smoothstep(-520.0, -650.0, z)
	# Level where you start.
	var flat := MapSpec.band(Vector2(x, z * 2.0).distance_to(Vector2.ZERO), 45.0, 40.0)
	return lerpf(h, _h.get_noise_2d(0, 0) * 7.0, flat)


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, TRACK), 2.2, 2.0) * 0.85
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, LANE), 2.0, 2.0) * 0.8)
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-47, -3, 94, 6)), 1.0, 3.0))
	m = maxf(m, MapSpec.band(p.distance_to(VILLAGE), 30.0, 12.0) * 0.5)
	for t: Vector3 in TEAMS:
		m = maxf(m, MapSpec.band(p.distance_to(Vector2(t.x, t.z)), 6.0, 5.0) * 0.8)
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	for r: Rect2 in crops:
		if r.grow(4.0).has_point(p):
			return 0.0
	# Field edges: thin tree lines; the far ridge is forest.
	if z < -520.0:
		return 0.95
	var hedge := maxf(MapSpec.band(absf(z + 190.0), 4.0, 2.0), MapSpec.band(absf(x - 260.0), 4.0, 2.0))
	hedge = maxf(hedge, MapSpec.band(absf(x + 260.0), 4.0, 2.0))
	return 0.04 + hedge * 0.8


func build(b: MapBuilder) -> void:
	var line := b.group("OurLine")
	b.trench(line, Vector3(-45, 0, 0), Vector3(45, 0, 0))
	b.trench(line, Vector3(-20, 0, 16), Vector3(20, 0, 16))
	for x in [-30.0, 4.0, 32.0]:
		b.crate(line, Vector3(x, 0, 2.2), 0.0)
	b.sandbags(line, Vector3(-6, 0, 20), 0.0)
	b.sandbags(line, Vector3(6, 0, 20), 0.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var village := b.group("Village")
	var spots := [
		[-34, -206, 0.2], [-12, -198, -0.1], [30, -200, 0.15], [48, -214, 1.5],
		[-40, -240, 1.4], [-14, -252, 0.05], [26, -250, -0.2], [52, -244, 0.4],
	]
	for i in spots.size():
		var s: Array = spots[i]
		b.house(village, Vector3(s[0], 0, s[1]), s[2], rng.randf_range(7, 10), rng.randf_range(6, 8), rng.randf() < 0.6, i % 2)
	for k in 5:
		b.hay(village, Vector3(-60 + k * 1.7, 0, -222), 0.1)
	b.row(village, MapBuilder.FENCE, Vector3(-60, 0, -190), Vector3(60, 0, -188), 14)
	b.wreck(village, Vector3(6, 0, -230), 0.8)

	var pits := b.group("ReverseSlope")
	for t: Vector3 in TEAMS:
		b.sandbags(pits, t + Vector3(0, 0, -6), PI)
		b.crate(pits, t + Vector3(5, 0, 2), rng.randf())
		b.crate(pits, t + Vector3(5.8, 0, 3.4), rng.randf())
	b.sandbags(pits, Vector3(60, 0, -328), PI)          # the sniper's hide
	b.sandbags(pits, Vector3(-40, 0, -316), PI)         # the IFV's scrape
	b.sandbags(pits, Vector3(-46, 0, -318), PI + 0.5)
	b.trench(pits, Vector3(80, 0, -338), Vector3(-80, 0, -342))

	var fields := b.group("Fields")
	b.tank_wreck(fields, Vector3(-150, 0, -90), 2.0)
	b.wreck(fields, Vector3(120, 0, -60), 0.4)
	b.tank_wreck(fields, Vector3(140, 0, -270), 3.4, false)
	for k in 8:
		var at := Vector3(rng.randf_range(-250, 250), 0, rng.randf_range(-300, -40))
		b.place(fields, load("res://scenes/props/crater.tscn").instantiate(), at, rng.randf() * TAU)
