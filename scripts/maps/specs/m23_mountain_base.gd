extends MountainSpec
## Mission 23, "Eagle's Nest" (big, about 1 km): their radar and command
## base on a plateau 70 m up a mountain, under a ring of snow peaks. The
## only road climbs to it in four long bends across an open slope, watched
## from the base's towers. Inside the concrete wall: the headquarters,
## two barracks, a vehicle shed, fuel tanks, a helipad and the radar mast
## that sees our drones coming. Behind the base a pass leads north.

var _ridge := MapSpec.hills(2323, 0.006, 5)
var _small := MapSpec.hills(23230, 0.025, 2)

const BASE_Y := 70.0
const BASE := Rect2(-100, -410, 200, 130)    ## inside the wall
const GATE_X := 0.0
const TOWERS := [Vector3(-96, 0, -284), Vector3(96, 0, -284), Vector3(-96, 0, -406), Vector3(96, 0, -406)]
const TOWER_H := 7.0


func _init() -> void:
	super()
	origin = Vector2i(-512, -832)
	size = 1024
	start = Vector3(0, 0, 40)
	home = Rect2(-25, 28, 50, 24)
	map_area = Rect2(-300, -560, 600, 640)
	aid_post = Vector3(10, 0, 52)
	nav_bounds = AABB(Vector3(-256, -10, -540), Vector3(512, 110, 620))
	nav_cell = 0.5
	fog_density = 0.0018
	snow_line = 160.0
	tree_line = 130.0
	woods_area = Rect2(-500, -820, 1000, 1000)
	woods_trees = 2400
	woods_outer_trees = 700
	woods_depth = 80.0
	grass_area = Rect2(-220, -440, 440, 520)
	pads = [[BASE.grow(14.0), BASE_Y, 10.0]]
	# The road up: four bends across the slope to the gate.
	add_trail([Vector3(0, 0.3, 10), Vector3(0, 0.6, -40), Vector3(-120, 18, -110), Vector3(90, 42, -170),
		Vector3(-60, 62, -232), Vector3(GATE_X, BASE_Y, -262), Vector3(GATE_X, BASE_Y, -290)], 3.2)
	# A goat path up the western gully: steep, but out of sight of the gate.
	add_trail([Vector3(-150, 2.0, -40), Vector3(-185, 22, -120), Vector3(-160, 44, -190), Vector3(-130, 62, -250), Vector3(-112, BASE_Y, -300)], 1.4)
	road = [Vector2(GATE_X, -290), Vector2(-60, -232), Vector2(90, -170), Vector2(-120, -110), Vector2(0, -40), Vector2(0, 50)]
	clearings = [[0.0, 40.0, 14.0]]
	markers = {
		"Slope1": Vector3(-118, 0, -108), "Slope2": Vector3(88, 0, -168), "Slope3": Vector3(-58, 0, -230),
		"Slope4": Vector3(30, 0, -200), "SlopeSniper": Vector3(-150, 0, -250),
		"Gate1": Vector3(-8, 0, -296), "Gate2": Vector3(8, 0, -296), "GateMG": Vector3(14, 0, -300),
		"Yard1": Vector3(-30, 0, -352), "Yard2": Vector3(34, 0, -350), "Yard3": Vector3(-70, 0, -376), "Yard4": Vector3(72, 0, -310),
		"Radar": Vector3(-56, 0, -396), "Helipad": Vector3(56, 0, -392),
		"IFV": Vector3(40, 0, -320),
		"CounterFrom": Vector3(0, 0, -505),
	}
	for i in TOWERS.size():
		var t: Vector3 = TOWERS[i]
		fixed_markers["Tower%d" % (i + 1)] = Vector3(t.x, BASE_Y + TOWER_H + 0.1, t.z)


func ground_shape(x: float, z: float) -> float:
	var ridge := 1.0 - absf(_ridge.get_noise_2d(x, z))
	var h := _small.get_noise_2d(x, z) * 1.0
	# The open slope from the valley up to the plateau.
	h += BASE_Y * smoothstep(-30.0, -270.0, z) + _ridge.get_noise_2d(x * 1.5, z * 1.5) * 6.0 * MapSpec.band(absf(z + 150.0), 60.0, 60.0)
	# The peaks behind it, and the pass between them.
	var behind := -440.0 - z
	if behind > 0.0:
		var gap := MapSpec.band(absf(x), 30.0, 120.0)
		h += lerpf(220.0, 60.0, gap) * smoothstep(0.0, 300.0, behind) + ridge * 60.0 * smoothstep(20.0, 200.0, behind) * (1.0 - gap * 0.7)
	# Shoulders closing in on either side.
	var side := absf(x) - 190.0 - _ridge.get_noise_2d(z * 0.2, 3.0) * 30.0
	if side > 0.0:
		h += 200.0 * smoothstep(0.0, 280.0, side) + ridge * 50.0 * smoothstep(20.0, 200.0, side)
	return h


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := 0.0
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p):
			m = maxf(m, MapSpec.band(MountainSpec.nearest(p, t[0]).x, t[1], 1.5) * 0.85)
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, BASE), 0.0, 4.0) * 0.55)
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-20, -360, 40, 60)), 0.0, 2.0) * 0.9)   # parade ground
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if MapSpec.rect_distance(p, BASE) < 30.0:
		return 0.0
	for t: Array in trails:
		if (t[2] as Rect2).has_point(p) and MountainSpec.nearest(p, t[0]).x < t[1] + 2.5:
			return 0.0
	# The slope below the base is kept bare (a killing ground), woods either side.
	var bare := MapSpec.band(absf(x), 120.0, 50.0) * MapSpec.band(absf(z + 160.0), 120.0, 30.0)
	return mountain_trees(x, z, 0.7) * (1.0 - bare * 0.9)


func structures() -> Dictionary:
	var wall: Array = []
	var y0 := BASE_Y - 0.5
	var top := BASE_Y + 3.2
	var r := BASE
	# The wall, with the gate in the south side and a breach in the west.
	MountainSpec.wall_box(wall, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), y0, top, 0.8)
	MountainSpec.wall_box(wall, Vector3(r.position.x, 0, r.end.y), Vector3(GATE_X - 6.0, 0, r.end.y), y0, top, 0.8)
	MountainSpec.wall_box(wall, Vector3(GATE_X + 6.0, 0, r.end.y), Vector3(r.end.x, 0, r.end.y), y0, top, 0.8)
	MountainSpec.wall_box(wall, Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x, 0, -318.0), y0, top, 0.8)
	MountainSpec.wall_box(wall, Vector3(r.position.x, 0, -310.0), Vector3(r.position.x, 0, r.end.y), y0, top, 0.8)
	MountainSpec.wall_box(wall, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), y0, top, 0.8)
	# Gate posts and a fallen boom.
	for s: float in [-1.0, 1.0]:
		wall.append(MountainSpec.bx(Vector3(GATE_X + s * 6.4, BASE_Y + 2.0, r.end.y), Vector3(1.2, 4.0, 1.2)))
	# Watchtowers: legs, a deck with a parapet, and stairs up the inside.
	var towers: Array = []
	for t: Vector3 in TOWERS:
		var c := Vector3(t.x, BASE_Y, t.z)
		var inward := Vector3(-signf(t.x), 0, 0)
		for lx: float in [-1.8, 1.8]:
			for lz: float in [-1.8, 1.8]:
				towers.append(MountainSpec.bx(c + Vector3(lx, TOWER_H / 2.0, lz), Vector3(0.4, TOWER_H, 0.4), "rust"))
		towers.append(MountainSpec.bx(c + Vector3(0, TOWER_H - 0.15, 0), Vector3(4.2, 0.3, 4.2), "planks"))
		towers.append(MountainSpec.bx(c - inward * 2.0 + Vector3(0, TOWER_H + 0.55, 0), Vector3(0.2, 1.1, 4.2), "planks"))
		towers.append(MountainSpec.bx(c + Vector3(0, TOWER_H + 0.55, signf(t.z + 345.0) * 2.0), Vector3(4.2, 1.1, 0.2), "planks"))
		towers.append(MountainSpec.bx(c + Vector3(0, TOWER_H + 2.6, 0), Vector3(4.6, 0.2, 4.6), "rust"))
		# The stair lands on the deck's open side, facing into the base.
		var side := c + inward * 2.85
		MountainSpec.stairs(towers, side + Vector3(0, 0, -signf(t.z + 345.0) * 13.0), side + Vector3(0, TOWER_H, -signf(t.z + 345.0) * 0.5), 1.4, "planks", false)
	# Helipad, and the plinth under the radar.
	var pads_out: Array = []
	pads_out.append(MountainSpec.bx(Vector3(56, BASE_Y + 0.05, -392), Vector3(18, 0.3, 18)))
	pads_out.append(MountainSpec.bx(Vector3(-56, BASE_Y + 0.2, -396), Vector3(8, 0.4, 8)))
	return {"Perimeter": wall, "Towers": towers, "Pads": pads_out}


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2323
	var base := b.group("Base")
	b.block(base, Vector3(0, 0, -386), 0.0, 26, 12, 3, CityBuilding.Style.PANEL, 0.1, 231).name = "HQ"
	b.block(base, Vector3(-66, 0, -332), PI / 2.0, 22, 10, 2, CityBuilding.Style.PANEL, 0.15, 232).name = "BarracksWest"
	b.block(base, Vector3(66, 0, -346), -PI / 2.0, 22, 10, 2, CityBuilding.Style.PANEL, 0.2, 233).name = "BarracksEast"
	b.garages(base, Vector3(20, 0, -404), 6, 0.0, 234)
	for k in 3:
		b.wagon(base, Vector3(-30 + k * 0.4, 0, -404 + k * 4.0), 0.0, 9.0, 1)   # fuel tanks
	for p: Vector3 in [Vector3(-14, 0, -300), Vector3(14, 0, -300), Vector3(-40, 0, -360), Vector3(40, 0, -366)]:
		b.sandbags(base, p, 0.0)
	b.sandbags(base, Vector3(-94, 0, -314), PI / 2.0)
	for k in 8:
		b.crate(base, Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-404, -396)), rng.randf() * TAU)
	b.wreck(base, Vector3(24, 0, -318), 1.2)
	# The slope: wrecks of an earlier attempt, a few scrapes for cover.
	var slope := b.group("Slope")
	b.tank_wreck(slope, Vector3(-116, 0, -104), 0.6)
	b.wreck(slope, Vector3(86, 0, -164), 2.4)
	b.wreck(slope, Vector3(-40, 0, -60), 0.3)
	for k in 7:
		b.place(slope, load("res://scenes/props/crater.tscn").instantiate(), Vector3(rng.randf_range(-110, 110), 0, rng.randf_range(-240, -60)), rng.randf() * TAU)
	var ours := b.group("OurLine")
	b.trench(ours, Vector3(-18, 0, 30), Vector3(18, 0, 30))
	b.house(ours, Vector3(-30, 0, 48), 0.2, 8, 6, true, 1)
