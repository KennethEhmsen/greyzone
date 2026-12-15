extends MapSpec
## Mission 8, "Rooftops" (medium): Victory Boulevard, a wide avenue lined
## with lime trees and tall blocks, running north into the centre. Block 14
## stands at its southern end; from its roof you see most of the way up to
## the old hotel tower. Side streets cut across every 50 m or so.

var _h := MapSpec.hills(808, 0.006, 3)


func _init() -> void:
	origin = Vector2i(-256, -384)
	size = 512
	start = Vector3(-14, 0, -24)
	home = Rect2(-30, -34, 60, 14)
	map_area = Rect2(-120, -250, 240, 260)
	aid_post = Vector3(10, 0, -18)
	nav_bounds = AABB(Vector3(-90, -6, -250), Vector3(180, 60, 270))
	nav_cell = 0.25
	fog_density = 0.0045
	woods_area = Rect2(-200, -320, 400, 380)
	woods_trees = 300
	woods_outer_trees = 600
	woods_depth = 80.0
	grass_area = Rect2(-150, -280, 300, 320)
	clearings = [[-14.0, -24.0, 10.0], [10.0, -18.0, 8.0]]
	markers = {
		"Route1": Vector3(0, 0, -58), "Route2": Vector3(0, 0, -86), "Route3": Vector3(-6, 0, -114),
		"Route4": Vector3(0, 0, -142), "Route5": Vector3(0, 0, -168),
		"Street1": Vector3(12, 0, -100), "Street2": Vector3(-14, 0, -128), "Street3": Vector3(10, 0, -150),
		"Street4": Vector3(-10, 0, -160), "Street5": Vector3(16, 0, -172), "StreetMG": Vector3(-6, 0, -176),
		"Civ1": Vector3(-46, 0, -60), "Civ2": Vector3(-50, 0, -104), "Civ3": Vector3(48, 0, -126),
	}


func _town(x: float, z: float) -> float:
	return MapSpec.band(MapSpec.rect_distance(Vector2(x, z), Rect2(-80, -240, 160, 240)), 0.0, 40.0)


func height(x: float, z: float) -> float:
	return lerpf(_h.get_noise_2d(x, z) * 7.0, 0.0, _town(x, z))


func mud(x: float, z: float) -> float:
	var m := MapSpec.band(absf(x), 12.0, 1.0) * float(z < 0.0 and z > -240.0)
	for cz in [-44.0, -120.0, -170.0, -224.0]:
		m = maxf(m, MapSpec.band(absf(z - cz), 5.0, 1.0) * float(absf(x) < 80.0))
	return m


func tree_density(x: float, z: float) -> float:
	if _town(x, z) > 0.5:
		return 0.0   # the boulevard's limes are placed by build()
	return 0.8


func build(b: MapBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var west := b.group("WestSide")
	var east := b.group("EastSide")
	# West side: fronts face the boulevard (+X).
	b.block(west, Vector3(-30, 0, -78), PI / 2.0, 30, 16, 5, 0, 0.2, 14).name = "Block14"
	b.block(west, Vector3(-30, 0, -145), PI / 2.0, 40, 16, 6, 1, 0.3, 31).name = "B31_N"
	b.block(west, Vector3(-30, 0, -197), PI / 2.0, 24, 16, 4, 2, 0.35, 32).name = "Tower_S"
	b.block(west, Vector3(-30, 0, -20), PI / 2.0, 30, 14, 3, 2, 0.4, 33)
	# East side: fronts face west (-X).
	b.block(east, Vector3(30, 0, -82), -PI / 2.0, 46, 16, 5, 0, 0.25, 21).name = "B21_E"
	b.block(east, Vector3(30, 0, -145), -PI / 2.0, 40, 16, 5, 1, 0.2, 22).name = "B22_N"
	b.block(east, Vector3(32, 0, -200), -PI / 2.0, 18, 18, 12, 0, 0.15, 99).name = "Tower"
	b.block(east, Vector3(30, 0, -20), -PI / 2.0, 26, 14, 4, 1, 0.3, 23)
	# Lime trees along both pavements.
	var trees := b.group("Limes")
	var z := -8.0
	while z > -235.0:
		for side in [-17.0, 17.0]:
			if rng.randf() < 0.85:
				b.tree(trees, Vector3(side + rng.randf_range(-0.4, 0.4), 0, z), rng.randf_range(7.0, 10.0), 0, rng.randi() % 99 + 1)
		z -= 11.0
	# Wrecks, a dead tram, barricades.
	var road := b.group("Boulevard")
	b.wreck(road, Vector3(7, 0, -66), 0.2)
	b.tank_wreck(road, Vector3(8, 0, -128), 3.0)
	b.box(road, Vector3(-8, 0, -96), Vector3(2.6, 3.2, 14.0), 0.06, b.paint(Color(0.62, 0.22, 0.18)))   # the tram
	b.wreck(road, Vector3(-9, 0, -188), 2.2)
	b.sandbags(road, Vector3(-6, 0, -180), PI)
	b.sandbags(road, Vector3(-2, 0, -181), PI)
	for k in 6:
		b.place(road, load("res://scenes/props/crater.tscn").instantiate(), Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-200, -50)), rng.randf() * TAU)
	for k in 6:
		b.crate(road, Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-200, -40)), rng.randf() * TAU)
