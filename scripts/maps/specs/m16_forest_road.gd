extends MapSpec
## Mission 16, "Forest Road" (medium): a gravel road winds down out of the
## north-west through dark spruce, past a timber yard, round a sharp bend
## under a wooded knoll and across a small river on a concrete bridge. You
## wait on the knoll; the column comes round the bend below you.

var _h := MapSpec.hills(1616, 0.005, 4)
var _small := MapSpec.hills(16160, 0.03, 2)

const BEND := Vector2(-10, -150)
const KNOLL := Vector2(14, -148)
const YARD := Vector2(-140, -292)


func _init() -> void:
	origin = Vector2i(-384, -576)
	size = 768
	start = Vector3(40, 0, -44)
	start_yaw = 0.5
	home = Rect2(0, 30, 70, 20)
	map_area = Rect2(-360, -460, 520, 520)
	aid_post = Vector3(46, 0, 52)
	nav_bounds = AABB(Vector3(-360, -15, -450), Vector3(520, 70, 530))
	fog_density = 0.004
	woods_area = Rect2(-380, -500, 600, 600)
	woods_trees = 6500
	woods_outer_trees = 1400
	woods_depth = 120.0
	grass_area = Rect2(-360, -480, 560, 560)
	river_half_width = 7.0
	river_bank = 6.0
	water_level = -1.0
	river_bed = -2.2
	bridge_x = 30.0
	road = [Vector2(-340, -430), Vector2(-240, -350), Vector2(-150, -280), Vector2(-60, -230),
		Vector2(BEND.x, BEND.y), Vector2(22, -80), Vector2(30, -36), Vector2(30, 40), Vector2(36, 120)]
	clearings = [[40.0, -44.0, 10.0], [46.0, 52.0, 8.0], [YARD.x, YARD.y, 30.0], [KNOLL.x, KNOLL.y, 6.0]]
	markers = {
		"Ambush": Vector3(KNOLL.x, 0, KNOLL.y),
		"Mill1": Vector3(YARD.x + 8, 0, YARD.y + 10), "Mill2": Vector3(YARD.x - 10, 0, YARD.y + 4), "Mill3": Vector3(YARD.x + 16, 0, YARD.y - 8),
	}


func river_z(x: float) -> float:
	return 12.0 + 6.0 * sin(x / 50.0) + 3.0 * sin(x / 19.0 + 0.7)


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 3.0 + _h.get_noise_2d(x, z) * 12.0 + _small.get_noise_2d(x, z) * 0.5
	h += 7.0 * MapSpec.band(p.distance_to(KNOLL), 6.0, 22.0)   # the knoll over the bend
	h += clampf(-z - 40.0, 0.0, 400.0) * 0.02
	# The road is cut into the slope: graded smooth.
	var road_d := MapSpec.line_distance(p, road)
	var graded := 3.0 + _h.get_noise_2d(x, z) * 6.0 + clampf(-z - 40.0, 0.0, 400.0) * 0.02
	h = lerpf(graded, h, smoothstep(4.0, 11.0, road_d))
	return cut_river(h, x, z)


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, road), 3.0, 1.5) * 0.9
	m = maxf(m, MapSpec.band(absf(z - river_z(x)), river_half_width + 2.0, 2.0) * 0.6)
	m = maxf(m, MapSpec.band(p.distance_to(YARD), 22.0, 8.0) * 0.6)
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if MapSpec.line_distance(p, road) < 7.0 or absf(z - river_z(x)) < river_half_width + 3.0:
		return 0.0
	if z > 25.0:
		return 0.3   # thinner woods on our side
	return 0.95


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1616
	var home_bank := b.group("SouthBank")
	b.trench(home_bank, Vector3(4, 0, 40), Vector3(22, 0, 40))
	b.trench(home_bank, Vector3(38, 0, 40), Vector3(62, 0, 40))
	b.sandbags(home_bank, Vector3(40, 0, 48), 0.0)

	# The knoll: fallen trunks and a scrape to fire from.
	var knoll := b.group("Knoll")
	var bark := b.paint(Color(0.32, 0.25, 0.18))
	b.box(knoll, Vector3(KNOLL.x - 3, 0, KNOLL.y + 1), Vector3(7.0, 0.7, 0.7), 0.4, bark)
	b.box(knoll, Vector3(KNOLL.x + 4, 0, KNOLL.y - 3), Vector3(6.0, 0.6, 0.6), -0.8, bark)
	b.sandbags(knoll, Vector3(KNOLL.x - 6, 0, KNOLL.y - 2), PI / 2.0 + 0.3)

	# The timber yard by the road.
	var yard := b.group("TimberYard")
	b.box(yard, Vector3(YARD.x - 12, 0, YARD.y - 10), Vector3(20, 6, 10), 0.6, b.paint(Color(0.4, 0.31, 0.22)))
	b.house(yard, Vector3(YARD.x + 14, 0, YARD.y + 16), 0.6, 8, 6, false, 1)
	var logs := b.paint(Color(0.47, 0.35, 0.21))
	for k in 8:
		b.box(yard, Vector3(YARD.x - 10 + (k % 4) * 6, 0, YARD.y + 6 + (k / 4) * 5), Vector3(5, 1.3, 2.0), 0.6, logs)
	b.wreck(yard, Vector3(YARD.x + 4, 0, YARD.y - 16), 2.0)

	var road_side := b.group("Roadside")
	b.wreck(road_side, Vector3(-80, 0, -246), 1.9)
	for k in 4:
		b.place(road_side, load("res://scenes/props/crater.tscn").instantiate(), Vector3(rng.randf_range(-60, 40), 0, rng.randf_range(-220, -60)), rng.randf() * TAU)
