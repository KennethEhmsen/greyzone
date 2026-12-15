extends SceneTree
## Builds generated maps from their specs (scripts/maps/specs/<id>.gd):
## the Terrain3D ground in res://terrain/maps/<id> and the scene
## scenes/maps/<id>.tscn (root GenLevel, sky and sun from the farmland map,
## woods, grass, the spec's props and its named spots under "Markers").
##
## Run: godot --headless --path . -s tools/build_maps.gd -- <id> [<id> ...]
##      (or "all" for every spec), then bake its navigation with
##      godot --headless --path . -s tools/bake_map_nav.gd -- <id>
## Warning: overwrites the map's terrain data and scene, including anything
## you sculpted, painted or placed there in the editor.

const TERRAIN_DIR := "res://terrain/maps/"
const SCENE_DIR := "res://scenes/maps/"

enum Tex { GRASS, MUD, EARTH, ROCK, SNOW }


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids := Array(OS.get_cmdline_user_args())
	if ids.has("all"):
		ids = []
		for f in DirAccess.get_files_at(MapSpec.SPECS):
			if f.ends_with(".gd"):
				ids.append(f.get_basename())
	GenLevel.skip_nav = true
	for spec_id: String in ids:
		var spec := MapSpec.load_spec(spec_id)
		var t0 := Time.get_ticks_msec()
		await _terrain(spec)
		var t1 := Time.get_ticks_msec()
		_scene(spec)
		for f in DirAccess.get_files_at(TERRAIN_DIR + spec_id):
			if f.begins_with("nav_"):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(TERRAIN_DIR + spec_id + "/" + f))
		print("%s: terrain %d ms, scene %d ms" % [spec_id, t1 - t0, Time.get_ticks_msec() - t1])
	quit()


func _terrain(spec: MapSpec) -> void:
	var dir := TERRAIN_DIR + spec.id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + "/" + f))
	var terrain: Node3D = ClassDB.instantiate("Terrain3D")
	terrain.set("region_size", 256)
	terrain.set("assets", load("res://terrain/terrain_assets.tres"))
	terrain.set("material", load("res://terrain/terrain_material.tres"))
	root.add_child(terrain)
	await process_frame
	var data: Object = terrain.get("data")
	data.call("import_images", _images(spec), Vector3(spec.origin.x, 0, spec.origin.y), 0.0, 1.0)
	data.call("save_directory", dir)
	terrain.queue_free()
	await process_frame


func _images(spec: MapSpec) -> Array:
	var patches := MapSpec.hills(515, 0.03, 3)
	var tint := MapSpec.hills(8080, 0.01, 3)
	var n := spec.size
	var height := Image.create_empty(n, n, false, Image.FORMAT_RF)
	var control := Image.create_empty(n, n, false, Image.FORMAT_RF)
	var color := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for py in n:
		for px in n:
			var x := float(spec.origin.x + px)
			var z := float(spec.origin.y + py)
			var h := spec.height(x, z)
			height.set_pixel(px, py, Color(h, 0, 0))
			var mud := clampf(spec.mud(x, z), 0.0, 1.0)
			var overlay := Tex.MUD
			var blend := mud
			if mud < 0.05:
				overlay = Tex.EARTH
				blend = smoothstep(-0.1, 0.5, patches.get_noise_2d(x, z)) * 0.8
			var slope := absf(spec.height(x + 1.0, z) - h) + absf(spec.height(x, z + 1.0) - h)
			var steep := slope > 0.9
			var base := Tex.GRASS
			if slope > spec.rock_slope:
				# Cliffs and scree: bare rock, a little dry grass in the cracks.
				base = Tex.ROCK
				overlay = Tex.EARTH
				blend = smoothstep(0.2, 0.6, patches.get_noise_2d(x, z)) * 0.35 * (1.0 - smoothstep(spec.rock_slope, spec.rock_slope * 1.6, slope))
				steep = false
			elif slope > spec.rock_slope * 0.6 and mud < 0.05:
				overlay = Tex.ROCK   # scree on the steeper grass
				blend = smoothstep(spec.rock_slope * 0.6, spec.rock_slope, slope)
				steep = false
			if h > spec.snow_line + patches.get_noise_2d(x * 0.3, z * 0.3) * 25.0 and mud < 0.3:
				# Snow lies on the flatter ground; the steepest rock stays bare.
				var lying := 1.0 - smoothstep(spec.rock_slope * 0.9, spec.rock_slope * 1.5, slope)
				if lying > 0.4:
					base = Tex.SNOW
					overlay = Tex.ROCK
					blend = 1.0 - lying
					steep = false
			var bits: int = Terrain3DUtil.enc_base(base) | Terrain3DUtil.enc_overlay(overlay) \
					| Terrain3DUtil.enc_blend(int(clampf(blend, 0.0, 1.0) * 255.0)) | Terrain3DUtil.enc_auto(steep) \
					| Terrain3DUtil.enc_hole(spec.is_hole(x, z))
			control.set_pixel(px, py, Color(Terrain3DUtil.as_float(bits), 0, 0))
			var t := tint.get_noise_2d(x, z) * 0.5 + 0.5
			color.set_pixel(px, py, Color(0.78, 0.84, 0.7).lerp(Color(1.0, 0.98, 0.86), t))
	return [height, control, color]


func _scene(spec: MapSpec) -> void:
	var scene_root := Node3D.new()
	scene_root.name = spec.id.to_pascal_case()
	scene_root.set_script(load("res://scripts/maps/gen_level.gd"))
	scene_root.set("spec_id", spec.id)
	scene_root.set("player_start", Vector3(spec.start.x, spec.height(spec.start.x, spec.start.z) + 0.6, spec.start.z))
	scene_root.set("start_yaw", spec.start_yaw)
	scene_root.set("map_area", spec.map_area)
	scene_root.set("aid_post", Vector3(spec.aid_post.x, spec.height(spec.aid_post.x, spec.aid_post.z), spec.aid_post.z))
	scene_root.set("home_rect", spec.home)
	scene_root.set("nav_bounds", spec.nav_bounds)
	scene_root.set("nav_cell", spec.nav_cell)
	scene_root.set("nav_dir", TERRAIN_DIR + spec.id)
	var b := MapBuilder.new(scene_root, spec)

	# The farmland's sky and sun, read from its scene file without building
	# the whole map.
	var state := (load("res://scenes/maps/farmland_village.tscn") as PackedScene).get_state()
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	for i in state.get_node_count():
		var node_name := String(state.get_node_name(i))
		if node_name != "WorldEnvironment" and node_name != "Sun":
			continue
		for k in state.get_node_property_count(i):
			var prop := String(state.get_node_property_name(i, k))
			var value: Variant = state.get_node_property_value(i, k)
			if node_name == "WorldEnvironment" and prop == "environment":
				env.environment = (value as Environment).duplicate(true)
			elif node_name == "Sun" and prop != "script":
				sun.set(prop, value)
	env.environment.fog_density = spec.fog_density
	b.add(scene_root, env)
	b.add(scene_root, sun)

	var ground := Node3D.new()
	ground.name = "Ground"
	b.add(scene_root, ground)
	var terrain: Node3D = ClassDB.instantiate("Terrain3D")
	terrain.name = "Terrain3D"
	terrain.set("data_directory", TERRAIN_DIR + spec.id)
	terrain.set("material", load("res://terrain/terrain_material.tres"))
	terrain.set("assets", load("res://terrain/terrain_assets.tres"))
	terrain.set("collision_mode", 3)
	b.add(ground, terrain)

	spec.build(b)
	for spot_name: String in spec.markers:
		b.marker(spot_name, spec.markers[spot_name])
	for spot_name: String in spec.fixed_markers:
		b.marker_at(spot_name, spec.fixed_markers[spot_name])
	# Box structures (tunnels, stairs, walls, long bridges) straight under the
	# root, so every navigation rebake sees all of them.
	for part: String in spec.structures():
		var st := SpecStructure.new()
		st.name = part
		st.spec_id = spec.id
		st.part = part
		b.add(scene_root, st)
	if not spec.lamps.is_empty():
		var lamps := Node3D.new()
		lamps.name = "Lamps"
		b.add(scene_root, lamps)
		for p: Vector3 in spec.lamps:
			var lamp := OmniLight3D.new()
			lamp.position = p
			lamp.light_color = Color(1.0, 0.78, 0.5)
			lamp.light_energy = 1.6
			lamp.omni_range = 11.0
			lamp.omni_attenuation = 1.4
			lamp.shadow_enabled = false
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 60.0
			lamp.distance_fade_length = 15.0
			b.add(lamps, lamp)

	if spec.has_river():
		var water := RiverWater.new()
		water.name = "River"
		water.spec_id = spec.id
		b.add(scene_root, water)
		if not is_nan(spec.bridge_x):
			var bridge := RiverBridge.new()
			bridge.name = "Bridge"
			bridge.spec_id = spec.id
			b.add(scene_root, bridge)
	if not spec.crops.is_empty():
		var crops := GenCrops.new()
		crops.name = "Crops"
		crops.spec_id = spec.id
		b.add(scene_root, crops)
	if spec.woods_trees + spec.woods_outer_trees > 0:
		var woods := GenWoods.new()
		woods.name = "Woods"
		woods.copse_trees = 0
		woods.forest_trees = 0
		woods.spec_id = spec.id
		b.add(scene_root, woods)
	var grass := GrassField.new()
	grass.name = "Grass"
	grass.area = spec.grass_area
	b.add(scene_root, grass)

	var packed := PackedScene.new()
	var err := packed.pack(scene_root)
	if err != OK:
		push_error("pack failed: %d" % err)
	err = ResourceSaver.save(packed, SCENE_DIR + spec.id + ".tscn")
	print("saved %s: %s" % [SCENE_DIR + spec.id + ".tscn", error_string(err)])
	scene_root.free()
