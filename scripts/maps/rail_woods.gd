@tool
class_name RailWoods
extends Woodland
## The woods round the rail junction: thickets and tree belts on the fields
## south of the yard and on the hills all round it, none in the yard itself,
## on the road, in the clearings or on top of anything placed in the map.
## MultiMesh tiles with solid trunks, like the river map's woods.

## Trees inside the play area (the rest go on the hills around it).
@export var inner_trees := 900:
	set(v):
		inner_trees = v
		_queue_rebuild()


func _rebuild() -> void:
	_queued = false
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	var terrain := get_parent().find_child("Terrain3D", true, false) if get_parent() else null
	var data: Object = terrain.get("data") if terrain else null
	var hills := RailLayout.noise()
	var rng := RandomNumberGenerator.new()
	rng.seed = wood_seed
	_noise.seed = wood_seed
	_noise.frequency = 0.015
	_noise.fractal_octaves = 3
	copse_count = 0
	forest_count = 0
	bush_count = 0
	sample.clear()
	var taken := _prop_positions()
	var tiles := {}
	var trunks := {}
	var bush_tiles := {}
	var inner := RailLayout.PLAY
	var outer := RailLayout.PLAY.grow(forest_depth)
	var wanted := inner_trees + forest_trees
	var tries := 0
	while forest_count < wanted and tries < wanted * 40:
		tries += 1
		var in_play := forest_count < inner_trees
		var area := inner if in_play else outer
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if not in_play and inner.has_point(p):
			continue
		if not _free(p, taken):
			continue
		var wood := _noise.get_noise_2d(p.x, p.y) * 0.5 + 0.5
		var keep := smoothstep(0.25, 0.5, wood)
		# Sparse near the yard, so its edge is a tree line, not a wall.
		keep *= lerpf(0.1, 1.0, smoothstep(4.0, 30.0, RailLayout.outside_yard(p.x, p.y)))
		if rng.randf() > keep:
			continue
		var pos := Vector3(p.x, RailLayout.height(p.x, p.y, hills) - 0.15, p.y)
		if data:
			var h: float = data.call("get_height", pos)
			if not is_nan(h):
				pos.y = h - 0.15
		var kind := 1 if rng.randf() < 0.12 else 0
		var height := rng.randf_range(6.5, 13.0)
		var s := height / JUNIPER_HEIGHT
		var key := Vector2i(floori(p.x / TILE), floori(p.y / TILE))
		if not tiles.has(key):
			tiles[key] = [[], []]
			trunks[key] = []
		tiles[key][kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), pos - global_position))
		trunks[key].append([pos - global_position, 0.32 * s, height * 0.6])
		forest_count += 1
		if forest_count % 50 == 0:
			sample.append(pos)
		if rng.randf() < 0.7:
			_bushes(rng, hills, data, pos, taken, bush_tiles)
	for key: Vector2i in tiles:
		for kind in TREES.size():
			if not tiles[key][kind].is_empty():
				_multimesh("Forest", TREES[kind], tiles[key][kind], forest_range, true)
		_trunk_body(trunks[key])
	for key: Vector2i in bush_tiles:
		for i in BUSHES.size():
			if not bush_tiles[key][i].is_empty():
				_multimesh("Bushes", BUSHES[i], bush_tiles[key][i], 220.0, true)


## Somewhere a tree may grow: not in the water, on the road, in a clearing,
## at the start or on top of a placed prop.
func _free(p: Vector2, taken: Array) -> bool:
	if RailLayout.outside_yard(p.x, p.y) < 3.0:
		return false
	if RailLayout.road_distance(p.x, p.y) < RailLayout.ROAD_HALF_WIDTH + 2.5:
		return false
	for c: Array in RailLayout.CLEARINGS:
		if p.distance_to(Vector2(c[0], c[1])) < float(c[2]) + 1.5:
			return false
	for b: Array in RailLayout.BUILDINGS:
		var at: Vector3 = b[1]
		if p.distance_to(Vector2(at.x, at.z)) < maxf(b[3], b[4]) * 0.75 + 4.0:
			return false
	return not _near(p, taken, 5.0)


func _bushes(rng: RandomNumberGenerator, hills: FastNoiseLite, data: Object, at: Vector3, taken: Array, bush_tiles: Dictionary) -> void:
	for i in int(bushes_per_tree + rng.randf()):
		var a := rng.randf() * TAU
		var d := rng.randf_range(1.5, 8.0)
		var p := Vector2(at.x + cos(a) * d, at.z + sin(a) * d)
		if not _free(p, taken):
			continue
		var pos := Vector3(p.x, RailLayout.height(p.x, p.y, hills), p.y)
		if data:
			var h: float = data.call("get_height", pos)
			if not is_nan(h):
				pos.y = h
		var kind := rng.randi() % BUSHES.size()
		var s := rng.randf_range(1.2, 2.6) if kind == 0 else rng.randf_range(0.9, 1.8)
		var key := Vector2i(floori(pos.x / TILE), floori(pos.z / TILE))
		if not bush_tiles.has(key):
			bush_tiles[key] = [[], []]
		bush_tiles[key][kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), pos - global_position))
		bush_count += 1
