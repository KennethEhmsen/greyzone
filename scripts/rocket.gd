class_name Rocket
extends Node3D
## Rocket from the shoulder-fired launcher. Flies fast and nearly flat,
## checks for hits with a ray each physics frame, and on impact blows a hole in
## whatever it hits: walls, roofs, trees, the supply truck, people.

@export var speed := 140.0
@export var gravity := 2.5
@export var life := 4.0
@export var blast_radius := 7.0
@export var blast_damage := 320.0
@export var wall_damage := 700.0

var shooter: Node = null
var _velocity := Vector3.ZERO
var _age := 0.0
var _done := false


func _ready() -> void:
	add_to_group("player_rocket")
	var body := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.045
	mesh.height = 0.6
	body.mesh = mesh
	body.rotation.x = -PI / 2.0
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.25, 0.27, 0.2)
	body.material_override = paint
	add_child(body)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.4)
	glow.light_energy = 2.0
	glow.omni_range = 4.0
	glow.position.z = 0.4
	add_child(glow)
	var smoke := CPUParticles3D.new()
	smoke.amount = 60
	smoke.lifetime = 1.2
	smoke.local_coords = false
	smoke.direction = Vector3(0, 0, 1)
	smoke.spread = 8.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.0
	smoke.gravity = Vector3(0, 0.4, 0)
	smoke.scale_amount_min = 0.3
	smoke.scale_amount_max = 0.6
	var puff := SphereMesh.new()
	puff.radius = 0.25
	puff.height = 0.5
	puff.radial_segments = 6
	puff.rings = 3
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.6, 0.6, 0.58, 0.5)
	grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = grey
	smoke.mesh = puff
	smoke.position.z = 0.35
	add_child(smoke)


func launch(direction: Vector3) -> void:
	_velocity = direction.normalized() * speed


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	_velocity += Vector3.DOWN * gravity * delta
	var from := global_position
	var to := from + _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, to)
	if shooter is CollisionObject3D:
		query.exclude = [(shooter as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_detonate(hit["position"] - _velocity.normalized() * 0.2, hit["collider"])
		return
	global_position = to
	if _velocity.length() > 0.1:
		look_at(to + _velocity, Vector3.UP)
	if _age >= life:
		_detonate(global_position, null)


func _detonate(pos: Vector3, direct: Object) -> void:
	_done = true
	var world := get_parent() as Node3D
	# A direct hit always goes through what it hits.
	if direct is Node:
		Destruction.damage_body(direct as Node, wall_damage * 2.0, pos)
	global_position = pos
	Effects.explode(world, pos, blast_radius, blast_damage, self, wall_damage)
	queue_free()
