extends MapSpec
## Mission 3, "Night Eyes" (big, about 1.3 km): open steppe at night. Long
## windbreak tree belts cut the fields into squares, two deep gullies give
## cover on the way out, a collective farm sits on the far side and their
## observation post is on the high ground 700 m out. You go out from a short
## dug-in line and have to get close enough to see.

var _h := MapSpec.hills(303, 0.0025, 4)
var _small := MapSpec.hills(3030, 0.02, 2)
var _copse := MapSpec.hills(33, 0.012, 3)

const GULLY_A := [Vector2(-640, -150), Vector2(-300, -190), Vector2(-60, -170), Vector2(200, -230), Vector2(640, -210)]
const GULLY_B := [Vector2(-180, 0), Vector2(-230, -260), Vector2(-210, -540), Vector2(-260, -900)]
const BELTS := [
	[Vector2(-500, -110), Vector2(480, -115)],
	[Vector2(-500, -400), Vector2(500, -420)],
	[Vector2(-330, 60), Vector2(-345, -800)],
	[Vector2(330, 40), Vector2(320, -800)],
	[Vector2(-40, -420), Vector2(-30, -800)],
]
const TRACK := [Vector2(0, 20), Vector2(30, -120), Vector2(120, -300), Vector2(180, -500), Vector2(60, -700)]
const FARM := Vector2(180, -520)


func _init() -> void:
	origin = Vector2i(-640, -1024)
	size = 1280
	start = Vector3(0, 0, 1)
	home = Rect2(-40, -3, 80, 7)
	map_area = Rect2(-480, -880, 960, 960)
	aid_post = Vector3(0, 0, 24)
	nav_bounds = AABB(Vector3(-420, -30, -800), Vector3(840, 90, 880))
	nav_cell = 0.5
	fog_density = 0.0016
	woods_area = Rect2(-520, -900, 1040, 980)
	woods_trees = 5200
	woods_outer_trees = 1500
	woods_depth = 160.0
	grass_area = Rect2(-500, -900, 1000, 980)
	clearings = [[0.0, 0.0, 22.0], [0.0, 24.0, 10.0], [FARM.x, FARM.y, 45.0], [40.0, -700.0, 25.0]]
	markers = {
		"Nest": Vector3(-60, 0, -232), "Tank": Vector3(150, 0, -478),
		"Mortar": Vector3(-205, 0, -560), "OP": Vector3(40, 0, -700),
		"PatrolW1": Vector3(-150, 0, -260), "PatrolW2": Vector3(-90, 0, -320), "PatrolW3": Vector3(-170, 0, -350),
		"PatrolE1": Vector3(110, 0, -280), "PatrolE2": Vector3(200, 0, -360), "PatrolE3": Vector3(90, 0, -370),
		"Sentry1": Vector3(160, 0, -545), "Sentry2": Vector3(210, 0, -500),
		"HunterFrom": Vector3(0, 0, -420),
	}


func _gully(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return maxf(MapSpec.band(MapSpec.line_distance(p, GULLY_A), 5.0, 14.0), MapSpec.band(MapSpec.line_distance(p, GULLY_B), 4.0, 12.0))


func height(x: float, z: float) -> float:
	var h := _h.get_noise_2d(x, z) * 10.0 + _small.get_noise_2d(x, z) * 0.6
	# The OP's hill.
	h += 9.0 * MapSpec.band(Vector2(x, z).distance_to(Vector2(40, -700)), 20.0, 90.0)
	h -= 5.5 * _gully(x, z)
	# Level where you start.
	var flat := MapSpec.band(Vector2(x, z * 2.0).distance_to(Vector2.ZERO), 40.0, 40.0)
	return lerpf(h, _h.get_noise_2d(0, 0) * 10.0, flat)


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, TRACK), 2.0, 2.0) * 0.8
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-42, -3, 84, 6)), 1.0, 3.0))
	m = maxf(m, MapSpec.band(p.distance_to(FARM), 32.0, 10.0) * 0.6)
	m = maxf(m, _gully(x, z) * 0.35)
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	for belt: Array in BELTS:
		if MapSpec.line_distance(p, belt) < 9.0:
			return 0.9
	# The odd copse out in the fields, thicker down in the gullies.
	return smoothstep(0.45, 0.7, _copse.get_noise_2d(x, z)) * 0.6 + _gully(x, z) * 0.25


func build(b: MapBuilder) -> void:
	var line := b.group("StartLine")
	b.trench(line, Vector3(-36, 0, 0), Vector3(36, 0, 0))
	b.crate(line, Vector3(4, 0, 2.5), 0.0)
	b.sandbags(line, Vector3(0, 0, 22), 0.0)

	var farm := b.group("Farm")
	b.house(farm, Vector3(FARM.x - 20, 0, FARM.y - 10), 0.05, 14, 9, false, 1)   # cowshed
	b.house(farm, Vector3(FARM.x + 12, 0, FARM.y - 18), -0.1, 14, 9, true, 1)
	b.house(farm, Vector3(FARM.x + 22, 0, FARM.y + 14), 1.6, 9, 7, false, 0)
	b.house(farm, Vector3(FARM.x - 18, 0, FARM.y + 18), 0.2, 7, 6, true, 0)
	for i in 6:
		b.hay(farm, Vector3(FARM.x - 4 + i * 1.7, 0, FARM.y + 4), 0.0)
	b.row(farm, MapBuilder.FENCE, Vector3(FARM.x - 40, 0, FARM.y + 34), Vector3(FARM.x + 40, 0, FARM.y + 34), 12)
	b.wreck(farm, Vector3(FARM.x + 30, 0, FARM.y - 2), 1.2)

	var pos := b.group("EnemyPositions")
	b.sandbags(pos, Vector3(-60, 0, -228), PI)
	b.sandbags(pos, Vector3(-55, 0, -231), PI - 0.7)
	b.sandbags(pos, Vector3(-205, 0, -555), PI)
	b.sandbags(pos, Vector3(40, 0, -696), PI)
	b.sandbags(pos, Vector3(45, 0, -700), PI / 2.0)
	b.place(pos, SignalMast.new(), Vector3(46, 0, -706))

	var fields := b.group("Fields")
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	for i in 14:   # hay stacks left in the fields: cover in the open
		var at := Vector3(rng.randf_range(-300, 300), 0, rng.randf_range(-640, -60))
		if _gully(at.x, at.z) < 0.1:
			for k in 3:
				b.hay(fields, at + Vector3(k * 1.7, 0, rng.randf_range(-0.5, 0.5)), rng.randf() * 0.4)
	b.tank_wreck(fields, Vector3(-120, 0, -140), 2.4)
	b.wreck(fields, Vector3(70, 0, -260), 0.6)
