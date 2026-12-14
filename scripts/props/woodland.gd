@tool
class_name Woodland
extends Node3D
## Woods and copses from the forest pack's junipers (Renard Noir, MIT).
##
## * Copses on the battlefield: real TreeProp junipers you can hide behind and
##   blow over, with bushes around their feet. Built before the level bakes its
##   navigation mesh, so enemies path around them.
## * Forest on the hills around the battlefield: thousands of trees drawn as
##   MultiMesh tiles (a few draw calls each), with solid trunks and undergrowth.
##   The trees use simpler meshes (LODs) with distance and fade out past
##   `forest_range`.
##
## Nothing grows on the painted mud (trenches, village, road, churned ground),
## near the player's start or the enemy positions, or on top of a prop you
## placed in the map. Change the counts or the seed in the Inspector.

const TILE := 40.0
const MUD_TEXTURE := 1   # see tools/build_terrain.gd
const PLAY := Rect2(-90, -165, 180, 195)   # the flat battlefield, as in tools/build_terrain.gd
const TREES := [
	preload("res://assets/foliage/meshes/juniper.res"),
	preload("res://assets/foliage/meshes/juniper_dead.res"),
]
const BUSHES := [
	preload("res://assets/foliage/meshes/bush_brush.res"),
	preload("res://assets/foliage/meshes/bush_jello.res"),
]
const JUNIPER_HEIGHT := 7.6
## Kept clear: [centre x, centre z, radius]. Player start, the enemy position
## in front of the village, the drone launch point.
const CLEARINGS := [
	[0.0, 0.0, 16.0],
	[-4.0, -86.0, 30.0],
	[0.0, 14.0, 13.0],   # aid post behind the trench (main.gd CIVILIAN_SPAWNS)
]
## Open ground in the middle of no man's land gets only the odd tree.
const NO_MANS_LAND := Rect2(-60, -75, 120, 70)

## Trees in the copses on the battlefield.
@export var copse_trees := 170:
	set(v):
		copse_trees = v
		_queue_rebuild()
## Trees in the forest around the battlefield.
@export var forest_trees := 2600:
	set(v):
		forest_trees = v
		_queue_rebuild()
## Bushes per tree, around the trunks and under the forest.
@export var bushes_per_tree := 4.0:
	set(v):
		bushes_per_tree = v
		_queue_rebuild()
## How far out the forest reaches from the edge of the battlefield (m).
@export var forest_depth := 170.0:
	set(v):
		forest_depth = v
		_queue_rebuild()
## Beyond this the forest tiles fade out (m).
@export var forest_range := 650.0:
	set(v):
		forest_range = v
		_queue_rebuild()
@export var wood_seed := 11:
	set(v):
		wood_seed = v
		_queue_rebuild()

var copse_count := 0    ## TreeProps placed on the battlefield (for tests)
var forest_count := 0   ## forest trees placed (for tests)
var bush_count := 0     ## bushes placed (for tests)
var sample := PackedVector3Array()   ## a few tree positions (for tests)

var _noise := FastNoiseLite.new()
var _queued := false


func _ready() -> void:
	# Straight away, not deferred: the level bakes its navigation mesh in its
	# own _ready, right after its children are ready.
	_rebuild()


func _queue_rebuild() -> void:
	if is_inside_tree() and not _queued:
		_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_queued = false
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	var terrain := get_parent().find_child("Terrain3D", true, false) if get_parent() else null
	var data: Object = terrain.get("data") if terrain else null
	var rng := RandomNumberGenerator.new()
	rng.seed = wood_seed
	_noise.seed = wood_seed
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3
	copse_count = 0
	forest_count = 0
	bush_count = 0
	sample.clear()
	var taken := _prop_positions()
	var bush_tiles := {}   # Vector2i -> [Array[Transform3D] per bush mesh]
	_copses(rng, data, taken, bush_tiles)
	_forest(rng, data, bush_tiles)
	for key: Vector2i in bush_tiles:
		for i in BUSHES.size():
			if not bush_tiles[key][i].is_empty():
				_multimesh("Bushes", BUSHES[i], bush_tiles[key][i], 220.0, true)


## TreeProp junipers in clumps where the noise is high.
func _copses(rng: RandomNumberGenerator, data: Object, taken: Array, bush_tiles: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Copses"
	add_child(holder)
	var inner := PLAY.grow(-6.0)
	var tries := 0
	while copse_count < copse_trees and tries < copse_trees * 200:
		tries += 1
		var p := Vector2(rng.randf_range(inner.position.x, inner.end.x), rng.randf_range(inner.position.y, inner.end.y))
		var wood := _noise.get_noise_2d(p.x, p.y) * 0.5 + 0.5
		var keep := smoothstep(0.42, 0.7, wood)
		if NO_MANS_LAND.has_point(p):
			keep *= 0.12
		if rng.randf() > keep or _in_clearing(p) or _near(p, taken, 7.0):
			continue
		var pos := Vector3(p.x, 0.0, p.y)
		if data and _is_mud(data, pos):
			continue
		var tree := TreeProp.new()
		tree.name = "Juniper%d" % copse_count
		tree.kind = TreeProp.Kind.JUNIPER_DEAD if rng.randf() < 0.18 else TreeProp.Kind.JUNIPER
		tree.height = rng.randf_range(5.5, 10.5)
		tree.shape_seed = rng.randi()
		tree.position = pos - global_position
		holder.add_child(tree)
		taken.append(p)
		copse_count += 1
		if copse_count % 10 == 0:
			sample.append(pos)
		_bushes_around(rng, data, pos, 2.0, 7.0, bush_tiles)


## MultiMesh forest on the hills, thick where the noise says so, with
## clearings, and thicker the further out you go.
func _forest(rng: RandomNumberGenerator, data: Object, bush_tiles: Dictionary) -> void:
	var outer := PLAY.grow(forest_depth)
	var tiles := {}   # Vector2i -> [Array[Transform3D] per tree mesh]
	var trunks := {}  # Vector2i -> Array[[Vector3, radius, height]]
	var tries := 0
	while forest_count < forest_trees and tries < forest_trees * 30:
		tries += 1
		var p := Vector2(rng.randf_range(outer.position.x, outer.end.x), rng.randf_range(outer.position.y, outer.end.y))
		var out := _distance_outside(p)
		if out < 4.0:
			continue
		var wood := _noise.get_noise_2d(p.x, p.y) * 0.5 + 0.5
		var keep := smoothstep(0.3, 0.55, wood + clampf(out / 120.0, 0.0, 0.35))
		if rng.randf() > keep:
			continue
		var pos := Vector3(p.x, 0.0, p.y)
		if data:
			if _is_mud(data, pos):
				continue
			var h: float = data.call("get_height", pos)
			if is_nan(h):
				continue
			pos.y = h - 0.15
		var kind := 1 if rng.randf() < 0.15 else 0
		var height := rng.randf_range(6.0, 12.0)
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
		if rng.randf() < 0.6:
			_bushes_around(rng, data, pos, 1.5, 9.0, bush_tiles)
	for key: Vector2i in tiles:
		for kind in TREES.size():
			if not tiles[key][kind].is_empty():
				_multimesh("Forest", TREES[kind], tiles[key][kind], forest_range, true)
		_trunk_body(trunks[key])


func _bushes_around(rng: RandomNumberGenerator, data: Object, at: Vector3, near: float, far: float, bush_tiles: Dictionary) -> void:
	for i in int(bushes_per_tree + rng.randf()):
		var a := rng.randf() * TAU
		var d := rng.randf_range(near, far)
		var pos := at + Vector3(cos(a) * d, 0.0, sin(a) * d)
		var p := Vector2(pos.x, pos.z)
		if _in_clearing(p):
			continue
		if data:
			if _is_mud(data, pos):
				continue
			var h: float = data.call("get_height", pos)
			if is_nan(h):
				continue
			pos.y = h
		var kind := rng.randi() % BUSHES.size()
		var s := rng.randf_range(1.2, 2.6) if kind == 0 else rng.randf_range(0.9, 1.8)
		var key := Vector2i(floori(pos.x / TILE), floori(pos.z / TILE))
		if not bush_tiles.has(key):
			bush_tiles[key] = [[], []]
		bush_tiles[key][kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), pos - global_position))
		bush_count += 1


func _multimesh(what: String, mesh: Mesh, xforms: Array, range_end: float, shadow: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = what
	mmi.multimesh = mm
	mmi.visibility_range_end = range_end
	mmi.visibility_range_end_margin = range_end * 0.1
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## One static body per tile holding a cylinder for every trunk: you can't walk
## through the forest trees, and they stop bullets.
func _trunk_body(trunks: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "Trunks"
	body.set_meta("break_sound", Sounds.BREAK_WOOD)
	add_child(body)
	for t: Array in trunks:
		var shape := CylinderShape3D.new()
		shape.radius = t[1]
		shape.height = t[2]
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = t[0] + Vector3(0, t[2] / 2.0, 0)
		body.add_child(col)


## Where the props already in the map stand, so trees don't grow through them.
func _prop_positions() -> Array:
	var out := []
	for group in get_parent().get_children():
		if group == self or not group is Node3D or group.name in ["Ground", "Vegetation", "Grass", "WorldEnvironment", "Sun"]:
			continue
		for prop in group.get_children():
			if prop is Node3D:
				var g := (prop as Node3D).global_position
				out.append(Vector2(g.x, g.z))
	return out


func _near(p: Vector2, points: Array, dist: float) -> bool:
	for q: Vector2 in points:
		if p.distance_squared_to(q) < dist * dist:
			return true
	return false


func _in_clearing(p: Vector2) -> bool:
	for c: Array in CLEARINGS:
		if p.distance_to(Vector2(c[0], c[1])) < c[2]:
			return true
	return false


func _distance_outside(p: Vector2) -> float:
	var dx := maxf(maxf(PLAY.position.x - p.x, p.x - PLAY.end.x), 0.0)
	var dz := maxf(maxf(PLAY.position.y - p.y, p.y - PLAY.end.y), 0.0)
	return Vector2(dx, dz).length()


func _is_mud(data: Object, pos: Vector3) -> bool:
	var tex: Vector3 = data.call("get_texture_id", pos)
	if not tex.is_finite():
		return false
	return (tex.y == MUD_TEXTURE and tex.z >= 0.3) or (tex.x == MUD_TEXTURE and tex.z < 0.7)
