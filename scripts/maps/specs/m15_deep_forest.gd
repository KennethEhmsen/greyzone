extends MapSpec
## Mission 15, "Drone Hunters" (big, about 1.2 km of forest): a deep mixed
## forest north of a stream. Logging tracks and a firebreak cut through it,
## there's a forester's lodge, a ruined sawmill and an old fire tower, and
## the three drone teams hide in clearings far apart. You come in over the
## stream bridge and go out on foot, following their signal.

var _h := MapSpec.hills(1515, 0.003, 4)
var _small := MapSpec.hills(15150, 0.02, 2)
var _thick := MapSpec.hills(151, 0.006, 3)

const TRACKS := [
	[Vector2(0, 60), Vector2(0, 0), Vector2(-20, -160), Vector2(-90, -300), Vector2(-150, -520), Vector2(-140, -860)],
	[Vector2(-20, -160), Vector2(140, -230), Vector2(300, -260), Vector2(420, -300)],
	[Vector2(-90, -300), Vector2(-250, -350), Vector2(-360, -380)],
]
const FIREBREAK := [Vector2(-640, -620), Vector2(640, -560)]
const LODGE := Vector2(140, -230)
const SAWMILL := Vector2(-150, -520)
const FIRE_TOWER := Vector2(260, -700)


func _init() -> void:
	origin = Vector2i(-768, -1280)
	size = 1536
	start = Vector3(-6, 0, 48)
	home = Rect2(-30, 36, 60, 20)
	map_area = Rect2(-620, -1060, 1240, 1240)
	aid_post = Vector3(14, 0, 60)
	nav_bounds = AABB(Vector3(-560, -20, -980), Vector3(1120, 90, 1080))
	nav_cell = 0.5
	fog_density = 0.0035
	woods_area = Rect2(-640, -1080, 1280, 1140)
	woods_trees = 15000
	woods_outer_trees = 2500
	woods_depth = 140.0
	grass_area = Rect2(-600, -1050, 1200, 1150)
	river_half_width = 4.0
	river_bank = 5.0
	water_level = -0.7
	river_bed = -1.6
	bridge_x = 0.0
	clearings = [[-6.0, 48.0, 16.0], [14.0, 60.0, 8.0],
		[-360.0, -380.0, 26.0], [420.0, -300.0, 24.0], [-140.0, -860.0, 28.0],
		[LODGE.x, LODGE.y, 30.0], [SAWMILL.x, SAWMILL.y, 36.0], [FIRE_TOWER.x, FIRE_TOWER.y, 14.0]]
	markers = {
		"Team1": Vector3(-360, 0, -380), "Team2": Vector3(420, 0, -300), "Team3": Vector3(-140, 0, -860),
		"Patrol1": Vector3(-60, 0, -230), "Patrol2": Vector3(-50, 0, -238), "Patrol3": Vector3(220, 0, -250),
		"Patrol4": Vector3(230, 0, -262), "Patrol5": Vector3(-150, 0, -500),
		"Lodge": Vector3(LODGE.x, 0, LODGE.y), "FireTower": Vector3(FIRE_TOWER.x, 0, FIRE_TOWER.y),
	}


func river_z(x: float) -> float:
	return 4.0 * sin(x / 45.0) + 3.0 * sin(x / 17.0 + 2.0)


func _track(p: Vector2) -> float:
	var d := INF
	for t: Array in TRACKS:
		d = minf(d, MapSpec.line_distance(p, t))
	return d


func height(x: float, z: float) -> float:
	var h := 2.0 + _h.get_noise_2d(x, z) * 14.0 + _small.get_noise_2d(x, z) * 0.6
	# The stream runs in a shallow gully; the land rises gently north.
	h -= 2.5 * MapSpec.band(absf(z - river_z(x)), 10.0, 30.0)
	h += clampf(-z, 0.0, 900.0) * 0.006
	# Tracks and clearings are graded.
	var p := Vector2(x, z)
	var smooth := 2.0 + _h.get_noise_2d(x, z) * 10.0 + clampf(-z, 0.0, 900.0) * 0.006
	h = lerpf(smooth, h, smoothstep(3.0, 10.0, _track(p)))
	return cut_river(h, x, z)


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(_track(p), 2.4, 1.5) * 0.85
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, FIREBREAK), 8.0, 3.0) * 0.3)
	m = maxf(m, MapSpec.band(absf(z - river_z(x)), river_half_width + 2.0, 2.0) * 0.6)
	for c in [LODGE, SAWMILL]:
		m = maxf(m, MapSpec.band(p.distance_to(c), 18.0, 8.0) * 0.6)
	return m


func tree_density(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if _track(p) < 5.0 or absf(z - river_z(x)) < river_half_width + 3.0:
		return 0.0
	if MapSpec.line_distance(p, FIREBREAK) < 11.0:
		return 0.03
	if z > 20.0:
		return 0.25   # the open meadow you start from
	# Thick and thin patches, never bare.
	return 0.45 + 0.55 * smoothstep(-0.3, 0.4, _thick.get_noise_2d(x, z))


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1515
	var start_area := b.group("StartLine")
	b.trench(start_area, Vector3(-26, 0, 34), Vector3(-6, 0, 34))
	b.trench(start_area, Vector3(6, 0, 34), Vector3(26, 0, 34))
	b.sandbags(start_area, Vector3(10, 0, 56), 0.0)
	b.crate(start_area, Vector3(16, 0, 62), 0.4)

	var lodge := b.group("Lodge")
	b.house(lodge, Vector3(LODGE.x - 6, 0, LODGE.y - 8), 0.2, 10, 7, false, 1)
	b.house(lodge, Vector3(LODGE.x + 12, 0, LODGE.y + 6), 1.5, 6, 5, true, 1)
	b.row(lodge, MapBuilder.FENCE, Vector3(LODGE.x - 20, 0, LODGE.y + 14), Vector3(LODGE.x + 20, 0, LODGE.y + 16), 6)
	b.wreck(lodge, Vector3(LODGE.x + 4, 0, LODGE.y + 10), 0.6)

	var mill := b.group("Sawmill")
	b.box(mill, Vector3(SAWMILL.x, 0, SAWMILL.y), Vector3(24, 6.5, 12), 0.3, b.paint(Color(0.38, 0.3, 0.22)))
	b.house(mill, Vector3(SAWMILL.x + 20, 0, SAWMILL.y + 14), 0.1, 8, 6, true, 1)
	var logs := b.paint(Color(0.45, 0.33, 0.2))
	for k in 6:   # log piles
		b.box(mill, Vector3(SAWMILL.x - 18 + (k % 3) * 6, 0, SAWMILL.y + 16 + (k / 3) * 5), Vector3(5, 1.4, 2.2), 0.3, logs)
	b.tank_wreck(mill, Vector3(SAWMILL.x + 10, 0, SAWMILL.y - 22), 1.2)

	# The old fire tower: four legs and a cabin, 18 m up.
	var tower := b.group("FireTower")
	var steel := b.paint(Color(0.32, 0.3, 0.28))
	for sx in [-1.5, 1.5]:
		for sz in [-1.5, 1.5]:
			b.box(tower, Vector3(FIRE_TOWER.x + sx, 0, FIRE_TOWER.y + sz), Vector3(0.3, 18.0, 0.3), 0.0, steel)
	b.box(tower, Vector3(FIRE_TOWER.x, 0, FIRE_TOWER.y), Vector3(4.2, 2.4, 4.2), 0.0, b.paint(Color(0.5, 0.42, 0.3)), 18.0)

	# Team hides: a scrape, sandbags, crates; masts are put up by the mission.
	var hides := b.group("Hides")
	for t in [Vector2(-360, -380), Vector2(420, -300), Vector2(-140, -860)]:
		b.sandbags(hides, Vector3(t.x - 4, 0, t.y + 6), PI)
		b.sandbags(hides, Vector3(t.x + 5, 0, t.y + 5), PI - 0.5)
		b.crate(hides, Vector3(t.x + 2, 0, t.y - 4), rng.randf())
	var woods := b.group("Forest")
	for k in 6:
		var at := Vector3(rng.randf_range(-300, 300), 0, rng.randf_range(-700, -100))
		b.place(woods, load("res://scenes/props/crater.tscn").instantiate(), at, rng.randf() * TAU)
