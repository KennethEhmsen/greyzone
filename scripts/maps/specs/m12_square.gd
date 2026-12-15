extends MapSpec
## Mission 12, "The Square" (medium): Ironbridge's old centre. A paved
## square with a war memorial, the town hall on its north side, a church
## and arcaded blocks around it. Three streets lead in from the north (the
## way their waves come) and the east street is wide enough for armour.

var _h := MapSpec.hills(1212, 0.006, 3)

const SQUARE := Vector2(0, -198)


func _init() -> void:
	origin = Vector2i(-256, -448)
	size = 512
	start = Vector3(0, 0, -112)
	home = Rect2(-20, -120, 40, 14)
	map_area = Rect2(-130, -340, 260, 250)
	aid_post = Vector3(12, 0, -108)
	nav_bounds = AABB(Vector3(-110, -6, -340), Vector3(220, 50, 250))
	nav_cell = 0.25
	fog_density = 0.0045
	woods_area = Rect2(-220, -420, 440, 360)
	woods_trees = 250
	woods_outer_trees = 600
	woods_depth = 80.0
	grass_area = Rect2(-160, -380, 320, 300)
	clearings = [[0.0, -112.0, 10.0]]
	markers = {
		"Square": Vector3(SQUARE.x, 0, SQUARE.y),
		"Civ1": Vector3(-12, 0, -145), "Civ2": Vector3(14, 0, -148),
	}


func _town(x: float, z: float) -> float:
	return MapSpec.band(MapSpec.rect_distance(Vector2(x, z), Rect2(-100, -330, 200, 230)), 0.0, 40.0)


func height(x: float, z: float) -> float:
	return lerpf(_h.get_noise_2d(x, z) * 6.0, 0.0, _town(x, z))


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.rect_distance(p, Rect2(-28, -222, 56, 48)), 0.0, 1.0) * 0.75   # the square
	m = maxf(m, MapSpec.band(absf(x), 8.0, 1.0) * float(z > -176.0 and z < -100.0))   # boulevard in
	for sx in [-56.0, 56.0]:
		m = maxf(m, MapSpec.band(absf(x - sx), 6.0, 1.0) * float(z > -330.0 and z < -150.0))
	m = maxf(m, MapSpec.band(absf(x), 6.0, 1.0) * float(z > -330.0 and z < -244.0))
	m = maxf(m, MapSpec.band(absf(z + 258.0), 5.0, 1.0) * float(absf(x) < 70.0))
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(56, -226), Vector2(24, -212)]), 5.0, 1.0))
	return m


func tree_density(x: float, z: float) -> float:
	if _town(x, z) > 0.5:
		return 0.0
	return 0.8


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	var square := b.group("Square")
	b.block(square, Vector3(0, 0, -236), 0.0, 48, 16, 4, 2, 0.25, 120).name = "TownHall"
	# The memorial: a plinth and an obelisk.
	var stone := b.paint(Color(0.6, 0.58, 0.54))
	b.box(square, Vector3(SQUARE.x, 0, SQUARE.y), Vector3(4.0, 1.2, 4.0), 0.0, stone)
	b.box(square, Vector3(SQUARE.x, 0, SQUARE.y), Vector3(1.2, 7.0, 1.2), 0.0, stone, 1.2)
	# Lime trees round the edge, benches of sandbags, wrecks.
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		b.tree(square, Vector3(SQUARE.x + cos(a) * 25.0, 0, SQUARE.y + sin(a) * 19.0), rng.randf_range(7, 9), 0, 400 + k)
	b.sandbags(square, Vector3(-14, 0, -210), PI)
	b.sandbags(square, Vector3(12, 0, -212), PI)
	b.sandbags(square, Vector3(0, 0, -216), PI)
	b.wreck(square, Vector3(-18, 0, -186), 1.1)
	b.wreck(square, Vector3(20, 0, -182), 2.6)
	for k in 4:
		b.crate(square, Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-220, -176)), rng.randf() * TAU)

	var around := b.group("Around")
	b.block(around, Vector3(-42, 0, -200), PI / 2.0, 40, 14, 4, 1, 0.3, 121)
	b.block(around, Vector3(42, 0, -194), -PI / 2.0, 30, 14, 5, 2, 0.35, 122)
	b.block(around, Vector3(-32, 0, -158), 0.0, 32, 14, 5, 0, 0.2, 123)
	b.block(around, Vector3(32, 0, -158), 0.0, 32, 14, 4, 1, 0.25, 124)
	# The church, west of the town hall: nave and bell tower.
	var church := b.paint(Color(0.85, 0.82, 0.74))
	b.box(around, Vector3(-82, 0, -236), Vector3(12, 10, 26), 0.0, church)
	b.box(around, Vector3(-82, 0, -219), Vector3(6, 22, 6), 0.0, church)
	# North of the square: the blocks the waves come through.
	b.block(around, Vector3(-28, 0, -282), 0.0, 40, 14, 5, 0, 0.3, 125)
	b.block(around, Vector3(28, 0, -282), 0.0, 40, 14, 6, 1, 0.3, 126)
	b.block(around, Vector3(-84, 0, -290), PI / 2.0, 30, 14, 4, 2, 0.4, 127)
	b.block(around, Vector3(84, 0, -280), -PI / 2.0, 40, 14, 5, 0, 0.3, 128)
	b.block(around, Vector3(84, 0, -200), -PI / 2.0, 40, 14, 4, 1, 0.3, 129)
	b.block(around, Vector3(-80, 0, -160), PI / 2.0, 30, 14, 3, 2, 0.35, 130)
	# The boulevard you come up.
	var south := b.group("Approach")
	b.block(south, Vector3(-26, 0, -120), PI / 2.0, 30, 14, 4, 0, 0.3, 131)
	b.block(south, Vector3(26, 0, -124), -PI / 2.0, 36, 14, 5, 1, 0.3, 132)
	b.wreck(south, Vector3(5, 0, -140), 0.3)
	b.sandbags(south, Vector3(-4, 0, -128), 0.0)
