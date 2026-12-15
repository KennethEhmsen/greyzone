class_name PracticeTarget
extends StaticBody3D
## A pop-up practice target for Training: a man-sized board on a post. One
## hit (bullet, grenade, rocket) knocks it flat.

signal knocked_down

var is_down := false
var _board: Node3D
var _shape: CollisionShape3D


func _ready() -> void:
	add_to_group("practice_target")
	add_to_group("damageable")   # grenades and rockets knock it down too
	_board = Node3D.new()
	add_child(_board)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.33, 0.2)
	var face := StandardMaterial3D.new()
	face.albedo_color = Color(0.82, 0.78, 0.66)
	var ring := StandardMaterial3D.new()
	ring.albedo_color = Color(0.7, 0.12, 0.1)
	_box(Vector3(0.08, 0.9, 0.08), Vector3(0, 0.45, 0), wood)
	_box(Vector3(0.6, 0.8, 0.04), Vector3(0, 1.3, 0), face)
	_box(Vector3(0.32, 0.32, 0.05), Vector3(0, 1.45, 0), ring)
	_box(Vector3(0.3, 0.3, 0.05), Vector3(0, 1.95, 0), face)   # head
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.6, 2.1, 0.3)
	_shape.shape = b
	_shape.position = Vector3(0, 1.05, 0)
	add_child(_shape)


func _box(size: Vector3, at: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	_board.add_child(m)


func damage(_amount: float, _source: Node = null) -> void:
	if is_down:
		return
	is_down = true
	Sounds.play_3d(self, Sounds.impact_for(self), global_position + Vector3.UP * 1.3, -4.0, 0.1, 60.0)
	var tw := create_tween()
	tw.tween_property(_board, "rotation:x", -PI / 2.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_shape.set_deferred("disabled", true)
	knocked_down.emit()
