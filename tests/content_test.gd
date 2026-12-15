extends SceneTree
## Headless test for the store assets: forest pack plants and trees, and the
## animated soldier model.
## Run: godot --headless --path . -s tests/content_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var map: Node3D = load("res://scenes/maps/farmland_village.tscn").instantiate()
	root.add_child(map)
	await _frames(3)

	var junipers := map.find_children("*", "TreeProp", true, false).filter(func(t: TreeProp) -> bool: return TreeProp.JUNIPER_MESHES.has(t.kind) and not t.get_parent().name == "Copses")
	_check(junipers.size() == 30, "30 juniper trees from the forest pack in the tree lines (%d)" % junipers.size())

	var veg: Vegetation = map.find_child("Vegetation", true, false)
	_check(veg.planted > 40000, "grass, clover and bushes planted (%d)" % veg.planted)
	var terrain := map.find_child("Terrain3D", true, false)
	var on_mud := 0
	var sampled := 0
	for p in veg.sample:
		sampled += 1
		if veg._is_mud(terrain.get("data"), p):
			on_mud += 1
	_check(sampled > 0 and on_mud == 0, "nothing grows on the mud of the trenches, village and road (%d of %d on mud)" % [on_mud, sampled])

	# Woods: copses on the battlefield, forest on the hills, bushes under both.
	var woods: Woodland = map.find_child("Woodland", true, false)
	_check(woods.copse_count >= 150, "copses of junipers on the battlefield (%d trees)" % woods.copse_count)
	_check(woods.forest_count >= 2000, "forest on the hills around it (%d trees)" % woods.forest_count)
	_check(woods.bush_count >= 4000, "bushes under the trees (%d)" % woods.bush_count)
	var bad := 0
	for p in woods.sample:
		if veg._is_mud(terrain.get("data"), p) or woods._in_clearing(Vector2(p.x, p.z)):
			bad += 1
	_check(not woods.sample.is_empty() and bad == 0, "no trees on the mud, at the player's start or the enemy position (%d of %d)" % [bad, woods.sample.size()])
	var copse: TreeProp = woods.get_node("Copses").get_child(0)
	var trunk_at := copse.global_position + Vector3(0, 1.2, 0)
	var trunk_hit := map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(trunk_at + Vector3(6, 0, 0), trunk_at))
	_check(not trunk_hit.is_empty() and copse.is_ancestor_of(trunk_hit.collider), "a copse tree's trunk stops bullets")

	# A juniper whose trunk is blown topples over and keeps lying there.
	var tree: TreeProp = junipers[0]
	var pivot: Node3D = tree.get_node("Model")
	var trunk: StaticBody3D = tree.find_children("*", "StaticBody3D", true, false)[0]
	Destruction.damage_body(trunk, 10000.0, tree.global_position + Vector3(3, 1, 0))
	await _frames(1)
	await create_timer(1.8).timeout
	_check(not is_instance_valid(trunk) or trunk.is_queued_for_deletion(), "a blast snaps a juniper's trunk")
	_check(is_instance_valid(pivot) and pivot.basis.y.angle_to(Vector3.UP) > deg_to_rad(70.0), "and the tree falls over")

	# Soldier model: animations follow what the enemy does.
	var enemy: Enemy = load("res://scenes/enemy.tscn").instantiate()
	map.add_child(enemy)
	enemy.global_position = Vector3(-60, 0.1, -130)
	enemy.set_physics_process(false)
	await _frames(2)
	var model: SoldierModel = enemy._model
	var skinned := model.find_children("*", "MeshInstance3D", true, false).filter(func(mi: MeshInstance3D) -> bool: return mi.skin != null)
	_check(skinned.size() > 0 and skinned.all(func(mi: MeshInstance3D) -> bool: return mi.get_node_or_null(mi.skeleton) is Skeleton3D),
			"the soldier mesh is bound to its skeleton (not stuck in the A-pose)")
	model.play_move(5.0)
	await _frames(2)
	var running := model.current() == "run"
	model.play_move(1.5)
	await _frames(2)
	_check(running and model.current() == "walk", "soldier runs and walks to match speed")
	model.play_shot()
	await _frames(2)
	_check(model.is_armed(), "a shot brings the rifle up into his hands")
	model.combat_ready = true
	model.play_idle()
	await _frames(1)
	var ready := model.is_armed()
	model.combat_ready = false
	model.play_idle()
	await _frames(1)
	_check(ready and not model.is_armed(), "he keeps it up while in combat and slings it on patrol")
	await create_timer(0.6).timeout
	model.play_idle()
	await _frames(2)
	_check(model.current() == "idle", "then back to standing ready")
	enemy.damage(1000.0)
	await _frames(2)
	_check(model.current().begins_with("dead"), "a killed soldier plays a death animation")

	# Gun and tank packs.
	var player: Node = load("res://scenes/player.tscn").instantiate()
	var gun: MeshInstance3D = player.get_node("Head/Camera/Weapon/Model")
	_check(gun.mesh.resource_path.ends_with("ak_rifle.res"), "you carry the AK model from the gun pack")
	player.free()
	_check(model._body.scene_file_path == "res://assets/cole/cole.scn" and model._anim.has_animation("run") and model._anim.has_animation("gun_shot"),
			"enemy soldiers are Soldier Cole, with his own moves and the rifle poses")
	var wrecks := map.find_children("*", "TankWreck", true, false)
	var space := map.get_world_3d().direct_space_state
	var blocked := 0
	for w: TankWreck in wrecks:
		var from := w.global_position + Vector3(0, 1.0, 12)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, w.global_position + Vector3(0, 1.0, 0)))
		if not hit.is_empty() and hit["collider"].get_parent() == w and Sounds.impact_for(hit["collider"]) == Sounds.IMPACT_METAL:
			blocked += 1
	_check(wrecks.size() == 2 and blocked == 2, "two tank wrecks stop bullets and ring like metal")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	map.queue_free()
	await _frames(3)
	quit(1 if _failures > 0 else 0)
