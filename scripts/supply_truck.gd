class_name SupplyTruck
extends StaticBody3D
## Mission target. Rifle fire doesn't hurt it; it has to be hit by the
## player's FPV drone. Built in code by level.gd so the nav mesh includes it.

signal destroyed

var is_destroyed := false
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("objective_truck")
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.25, 0.3, 0.2)
	for part: Array in [[Vector3(0, 1.1, 0.6), Vector3(2.4, 2.2, 4.2)], [Vector3(0, 0.9, -2.2), Vector3(2.4, 1.8, 1.6)]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[1]
		mesh.mesh = box
		mesh.material_override = _mat
		mesh.position = part[0]
		add_child(mesh)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = part[1]
		col.shape = shape
		col.position = part[0]
		add_child(col)


func damage(_amount: float, source: Node = null) -> void:
	if is_destroyed or source == null or not source.is_in_group("player_drone"):
		return
	is_destroyed = true
	remove_from_group("damageable")
	_mat.albedo_color = Color(0.08, 0.07, 0.06)
	destroyed.emit()
