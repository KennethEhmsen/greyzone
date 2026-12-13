class_name Effects
extends RefCounted
## Shared one-shot effects: explosions with area damage, and bullet impact marks.


## Damages every node in the "damageable" group within `radius`, with linear
## falloff. Targets behind cover (no line of sight from the blast) take 25%,
## which is what makes trenches and walls worth hiding behind.
## `destruction` is the damage dealt to breakable scenery at the centre of the
## blast (see Destruction); 0 leaves walls and fences alone.
static func explode(world: Node3D, pos: Vector3, radius: float, damage: float, source: Node = null, destruction := 0.0) -> void:
	var space := world.get_world_3d().direct_space_state
	Civilian.alarm_near(world.get_tree(), pos, 90.0)
	for node in world.get_tree().get_nodes_in_group("damageable"):
		if node == source or not (node is Node3D):
			continue
		var target := node as Node3D
		var aim := target.global_position + Vector3.UP * 0.8
		var dist := pos.distance_to(aim)
		if dist > radius:
			continue
		var amount := damage * (1.0 - dist / radius)
		var query := PhysicsRayQueryParameters3D.create(pos, aim)
		if source is CollisionObject3D:
			query.exclude = [(source as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and hit["collider"] != target:
			amount *= 0.25
		target.call("damage", amount, source)
	if destruction > 0.0:
		# Walls only give way close to the blast; people get hurt much further out.
		Destruction.blast(world, pos, radius * 0.5, destruction)
	_flash(world, pos, radius)
	_scorch(world, pos, radius)
	var big := destruction >= 250.0 or damage >= 300.0
	var boom: AudioStream = (Sounds.EXPLOSIONS_BIG if big else Sounds.EXPLOSIONS_SMALL).pick_random()
	Sounds.play_3d(world, boom, pos, (10.0 if big else 8.0) if radius > 3.0 else -4.0, 0.08, 900.0)


## A dark burn mark on the ground under the blast. Removed after a minute.
static func _scorch(world: Node3D, pos: Vector3, radius: float) -> void:
	var space := world.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 3.0))
	if hit.is_empty() or not (hit["collider"] is StaticBody3D):
		return
	var mark := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius * 0.3
	disc.bottom_radius = radius * 0.3
	disc.height = 0.02
	disc.radial_segments = 14
	mark.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.05, 0.045)
	mat.roughness = 1.0
	mark.material_override = mat
	world.add_child(mark)
	mark.global_position = hit["position"] + Vector3.UP * 0.015
	world.get_tree().create_timer(60.0, false).timeout.connect(mark.queue_free)


static func _flash(world: Node3D, pos: Vector3, radius: float) -> void:
	var root := Node3D.new()
	world.add_child(root)
	root.global_position = pos

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.62, 0.25, 0.9)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	ball.mesh = sphere
	ball.material_override = mat
	ball.scale = Vector3.ONE * 0.2
	root.add_child(ball)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.4)
	light.omni_range = radius * 3.0
	light.light_energy = 8.0
	root.add_child(light)

	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * radius * 0.6, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.tween_property(light, "light_energy", 0.0, 0.5)
	tw.chain().tween_callback(root.queue_free)


## Small dark mark where a bullet hit the world. Removed after 8 seconds.
static func impact_mark(world: Node3D, pos: Vector3) -> void:
	var mark := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.04
	sphere.height = 0.08
	mark.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.09, 0.08)
	mark.material_override = mat
	world.add_child(mark)
	mark.global_position = pos
	world.get_tree().create_timer(8.0).timeout.connect(mark.queue_free)
