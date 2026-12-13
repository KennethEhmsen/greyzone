@tool
class_name PropBuilder
## Small helpers the prop scripts use to build meshes with matching colliders.
## Materials live in assets/materials/ and use world-space triplanar mapping,
## so textures line up across pieces without any UV work.

const MATERIAL_DIR := "res://assets/materials/"


static func material(name: String) -> Material:
	return load(MATERIAL_DIR + name + ".tres")


## A box with a matching box collider, wrapped in a StaticBody3D.
static func box(parent: Node3D, pos: Vector3, size: Vector3, mat: String, rot := Vector3.ZERO, solid := true) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape: Shape3D = null
	if solid:
		shape = BoxShape3D.new()
		shape.size = size
	return add(parent, pos, mesh, mat, rot, shape)


static func cylinder(parent: Node3D, pos: Vector3, top: float, bottom: float, height: float, mat: String,
		rot := Vector3.ZERO, solid := true, sides := 12) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	var shape: Shape3D = null
	if solid:
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(top, bottom)
		cyl.height = height
		shape = cyl
	return add(parent, pos, mesh, mat, rot, shape)


static func sphere(parent: Node3D, pos: Vector3, radius: float, height: float, mat: String) -> Node3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 6
	return add(parent, pos, mesh, mat, Vector3.ZERO, null)


## A mesh, optionally with a collider. Solid pieces become StaticBody3D nodes
## so bullets, explosions and the navigation bake all see them.
static func add(parent: Node3D, pos: Vector3, mesh: Mesh, mat: String, rot: Vector3, shape: Shape3D) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material(mat)
	if shape == null:
		mi.position = pos
		mi.rotation = rot
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	body.add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


## Removes the generated pieces before a rebuild. Generated nodes have no
## owner, so they are never saved into the scene file.
static func clear(node: Node) -> void:
	for child in node.get_children():
		if child.owner == null:
			node.remove_child(child)
			child.queue_free()
