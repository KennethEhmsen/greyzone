extends MapSpec
## Mission 19, "Grain Elevator" (medium): a farming village on a low rise,
## its grain elevator at the north end beside the rail spur. North of the
## village the ground falls away into open fields, where their tanks,
## mortars and trucks gather 220 to 260 m out: too far to see from the
## ground, plain to see from the elevator roof.

var _h := MapSpec.hills(1919, 0.004, 4)
var _small := MapSpec.hills(19190, 0.03, 2)

const ELEVATOR := Vector3(-30, 0, -104)
const SHED := Vector3(0, 0, -98)
const SPUR_Z := -80.0
## The village and the elevator yard: level ground.
const VILLAGE := Rect2(-110, -125, 190, 150)


func _init() -> void:
	origin = Vector2i(-256, -448)
	size = 512
	start = Vector3(12, 0, 30)
	home = Rect2(-8, 22, 40, 18)
	map_area = Rect2(-200, -390, 400, 440)
	aid_post = Vector3(20, 0, 44)
	nav_bounds = AABB(Vector3(-200, -15, -380), Vector3(400, 60, 430))
	nav_cell = 0.25
	fog_density = 0.0028
	woods_area = Rect2(-250, -440, 500, 500)
	woods_trees = 1600
	woods_outer_trees = 900
	woods_depth = 90.0
	grass_area = Rect2(-200, -400, 400, 460)
	road = [Vector2(20, -440), Vector2(24, -320), Vector2(6, -200), Vector2(10, -120),
		Vector2(10, -40), Vector2(14, 20), Vector2(16, 60)]
	crops = [Rect2(-200, -250, 110, 90), Rect2(120, -170, 80, 110)]
	clearings = [[12.0, 30.0, 12.0], [20.0, 44.0, 8.0],
		[40.0, -330.0, 30.0], [120.0, -310.0, 26.0], [-60.0, -340.0, 30.0]]
	markers = {
		"TargetTanks": Vector3(40, 0, -330),
		"TargetMortars": Vector3(120, 0, -310),
		"TargetTrucks": Vector3(-60, 0, -340),
		"ElevatorGuard1": Vector3(-14, 0, -112), "ElevatorGuard2": Vector3(-46, 0, -114),
		"ElevatorGuard3": Vector3(-30, 0, -90),
		"Sentry1": Vector3(-50, 0, -40), "Sentry2": Vector3(26, 0, -62), "Sentry3": Vector3(-84, 0, -66),
		"CounterFrom": Vector3(-170, 0, -190),
	}


func _village(x: float, z: float) -> float:
	return MapSpec.band(MapSpec.rect_distance(Vector2(x, z), VILLAGE), 0.0, 35.0)


func height(x: float, z: float) -> float:
	# A low rise under the village; north of it the fields slope gently down.
	var fall := clampf(-z - 140.0, 0.0, 200.0) * 0.025
	var amp := lerpf(7.0, 2.0, smoothstep(140.0, 200.0, -z))   # the fields are open and low
	var h := 3.0 + _h.get_noise_2d(x, z) * amp + _small.get_noise_2d(x, z) * 0.4 - fall
	var graded := 3.0 + _h.get_noise_2d(x, z) * 3.0 - fall
	h = lerpf(graded, h, smoothstep(4.0, 10.0, MapSpec.line_distance(Vector2(x, z), road)))
	return lerpf(h, 3.0, _village(x, z))


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, road), 3.0, 1.5) * 0.9
	m = maxf(m, MapSpec.band(absf(z - SPUR_Z), 2.5, 1.5) * float(x > -200.0 and x < 90.0) * 0.8)
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-50, -122, 70, 34)), 0.0, 3.0) * 0.6)   # elevator yard
	for c: Vector3 in [Vector3(40, 0, -330), Vector3(120, 0, -310), Vector3(-60, 0, -340)]:
		m = maxf(m, MapSpec.band(p.distance_to(Vector2(c.x, c.z)), 14.0, 8.0) * 0.7)   # churned by their vehicles
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if MapSpec.line_distance(p, road) < 7.0 or absf(z - SPUR_Z) < 5.0:
		return 0.0
	if MapSpec.rect_distance(p, VILLAGE) < 4.0:
		return 0.08   # garden trees
	if z < -150.0 and z > -380.0:
		return 0.12 if absf(x) < 160.0 else 0.6   # open fields, hedges
	return 0.7


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1919
	var yard := b.group("ElevatorYard")
	b.block(yard, ELEVATOR, 0.0, 14, 14, 10, 2, 0.1, 191).name = "Elevator"
	b.block(yard, SHED, 0.0, 22, 12, 2, 0, 0.2, 192).name = "ElevatorShed"
	b.rails(yard, Vector3(-200, 0, SPUR_Z), Vector3(90, 0, SPUR_Z))
	for w: Array in [[-96.0, 14.0, 0], [-80.0, 14.0, 0], [-60.0, 12.0, 1], [44.0, 14.0, 0], [60.0, 14.0, 2]]:
		b.wagon(yard, Vector3(w[0], 0, SPUR_Z), 0.0, w[1], w[2])
	b.wall(yard, Vector3(-60, 0, -124), Vector3(30, 0, -124), 2.2)
	b.sandbags(yard, Vector3(-36, 0, -92), 0.0)
	b.sandbags(yard, Vector3(-6, 0, -88), 0.2)
	for k in 6:
		b.crate(yard, Vector3(rng.randf_range(-48, 18), 0, rng.randf_range(-120, -112)), rng.randf() * TAU)
	# The village along the road.
	var village := b.group("Village")
	var lots := [[-20, -30, 0.0], [-20, -56, 0.0], [38, -20, PI], [40, -46, PI], [-48, -12, PI / 2.0],
		[-70, -40, PI / 2.0], [44, 4, PI], [-22, 0, 0.0], [62, -70, -PI / 2.0], [-96, -14, 0.3],
		[-56, -86, 0.0], [70, -26, PI]]
	for i in lots.size():
		var l: Array = lots[i]
		b.house(village, Vector3(l[0], 0, l[1]), l[2], rng.randf_range(7, 10), rng.randf_range(6, 8), rng.randf() < 0.45, i % 2)
	b.block(village, Vector3(-16, 0, -78), 0.0, 18, 10, 2, 1, 0.3, 193).name = "Shop"
	b.wreck(village, Vector3(6, 0, -30), 0.2)
	b.wreck(village, Vector3(14, 0, -90), 2.8)
	for k in 6:
		b.hay(village, Vector3(rng.randf_range(-100, 80), 0, rng.randf_range(-70, 10)), rng.randf() * TAU)
	# Our side: a ditch line south of the village.
	var ours := b.group("OurLine")
	b.trench(ours, Vector3(-8, 0, 36), Vector3(34, 0, 36))
	# Their gathering ground: tracks, wrecks, a ruined farm.
	var north := b.group("Fields")
	b.house(north, Vector3(80, 0, -260), 0.4, 9, 7, true, 1)
	b.house(north, Vector3(-20, 0, -280), -0.2, 8, 6, true, 1)
	b.tank_wreck(north, Vector3(-110, 0, -200), 1.2)
	b.wreck(north, Vector3(30, 0, -210), 0.6)
