extends MountainSpec
## Mission 21, "Valley Town" (big, about 1 km): a market town on the floor
## of a narrow valley, with mountains rising 250 m on either side and snow
## on the tops. The road comes up the valley from the south. Two enemy
## observation posts on the lower slopes look straight down into the
## streets and call in their mortars; the town hall and the hotel on the
## square are held. Everything on the valley floor can be seen from above.

var _ridge := MapSpec.hills(2121, 0.006, 5)
var _floor := MapSpec.hills(21210, 0.02, 2)

const TOWN := Rect2(-85, -300, 170, 160)
const SQUARE := Vector3(0, 0, -225)
const OP_W := Vector3(-188, 0, -200)
const OP_E := Vector3(186, 0, -262)
const MORTARS := Vector3(30, 0, -470)


## The valley's centre line (x) at z: it bends a little, straight through town.
static func valley_x(z: float) -> float:
	return 30.0 * sin((z - SQUARE.z) * 0.005)


func _init() -> void:
	super()
	origin = Vector2i(-512, -768)
	size = 1024
	start = Vector3(valley_x(40.0), 0, 40)
	home = Rect2(start.x - 25, 30, 50, 22)
	map_area = Rect2(-330, -560, 660, 660)
	aid_post = Vector3(start.x + 8, 0, 52)
	nav_bounds = AABB(Vector3(-256, -10, -540), Vector3(512, 80, 640))
	nav_cell = 0.5
	fog_density = 0.0016
	snow_line = 175.0
	woods_area = Rect2(-500, -760, 1000, 1000)
	woods_trees = 2200
	woods_outer_trees = 600
	woods_depth = 80.0
	grass_area = Rect2(-200, -520, 400, 620)
	for z in range(-760, 260, 40):
		road.append(Vector2(valley_x(z), z))
	pads = [[TOWN, 0.0, 30.0], [Rect2(OP_W.x - 7, OP_W.z - 7, 14, 14), _op_height(OP_W), 4.0],
		[Rect2(OP_E.x - 7, OP_E.z - 7, 14, 14), _op_height(OP_E), 4.0],
		[Rect2(MORTARS.x - 18, MORTARS.z - 10, 36, 20), ground_shape(MORTARS.x, MORTARS.z), 8.0]]
	# Goat paths from the edge of town up to the two posts.
	add_trail([Vector3(-80, 0, -205), Vector3(-130, _op_height(OP_W) * 0.45, -215), Vector3(-160, _op_height(OP_W) * 0.8, -196), OP_W + Vector3(6, _op_height(OP_W), 0)], 1.6)
	add_trail([Vector3(82, 0, -250), Vector3(126, _op_height(OP_E) * 0.4, -236), Vector3(160, _op_height(OP_E) * 0.8, -258), OP_E + Vector3(-6, _op_height(OP_E), 0)], 1.6)
	clearings = [[start.x, 40.0, 14.0], [OP_W.x, OP_W.z, 12.0], [OP_E.x, OP_E.z, 12.0], [MORTARS.x, MORTARS.z, 24.0]]
	markers = {
		"OPWest1": OP_W + Vector3(-2, 0, -2), "OPWest2": OP_W + Vector3(3, 0, 2), "OPWestSniper": OP_W + Vector3(0, 0, 3),
		"OPEast1": OP_E + Vector3(2, 0, -2), "OPEast2": OP_E + Vector3(-3, 0, 2), "OPEastMG": OP_E + Vector3(-1, 0, 3),
		"Square": SQUARE, "Mortars": MORTARS,
		"Patrol1": Vector3(valley_x(-130), 0, -130), "Patrol2": Vector3(valley_x(-300), 0, -300),
		"Street1": Vector3(-14, 0, -168), "Street2": Vector3(16, 0, -284), "Street3": Vector3(-60, 0, -246),
		"Street4": Vector3(62, 0, -206),
		"CounterFrom": Vector3(valley_x(-430), 0, -430),
		"Civ1": Vector3(-22, 0, -200), "Civ2": Vector3(20, 0, -262), "Civ3": Vector3(-58, 0, -176),
	}


func _side(x: float, z: float) -> float:
	## Metres from the edge of the valley floor (negative on the floor).
	return absf(x - valley_x(z)) - lerpf(150.0, 115.0, smoothstep(-150.0, 60.0, z)) + _floor.get_noise_2d(z * 0.15, x * 0.05) * 30.0


func _op_height(p: Vector3) -> float:
	return ground_shape(p.x, p.z)


func ground_shape(x: float, z: float) -> float:
	var d := _side(x, z)
	var ridge := 1.0 - absf(_ridge.get_noise_2d(x, z))
	var h := _floor.get_noise_2d(x, z) * 1.2
	if d > 0.0:
		# Grassy foothills first, then the rock walls.
		h += 18.0 * smoothstep(0.0, 70.0, d) + 250.0 * pow(smoothstep(40.0, 340.0, d), 1.15)
		h += ridge * 70.0 * smoothstep(60.0, 260.0, d) + _ridge.get_noise_2d(x * 2.0, z * 2.0) * 10.0 * smoothstep(20.0, 120.0, d)
	# The head of the valley in the north, and the slope behind the start.
	h += 260.0 * smoothstep(-560.0, -760.0, z) * (0.8 + 0.2 * ridge)
	h += 90.0 * smoothstep(110.0, 250.0, z) * smoothstep(-40.0, 40.0, absf(x - valley_x(z)) - 30.0)
	return h


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, road), 3.5, 1.5) * 0.9
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-22, -242, 44, 34)), 0.0, 2.0) * 0.8)   # the square
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p):
			m = maxf(m, MapSpec.band(MountainSpec.nearest(p, t[0]).x, 1.2, 1.2) * 0.75)
	for c: Vector3 in [OP_W, OP_E, MORTARS]:
		m = maxf(m, MapSpec.band(p.distance_to(Vector2(c.x, c.z)), 6.0, 4.0) * 0.6)
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if MapSpec.rect_distance(p, TOWN) < 6.0:
		return 0.03
	if MapSpec.line_distance(p, road) < 7.0:
		return 0.0
	return mountain_trees(x, z, 0.12 if _side(x, z) < 20.0 else 0.75)


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2121
	var town := b.group("Town")
	b.block(town, Vector3(0, 0, -258), 0.0, 24, 12, 4, CityBuilding.Style.BRICK, 0.15, 211).name = "TownHall"
	b.block(town, Vector3(-40, 0, -224), PI / 2.0, 20, 12, 5, CityBuilding.Style.PLASTER, 0.2, 212).name = "Hotel"
	b.block(town, Vector3(40, 0, -224), -PI / 2.0, 20, 12, 4, CityBuilding.Style.PANEL, 0.25, 213).name = "Flats"
	b.block(town, Vector3(-40, 0, -178), 0.0, 24, 12, 2, CityBuilding.Style.BRICK, 0.1, 214).name = "School"
	b.block(town, Vector3(42, 0, -178), 0.0, 18, 10, 3, CityBuilding.Style.PLASTER, 0.3, 215).name = "Shops"
	var lots := [[-30, -290, 0.0], [30, -290, 0.0], [-62, -276, PI / 2.0], [62, -272, -PI / 2.0],
		[-66, -200, PI / 2.0], [66, -246, -PI / 2.0], [-24, -152, PI], [26, -150, PI],
		[-62, -152, PI], [64, -152, PI], [-70, -236, PI / 2.0]]
	for i in lots.size():
		var l: Array = lots[i]
		b.house(town, Vector3(l[0], 0, l[1]), l[2], rng.randf_range(7, 10), rng.randf_range(6, 8), rng.randf() < 0.5, i % 2)
	b.sandbags(town, Vector3(-6, 0, -238), 0.0)
	b.sandbags(town, Vector3(8, 0, -240), 0.2)
	b.wreck(town, Vector3(valley_x(-200) + 4, 0, -200), 0.3)
	b.wreck(town, Vector3(12, 0, -214), 2.2)
	b.tank_wreck(town, Vector3(valley_x(-320) - 3, 0, -320), 0.1)
	for k in 6:
		b.crate(town, Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-240, -212)), rng.randf() * TAU)
	b.row(town, MapBuilder.FENCE, Vector3(-80, 0, -140), Vector3(-30, 0, -140), 6)
	b.row(town, MapBuilder.FENCE, Vector3(30, 0, -140), Vector3(80, 0, -140), 6)
	# The posts on the slopes: sandbags facing the town.
	var posts := b.group("Posts")
	b.sandbags(posts, OP_W + Vector3(5, 0, 0), PI / 2.0)
	b.sandbags(posts, OP_W + Vector3(3, 0, 5), PI / 3.0)
	b.crate(posts, OP_W + Vector3(-3, 0, -3), 0.4)
	b.sandbags(posts, OP_E + Vector3(-5, 0, 0), -PI / 2.0)
	b.sandbags(posts, OP_E + Vector3(-3, 0, 5), -PI / 3.0)
	b.crate(posts, OP_E + Vector3(3, 0, -3), 1.1)
	# The mortar line up the valley, and our own position at the south end.
	var north := b.group("North")
	b.sandbags(north, MORTARS + Vector3(-8, 0, 6), 0.0)
	b.sandbags(north, MORTARS + Vector3(8, 0, 6), 0.0)
	b.wreck(north, Vector3(valley_x(-380) + 5, 0, -380), 1.4)
	var ours := b.group("OurLine")
	b.trench(ours, Vector3(start.x - 18, 0, 32), Vector3(start.x + 18, 0, 32))
	b.wreck(ours, Vector3(start.x + 12, 0, 12), 0.6)
