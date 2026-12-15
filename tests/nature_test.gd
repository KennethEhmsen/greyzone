extends SceneTree
## Headless test for the landscape: sky, ground textures, the wind-blown grass
## field and the grown broadleaf trees.
## Run: godot --headless --path . -s tests/nature_test.gd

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
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(10)
	var player: Player = main.player
	for e in get_nodes_in_group("enemy"):
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED

	# Sky and light.
	var env_node: WorldEnvironment = main.find_child("WorldEnvironment", true, false)
	var env := env_node.environment
	var sky_mat := env.sky.sky_material as ShaderMaterial
	_check(sky_mat != null and sky_mat.shader.resource_path.ends_with("sky.gdshader"), "the sky is the cloud shader")
	_check(env.fog_enabled and env.fog_aerial_perspective > 0.0 and env.tonemap_mode == Environment.TONE_MAPPER_AGX, "with haze in the distance and filmic (AgX) colour")

	# Ground textures.
	var terrain: Node = main.find_child("Terrain3D", true, false)
	var list: Array = load("res://terrain/terrain_assets.tres").get("texture_list")
	var grass_tex: Texture2D = list[0].get("albedo_texture") if list.size() > 0 else null
	_check(list.size() == 5 and grass_tex != null and grass_tex.get_width() == 1024, "five photo-scanned ground textures (grass, mud, dry grass, and rock and snow for the mountains)")
	var data: Object = terrain.get("data")
	var tints := {}
	for x in range(-80, 81, 40):
		var c: Color = data.call("get_pixel", 2, Vector3(x, 0, -40))
		tints[snappedf(c.g, 0.02)] = true
	_check(tints.size() >= 3, "the colour map varies the grass tone across the field")

	# Grass field.
	var grass: GrassField = main.find_child("Grass", true, false)
	_check(grass != null and grass.chunk_count() > 40, "a grass field is planted round you (%d chunks)" % (grass.chunk_count() if grass else 0))
	var near := grass.clumps_near(player.global_position + Vector3(0, 0, -25), 3.0)
	_check(near > 40, "thick: %d clumps within 3 m of a spot in the field" % near)
	_check(grass.clumps_near(Vector3(0, 0, -92), 2.0) == 0, "none on the village mud")
	var mmi: MultiMeshInstance3D = grass.get_child(0)
	_check(mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and (mmi.material_override as ShaderMaterial).shader.resource_path.ends_with("grass.gdshader"),
			"drawn with the wind shader, no shadows")
	var before := {}
	for c in grass.get_children():
		before[c.name] = true
	player.global_position = Vector3(45, 1, -45)
	await _frames(40)
	var moved := 0
	for c in grass.get_children():
		if not before.has(c.name) and not c.is_queued_for_deletion():
			moved += 1
	_check(moved > 20 and grass.chunk_count() < 140, "walk 80 m and it follows you (%d new chunks, %d in all)" % [moved, grass.chunk_count()])
	var spot := player.global_position + Vector3(6, 0, 6)
	spot.y = data.call("get_height", spot)
	var there := grass.clumps_near(spot, 1.2)
	Effects.crater(main, spot, 1.6, 0.35)
	await _frames(2)
	_check(there > 0 and grass.clumps_near(spot, 1.2) == 0, "a crater blows the grass away (%d clumps gone)" % there)

	# Trees.
	var broadleaf := main.find_children("*", "TreeProp", true, false).filter(func(t: TreeProp) -> bool: return t.kind == TreeProp.Kind.BROADLEAF)
	_check(broadleaf.size() >= 50, "%d broadleaf trees on the map" % broadleaf.size())
	var tree: TreeProp = broadleaf[0]
	var model: MeshInstance3D = tree.get_node("Model").get_child(0)
	var mesh := model.mesh as ArrayMesh
	_check(mesh.get_surface_count() == 2 and mesh.surface_get_material(1) is ShaderMaterial, "grown with branches and leaf cards (not spheres)")
	_check(mesh.get_faces().size() / 3 < 3000, "and cheap: %d triangles" % (mesh.get_faces().size() / 3))
	var meshes := {}
	for t: TreeProp in broadleaf:
		meshes[(t.get_node("Model").get_child(0) as MeshInstance3D).mesh] = true
	_check(meshes.size() <= TreeBuilder.VARIANTS and meshes.size() >= 3, "%d shapes shared by all of them" % meshes.size())
	var aabb := model.get_aabb()
	_check(aabb.size.y * model.scale.y > tree.height * 0.85 and aabb.size.y * model.scale.y < tree.height * 1.25, "each as tall as its height setting")
	_check(tree.find_children("*", "StaticBody3D", true, false).size() > 0, "with a trunk you can take cover behind")

	# Graphics quality.
	var saved_q := GameSettings.quality
	GameSettings.quality = 0
	GameSettings.apply_graphics(self)
	await _frames(3)
	var sun: DirectionalLight3D = main.find_child("Sun", true, false)
	_check(is_equal_approx(grass.radius, 18.0) and not env.ssao_enabled and sun.directional_shadow_max_distance < 100.0,
			"Low quality: less grass, shorter shadows, no ambient occlusion")
	_check(grass.chunk_count() < 30, "and the grass is replanted thinner (%d chunks)" % grass.chunk_count())
	GameSettings.quality = 3
	GameSettings.render_scale = 0.75
	GameSettings.apply_graphics(self)
	await _frames(3)
	_check(is_equal_approx(grass.radius, 50.0) and env.ssao_enabled and is_equal_approx(root.scaling_3d_scale, 0.75), "Ultra and a 75% render scale apply straight away")
	GameSettings.quality = saved_q
	GameSettings.render_scale = 1.0
	GameSettings.apply_graphics(self)

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
