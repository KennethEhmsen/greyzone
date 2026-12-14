@tool
class_name BoxBatch
extends RefCounted
## Collects thousands of boxes and turns them into one mesh with a surface
## per material, so a whole apartment block is a handful of draw calls
## instead of one node per wall. Materials are the world-space triplanar ones
## in assets/materials/, so the boxes need no UVs.

var _verts := {}     ## material name -> PackedVector3Array
var _normals := {}   ## material name -> PackedVector3Array

const _FACES := [
	# normal, then the four corners (unit cube, -0.5..0.5), counter-clockwise seen from outside
	[Vector3.RIGHT, Vector3(0.5, -0.5, 0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, 0.5, 0.5)],
	[Vector3.LEFT, Vector3(-0.5, -0.5, -0.5), Vector3(-0.5, -0.5, 0.5), Vector3(-0.5, 0.5, 0.5), Vector3(-0.5, 0.5, -0.5)],
	[Vector3.UP, Vector3(-0.5, 0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.5, -0.5), Vector3(-0.5, 0.5, -0.5)],
	[Vector3.DOWN, Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5)],
	[Vector3.BACK, Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5)],
	[Vector3.FORWARD, Vector3(0.5, -0.5, -0.5), Vector3(-0.5, -0.5, -0.5), Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5)],
]


## Adds a box of `size` centred on `center`, turned by `basis`.
## `skip_bottom` drops the underside (floors, steps) to save triangles.
func box(center: Vector3, size: Vector3, mat: String, basis := Basis.IDENTITY, skip_bottom := false) -> void:
	if size.x <= 0.001 or size.y <= 0.001 or size.z <= 0.001:
		return
	if not _verts.has(mat):
		_verts[mat] = PackedVector3Array()
		_normals[mat] = PackedVector3Array()
	var v: PackedVector3Array = _verts[mat]
	var n: PackedVector3Array = _normals[mat]
	var scaled := basis * Basis.from_scale(size)
	for face: Array in _FACES:
		var normal: Vector3 = face[0]
		if skip_bottom and normal == Vector3.DOWN:
			continue
		var wn := (basis * normal).normalized()
		var a: Vector3 = center + scaled * (face[1] as Vector3)
		var b: Vector3 = center + scaled * (face[2] as Vector3)
		var c: Vector3 = center + scaled * (face[3] as Vector3)
		var d: Vector3 = center + scaled * (face[4] as Vector3)
		# Godot's front faces wind clockwise: a, c, b / a, d, c.
		v.append_array([a, c, b, a, d, c])
		n.append_array([wn, wn, wn, wn, wn, wn])
	_verts[mat] = v
	_normals[mat] = n


func is_empty() -> bool:
	return _verts.is_empty()


func triangle_count() -> int:
	var count := 0
	for mat: String in _verts:
		count += (_verts[mat] as PackedVector3Array).size() / 3
	return count


## The finished mesh: one surface per material.
func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat: String in _verts:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _verts[mat]
		arrays[Mesh.ARRAY_NORMAL] = _normals[mat]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, PropBuilder.material(mat))
	return mesh
