extends MapSpec
## Mission 11, "Hospital" (close combat): the old district clinic, a
## three-storey building in a walled compound with a garage row for the
## ambulances, a boiler house and a small mortuary block. The wounded
## shelter in the front yard; the street outside is where the ambulance
## comes. Back gardens and sheds run north, which is where they come from.

var _h := MapSpec.hills(1111, 0.008, 3)

const YARD := Vector2(0, -60)
const EVAC := Vector2(2, -34)


func _init() -> void:
	origin = Vector2i(-192, -288)
	size = 384
	start = Vector3(-22, 0, -6)
	home = Rect2(-40, -14, 80, 14)
	map_area = Rect2(-100, -170, 200, 200)
	aid_post = Vector3(30, 0, -4)
	nav_bounds = AABB(Vector3(-80, -6, -160), Vector3(160, 40, 170))
	nav_cell = 0.25
	fog_density = 0.005
	woods_area = Rect2(-170, -260, 340, 330)
	woods_trees = 350
	woods_outer_trees = 500
	woods_depth = 70.0
	grass_area = Rect2(-120, -200, 240, 230)
	clearings = [[YARD.x, YARD.y, 28.0], [EVAC.x, EVAC.y, 14.0], [-22.0, -6.0, 8.0]]
	markers = {
		"Yard": Vector3(YARD.x, 0, YARD.y), "Evac": Vector3(EVAC.x, 0, EVAC.y),
		"Raider1": Vector3(10, 0, -56), "Raider2": Vector3(-12, 0, -54), "Raider3": Vector3(2, 0, -48),
		"Raider4": Vector3(10, 0, -34),
		"WaveFrom": Vector3(0, 0, -138),
		"Civ1": Vector3(-20, 0, -24), "Civ2": Vector3(48, 0, -26),
	}


func _town(x: float, z: float) -> float:
	return MapSpec.band(MapSpec.rect_distance(Vector2(x, z), Rect2(-75, -155, 150, 165)), 0.0, 35.0)


func height(x: float, z: float) -> float:
	return lerpf(_h.get_noise_2d(x, z) * 5.0, 0.0, _town(x, z))


func mud(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var m := MapSpec.band(absf(z - EVAC.y), 5.0, 1.0) * float(absf(x) < 90.0)    # the street
	m = maxf(m, MapSpec.band(MapSpec.rect_distance(p, Rect2(-34, -70, 68, 26)), 0.0, 1.0) * 0.6)   # yard
	m = maxf(m, MapSpec.band(absf(x - 52.0), 4.0, 1.0) * float(z < -30.0 and z > -150.0))   # side lane
	return m


func tree_density(x: float, z: float) -> float:
	if absf(x) < 45.0 and z > -110.0 and z < -40.0:
		return 0.0
	if _town(x, z) > 0.5:
		return 0.18   # back gardens
	return 0.8


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1111
	var compound := b.group("Compound")
	b.block(compound, Vector3(0, 0, -86), 0.0, 36, 14, 3, 2, 0.2, 111).name = "Clinic"
	b.block(compound, Vector3(-32, 0, -98), PI / 2.0, 14, 10, 2, 1, 0.3, 112).name = "Mortuary"
	b.garages(compound, Vector3(22, 0, -102), 5, 0.0, 113)   # ambulance bays, doors south
	b.box(compound, Vector3(36, 0, -66), Vector3(6, 4.5, 8), 0.0, b.paint(Color(0.5, 0.36, 0.28)))   # boiler house
	b.box(compound, Vector3(36, 0, -70), Vector3(1.0, 14.0, 1.0), 0.0, b.paint(Color(0.45, 0.3, 0.24)), 4.5)   # its chimney
	# The compound wall, with the main gate on the street and a back gate.
	b.wall(compound, Vector3(-44, 0, -42), Vector3(-6, 0, -42), 2.2)
	b.wall(compound, Vector3(8, 0, -42), Vector3(44, 0, -42), 2.2)
	b.wall(compound, Vector3(-44, 0, -42), Vector3(-44, 0, -112), 2.2)
	b.wall(compound, Vector3(44, 0, -42), Vector3(44, 0, -112), 2.2)
	b.wall(compound, Vector3(-44, 0, -112), Vector3(-4, 0, -112), 2.2)
	b.wall(compound, Vector3(4, 0, -112), Vector3(44, 0, -112), 2.2)
	# The yard: benches of sandbags, a burnt-out ambulance, stretchers' crates.
	b.sandbags(compound, Vector3(-14, 0, -66), 0.0)
	b.sandbags(compound, Vector3(14, 0, -66), 0.0)
	b.wreck(compound, Vector3(-24, 0, -52), 0.4)
	b.crate(compound, Vector3(6, 0, -70), 0.1)
	b.crate(compound, Vector3(-6, 0, -71), -0.2)
	for k in 3:
		b.tree(compound, Vector3(-30 + k * 30, 0, -48), rng.randf_range(7, 9), 0, 300 + k)

	# Across the street: houses and a shop; north: gardens and sheds.
	var street := b.group("Street")
	for k in 5:
		var x := -70.0 + k * 34.0
		b.house(street, Vector3(x, 0, -14), PI, rng.randf_range(8, 11), rng.randf_range(6, 8), rng.randf() < 0.5, k % 2)
	b.block(street, Vector3(66, 0, -68), -PI / 2.0, 30, 12, 4, 0, 0.3, 114)
	b.block(street, Vector3(-66, 0, -70), PI / 2.0, 28, 12, 3, 1, 0.35, 115)
	b.wreck(street, Vector3(-30, 0, -32), 3.1)
	var north := b.group("Gardens")
	for k in 6:
		var x := -60.0 + k * 24.0
		b.row(north, MapBuilder.FENCE, Vector3(x, 0, -122), Vector3(x, 0, -150), 4)
		b.box(north, Vector3(x + 8, 0, -132 - rng.randf_range(0, 10)), Vector3(2.6, 2.2, 3.0), rng.randf(), b.paint(Color(0.4, 0.33, 0.25)))
	b.house(north, Vector3(-30, 0, -140), 0.1, 9, 7, true, 0)
	b.house(north, Vector3(34, 0, -142), -0.2, 8, 7, false, 1)
