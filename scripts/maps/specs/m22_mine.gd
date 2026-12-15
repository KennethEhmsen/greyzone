extends MountainSpec
## Mission 22, "The Mine" (medium): an old ore mine high on a mountainside,
## now their ammunition store and a command post. A road climbs from the
## valley in two long bends to the mine yard on a shoulder of the mountain
## (offices, sheds, the headframe, ore wagons). From the yard the adit runs
## into the rock: the upper level has a long main drift with crosscuts to
## the old workings and the depot, a decline drops eight metres to the
## lower level, where the command post and the magazine are. Lit by work
## lamps, propped with timber. The rock face rises 200 m over all of it.

var _ridge := MapSpec.hills(2222, 0.007, 5)
var _small := MapSpec.hills(22220, 0.03, 2)

const YARD := 20.0          ## the yard and the upper level
const LOWER := 12.0         ## the lower level
const FACE_Z := -236.0      ## where the rock face meets the yard
const PORTAL := Vector3(0, YARD, FACE_Z)

var tunnels := TunnelNetwork.new()


func _init() -> void:
	super()
	origin = Vector2i(-384, -640)
	size = 768
	start = Vector3(0, 0, 20)
	home = Rect2(-25, 10, 50, 20)
	map_area = Rect2(-200, -440, 400, 480)
	aid_post = Vector3(10, 0, 32)
	nav_bounds = AABB(Vector3(-160, -8, -430), Vector3(320, 70, 470))
	nav_cell = 0.25
	fog_density = 0.002
	snow_line = 185.0
	tree_line = 150.0
	woods_area = Rect2(-380, -630, 760, 760)
	woods_trees = 1500
	woods_outer_trees = 500
	woods_depth = 70.0
	grass_area = Rect2(-160, -240, 320, 280)
	# Upper level.
	tunnels.add_room(Rect2(-2, -336, 4, 100), YARD)          # main drift
	tunnels.add_opening(Rect2(-2, FACE_Z, 4, 3))               # the mouth
	tunnels.add_room(Rect2(2, -258, 9, 9), YARD)             # lamp room
	tunnels.add_room(Rect2(-62, -286, 60, 4), YARD)          # west crosscut
	tunnels.add_room(Rect2(-62, -326, 4, 40), YARD)          # west gallery
	tunnels.add_room(Rect2(-74, -344, 22, 18), YARD)         # the old workings
	tunnels.add_room(Rect2(2, -316, 48, 4), YARD)            # east crosscut
	tunnels.add_room(Rect2(50, -328, 18, 22), YARD)          # the depot
	# The decline, then the lower level.
	tunnels.add_ramp(Rect2(-2, -376, 4, 40), YARD, LOWER)
	tunnels.add_room(Rect2(-2, -392, 4, 16), LOWER)
	tunnels.add_room(Rect2(-50, -392, 48, 4), LOWER)         # west drive
	tunnels.add_room(Rect2(-72, -406, 22, 22), LOWER)        # command post
	tunnels.add_room(Rect2(2, -392, 40, 4), LOWER)           # east drive
	tunnels.add_room(Rect2(42, -404, 16, 18), LOWER)         # the magazine
	lamps = tunnels.lamps(11.0)
	# The road up from the valley in two bends, and a steep footpath.
	add_trail([Vector3(0, 0.2, -40), Vector3(-70, 1.5, -95), Vector3(70, 11.0, -140), Vector3(-30, YARD, -182), Vector3(0, YARD, -200)], 3.0)
	add_path([Vector2(-110, -60), Vector2(-120, -120), Vector2(-90, -175)], 1.2)
	road = [Vector2(0, -200), Vector2(-30, -182), Vector2(70, -140), Vector2(-70, -95), Vector2(0, -40), Vector2(0, 40)]
	clearings = [[0.0, 20.0, 14.0], [0.0, -206.0, 75.0]]
	markers = {
		"YardGuard1": Vector3(-30, 0, -210), "YardGuard2": Vector3(26, 0, -196), "YardGuard3": Vector3(50, 0, -226),
		"YardGuard4": Vector3(-52, 0, -228), "YardMG": Vector3(-8, 0, -186),
		"RoadGuard1": Vector3(70, 0, -140), "RoadGuard2": Vector3(-68, 0, -96),
		"Portal": Vector3(0, 0, -232),
	}
	fixed_markers = {
		"Tunnel1": Vector3(0, YARD + 0.1, -250), "Tunnel2": Vector3(6, YARD + 0.1, -254),
		"Tunnel3": Vector3(0, YARD + 0.1, -300), "Tunnel4": Vector3(-30, YARD + 0.1, -284),
		"Tunnel5": Vector3(-60, YARD + 0.1, -305), "Tunnel6": Vector3(24, YARD + 0.1, -314),
		"Workings1": Vector3(-68, YARD + 0.1, -338), "Workings2": Vector3(-58, YARD + 0.1, -332),
		"Depot1": Vector3(56, YARD + 0.1, -312), "Depot2": Vector3(62, YARD + 0.1, -322),
		"Decline": Vector3(0, (YARD + LOWER) / 2.0 + 0.1, -356),
		"Lower1": Vector3(0, LOWER + 0.1, -388), "Lower2": Vector3(-30, LOWER + 0.1, -390),
		"Lower3": Vector3(24, LOWER + 0.1, -390),
		"Command1": Vector3(-66, LOWER + 0.1, -400), "Command2": Vector3(-56, LOWER + 0.1, -390),
		"Command3": Vector3(-62, LOWER + 0.1, -394),
		"Magazine": Vector3(50, LOWER + 0.1, -396), "MagazineGuard": Vector3(46, LOWER + 0.1, -390),
	}


func ground_shape(x: float, z: float) -> float:
	var ridge := 1.0 - absf(_ridge.get_noise_2d(x, z))
	var h := _small.get_noise_2d(x, z) * 0.8
	# Up from the valley to the shoulder the yard stands on.
	h += YARD * smoothstep(-95.0, -175.0, z)
	# The rock face behind the yard, then the mountain.
	if z < FACE_Z:
		var d := FACE_Z - z
		var face := lerpf(2.6, 0.8, smoothstep(85.0, 170.0, absf(x)))   # sheer only behind the yard
		h += minf(d * face, 34.0) + 175.0 * smoothstep(10.0, 300.0, d) + ridge * 45.0 * smoothstep(20.0, 200.0, d)
	# Spurs either side close the valley in.
	var side := absf(x) - 130.0 - _ridge.get_noise_2d(z * 0.3, 7.0) * 25.0
	if side > 0.0:
		h += 150.0 * smoothstep(0.0, 250.0, side) + ridge * 40.0 * smoothstep(30.0, 200.0, side)
	# The spoil heap at the east end of the yard.
	h += 9.0 * MapSpec.band(Vector2(x, z).distance_to(Vector2(105, -205)), 4.0, 22.0)
	return h


func height(x: float, z: float) -> float:
	# The yard itself: level, right up to the face.
	var h := super(x, z)
	var yard := MapSpec.band(MapSpec.rect_distance(Vector2(x, z), Rect2(-80, FACE_Z, 160, 60)), 0.0, 10.0)
	if z >= FACE_Z - 0.01:
		h = lerpf(h, YARD, yard)
	return h


func is_hole(x: float, z: float) -> bool:
	return absf(x) < 8.0 and z < FACE_Z + 2.0 and z > FACE_Z - 10.0 and tunnels.is_mouth(x, z, height(x, z))


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := 0.0
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p):
			m = maxf(m, MapSpec.band(MountainSpec.nearest(p, t[0]).x, t[1], 1.5) * 0.85)
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-70, FACE_Z, 140, 50)), 0.0, 6.0) * 0.9)
	m = maxf(m, MapSpec.band(p.distance_to(Vector2(105, -205)), 18.0, 8.0))
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if MapSpec.rect_distance(p, Rect2(-80, FACE_Z, 160, 60)) < 8.0:
		return 0.0
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p) and MountainSpec.nearest(p, t[0]).x < t[1] + 2.0:
			return 0.0
	return mountain_trees(x, z, 0.7)


func structures() -> Dictionary:
	var mine := tunnels.boxes()
	# The portal: a concrete headwall over the mouth, timber frame inside.
	var top := YARD + TunnelNetwork.HEIGHT
	MountainSpec.wall_box(mine, Vector3(-9, 0, FACE_Z - 0.6), Vector3(9, 0, FACE_Z - 0.6), top, YARD + 12.0, 1.2)
	for s: float in [-1.0, 1.0]:
		MountainSpec.wall_box(mine, Vector3(s * 5.5, 0, FACE_Z - 0.6), Vector3(s * 2.0, 0, FACE_Z - 0.6), YARD - 1.0, top, 1.2)
		MountainSpec.wall_box(mine, Vector3(s * 3.0, 0, FACE_Z + 1.5), Vector3(s * 3.0, 0, FACE_Z - 8.0), YARD - 1.0, top + 2.0, 2.0, "rock")
	mine.append(MountainSpec.bx(Vector3(0, top + 0.6, FACE_Z - 3.0), Vector3(8.0, 1.2, 9.0), "rock"))
	# Hard standing over the cut-open ground at the mouth.
	mine.append(MountainSpec.bx(Vector3(0, YARD - 0.5, FACE_Z + 1.0), Vector3(8.0, 1.0, 4.0), "mud"))
	# The headframe over the old shaft: four legs, a deck and a wheel house.
	var frame: Array = []
	var hf := Vector3(46, YARD, -222)
	for lx: float in [-2.5, 2.5]:
		for lz: float in [-2.5, 2.5]:
			frame.append(MountainSpec.bx(hf + Vector3(lx, 9.0, lz), Vector3(0.5, 18.0, 0.5), "rust"))
	frame.append(MountainSpec.bx(hf + Vector3(0, 18.2, 0), Vector3(6.4, 0.4, 6.4), "rust"))
	frame.append(MountainSpec.bx(hf + Vector3(0, 19.6, 0), Vector3(3.0, 2.4, 3.0), "rust"))
	frame.append(MountainSpec.bx(hf + Vector3(0, 0.6, 0), Vector3(5.0, 1.2, 5.0), "concrete"))
	# The ore bunker beside it.
	frame.append(MountainSpec.bx(Vector3(30, YARD + 3.0, -228), Vector3(10, 6, 6), "concrete"))
	return {"Mine": mine, "Headframe": frame}


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2222
	var yard := b.group("MineYard")
	b.block(yard, Vector3(-40, 0, -206), 0.0, 20, 10, 2, CityBuilding.Style.BRICK, 0.2, 221).name = "MineOffice"
	b.house(yard, Vector3(-60, 0, -222), PI / 2.0, 10, 7, true, 1)
	b.house(yard, Vector3(64, 0, -196), -PI / 2.0, 9, 7, false, 0)
	b.garages(yard, Vector3(8, 0, -186), 5, PI)
	b.rails(yard, Vector3(0, 0, FACE_Z - 2.0), Vector3(0, 0, -200))
	b.rails(yard, Vector3(0, 0, -212), Vector3(30, 0, -222))
	b.wagon(yard, Vector3(0, 0, -214), PI / 2.0, 6.0, 2)
	b.wagon(yard, Vector3(18, 0, -219), 0.3, 6.0, 2)
	b.wreck(yard, Vector3(-18, 0, -192), 0.4)
	for k in 6:
		b.crate(yard, Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-232, -212)), rng.randf() * TAU)
	b.sandbags(yard, Vector3(-8, 0, -190), PI)
	b.sandbags(yard, Vector3(8, 0, -190), PI)
	b.wall(yard, Vector3(-80, 0, -178), Vector3(-20, 0, -178), 1.8)
	b.wall(yard, Vector3(20, 0, -178), Vector3(80, 0, -178), 1.8)
	# Inside: ammunition in the depot and the magazine, the command post's crates.
	var inside := b.group("Underground")
	for k in 10:
		b.place_at(inside, MapBuilder.CRATE.instantiate(), Vector3(rng.randf_range(52, 66), YARD, rng.randf_range(-326, -320)), rng.randf() * TAU)
	for k in 12:
		b.place_at(inside, MapBuilder.CRATE.instantiate(), Vector3(rng.randf_range(44, 56), LOWER, rng.randf_range(-402, -398)), rng.randf() * TAU)
	for k in 5:
		b.place_at(inside, MapBuilder.CRATE.instantiate(), Vector3(rng.randf_range(-70, -60), LOWER, rng.randf_range(-404, -400)), rng.randf() * TAU)
	# Sandbagged firing points in the chambers (the galleries are too narrow).
	b.place_at(inside, MapBuilder.SANDBAGS.instantiate(), Vector3(-63, YARD, -329), 0.0)
	b.place_at(inside, MapBuilder.SANDBAGS.instantiate(), Vector3(59, YARD, -309), 0.0)
	b.place_at(inside, MapBuilder.SANDBAGS.instantiate(), Vector3(-58, LOWER, -387), PI / 2.0)
	# Our start: a ruined farm in the valley.
	var ours := b.group("Valley")
	b.house(ours, Vector3(-24, 0, 30), 0.3, 9, 7, true, 1)
	b.trench(ours, Vector3(-16, 0, 12), Vector3(16, 0, 12))
	b.wreck(ours, Vector3(14, 0, -30), 1.0)
