extends MapSpec
## Mission 7, "Outskirts" (medium): the southern edge of Ironbridge. You
## come in past allotments and rows of lock-up garages to the ring road.
## Across it stand three tired panel blocks with yards where people still
## live, then the first crossroads, and more blocks going north into town.

var _h := MapSpec.hills(707, 0.006, 3)

const RING_Z := 0.0
const CROSSROADS := Vector2(0, -58)


func _init() -> void:
	origin = Vector2i(-256, -384)
	size = 512
	start = Vector3(-4, 0, 62)
	home = Rect2(-60, 55, 120, 14)
	map_area = Rect2(-150, -180, 300, 300)
	aid_post = Vector3(16, 0, 80)
	nav_bounds = AABB(Vector3(-130, -6, -170), Vector3(260, 50, 270))
	nav_cell = 0.25
	fog_density = 0.004
	woods_area = Rect2(-220, -300, 440, 420)
	woods_trees = 500
	woods_outer_trees = 600
	woods_depth = 90.0
	grass_area = Rect2(-180, -220, 360, 340)
	clearings = [[0.0, 62.0, 14.0], [16.0, 80.0, 10.0]]
	markers = {
		"Crossroads": Vector3(CROSSROADS.x, 0, CROSSROADS.y),
		"PatrolW": Vector3(-62, 0, 6), "PatrolE": Vector3(60, 0, 6),
		"CounterFrom": Vector3(0, 0, -128),
		"Civ1": Vector3(-70, 0, -40), "Civ2": Vector3(-52, 0, -44), "Civ3": Vector3(40, 0, -46),
		"Civ4": Vector3(62, 0, -42), "Civ5": Vector3(-18, 0, -104), "Civ6": Vector3(30, 0, 30),
	}


## Flat in town, rolling outside it.
func _town(x: float, z: float) -> float:
	return MapSpec.band(MapSpec.rect_distance(Vector2(x, z), Rect2(-120, -170, 240, 270)), 0.0, 40.0)


func height(x: float, z: float) -> float:
	return lerpf(_h.get_noise_2d(x, z) * 6.0, 0.0, _town(x, z))


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# Asphalt-grey roads read as packed earth on the terrain: the ring road,
	# the street north and the cross street.
	var m := MapSpec.band(absf(z - RING_Z), 6.0, 1.0)
	m = maxf(m, MapSpec.band(absf(x), 6.0, 1.0) * float(z < 10.0 and z > -170.0))
	m = maxf(m, MapSpec.band(absf(z - CROSSROADS.y), 6.0, 1.0) * float(absf(x) < 120.0))
	m = maxf(m, MapSpec.band(absf(z + 120.0), 5.0, 1.0) * float(absf(x) < 120.0))
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(-4, 70), Vector2(-4, 6)]), 2.0, 1.0) * 0.8)
	# The garage lanes and worn yards.
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-110, 26, 220, 8)), 0.0, 1.5) * 0.7)
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-90, -52, 180, 14)), 0.0, 2.0) * 0.35)
	return m


func tree_density(x: float, z: float) -> float:
	if _town(x, z) > 0.5 and z < 50.0:
		return 0.06   # yard trees here and there
	if z > 50.0 and absf(x) < 120.0:
		return 0.15   # allotments
	return 0.8


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var south := b.group("Allotments")
	# Allotment plots behind fences, sheds, the odd wreck.
	for i in 8:
		var x := -100.0 + i * 26.0
		if absf(x + 4.0) < 10.0:
			continue
		b.row(south, MapBuilder.FENCE, Vector3(x, 0, 48), Vector3(x + 18, 0, 48), 4)
		b.box(south, Vector3(x + 6, 0, 56), Vector3(2.5, 2.2, 2.5), rng.randf() * 0.3, b.paint(Color(0.42, 0.35, 0.26)))
	b.wreck(south, Vector3(30, 0, 64), 1.3)

	var garages := b.group("Garages")
	b.garages(garages, Vector3(-108, 0, 20), 30, 0.0, 71)    # doors face +Z, onto the lane
	b.garages(garages, Vector3(10, 0, 20), 30, 0.0, 72)
	b.garages(garages, Vector3(-108, 0, 40), 30, PI, 73)
	b.garages(garages, Vector3(10, 0, 40), 30, PI, 74)

	var ring := b.group("RingRoad")
	b.wreck(ring, Vector3(-30, 0, -2), 0.1)
	b.wreck(ring, Vector3(48, 0, 3), 3.0)
	b.sandbags(ring, Vector3(6, 0, -9), PI)
	for k in 4:
		b.place(ring, load("res://scenes/props/crater.tscn").instantiate(), Vector3(rng.randf_range(-90, 90), 0, rng.randf_range(-4, 4)), rng.randf() * TAU)

	# The three blocks you clear, fronts facing south onto the ring road.
	var blocks := b.group("Blocks")
	b.block(blocks, Vector3(-62, 0, -24), 0.0, 36, 14, 5, 0, 0.2, 10).name = "B10_N"
	b.block(blocks, Vector3(58, 0, -24), 0.0, 32, 14, 4, 1, 0.3, 20).name = "B20_N"
	b.block(blocks, Vector3(-58, 0, -88), PI / 2.0, 24, 14, 9, 0, 0.15, 40).name = "B40_N"
	# Further into town.
	b.block(blocks, Vector3(56, 0, -90), 0.0, 30, 14, 6, 2, 0.25, 50)
	b.block(blocks, Vector3(-60, 0, -146), 0.0, 36, 14, 5, 1, 0.3, 60)
	b.block(blocks, Vector3(54, 0, -146), 0.0, 28, 14, 7, 0, 0.2, 70)
	# Yards: walls, washing-line posts, a kiosk at the crossroads.
	b.wall(blocks, Vector3(-84, 0, -44), Vector3(-40, 0, -44))
	b.wall(blocks, Vector3(38, 0, -44), Vector3(78, 0, -44))
	b.box(blocks, Vector3(12, 0, -68), Vector3(3, 2.6, 2.4), 0.0, b.paint(Color(0.5, 0.56, 0.6)))
	b.wreck(blocks, Vector3(-8, 0, -62), 1.6)
	b.sandbags(blocks, Vector3(-4, 0, -112), 0.0)
	for k in 6:
		b.crate(blocks, Vector3(rng.randf_range(-80, 80), 0, rng.randf_range(-130, -40)), rng.randf() * TAU)

	var aid := b.group("AidPost")
	b.sandbags(aid, Vector3(12, 0, 76), 0.0)
	b.crate(aid, Vector3(20, 0, 82), 0.2)
