extends MapSpec
## Mission 20, "Grey Zone" (big): the final push. From the village of
## Kettle, across the fields and up the road to Kettle Junction: the station,
## six tracks of yard full of wagons, the signal box, the grain elevator and
## the locomotive depot on the far side. Their waves come down from the
## wooded hills to the north. About 500 x 450 m of fighting.

var _h := MapSpec.hills(2020, 0.0035, 4)
var _roll := MapSpec.hills(20200, 0.012, 3)

const YARD := Rect2(-260, -215, 520, 170)
const VILLAGE := Rect2(-110, 50, 220, 120)
const CROSSROADS := Vector2(0, 110)
## The playing field; past it the wooded hills rise.
const PLAY := Rect2(-270, -340, 540, 520)
const BRANCH := [Vector3(170, 0, -104), Vector3(480, 0, 30)]


func _init() -> void:
	origin = Vector2i(-512, -640)
	size = 1024
	start = Vector3(0, 0, 134)
	home = Rect2(-30, 120, 60, 26)
	map_area = Rect2(-280, -350, 560, 540)
	aid_post = Vector3(14, 0, 146)
	nav_bounds = AABB(Vector3(-260, -15, -330), Vector3(520, 60, 500))
	nav_cell = 0.25
	fog_density = 0.0022
	woods_area = Rect2(-500, -630, 1000, 1000)
	woods_trees = 7000
	woods_outer_trees = 2500
	woods_depth = 150.0
	grass_area = Rect2(-300, -400, 600, 600)
	road = [Vector2(-46, -84), Vector2(-46, -40), Vector2(-30, 10), Vector2(-14, 70),
		Vector2(CROSSROADS.x, CROSSROADS.y), Vector2(4, 200), Vector2(20, 360)]
	crops = [Rect2(30, -10, 150, 60), Rect2(-230, -20, 130, 60)]
	clearings = [[0.0, 134.0, 14.0], [14.0, 146.0, 8.0], [100.0, -166.0, 20.0]]
	markers = {
		"DepotYard": Vector3(100, 0, -166),
		"StationGuard1": Vector3(-20, 0, -54), "StationGuard2": Vector3(20, 0, -54),
		"StationGuard3": Vector3(-46, 0, -52), "StationGuard4": Vector3(30, 0, -70),
		"StationGuard5": Vector3(-30, 0, -72),
		"YardTank": Vector3(-70, 0, -110), "YardIFV": Vector3(56, 0, -110),
		"Yard1": Vector3(-50, 0, -100), "Yard2": Vector3(-80, 0, -128), "Yard3": Vector3(0, 0, -112),
		"Yard4": Vector3(30, 0, -128), "Yard5": Vector3(70, 0, -100), "Yard6": Vector3(50, 0, -140),
		"YardMG": Vector3(-10, 0, -128),
		"DepotGuard1": Vector3(86, 0, -168), "DepotGuard2": Vector3(116, 0, -168),
		"DepotGuard3": Vector3(100, 0, -160),
		"WaveFrom": Vector3(95, 0, -300), "ArmourFrom": Vector3(60, 0, -312),
	}


func _flat(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return maxf(MapSpec.band(MapSpec.rect_distance(p, YARD), 0.0, 25.0),
		MapSpec.band(MapSpec.rect_distance(p, VILLAGE), 0.0, 25.0))


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := _roll.get_noise_2d(x, z) * 1.8 * (1.0 - _flat(x, z))
	var out := MapSpec.rect_distance(p, PLAY)
	h += smoothstep(0.0, 160.0, out) * 30.0 * (0.6 + 0.4 * _h.get_noise_2d(x, z))
	# Roads are graded.
	var road_d := MapSpec.line_distance(p, road)
	return lerpf(h * 0.3, h, smoothstep(4.0, 10.0, road_d))


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, road), 3.0, 1.5) * 0.9
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-250, -140, 500, 56)), 0.0, 3.0) * 0.75)   # ballast
	m = maxf(m, MapSpec.band(absf(z - CROSSROADS.y), 3.0, 1.5) * float(absf(x) < 110.0))   # village street
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(72, -178, 56, 24)), 0.0, 3.0) * 0.7)   # depot apron
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(BRANCH[0].x, BRANCH[0].z), Vector2(BRANCH[1].x, BRANCH[1].z)]), 2.5, 1.5) * 0.7)
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if _flat(x, z) > 0.5 or MapSpec.line_distance(p, road) < 7.0:
		return 0.03 if MapSpec.rect_distance(p, VILLAGE) < 1.0 else 0.0
	if MapSpec.rect_distance(p, PLAY) < 1.0:
		return 0.15   # hedgerows and odd trees in the fields
	return 0.9


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2020
	# The junction, laid out as on the rail map so the mission's spots fit.
	var yard := b.group("Junction")
	for tz: float in RailLayout.TRACKS:
		b.rails(yard, Vector3(-500, 0, tz), Vector3(500, 0, tz))
	b.rails(yard, BRANCH[0], BRANCH[1])
	for w: Array in RailLayout.WAGONS:
		b.wagon(yard, Vector3(w[0], 0, RailLayout.TRACKS[w[1]]), 0.0, w[2], w[3])
	for bd: Array in RailLayout.BUILDINGS:
		b.block(yard, bd[1], bd[2], bd[3], bd[4], bd[5], bd[6], 0.2, 200 + bd[5]).name = bd[0]
	var pl := RailLayout.PLATFORM
	b.box(yard, Vector3(pl.get_center().x, 0, pl.get_center().y), Vector3(pl.size.x, RailLayout.PLATFORM_HEIGHT, pl.size.y), 0.0, b.paint(Color(0.5, 0.49, 0.47)))
	b.wall(yard, Vector3(78, 0, -158), Vector3(78, 0, -200), 2.0)
	b.wall(yard, Vector3(122, 0, -158), Vector3(122, 0, -200), 2.0)
	b.sandbags(yard, Vector3(92, 0, -160), 0.0)
	b.sandbags(yard, Vector3(108, 0, -160), 0.0)
	b.garages(yard, Vector3(-150, 0, -160), 6, 0.0, 2001)
	for k in 10:
		b.crate(yard, Vector3(rng.randf_range(-140, 140), 0, rng.randf_range(-150, -142)), rng.randf() * TAU)
	b.tank_wreck(yard, Vector3(-130, 0, -76), 0.4)
	b.wreck(yard, Vector3(-56, 0, -60), 1.9)
	# No man's land: their forward posts in the fields below the station.
	var fields := b.group("Fields")
	b.sandbags(fields, Vector3(-24, 0, -26), PI)
	b.sandbags(fields, Vector3(30, 0, -18), PI)
	b.trench(fields, Vector3(-90, 0, -36), Vector3(-50, 0, -30))
	b.trench(fields, Vector3(40, 0, -34), Vector3(90, 0, -40))
	b.tank_wreck(fields, Vector3(-60, 0, 20), 2.4)
	b.wreck(fields, Vector3(-24, 0, 36), 0.9)
	b.house(fields, Vector3(150, 0, -20), 0.3, 9, 7, true, 1)
	b.house(fields, Vector3(-170, 0, 30), -0.4, 8, 6, true, 1)
	# Kettle: the village we start from, round its crossroads.
	var village := b.group("Village")
	var lots := [[-26, 92, 0.0], [-46, 90, 0.0], [-70, 94, 0.0], [24, 92, 0.0], [48, 90, 0.0], [74, 94, 0.0],
		[-28, 130, PI], [-52, 128, PI], [-80, 132, PI], [30, 128, PI], [58, 130, PI], [84, 126, PI],
		[-20, 156, PI / 2.0], [24, 158, -PI / 2.0], [-96, 110, PI / 2.0], [100, 108, -PI / 2.0]]
	for i in lots.size():
		var l: Array = lots[i]
		b.house(village, Vector3(l[0], 0, l[1]), l[2], rng.randf_range(7, 10), rng.randf_range(6, 8), rng.randf() < 0.5, i % 2)
	b.block(village, Vector3(50, 0, 152), PI, 14, 10, 2, 1, 0.35, 2002).name = "Church"
	var ours := b.group("OurLine")
	b.trench(ours, Vector3(-60, 0, 66), Vector3(-20, 0, 64))
	b.trench(ours, Vector3(20, 0, 64), Vector3(70, 0, 66))
	for k in 6:
		b.hay(village, Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(100, 170)), rng.randf() * TAU)
