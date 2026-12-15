@tool
class_name SpecStructure
extends StaticBody3D
## One part of a map spec's box structures (MapSpec.structures(): mine
## tunnels, stone stairs, retaining walls, a long bridge). Built when the map
## loads, as one collider per box and one mesh per material, so the scene
## file stays small and a rebuilt spec changes it without rebuilding the map.

@export var spec_id := ""
@export var part := ""

## spec id -> its structures, so a map with several parts asks once.
static var _cache := {}


func _ready() -> void:
	set_meta("ground", 0)   # Sounds.Ground.DIRT: stone and gravel underfoot
	_build()


static func parts_of(id: String) -> Dictionary:
	if not _cache.has(id):
		_cache[id] = MapSpec.load_spec(id).structures()
	return _cache[id]


## Forget the cached boxes (tests, or after editing a spec).
static func clear_cache() -> void:
	_cache.clear()


func _build() -> void:
	for c in get_children():
		if c.owner == null:
			c.free()
	for id in get_shape_owners():
		remove_shape_owner(id)
	if spec_id == "" or part == "":
		return
	var boxes: Array = parts_of(spec_id).get(part, [])
	var batch := BoxBatch.new()
	for bx: Array in boxes:
		var basis: Basis = bx[3] if bx.size() > 3 else Basis.IDENTITY
		var centre: Vector3 = bx[0] - position
		batch.box(centre, bx[1], bx[2], basis)
		var shape := BoxShape3D.new()
		shape.size = bx[1]
		var owner_id := create_shape_owner(self)
		shape_owner_add_shape(owner_id, shape)
		shape_owner_set_transform(owner_id, Transform3D(basis, centre))
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = batch.commit()
	add_child(mi)


## How many boxes this part has (tests).
func box_count() -> int:
	return get_shape_owners().size()
