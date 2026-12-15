extends MountainSpec
## Mission 24, "Gorge Bridge" (big, about 1 km): a road bridge 180 m long
## and 80 m above a mountain river, the only crossing for miles. Our side
## is a wooded plateau in the south; theirs is a checkpoint on the north
## rim, under snow peaks. They have wired the bridge to blow. A goat path
## zigzags down the cliffs on each side to a ford in the gorge, for anyone
## who'd rather not walk across in the open.

var _ridge := MapSpec.hills(2424, 0.006, 5)
var _small := MapSpec.hills(24240, 0.025, 2)

const RIM_S := 82.0      ## the south plateau at the bridge
const RIM_N := 84.0      ## the north rim
const DECK := 84.5       ## the bridge deck
const BRIDGE_S := -168.0 ## where the bridge meets each rim (z)
const BRIDGE_N := -352.0
const WIDTH := 9.0
const PIERS := [-200.0, -236.0, -272.0, -308.0]
const FORD_X := -150.0


func _init() -> void:
	super()
	origin = Vector2i(-512, -768)
	size = 1024
	start = Vector3(0, 0, -40)
	start_yaw = 0.0
	home = Rect2(-30, -52, 60, 26)
	map_area = Rect2(-320, -560, 640, 640)
	aid_post = Vector3(10, 0, -30)
	nav_bounds = AABB(Vector3(-256, -6, -500), Vector3(512, 110, 520))
	nav_cell = 0.5
	fog_density = 0.0017
	snow_line = 170.0
	tree_line = 150.0
	river_half_width = 10.0
	river_bank = 4.0
	water_level = -1.0
	river_bed = -2.4
	ford_x = FORD_X
	woods_area = Rect2(-500, -760, 1000, 1000)
	woods_trees = 2600
	woods_outer_trees = 600
	woods_depth = 80.0
	grass_area = Rect2(-250, -480, 500, 500)
	# The road climbs onto the bridge on each side.
	pads = [[Rect2(-12, BRIDGE_S, 24, 20), DECK - 0.05, 18.0], [Rect2(-12, BRIDGE_N - 24, 24, 24), DECK - 0.05, 18.0],
		[Rect2(-40, BRIDGE_N - 70, 80, 40), RIM_N, 12.0]]
	# Goat paths zigzag down the cliffs to the ford and up the other side.
	var rz := river_z(FORD_X)
	add_path([Vector2(-40, rz + 120), Vector2(FORD_X + 40, rz + 96), Vector2(FORD_X - 30, rz + 75),
		Vector2(FORD_X + 30, rz + 55), Vector2(FORD_X - 20, rz + 35), Vector2(FORD_X, rz + 15)], 2.4, 0.2)
	add_path([Vector2(FORD_X, rz - 15), Vector2(FORD_X + 28, rz - 35), Vector2(FORD_X - 30, rz - 55),
		Vector2(FORD_X + 30, rz - 75), Vector2(FORD_X - 10, rz - 96), Vector2(-40, rz - 122)], 2.4, 0.2)
	road = [Vector2(0, -520), Vector2(0, BRIDGE_N), Vector2(0, BRIDGE_S), Vector2(0, 40)]
	clearings = [[0.0, -40.0, 14.0]]
	markers = {
		"SouthGuard1": Vector3(-14, 0, -150), "SouthGuard2": Vector3(16, 0, -156),
		"Checkpoint": Vector3(0, 0, -372), "North1": Vector3(-20, 0, -365), "North2": Vector3(22, 0, -368),
		"North3": Vector3(-42, 0, -376), "North4": Vector3(30, 0, -386), "NorthMG": Vector3(8, 0, -358),
		"NorthSniper": Vector3(80, 0, -362), "Ford": Vector3(FORD_X, 0, river_z(FORD_X)),
		"CounterFrom": Vector3(0, 0, -470), "Tank": Vector3(-6, 0, -440),
	}
	fixed_markers = {
		"Charge1": Vector3(2.5, DECK + 0.1, -200), "Charge2": Vector3(-2.5, DECK + 0.1, -254), "Charge3": Vector3(2.5, DECK + 0.1, -308),
		"Span": Vector3(0, DECK + 0.1, -260),
	}


## The river's centre line in the gorge.
func river_z(x: float) -> float:
	return -260.0 + 14.0 * sin(x * 0.006) + 6.0 * sin(x * 0.017 + 1.0)


func ground_shape(x: float, z: float) -> float:
	var ridge := 1.0 - absf(_ridge.get_noise_2d(x, z))
	var off := absf(z - river_z(x))
	var south := z > river_z(x)
	var rim := RIM_S if south else RIM_N
	# The plateaus, gently rolling away from the rim.
	var h := rim + _small.get_noise_2d(x, z) * 2.0 + _ridge.get_noise_2d(x * 0.7, z * 0.7) * 6.0 * smoothstep(110.0, 220.0, off)
	# The gorge: a narrow floor, then cliffs to the rim.
	var g := smoothstep(22.0, 92.0, off)
	g = pow(g, 0.8)
	h = lerpf(1.5 + _small.get_noise_2d(x, z) * 0.6, h, g)
	h += _ridge.get_noise_2d(x * 3.0, z * 3.0) * 4.0 * MapSpec.band(absf(off - 60.0), 25.0, 15.0)
	# Peaks north of their rim and the hills behind ours.
	var north := -420.0 - z
	if north > 0.0:
		h += 190.0 * smoothstep(0.0, 300.0, north) * (1.0 - MapSpec.band(absf(x), 25.0, 80.0) * 0.75) + ridge * 60.0 * smoothstep(20.0, 220.0, north)
	var back := z - 20.0
	if back > 0.0:
		h += 70.0 * smoothstep(0.0, 220.0, back) + ridge * 30.0 * smoothstep(0.0, 200.0, back)
	var side := absf(x) - 280.0
	if side > 0.0:
		h += 140.0 * smoothstep(0.0, 220.0, side) * smoothstep(40.0, 110.0, off) + ridge * 40.0 * smoothstep(0.0, 200.0, side)
	return h


func height(x: float, z: float) -> float:
	return cut_river(super(x, z), x, z)


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(absf(x), 4.0, 2.0) * float(z > BRIDGE_S - 4.0 or z < BRIDGE_N + 4.0) * 0.9
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p):
			m = maxf(m, MapSpec.band(MountainSpec.nearest(p, t[0]).x, t[1], 1.2) * 0.8)
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-40, BRIDGE_N - 70, 80, 40)), 0.0, 3.0) * 0.6)
	# Shingle along the river.
	m = maxf(m, MapSpec.band(absf(z - river_z(x)), river_half_width + 6.0, 4.0) * 0.6)
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if absf(x) < 12.0 and (z > BRIDGE_S - 30.0 or z < BRIDGE_N + 30.0):
		return 0.0
	if MapSpec.rect_distance(p, Rect2(-40, BRIDGE_N - 70, 80, 40)) < 6.0:
		return 0.0
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p) and MountainSpec.nearest(p, t[0]).x < t[1] + 2.0:
			return 0.0
	return mountain_trees(x, z, 0.65)


func structures() -> Dictionary:
	var deck: Array = []
	var s_end := Vector3(0, DECK, BRIDGE_S + 6.0)
	var n_end := Vector3(0, DECK, BRIDGE_N - 6.0)
	# The deck in 24 m sections so it reads as built, with parapets and
	# lamp posts; abutments where it meets the rock.
	var z := s_end.z
	while z > n_end.z + 0.1:
		var z2 := maxf(z - 24.0, n_end.z)
		MountainSpec.slab(deck, Vector3(0, DECK, z), Vector3(0, DECK, z2), WIDTH, 1.4)
		for s: float in [-1.0, 1.0]:
			deck.append(MountainSpec.bx(Vector3(s * (WIDTH / 2.0 - 0.2), DECK + 0.5, (z + z2) / 2.0), Vector3(0.4, 1.0, z - z2)))
		z = z2
	for s: float in [-1.0, 1.0]:
		for k in 8:
			deck.append(MountainSpec.bx(Vector3(s * (WIDTH / 2.0 - 0.2), DECK + 2.5, s_end.z - 12.0 - k * 22.0), Vector3(0.2, 3.0, 0.2), "rust"))
	for e: Vector3 in [s_end, n_end]:
		deck.append(MountainSpec.bx(Vector3(0, DECK - 6.0, e.z), Vector3(WIDTH + 2.0, 12.0, 8.0)))
	# Piers down to the gorge floor, with their cutwaters.
	var piers: Array = []
	for pz: float in PIERS:
		var foot := height(0.0, pz) - 3.0
		var top := DECK - 1.4
		piers.append(MountainSpec.bx(Vector3(0, (top + foot) / 2.0, pz), Vector3(WIDTH - 1.0, top - foot, 4.0)))
		piers.append(MountainSpec.bx(Vector3(0, top - 1.0, pz), Vector3(WIDTH + 1.0, 2.0, 5.0)))
	# Their checkpoint at the north end: a barrier and two pillboxes.
	var post: Array = []
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * 9.0, RIM_N, BRIDGE_N - 16.0)
		MountainSpec.wall_box(post, c + Vector3(-2.5, 0, 2.5), c + Vector3(2.5, 0, 2.5), RIM_N - 0.5, RIM_N + 2.2, 0.6)
		MountainSpec.wall_box(post, c + Vector3(-2.5, 0, -2.5), c + Vector3(2.5, 0, -2.5), RIM_N - 0.5, RIM_N + 2.2, 0.6)
		MountainSpec.wall_box(post, c + Vector3(s * 2.5, 0, -2.5), c + Vector3(s * 2.5, 0, 2.5), RIM_N - 0.5, RIM_N + 2.2, 0.6)
		post.append(MountainSpec.bx(c + Vector3(0, 2.4, 0), Vector3(5.6, 0.4, 5.6)))
	return {"Bridge": deck, "Piers": piers, "Checkpoint": post}


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2424
	var north := b.group("NorthRim")
	b.block(north, Vector3(-26, 0, -392), 0.0, 18, 10, 2, CityBuilding.Style.PLASTER, 0.2, 241).name = "CustomsHouse"
	b.house(north, Vector3(28, 0, -396), 0.0, 9, 7, false, 1)
	b.garages(north, Vector3(16, 0, -410), 4, 0.0, 242)
	b.sandbags(north, Vector3(-4, 0, -360), 0.0)
	b.sandbags(north, Vector3(6, 0, -362), 0.0)
	b.wreck(north, Vector3(-6, 0, -376), 0.3)
	for k in 5:
		b.crate(north, Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-404, -380)), rng.randf() * TAU)
	var south := b.group("SouthRim")
	b.house(south, Vector3(-30, 0, -120), 0.1, 9, 7, true, 1)
	b.house(south, Vector3(26, 0, -128), -0.2, 8, 6, true, 0)
	b.wreck(south, Vector3(5, 0, -110), 2.8)
	b.sandbags(south, Vector3(-6, 0, -150), 0.0)
	var ours := b.group("OurLine")
	b.trench(ours, Vector3(-20, 0, -36), Vector3(20, 0, -36))
	b.tank_wreck(ours, Vector3(-40, 0, -60), 0.5)
