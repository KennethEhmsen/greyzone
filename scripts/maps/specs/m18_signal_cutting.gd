extends MapSpec
## Mission 18, "Signal Box" (close combat, at night): the main line runs
## east-west through a 5 m deep cutting. A road bridge crosses it on one
## pier; the signal box stands on the far lip, the locomotive depot behind
## it. Wagons left standing in the cutting are the only cover down there.
## About 250 x 230 m of fighting, most of it at 10 to 60 m.

var _n := MapSpec.hills(1818, 0.008, 3)

const CUT_Z := -110.0
const CUT_FLOOR := 10.0    ## half width of the level floor
const CUT_TOP := 20.0      ## half width at the lip
const CUT_DEPTH := 5.0
const BRIDGE_X := -30.0
const TRACKS := [-104.0, -116.0]
const BOX := Vector3(40, 0, -142)
const DEPOT := Vector3(100, 0, -192)
## The level ground of the railway works (no bumps).
const WORKS := Rect2(-150, -215, 300, 165)


func _init() -> void:
	origin = Vector2i(-192, -352)
	size = 384
	start = Vector3(-10, 0, -22)
	home = Rect2(-35, -30, 50, 14)
	map_area = Rect2(-150, -270, 300, 270)
	aid_post = Vector3(-14, 0, -6)
	nav_bounds = AABB(Vector3(-150, -12, -270), Vector3(300, 50, 280))
	nav_cell = 0.25
	fog_density = 0.006
	woods_area = Rect2(-190, -350, 380, 380)
	woods_trees = 900
	woods_outer_trees = 400
	woods_depth = 60.0
	grass_area = Rect2(-150, -280, 300, 300)
	clearings = [[-10.0, -22.0, 12.0], [-14.0, -6.0, 8.0]]
	markers = {
		"Guard1": Vector3(30, 0, -130), "Guard2": Vector3(54, 0, -132),
		"Guard3": Vector3(-14, 0, -110), "Guard4": Vector3(70, 0, -109),
		"Guard5": Vector3(4, 0, -136),
		"PatrolA": Vector3(-70, 0, -110), "PatrolB": Vector3(60, 0, -110),
		"DepotGuard1": Vector3(84, 0, -174), "DepotGuard2": Vector3(118, 0, -174),
		"DepotGuard3": Vector3(100, 0, -166),
		"IFV": Vector3(98, 0, -162),
		"CounterFrom": Vector3(60, 0, -250),
	}


func _works(x: float, z: float) -> float:
	return MapSpec.band(MapSpec.rect_distance(Vector2(x, z), WORKS), 0.0, 30.0)


func height(x: float, z: float) -> float:
	var h := lerpf(_n.get_noise_2d(x, z) * 4.0, 0.0, _works(x, z))
	var d := absf(z - CUT_Z)
	return h - CUT_DEPTH * (1.0 - smoothstep(CUT_FLOOR, CUT_TOP, d))


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(absf(z - CUT_Z), CUT_FLOOR, 2.0) * 0.8   # ballast
	m = maxf(m, MapSpec.band(absf(x - BRIDGE_X), 3.5, 1.0) * float(z > -240.0 and z < 30.0))
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(70, -180, 60, 24)), 0.0, 3.0) * 0.7)   # depot apron
	m = maxf(m, MapSpec.band(p.distance_to(Vector2(BOX.x, BOX.z + 10)), 8.0, 3.0) * 0.5)
	return m


func tree_density(x: float, z: float) -> float:
	if _works(x, z) > 0.4 or absf(x - BRIDGE_X) < 7.0:
		return 0.0
	return 0.85


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1818
	var line := b.group("Cutting")
	for tz: float in TRACKS:
		b.rails(line, Vector3(-190, 0, tz), Vector3(190, 0, tz))
	# Wagons left standing: [x, track, length, kind].
	for w: Array in [[-112.0, 0, 14.0, 0], [-84.0, 0, 12.0, 1], [16.0, 0, 14.0, 0], [86.0, 0, 14.0, 0],
			[-58.0, 1, 14.0, 2], [44.0, 1, 12.0, 1], [118.0, 1, 14.0, 0], [-128.0, 1, 14.0, 0]]:
		b.wagon(line, Vector3(w[0], 0, TRACKS[w[1]]), 0.0, w[2], w[3])
	# The road bridge: a deck level with the lips, one pier between the tracks.
	var bridge := b.group("RoadBridge")
	var concrete := b.paint(Color(0.56, 0.55, 0.52))
	var span := 2.0 * CUT_TOP + 6.0
	b.box(bridge, Vector3(BRIDGE_X, 0, CUT_Z), Vector3(7.0, 0.6, span), 0.0, concrete, CUT_DEPTH - 0.6)
	for sx in [-3.3, 3.3]:
		b.box(bridge, Vector3(BRIDGE_X + sx, 0, CUT_Z), Vector3(0.3, 1.0, span), 0.0, concrete, CUT_DEPTH)
	b.box(bridge, Vector3(BRIDGE_X, 0, CUT_Z), Vector3(6.0, CUT_DEPTH - 0.6, 1.2), 0.0, concrete)
	# North lip: the signal box and its yard, the depot behind.
	var works := b.group("Works")
	b.block(works, BOX, 0.0, 10, 10, 3, 1, 0.15, 181).name = "SignalBox"
	b.block(works, DEPOT, 0.0, 40, 18, 1, 1, 0.2, 182).name = "Depot"
	b.garages(works, Vector3(-60, 0, -150), 5, 0.0, 183)
	b.wall(works, Vector3(-80, 0, -136), Vector3(-20, 0, -136), 1.4)
	b.wall(works, Vector3(70, 0, -160), Vector3(70, 0, -205), 2.0)
	b.wall(works, Vector3(130, 0, -160), Vector3(130, 0, -205), 2.0)
	b.sandbags(works, Vector3(BOX.x - 6, 0, BOX.z + 9), 0.0)
	b.sandbags(works, Vector3(BOX.x + 8, 0, BOX.z + 8), 0.3)
	b.sandbags(works, Vector3(88, 0, -166), 0.0)
	b.wreck(works, Vector3(-4, 0, -160), 0.8)
	for k in 6:
		b.crate(works, Vector3(rng.randf_range(76, 124), 0, rng.randf_range(-178, -170)), rng.randf() * TAU)
	# South lip: the line-side cottages and sheds we come through.
	var south := b.group("Lineside")
	b.house(south, Vector3(-60, 0, -60), 0.1, 9, 7, true)
	b.house(south, Vector3(-80, 0, -74), PI / 2.0, 8, 6, false)
	b.house(south, Vector3(30, 0, -62), -0.1, 8, 6, true, 1)
	b.house(south, Vector3(60, 0, -72), PI, 10, 7, true)
	b.garages(south, Vector3(-4, 0, -76), 4, PI, 184)
	b.wall(south, Vector3(-120, 0, -86), Vector3(-36, 0, -86), 1.2)
	b.wall(south, Vector3(-24, 0, -86), Vector3(120, 0, -86), 1.2)
	b.wreck(south, Vector3(-26, 0, -48), 2.9)
	b.sandbags(south, Vector3(-18, 0, -36), 0.0)
	b.sandbags(south, Vector3(-2, 0, -38), 0.0)
	for k in 5:
		b.crate(south, Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(-80, -50)), rng.randf() * TAU)
