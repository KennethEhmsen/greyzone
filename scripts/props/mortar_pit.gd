class_name MortarPit
extends Node3D
## An enemy mortar position: a tube on its baseplate and bipod in a shallow
## ring of sandbags, with ammo boxes. Any blast that hits it hard enough
## (a grenade within a few metres, a rocket, a drone, a bomb) wrecks it.
## Built from simple shapes, so it needs no model files.

signal destroyed

## Blast damage that wrecks it (a grenade does about 160 at the centre).
const WRECK_DAMAGE := 60.0

var is_destroyed := false
var _tube: Node3D


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("mortar_pit")
	_build()


func _mat(color: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build() -> void:
	var steel := _mat(Color(0.22, 0.25, 0.2), 0.6)
	var sand := _mat(Color(0.5, 0.45, 0.33))
	var wood := _mat(Color(0.33, 0.27, 0.16))
	# Sandbag ring, open at the back.
	for i in 9:
		var a := -PI * 0.85 + i * (PI * 1.7 / 8.0)
		var p := Vector3(sin(a), 0.0, -cos(a)) * 1.9
		_box(Vector3(0.8, 0.35, 0.45), p + Vector3.UP * 0.17, sand, Vector3(0, -a, 0))
		_box(Vector3(0.75, 0.3, 0.42), p + Vector3.UP * 0.5, sand, Vector3(0, -a + 0.2, 0))
	# Baseplate, tube and bipod.
	var plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.32
	disc.bottom_radius = 0.36
	disc.height = 0.06
	plate.mesh = disc
	plate.position = Vector3(0, 0.03, 0.25)
	plate.material_override = steel
	add_child(plate)
	_tube = Node3D.new()
	_tube.position = Vector3(0, 0.08, 0.25)
	_tube.rotation.x = deg_to_rad(-50.0)   # elevated, muzzle north (-Z)
	add_child(_tube)
	var tube := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.05
	cyl.height = 1.2
	tube.mesh = cyl
	tube.position = Vector3(0, 0.6, 0)
	tube.material_override = steel
	_tube.add_child(tube)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.03, 0.75, 0.03), Vector3(side * 0.22, 0.33, -0.3), steel, Vector3(0.35, 0, side * 0.3))
	# Ammo boxes.
	for i in 3:
		_box(Vector3(0.5, 0.2, 0.3), Vector3(-0.9 + i * 0.05, 0.1 + i * 0.2, 1.0), wood, Vector3(0, 0.1 * i, 0))


func damage(amount: float, _source: Node = null) -> void:
	if is_destroyed or amount < WRECK_DAMAGE:
		return
	is_destroyed = true
	remove_from_group("damageable")
	# The tube is thrown over and everything is scorched.
	_tube.rotation = Vector3(deg_to_rad(-95.0), 0.0, deg_to_rad(70.0))
	_tube.position += Vector3(0.6, 0.05, 0.3)
	var charred := _mat(Color(0.07, 0.065, 0.06), 1.0)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = charred
	Effects.burn(self, Vector3(0, 0.3, 0.8), 0.7, 40.0)
	destroyed.emit()


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 0.5
