extends MapSpec
## Basic training: a small, flat training ground behind the lines. A start
## area, a sprint lane, a low wall to vault, a firing line with steel plates
## at 25 and 100 m and one at 250 m for the sniper rifle, a grenade bay, two
## old car hulks (launcher and FPV drone) and a roofless shoot house. The
## training mission (scripts/missions/m00_training.gd) puts up the targets.

var _h := MapSpec.hills(1000, 0.006, 3)


func _init() -> void:
	origin = Vector2i(-256, -384)
	size = 512
	start = Vector3(0, 0, 0)
	home = Rect2(-10, -6, 20, 12)
	map_area = Rect2(-90, -340, 180, 360)
	aid_post = Vector3(14, 0, 4)
	nav_bounds = AABB(Vector3(-70, -6, -340), Vector3(140, 40, 360))
	nav_cell = 0.25
	fog_density = 0.002
	woods_area = Rect2(-220, -380, 440, 470)
	woods_trees = 250
	woods_outer_trees = 700
	woods_depth = 90.0
	grass_area = Rect2(-120, -340, 240, 380)
	clearings = [[0.0, 0.0, 12.0], [14.0, 4.0, 8.0]]
	markers = {
		"Move": Vector3(0, 0, -14),
		"Sprint": Vector3(0, 0, -48),
		"Vault": Vector3(0, 0, -62),
		"Crawl": Vector3(0, 0, -66),
		"FiringLine": Vector3(0, 0, -72),
		"Plate1": Vector3(-6, 0, -97), "Plate2": Vector3(0, 0, -97), "Plate3": Vector3(6, 0, -97),
		"Plate100": Vector3(-2, 0, -172),
		"Plate250": Vector3(10, 0, -322),
		"Flag": Vector3(-46, 0, -290),
		"GrenadeBay": Vector3(24, 0, -72),
		"GrenadeTarget": Vector3(24, 0, -84),
		"LauncherHulk": Vector3(-22, 0, -150),
		"DroneHulk": Vector3(34, 0, -240),
		"HouseDoor": Vector3(-30, 0, -34),
		"House1": Vector3(-36, 0, -38), "House2": Vector3(-42, 0, -32), "House3": Vector3(-38, 0, -27),
	}


func _flat(x: float, z: float) -> float:
	return MapSpec.band(MapSpec.rect_distance(Vector2(x, z), Rect2(-60, -335, 120, 345)), 0.0, 50.0)


func height(x: float, z: float) -> float:
	var h := lerpf(_h.get_noise_2d(x, z) * 6.0, 0.0, _flat(x, z))
	# A low earth bank (the stop butt) behind the far end of the range.
	return h + 5.0 * MapSpec.band(absf(z + 345.0), 6.0, 10.0) * MapSpec.band(absf(x), 50.0, 20.0)


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, [Vector2(0, 2), Vector2(0, -70)]), 1.5, 2.0) * 0.8   # the lane, worn
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-14, -74, 46, 5)), 0.5, 2.0))           # firing line
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-8, -6, 16, 12)), 0.5, 3.0) * 0.6)      # start area
	return m


func tree_density(x: float, z: float) -> float:
	if absf(x) < 70.0 and z > -340.0 and z < 25.0:
		return 0.0
	return 0.8


func build(b: MapBuilder) -> void:
	var camp := b.group("Camp")
	for x in [-6.0, 6.0]:
		b.crate(camp, Vector3(x, 0, 4), 0.2)
	b.sandbags(camp, Vector3(-4, 0, -4), 0.0)
	b.wreck(camp, Vector3(-16, 0, 6), 1.2)

	var lane := b.group("Lane")
	# Posts along the sprint lane, then the vault wall across it.
	b.row(lane, MapBuilder.FENCE, Vector3(-4, 0, -20), Vector3(-4, 0, -54), 6)
	b.row(lane, MapBuilder.FENCE, Vector3(4, 0, -20), Vector3(4, 0, -54), 6)
	b.wall(lane, Vector3(-4, 0, -57), Vector3(4, 0, -57), 1.0)

	var range_ := b.group("Range")
	for x in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		b.sandbags(range_, Vector3(x, 0, -73.5), 0.0)
	# Berms behind each row of plates catch the rounds.
	b.box(range_, Vector3(0, 0, -100), Vector3(20, 1.2, 1.5), 0.0, b.paint(Color(0.36, 0.31, 0.24)))
	b.box(range_, Vector3(-2, 0, -175), Vector3(8, 1.6, 1.5), 0.0, b.paint(Color(0.36, 0.31, 0.24)))
	b.box(range_, Vector3(10, 0, -325), Vector3(8, 2.0, 1.5), 0.0, b.paint(Color(0.36, 0.31, 0.24)))
	# Grenade bay: a sandbag wall in front of the target, so only a throw gets it.
	b.sandbags(range_, Vector3(24, 0, -81.5), 0.0)
	b.sandbags(range_, Vector3(21, 0, -81.5), 0.0)
	b.sandbags(range_, Vector3(27, 0, -81.5), 0.0)
	b.wall(range_, Vector3(18, 0, -88), Vector3(30, 0, -88), 1.4, Color(0.4, 0.36, 0.3))
	# The flag the binoculars look for: a tall pole with a red cloth.
	b.box(range_, Vector3(-46, 0, -290), Vector3(0.15, 9.0, 0.15), 0.0, b.paint(Color(0.3, 0.3, 0.3)))
	b.box(range_, Vector3(-45.2, 0, -290), Vector3(1.6, 1.0, 0.05), 0.0, b.paint(Color(0.8, 0.1, 0.08)), 7.8)

	# The shoot house: roofless rooms of block wall, a door on the east side.
	var house := b.group("ShootHouse")
	var grey := Color(0.6, 0.58, 0.54)
	b.wall(house, Vector3(-46, 0, -42), Vector3(-30, 0, -42), 2.6, grey)   # south
	b.wall(house, Vector3(-46, 0, -24), Vector3(-30, 0, -24), 2.6, grey)   # north
	b.wall(house, Vector3(-46, 0, -42), Vector3(-46, 0, -24), 2.6, grey)   # west
	b.wall(house, Vector3(-30, 0, -42), Vector3(-30, 0, -35.4), 2.6, grey) # east, door gap at z -35.4..-32.6
	b.wall(house, Vector3(-30, 0, -32.6), Vector3(-30, 0, -24), 2.6, grey)
	b.wall(house, Vector3(-38, 0, -42), Vector3(-38, 0, -35), 2.6, grey)   # inner wall, gap -35..-32
	b.wall(house, Vector3(-38, 0, -32), Vector3(-38, 0, -30), 2.6, grey)
	b.wall(house, Vector3(-38, 0, -30), Vector3(-46, 0, -30), 2.6, grey)
	b.crate(house, Vector3(-34, 0, -26), 0.4)
