class_name Grenade
extends RigidBody3D
## Fragmentation hand grenade: thrown with G, bounces, and goes off when the
## fuse runs out. Enemies that see it land nearby dive for cover.

@export var fuse := 3.2           ## seconds from the throw
@export var blast_radius := 9.0
@export var blast_damage := 160.0
@export var wall_damage := 120.0  ## enough to break fences and hay, crack plaster

var thrower: Node = null
var _time := 0.0
var _warned := false
var _exploded := false

const PIN := preload("res://assets/audio/grenade_pin.wav")


func _init() -> void:
	mass = 0.4
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.25
	mat.friction = 0.8
	physics_material_override = mat
	angular_damp = 1.5
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.06
	col.shape = shape
	add_child(col)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.13
	mesh.radial_segments = 10
	mesh.rings = 3
	body.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.22, 0.26, 0.17)
	paint.roughness = 0.7
	body.material_override = paint
	add_child(body)


func _ready() -> void:
	add_to_group("grenade")
	body_entered.connect(_on_bounce)


func _physics_process(delta: float) -> void:
	_time += delta
	if not _warned and _time > 0.4 and linear_velocity.length() < 1.5:
		_warned = true
		for e in get_tree().get_nodes_in_group("enemy"):
			var enemy := e as Enemy
			if enemy and enemy.global_position.distance_to(global_position) < blast_radius + 2.0:
				enemy.suppress(global_position)
	if _time >= fuse:
		explode()


func explode() -> void:
	if _exploded:
		return
	_exploded = true
	Effects.explode(get_parent() as Node3D, global_position + Vector3.UP * 0.1, blast_radius, blast_damage, thrower, wall_damage)
	queue_free()


## Throws a grenade from `from` with the given velocity.
static func throw(world: Node3D, from: Vector3, velocity: Vector3, by: Node) -> Grenade:
	var g := Grenade.new()
	g.thrower = by
	world.add_child(g)
	g.global_position = from
	g.linear_velocity = velocity
	g.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	if by is CollisionObject3D:
		g.add_collision_exception_with(by)
	if by is Player:
		Sounds.play_2d(world, PIN, -10.0, 0.0)
	Sounds.play_3d(world, Sounds.THROW, from, -6.0, 0.1, 25.0)
	return g


func _on_bounce(_body: Node) -> void:
	if linear_velocity.length() > 2.0:
		Sounds.play_3d(get_parent() as Node3D, Sounds.IMPACT_METAL, global_position, -16.0, 0.3, 30.0)
