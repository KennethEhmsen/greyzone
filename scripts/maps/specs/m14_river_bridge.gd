extends MapSpec
## Mission 14, "The Bridge" (medium): the Vell is wide here, slow and
## brown, in an open valley with willows along both banks. A concrete road
## bridge carries the highway north past an old water mill and a cluster of
## houses on the far bank, then climbs straight up the valley side into
## pine woods, which is where their armour comes from.

var _h := MapSpec.hills(1414, 0.005, 4)
var _small := MapSpec.hills(14140, 0.03, 2)


func _init() -> void:
	origin = Vector2i(-384, -576)
	size = 768
	start = Vector3(-14, 0, 40)
	start_yaw = 0.15
	home = Rect2(-30, 30, 60, 14)
	map_area = Rect2(-200, -300, 400, 400)
	aid_post = Vector3(-24, 0, 58)
	nav_bounds = AABB(Vector3(-170, -10, -280), Vector3(340, 60, 370))
	fog_density = 0.003
	woods_area = Rect2(-280, -440, 560, 560)
	woods_trees = 2400
	woods_outer_trees = 1200
	woods_depth = 120.0
	grass_area = Rect2(-220, -320, 440, 440)
	river_half_width = 13.0
	river_bank = 9.0
	water_level = -1.4
	river_bed = -3.2
	bridge_x = 0.0
	road = [Vector2(0, -330), Vector2(0, -160), Vector2(0, -90), Vector2(0, 0), Vector2(-6, 60), Vector2(-14, 120)]
	clearings = [[-14.0, 40.0, 12.0], [-24.0, 58.0, 8.0]]
	markers = {
		"ArmourFrom": Vector3(0, 0, -170),
		"SniperPost": Vector3(-34, 0, -88),
		"Mill": Vector3(-46, 0, -68),
	}


func river_z(x: float) -> float:
	return -40.0 + 10.0 * sin(x / 70.0 + 0.4) + 4.0 * sin(x / 23.0)


func height(x: float, z: float) -> float:
	var n := _h.get_noise_2d(x, z) * 0.5 + 0.5
	var rz := river_z(x)
	var off := absf(z - rz)
	# A wide valley: flat meadows by the water, rising on both sides.
	var h := 0.4 + n * 2.0 + smoothstep(40.0, 170.0, off) * (8.0 + n * 10.0)
	h += _small.get_noise_2d(x, z) * 0.3
	# The road is graded: a gentle line up the valley side.
	var road_d := MapSpec.line_distance(Vector2(x, z), road)
	h = lerpf(0.5 + smoothstep(40.0, 170.0, off) * 9.0, h, smoothstep(4.0, 12.0, road_d))
	return cut_river(h, x, z)


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(MapSpec.line_distance(p, road), 3.5, 1.5) * 0.9
	m = maxf(m, MapSpec.band(absf(z - river_z(x)), river_half_width + 2.0, 3.0) * 0.6)   # muddy banks
	m = maxf(m, MapSpec.band(p.distance_to(Vector2(-46, -74)), 16.0, 6.0) * 0.5)        # mill yard
	m = maxf(m, MapSpec.band(MapSpec.line_distance(p, [Vector2(-46, -74), Vector2(0, -76)]), 2.0, 1.5) * 0.7)
	return m


func tree_density(x: float, z: float) -> float:
	var off := absf(z - river_z(x))
	if MapSpec.line_distance(Vector2(x, z), road) < 10.0:
		return 0.0
	if off < river_half_width + 4.0:
		return 0.0
	if off < river_half_width + 14.0:
		return 0.35   # willows along the banks
	if z < -150.0:
		return 0.95   # the pine woods up the far side
	return 0.08 if absf(x) < 130.0 else 0.6


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1414
	var south := b.group("SouthBank")
	b.trench(south, Vector3(-30, 0, 34), Vector3(-6, 0, 34))
	b.trench(south, Vector3(6, 0, 34), Vector3(28, 0, 34))
	b.sandbags(south, Vector3(-4, 0, 16), PI * 0.02)
	b.crate(south, Vector3(-20, 0, 36.5), 0.1)
	b.house(south, Vector3(42, 0, 30), -0.3, 9, 7, true, 1)   # the bridge keeper's house
	b.wreck(south, Vector3(10, 0, 70), 2.2)

	var north := b.group("NorthBank")
	# The water mill on the bank, its yard and the mill house.
	b.block(north, Vector3(-46, 0, -78), 0.15, 14, 10, 3, 1, 0.3, 141).name = "WaterMill"
	b.house(north, Vector3(-68, 0, -92), 0.3, 9, 7, false, 1)
	b.house(north, Vector3(26, 0, -78), -0.1, 8, 7, true, 0)
	b.house(north, Vector3(40, 0, -96), 0.2, 9, 7, false, 1)
	b.house(north, Vector3(-24, 0, -104), -0.15, 8, 6, true, 0)
	b.sandbags(north, Vector3(-6, 0, -68), PI)
	b.sandbags(north, Vector3(8, 0, -70), PI)
	b.sandbags(north, Vector3(-34, 0, -84), PI)
	b.row(north, MapBuilder.FENCE, Vector3(16, 0, -88), Vector3(54, 0, -88), 6)
	for k in 6:
		b.hay(north, Vector3(-74 + k * 1.7, 0, -64), 0.1)
	b.tank_wreck(north, Vector3(14, 0, -126), 3.3)
	for k in 5:
		b.place(north, load("res://scenes/props/crater.tscn").instantiate(), Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-150, -80)), rng.randf() * TAU)
