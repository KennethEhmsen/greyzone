class_name Effects
extends RefCounted
## Shared one-shot effects: explosions with area damage, and bullet impact marks.


## Damages every node in the "damageable" group within `radius`, with linear
## falloff. Targets behind cover (no line of sight from the blast) take 25%,
## which is what makes trenches and walls worth hiding behind.
static func explode(world: Node3D, pos: Vector3, radius: float, damage: float, source: Node = null) -> void:
	var space := world.get_world_3d().direct_space_state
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
	_flash(world, pos, radius)
	Sounds.play_3d(world, Sounds.EXPLOSION, pos, 4.0, 0.1, 800.0)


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
