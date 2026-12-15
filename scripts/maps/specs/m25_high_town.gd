extends MountainSpec
## Mission 25, "High Town" (big, about 1 km): an old town built up a
## mountainside in five terraces, each held up by a stone retaining wall
## ten metres high, with the monastery and its bell tower on the top
## terrace and the snow peaks behind. Stone stairs climb every wall, two to
## a level and never one above the other, so you zigzag up through the
## streets; a hairpin road climbs the east flank for vehicles. Every level
## looks down on the one below.

var _ridge := MapSpec.hills(2525, 0.006, 5)
var _small := MapSpec.hills(25250, 0.025, 2)

## [south edge z (the foot of the wall below it), height, half width].
## Level 0 is the lower town; each terrace starts where the wall below
## it ends.
const LEVELS := [[30.0, 0.0, 115.0], [-56.0, 10.0, 105.0], [-110.0, 20.0, 95.0], [-164.0, 30.0, 80.0], [-218.0, 42.0, 60.0]]
const TOP_END := -280.0       ## north edge of the top terrace
const WALL := 4.0             ## each retaining wall is this deep (z)
## Stairs up each wall: x positions (two per wall, alternating sides).
const STAIRS := [[-60.0, 45.0], [30.0, -70.0], [-40.0, 50.0], [20.0, -35.0]]
const STAIR_W := 2.6


func _init() -> void:
	super()
	origin = Vector2i(-512, -832)
	size = 1024
	start = Vector3(0, 0, 70)
	home = Rect2(-30, 58, 60, 26)
	map_area = Rect2(-300, -420, 600, 540)
	aid_post = Vector3(12, 0, 80)
	nav_bounds = AABB(Vector3(-200, -8, -340), Vector3(400, 90, 450))
	nav_cell = 0.25
	fog_density = 0.0016
	snow_line = 165.0
	tree_line = 140.0
	woods_area = Rect2(-500, -820, 1000, 1000)
	woods_trees = 2000
	woods_outer_trees = 600
	woods_depth = 80.0
	grass_area = Rect2(-200, -320, 400, 440)
	for k in range(1, LEVELS.size()):
		var lower: Array = LEVELS[k - 1]
		var upper: Array = LEVELS[k]
		var foot_z: float = upper[0]
		var rise: float = upper[1] - lower[1]
		var run := rise / 0.22 * 0.3   # 22 cm risers, 30 cm treads
		for x: float in STAIRS[k - 1]:
			flights.append([Vector3(x, lower[1], foot_z + run - WALL), Vector3(x, upper[1], foot_z - WALL), STAIR_W])
	# The road up the east flank: past the end of each wall, then in along
	# the terrace above.
	var road_pts: Array = [Vector3(90, 0, 20)]
	for k in range(1, LEVELS.size()):
		var lv: Array = LEVELS[k]
		var prev: Array = LEVELS[k - 1]
		var wall_end := maxf(lv[2], prev[2]) + 8.0
		road_pts.append(Vector3(wall_end + 12.0, prev[1], float(lv[0]) + 25.0))
		road_pts.append(Vector3(wall_end + 12.0, lv[1], float(lv[0]) - WALL - 30.0))
		road_pts.append(Vector3(float(lv[2]) - 10.0, lv[1], float(lv[0]) - WALL - 30.0))
	add_trail(road_pts, 3.0)
	road.clear()
	for i in range(road_pts.size() - 1, -1, -1):
		road.append(Vector2(road_pts[i].x, road_pts[i].z))
	clearings = [[0.0, 70.0, 14.0]]
	markers = {
		"Lower1": Vector3(-40, 0, 0), "Lower2": Vector3(36, 0, -12), "Lower3": Vector3(-80, 0, -30), "Lower4": Vector3(70, 0, 4),
		"Level1_1": Vector3(-20, 0, -80), "Level1_2": Vector3(50, 0, -90), "Level1_MG": Vector3(4, 0, -62),
		"Level2_1": Vector3(-50, 0, -130), "Level2_2": Vector3(30, 0, -140), "Level2_3": Vector3(66, 0, -124),
		"Level3_1": Vector3(-30, 0, -186), "Level3_2": Vector3(40, 0, -196), "Level3_Sniper": Vector3(-60, 0, -170),
		"Citadel1": Vector3(-24, 0, -232), "Citadel2": Vector3(26, 0, -240), "Citadel3": Vector3(0, 0, -268),
		"Square": Vector3(0, 0, -20), "CounterFrom": Vector3(150, 0, -310),
		"Civ1": Vector3(-14, 0, -24), "Civ2": Vector3(20, 0, -100), "Civ3": Vector3(-8, 0, -150),
	}


## Which terrace z is on (0..4), ignoring the walls.
static func level_of(z: float) -> int:
	for k in range(LEVELS.size() - 1, -1, -1):
		if z <= LEVELS[k][0] - (WALL if k > 0 else 0.0) + 0.001:
			return k
	return 0


func _terrace(z: float) -> Vector2:
	## (height, half width) of the town at z: flat on each terrace, a
	## straight 4 m step up through each wall.
	for k in range(LEVELS.size() - 1, 0, -1):
		var lv: Array = LEVELS[k]
		var foot: float = lv[0]
		if z <= foot:
			var prev: Array = LEVELS[k - 1]
			var t := clampf((foot - z) / WALL, 0.0, 1.0)
			return Vector2(lerpf(prev[1], lv[1], t), lv[2] if t >= 1.0 else maxf(lv[2], prev[2]))
	return Vector2(LEVELS[0][1], LEVELS[0][2])


func ground_shape(x: float, z: float) -> float:
	var ridge := 1.0 - absf(_ridge.get_noise_2d(x, z))
	# The mountainside the town is cut into.
	var slope := 0.0 + clampf(-z, 0.0, 400.0) * 0.2 + _small.get_noise_2d(x, z) * 1.5
	slope += 230.0 * smoothstep(-290.0, -620.0, z) + ridge * 70.0 * smoothstep(-300.0, -500.0, z)
	var side := absf(x) - 220.0
	if side > 0.0:
		slope += 150.0 * smoothstep(0.0, 260.0, side) + ridge * 40.0 * smoothstep(0.0, 200.0, side)
	slope += 40.0 * smoothstep(160.0, 250.0, z)   # the rise behind the meadow
	if z < 30.0 + 8.0 and z > TOP_END - 10.0:
		var t := _terrace(z)
		var inside := MapSpec.band(absf(x) - t.y, 0.0, 8.0)
		inside *= 1.0 - smoothstep(TOP_END, TOP_END - 10.0, z)
		inside *= smoothstep(38.0, 30.0, z) if z > 30.0 else 1.0
		return lerpf(slope, t.x, inside)
	return slope


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := 0.0
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p):
			m = maxf(m, MapSpec.band(MountainSpec.nearest(p, t[0]).x, t[1], 1.5) * 0.9)
	# Paved streets: cobbles along each terrace and the square.
	if z < 30.0 and z > TOP_END and absf(x) < _terrace(z).y:
		m = maxf(m, 0.5)
		m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-24, -36, 48, 30)), 0.0, 2.0) * 0.9)
	return m


func tree_density(x: float, z: float) -> float:
	if z < 34.0 and z > TOP_END - 6.0 and absf(x) < _terrace(z).y + 8.0:
		return 0.02 if absf(x) > 30.0 else 0.0
	var p := Vector2(x, z)
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p) and MountainSpec.nearest(p, t[0]).x < t[1] + 2.5:
			return 0.0
	return mountain_trees(x, z, 0.7)


func structures() -> Dictionary:
	var walls: Array = []
	for k in range(1, LEVELS.size()):
		var lower: Array = LEVELS[k - 1]
		var upper: Array = LEVELS[k]
		var foot: float = upper[0]
		var hw: float = maxf(upper[2], lower[2]) + 8.0
		var cz := foot - WALL / 2.0
		var bottom: float = lower[1] - 1.0
		var top: float = upper[1] + 1.0   # a parapet along the upper street
		# Gaps for this wall's stairs.
		var gaps: Array = []
		for x: float in STAIRS[k - 1]:
			gaps.append(x)
		gaps.sort()
		var x0 := -hw
		for gx: float in gaps:
			var half := STAIR_W / 2.0 + 0.35
			_wall(walls, x0, gx - half, cz, bottom, top)
			x0 = gx + half
		_wall(walls, x0, hw, cz, bottom, top)
	return {"TerraceWalls": walls, "Stairs": flight_boxes()}


func _wall(out: Array, x0: float, x1: float, cz: float, bottom: float, top: float) -> void:
	if x1 - x0 < 0.2:
		return
	out.append(MountainSpec.bx(Vector3((x0 + x1) / 2.0, (bottom + top) / 2.0, cz), Vector3(x1 - x0, top - bottom, WALL), "paving"))


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2525
	# Level 0: the lower town and its square.
	var l0 := b.group("LowerTown")
	b.block(l0, Vector3(-40, 0, -40), 0.0, 22, 10, 3, CityBuilding.Style.PLASTER, 0.2, 251).name = "Inn"
	b.block(l0, Vector3(46, 0, -36), 0.0, 20, 10, 2, CityBuilding.Style.BRICK, 0.25, 252).name = "Market"
	for l: Array in [[-80, -10, PI / 2.0], [80, -16, -PI / 2.0], [-30, 14, PI], [32, 14, PI], [-90, -40, 0.0], [92, -40, 0.0]]:
		b.house(l0, Vector3(l[0], 0, l[1]), l[2], rng.randf_range(7, 9), rng.randf_range(6, 7), rng.randf() < 0.4, rng.randi() % 2)
	b.wreck(l0, Vector3(10, 0, -4), 0.4)
	b.sandbags(l0, Vector3(-6, 0, -28), 0.0)
	# Level 1.
	var l1 := b.group("Level1")
	b.block(l1, Vector3(-10, 0, -92), 0.0, 24, 10, 3, CityBuilding.Style.PLASTER, 0.15, 253).name = "PostOffice"
	b.block(l1, Vector3(-88, 0, -90), 0.0, 16, 10, 2, CityBuilding.Style.BRICK, 0.3, 254).name = "Bakery"
	for l: Array in [[60, -88, 0.0], [84, -92, 0.0], [-46, -70, PI]]:
		b.house(l1, Vector3(l[0], 0, l[1]), l[2], rng.randf_range(7, 9), rng.randf_range(6, 7), rng.randf() < 0.4, rng.randi() % 2)
	b.sandbags(l1, Vector3(4, 0, -64), 0.0)
	# Level 2.
	var l2 := b.group("Level2")
	b.block(l2, Vector3(4, 0, -146), 0.0, 26, 10, 3, CityBuilding.Style.BRICK, 0.2, 255).name = "OldSchool"
	b.block(l2, Vector3(66, 0, -146), 0.0, 16, 10, 2, CityBuilding.Style.PLASTER, 0.2, 256).name = "Pharmacy"
	for l: Array in [[-60, -142, 0.0], [-80, -122, PI / 2.0]]:
		b.house(l2, Vector3(l[0], 0, l[1]), l[2], rng.randf_range(7, 9), rng.randf_range(6, 7), rng.randf() < 0.4, rng.randi() % 2)
	# Level 3: the town hall.
	var l3 := b.group("Level3")
	b.block(l3, Vector3(-10, 0, -200), 0.0, 28, 12, 4, CityBuilding.Style.BRICK, 0.15, 257).name = "TownHall"
	b.house(l3, Vector3(48, 0, -198), 0.0, 9, 7, true, 1)
	b.sandbags(l3, Vector3(-50, 0, -172), 0.0)
	# Level 4: the monastery and its bell tower.
	var l4 := b.group("Citadel")
	b.block(l4, Vector3(-14, 0, -262), 0.0, 30, 14, 3, CityBuilding.Style.PLASTER, 0.1, 258).name = "Monastery"
	b.block(l4, Vector3(30, 0, -256), 0.0, 10, 10, 7, CityBuilding.Style.BRICK, 0.05, 259).name = "BellTower"
	b.sandbags(l4, Vector3(-6, 0, -226), 0.0)
	b.sandbags(l4, Vector3(14, 0, -228), 0.1)
	for k in 4:
		b.crate(l4, Vector3(rng.randf_range(-40, 0), 0, rng.randf_range(-246, -236)), rng.randf() * TAU)
	# Our start in the meadow below the town.
	var ours := b.group("OurLine")
	b.trench(ours, Vector3(-18, 0, 62), Vector3(18, 0, 62))
	b.wreck(ours, Vector3(30, 0, 48), 1.0)
