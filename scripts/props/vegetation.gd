@tool
class_name Vegetation
extends Node3D
## Grass, clover and bushes scattered over the map from the forest pack
## (Renard Noir, MIT). Nothing grows on the painted mud (trenches, village,
## road, churned field), and the plants follow the Terrain3D hills.
## Drawn as MultiMesh tiles so thousands of plants cost a few draw calls, and
## each tile fades out past its own range. No collision: plants hide you from
## view but don't stop bullets. Change the counts or the seed in the Inspector.

const TILE := 40.0
const MUD_TEXTURE := 1   # see tools/build_terrain.gd
## [mesh, count, min scale, max scale, visible up to (m), casts shadow]
const PLANTS := {
	"grass": [preload("res://assets/foliage/meshes/grass.res"), 60000, 0.7, 1.3, 50.0, false],
	"clovers": [preload("res://assets/foliage/meshes/clovers.res"), 6000, 1.5, 2.5, 30.0, false],
	"mouse_ears": [preload("res://assets/foliage/meshes/mouse_ears.res"), 6000, 1.5, 2.5, 30.0, false],
	"bush_brush": [preload("res://assets/foliage/meshes/bush_brush.res"), 2200, 1.0, 1.8, 160.0, true],
	"bush_jello": [preload("res://assets/foliage/meshes/bush_jello.res"), 1800, 0.8, 1.4, 160.0, true],
}

## The patch of ground to plant, in world X/Z.
@export var area := Rect2(-150, -260, 300, 330):
	set(v):
		area = v
		_rebuild.call_deferred()
@export var density := 1.0:
	set(v):
		density = v
		_rebuild.call_deferred()
@export var plant_seed := 7:
	set(v):
		plant_seed = v
		_rebuild.call_deferred()

var planted := 0   ## plants placed in the last rebuild (for tests)
var sample := PackedVector3Array()   ## every 25th plant position (for tests)


func _ready() -> void:
	_rebuild.call_deferred()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	var terrain := get_parent().find_child("Terrain3D", true, false) if get_parent() else null
	var data: Object = terrain.get("data") if terrain else null
	var rng := RandomNumberGenerator.new()
	rng.seed = plant_seed
	planted = 0
	sample.clear()
	for plant: String in PLANTS:
		var def: Array = PLANTS[plant]
		var tiles := {}   # Vector2i -> Array[Transform3D]
		for i in int(def[1] * density):
			var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
			var s := rng.randf_range(def[2], def[3])
			var yaw := rng.randf() * TAU
			var pos := Vector3(p.x, 0.0, p.y)
			if data:
				if _is_mud(data, pos):
					continue
				var h: float = data.call("get_height", pos)
				if is_nan(h):
					continue
				pos.y = h
			if i % 25 == 0:
				sample.append(pos)
			var key := Vector2i(floori(p.x / TILE), floori(p.y / TILE))
			if not tiles.has(key):
				tiles[key] = []
			tiles[key].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos - global_position))
		for key: Vector2i in tiles:
			_tile(plant, def, tiles[key])
			planted += tiles[key].size()


func _is_mud(data: Object, pos: Vector3) -> bool:
	var tex: Vector3 = data.call("get_texture_id", pos)
	if not tex.is_finite():
		return false
	return (tex.y == MUD_TEXTURE and tex.z >= 0.3) or (tex.x == MUD_TEXTURE and tex.z < 0.7)


func _tile(plant: String, def: Array, xforms: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = def[0]
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = plant
	mmi.multimesh = mm
	mmi.visibility_range_end = def[4]
	mmi.visibility_range_end_margin = def[4] * 0.15
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if def[5] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
