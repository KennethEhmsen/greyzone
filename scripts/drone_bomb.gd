class_name DroneBomb
extends RigidBody3D
## A small finned bomb dropped by the bomber drone. It falls nose-down and
## goes off on the first thing it touches.

const BLAST_RADIUS := 5.0
const BLAST_DAMAGE := 120.0
const WALL_DAMAGE := 160.0

var dropped_by: Node = null
var _age := 0.0
var _exploded := false


func _init() -> void:
	mass = 0.5
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 1
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.05
	col.shape = shape
	add_child(col)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.04
	mesh.height = 0.22
	mesh.radial_segments = 8
	mesh.rings = 2
	body.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.28, 0.22)
	body.material_override = mat
	add_child(body)
	body_entered.connect(_on_hit)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > 20.0:
		queue_free()


func _on_hit(_other: Node) -> void:
	if _age < 0.05:
		return
	explode()


func explode() -> void:
	if _exploded:
		return
	_exploded = true
	Effects.explode(get_parent() as Node3D, global_position + Vector3.UP * 0.1, BLAST_RADIUS, BLAST_DAMAGE, self, WALL_DAMAGE)
	queue_free()
