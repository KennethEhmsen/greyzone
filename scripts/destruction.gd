@tool
class_name Destruction
extends RefCounted
## Breakable scenery. Any StaticBody3D in the "destructible" group with an
## "hp" metadata value can be blown apart by explosions: it is replaced by
## physics chunks that tumble away from the blast, then settle as rubble.
## A body can also carry an "on_break" Callable (houses use it to drop their
## roof once enough walls are gone).

const GROUP := "destructible"
const DEBRIS_GROUP := "debris"
const MAX_DEBRIS := 300
const CHUNK_SIZE := 0.6
const MAX_CHUNKS := 18


## Marks a solid piece as breakable with the given hit points.
static func make_breakable(body: Node, hp: float) -> void:
	body.add_to_group(GROUP)
	body.set_meta("hp", hp)


## Damages every breakable body near `pos`. `power` is the damage at the
## centre of the blast; it falls off linearly to zero at `radius`.
static func blast(world: Node3D, pos: Vector3, radius: float, power: float) -> int:
	var broken := 0
	for node in world.get_tree().get_nodes_in_group(GROUP):
		var body := node as StaticBody3D
		if body == null or not body.is_inside_tree() or body.is_queued_for_deletion():
			continue
		var d := _distance_to_body(body, pos)
		if d > radius:
			continue
		if damage_body(body, power * (1.0 - d / radius), pos):
			broken += 1
	return broken


## Applies damage to one breakable body. Returns true if it broke.
static func damage_body(body: Node, amount: float, from: Vector3) -> bool:
	if not body.is_in_group(GROUP) or body.is_queued_for_deletion():
		return false
	var hp: float = body.get_meta("hp", 100.0) - amount
	body.set_meta("hp", hp)
	if hp > 0.0:
		return false
	shatter(body as StaticBody3D, from)
	return true


## Replaces a body with chunks flying away from `from`.
static func shatter(body: StaticBody3D, from: Vector3) -> void:
	if body == null or body.is_queued_for_deletion():
		return
	body.remove_from_group(GROUP)
	var world := body.get_tree().current_scene as Node3D
	if world == null:
		world = body.get_parent() as Node3D
	var mesh_node: MeshInstance3D = null
	for child in body.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).visible:
			mesh_node = child
			break
	if mesh_node and mesh_node.mesh:
		var aabb := mesh_node.mesh.get_aabb()
		var size := aabb.size
		var counts := Vector3i(
				clampi(roundi(size.x / CHUNK_SIZE), 1, 4),
				clampi(roundi(size.y / CHUNK_SIZE), 1, 4),
				clampi(roundi(size.z / CHUNK_SIZE), 1, 4))
		while counts.x * counts.y * counts.z > MAX_CHUNKS:
			if counts.x >= counts.y and counts.x >= counts.z:
				counts.x -= 1
			elif counts.y >= counts.z:
				counts.y -= 1
			else:
				counts.z -= 1
		var piece := size / Vector3(counts)
		var chunk_size := piece * 0.92
		if mesh_node.mesh is PrismMesh:
			chunk_size.y *= 0.3   # roofs break into slabs of tiles, not solid blocks
		var xform := mesh_node.global_transform
		for ix in counts.x:
			for iy in counts.y:
				for iz in counts.z:
					var local := aabb.position + piece * (Vector3(ix, iy, iz) + Vector3(0.5, 0.5, 0.5))
					_chunk(world, xform * local, xform.basis, chunk_size, mesh_node.material_override, from)
	Sounds.play_3d(world, Sounds.break_for(body), body.global_position, 2.0, 0.15, 120.0)
	var on_break: Variant = body.get_meta("on_break") if body.has_meta("on_break") else null
	body.queue_free()
	if on_break is Callable and (on_break as Callable).is_valid():
		(on_break as Callable).call()
	var level := body.get_tree().get_first_node_in_group("level")
	if level:
		level.call("request_rebake", body.global_position)


static func _chunk(world: Node3D, pos: Vector3, basis: Basis, size: Vector3, mat: Material, from: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.add_to_group(DEBRIS_GROUP)
	rb.mass = clampf(size.x * size.y * size.z * 1200.0, 2.0, 200.0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size.abs().max(Vector3.ONE * 0.05)
	col.shape = shape
	rb.add_child(col)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = shape.size
	mi.mesh = box
	mi.material_override = mat
	rb.add_child(mi)
	world.add_child(rb)
	rb.global_transform = Transform3D(basis.orthonormalized(), pos)
	var away := (pos - from)
	var push := away.normalized() * clampf(30.0 / maxf(away.length(), 0.5), 2.0, 14.0) + Vector3.UP * randf_range(1.0, 4.0)
	rb.linear_velocity = push
	rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	# Settle into static rubble after a few seconds so hundreds of pieces stay cheap.
	var settle := Timer.new()
	settle.wait_time = 6.0
	settle.one_shot = true
	settle.autostart = true
	settle.timeout.connect(Callable(rb, "set").bind("freeze", true))
	rb.add_child(settle)
	var debris := world.get_tree().get_nodes_in_group(DEBRIS_GROUP)
	if debris.size() > MAX_DEBRIS:
		debris[0].queue_free()


## Rough distance from a point to a body: to the surface of its mesh's box.
static func _distance_to_body(body: Node3D, pos: Vector3) -> float:
	for child in body.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh:
			var mi := child as MeshInstance3D
			var local := mi.global_transform.affine_inverse() * pos
			var aabb := mi.mesh.get_aabb()
			var clamped := local.clamp(aabb.position, aabb.end)
			return (mi.global_transform * clamped).distance_to(pos)
	return body.global_position.distance_to(pos)
