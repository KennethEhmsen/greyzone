@tool
class_name SupplyTruck
extends StaticBody3D
## Mission target: a canvas-covered cargo truck. Rifle fire and grenades
## don't stop it; it takes an FPV drone or a launcher rocket. Placed in the map scene, and
## its model is built in code so it shows in the editor too.

signal destroyed

var is_destroyed := false
var _meshes: Array[MeshInstance3D] = []
var _charred: StandardMaterial3D


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	add_to_group("damageable")
	add_to_group("objective_truck")


func _build() -> void:
	PropBuilder.clear(self)
	_meshes.clear()
	# [position, size, material, has collider]; the front of the truck faces -Z.
	var parts := [
		[Vector3(0, 1.2, -2.3), Vector3(2.3, 1.5, 1.6), "canvas", true],      # cab
		[Vector3(0, 0.85, -3.4), Vector3(2.2, 0.8, 0.7), "canvas", false],    # bonnet
		[Vector3(0, 0.75, 0.6), Vector3(2.4, 0.3, 4.2), "rust", false],       # cargo bed
		[Vector3(0, 1.75, 0.6), Vector3(2.4, 1.8, 4.2), "canvas", true],      # canvas cover
		[Vector3(0, 0.55, -0.8), Vector3(0.9, 0.2, 6.6), "rust", false],      # chassis
	]
	for part: Array in parts:
		var mesh := BoxMesh.new()
		mesh.size = part[1]
		_add_mesh(mesh, part[0], part[2], Vector3.ZERO)
		if part[3]:
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = part[1]
			col.shape = shape
			col.position = part[0]
			add_child(col)
	# Windscreen.
	var glass := BoxMesh.new()
	glass.size = Vector3(1.9, 0.6, 0.05)
	_add_mesh(glass, Vector3(0, 1.55, -3.11), "rust", Vector3(0.15, 0, 0))
	# Wheels.
	for z: float in [-2.9, 0.0, 1.6]:
		for x: float in [-1.15, 1.15]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.48
			wheel.bottom_radius = 0.48
			wheel.height = 0.35
			wheel.radial_segments = 14
			_add_mesh(wheel, Vector3(x, 0.48, z), "rubber", Vector3(0, 0, PI / 2.0))


func _add_mesh(mesh: Mesh, pos: Vector3, mat: String, rot: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = PropBuilder.material(mat)
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	_meshes.append(mi)


func damage(_amount: float, source: Node = null) -> void:
	if Coop.forward_damage(self, _amount, source):
		return
	if is_destroyed or source == null or not (source.is_in_group("player_drone") or source.is_in_group("player_rocket")):
		return
	is_destroyed = true
	remove_from_group("damageable")
	_charred = StandardMaterial3D.new()
	_charred.albedo_color = Color(0.08, 0.07, 0.06)
	_charred.roughness = 1.0
	for mi in _meshes:
		mi.material_override = _charred
	Effects.burn(self, Vector3(0, 1.4, 0), 1.6, 90.0)
	destroyed.emit()
