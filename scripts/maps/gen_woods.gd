@tool
class_name GenWoods
extends Woodland
## The woods on a generated map: trees where the map's spec says
## (MapSpec.tree_density), none on mud, in clearings or on placed props,
## more on the hills around the play area. MultiMesh tiles with solid
## trunks, like the river map's forest.

@export var spec_id := "":
	set(v):
		spec_id = v
		_queue_rebuild()

var _spec: MapSpec


func _rebuild() -> void:
	_queued = false
	if not is_inside_tree() or spec_id == "":
		return
	PropBuilder.clear(self)
	_spec = MapSpec.load_spec(spec_id)
	var terrain := get_parent().find_child("Terrain3D", true, false) if get_parent() else null
	var data: Object = terrain.get("data") if terrain else null
	var rng := RandomNumberGenerator.new()
	rng.seed = wood_seed
	copse_count = 0
	forest_count = 0
	bush_count = 0
	sample.clear()
	var taken := _prop_positions()
	var tiles := {}
	var trunks := {}
	var bush_tiles := {}
	var inner := _spec.woods_area
	var outer := inner.grow(_spec.woods_depth)
	var wanted := _spec.woods_trees + _spec.woods_outer_trees
	var tries := 0
	while forest_count < wanted and tries < wanted * 40:
		tries += 1
		var in_play := forest_count < _spec.woods_trees
		var area := inner if in_play else outer
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if not in_play and inner.has_point(p):
			continue
		if not _free(p, taken):
			continue
		if rng.randf() > _spec.tree_density(p.x, p.y):
			continue
		var pos := Vector3(p.x, _spec.height(p.x, p.y) - 0.15, p.y)
		if data:
			var h: float = data.call("get_height", pos)
			if not is_nan(h):
				pos.y = h - 0.15
		var kind := 1 if rng.randf() < 0.12 else 0
		var tree_height := rng.randf_range(6.5, 13.0)
		var s := tree_height / JUNIPER_HEIGHT
		var key := Vector2i(floori(p.x / TILE), floori(p.y / TILE))
		if not tiles.has(key):
			tiles[key] = [[], []]
			trunks[key] = []
		tiles[key][kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), pos - global_position))
		trunks[key].append([pos - global_position, 0.32 * s, tree_height * 0.6])
		forest_count += 1
		if forest_count % 50 == 0:
			sample.append(pos)
		if rng.randf() < 0.6:
			_bushes(rng, data, pos, taken, bush_tiles)
	for key: Vector2i in tiles:
		for kind in TREES.size():
			if not tiles[key][kind].is_empty():
				_multimesh("Forest", TREES[kind], tiles[key][kind], forest_range, true)
		_trunk_body(trunks[key])
	for key: Vector2i in bush_tiles:
		for i in BUSHES.size():
			if not bush_tiles[key][i].is_empty():
				_multimesh("Bushes", BUSHES[i], bush_tiles[key][i], 220.0, true)


func _free(p: Vector2, taken: Array) -> bool:
	if _spec.mud(p.x, p.y) > 0.3 or _spec.in_clearing(p.x, p.y, 1.5):
		return false
	return not _near(p, taken, 5.0)


func _bushes(rng: RandomNumberGenerator, data: Object, at: Vector3, taken: Array, bush_tiles: Dictionary) -> void:
	for i in int(bushes_per_tree + rng.randf()):
		var a := rng.randf() * TAU
		var d := rng.randf_range(1.5, 8.0)
		var p := Vector2(at.x + cos(a) * d, at.z + sin(a) * d)
		if not _free(p, taken):
			continue
		var pos := Vector3(p.x, _spec.height(p.x, p.y), p.y)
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
