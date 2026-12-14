extends SceneTree
## Converts the store assets Kenneth added into game-ready resources.
## Run: godot --headless --path . -s tools/import_assets.gd
##
## Foliage (Renard Noir, MIT, assets/foliage/LICENSE.txt): the FBX models are
## in centimetres and Z-up, so each mesh is baked to metres and Y-up into
## assets/foliage/meshes/*.res, with alpha-scissor materials (cheap for
## thousands of grass instances).
##
## Blake (Manneko, free to use in games, assets/Blake/LICENSE.txt): the
## binary materials point at a gun texture that isn't in the pack, so they are
## rewritten as text materials, and the scene is resaved so its meshes use the
## current surface format.
##
## PSX characters (Characters_psx 1.2 and Extras 01): the rigged Mixamo FBX
## files in assets/psx_characters/source are imported with a bone map
## (mixamo_bone_map.tres, set in their .import files) that renames the bones
## to Godot's humanoid profile, so Blake's animations play on them. Each one
## is baked to assets/psx_characters/<name>.scn: skeleton, skinned mesh and a
## pixel-crisp material, no FBX needed at runtime.

const SRC := "res://assets/foliage/models/"
const OUT := "res://assets/foliage/meshes/"
const TEX := "res://assets/foliage/textures/"
## FBX surface name -> texture file.
const SURFACE_TEXTURES := {
	"Trunk Branch": "Bark1.png",
	"Trunk Branch.001": "Bark1.png",
	"Forage1.001": "Forage1.png",
	"Grassy Vegetation1": "Grassy Vegetation1.png",
	"plantitas1diff": "Clover Mouse Ears.png",
	"Plant JelloBush": "Plant JelloBush.png",
	"Plant1": "Plant1.png",
}
## Texture -> colour multiplier, to sit the bright pack colours into the
## dry steppe palette of the map.
const TINTS := {
	"Grassy Vegetation1.png": Color(0.55, 0.58, 0.36),
	"Forage1.png": Color(0.78, 0.82, 0.66),
	"Clover Mouse Ears.png": Color(0.75, 0.78, 0.62),
	"Plant1.png": Color(0.8, 0.82, 0.7),
	"Plant JelloBush.png": Color(0.8, 0.82, 0.7),
}
## Model -> output name.
const MODELS := {
	"Tree_Juniper_Regular.fbx": "juniper",
	"Tree_Juniper_Dead.fbx": "juniper_dead",
	"Plant_JelloBush_Slim.fbx": "bush_jello",
	"Plant_Simple_Brush_Regular.fbx": "bush_brush",
	"UG_Grass_Regular_.fbx": "grass",
	"UG_Mouse_Ears.fbx": "mouse_ears",
	"UG_Simple_Clovers.fbx": "clovers",
}

var _materials := {}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if OS.get_cmdline_user_args().has("psx"):
		_psx()
		quit()
		return
	for file: String in MODELS:
		var scene: Node = load(SRC + file).instantiate()
		var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var mesh := _bake(mi.mesh, mi.transform, not MODELS[file] in ["grass", "clovers", "mouse_ears"])
		var path: String = OUT + MODELS[file] + ".res"
		ResourceSaver.save(mesh, path)
		print("%s: %d surfaces, %.2f m tall -> %s" % [file, mesh.get_surface_count(), mesh.get_aabb().size.y, path])
		scene.free()
	_blake()
	_quaternius()
	_psx()
	quit()


## Quaternius guns and tanks (CC0). Each model's meshes are merged into one
## mesh, turned so its length (the model's X axis) runs along -Z with the
## muzzle or gun barrel forward, and scaled to a real-world length.
## [output name, length in metres, origin in the middle (else on the ground),
##  front is the model's +X end]
const QUATERNIUS := {
	"guns/AssaultRifle_5.fbx": ["ak_rifle", 0.88, true, true],
	"guns/AssaultRifle_2.fbx": ["ak_rifle_wood", 0.88, true, true],
	"tanks/Tank.fbx": ["tank_green", 7.2, false, false],
	"tanks/Tank2.fbx": ["tank_tan", 7.0, false, false],
}


func _quaternius() -> void:
	for file: String in QUATERNIUS:
		var def: Array = QUATERNIUS[file]
		var scene: Node3D = load("res://assets/quaternius/" + file).instantiate()
		var mesh := _merge(scene, def[1], def[2], def[3])
		scene.free()
		var path := "res://assets/quaternius/meshes/%s.res" % def[0]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/quaternius/meshes"))
		ResourceSaver.save(mesh, path)
		print("%s -> %s, %s" % [file, path, mesh.get_aabb().size])


func _relative(node: Node3D, top: Node3D) -> Transform3D:
	var xf := Transform3D()
	var n: Node = node
	while n and n != top:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


## `centred`: origin at the middle (guns, held in the hand); otherwise the
## origin is on the ground under the middle (vehicles).
func _merge(scene: Node3D, length: float, centred: bool, front_plus_x: bool) -> ArrayMesh:
	var turn := Basis(Vector3.UP, PI / 2.0 if front_plus_x else -PI / 2.0)
	var parts := []
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D(turn, Vector3.ZERO) * _relative(mi, scene)
		parts.append([mi, xf])
		var b := xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var k := length / maxf(box.size.z, 0.0001)
	var shift := -box.get_center()
	if not centred:
		shift.y = -box.position.y
	var out := ArrayMesh.new()
	for part in parts:
		var mi: MeshInstance3D = part[0]
		var xf: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) * Transform3D(Basis(), shift) * part[1]
		var nb := xf.basis.inverse().transposed()
		for i in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(i)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in verts.size():
				verts[v] = xf * verts[v]
			arrays[Mesh.ARRAY_VERTEX] = verts
			if arrays[Mesh.ARRAY_NORMAL]:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for n in normals.size():
					normals[n] = (nb * normals[n]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TANGENT] = null
			for extra in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				arrays[extra] = null
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mat := mi.get_active_material(i)
			if mat:
				var copy := mat.duplicate()
				if centred and copy is BaseMaterial3D:
					# The pack's flat colours read too pale up close in the hand.
					(copy as BaseMaterial3D).albedo_color = (copy as BaseMaterial3D).albedo_color.darkened(0.65)
					(copy as BaseMaterial3D).roughness = 0.6
				out.surface_set_material(out.get_surface_count() - 1, copy)
	return out


## Bakes the node transform (scale 100, Z-up) into the vertices and sits the
## model on y = 0.
func _bake(src: Mesh, xform: Transform3D, lods := false) -> ArrayMesh:
	var out := ArrayMesh.new()
	var normal_basis := xform.basis.inverse().transposed()
	var min_y := INF
	var surfaces := []
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts.size():
			verts[v] = xform * verts[v]
			min_y = minf(min_y, verts[v].y)
		arrays[Mesh.ARRAY_VERTEX] = verts
		if arrays[Mesh.ARRAY_NORMAL]:
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for n in normals.size():
				normals[n] = (normal_basis * normals[n]).normalized()
			arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		surfaces.append(arrays)
	# Through an ImporterMesh so the trees and bushes get simpler versions
	# (LODs) that Godot swaps in with distance; a forest of full-detail
	# junipers would be millions of triangles.
	var im := ImporterMesh.new()
	for i in surfaces.size():
		var arrays: Array = surfaces[i]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts.size():
			verts[v].y -= min_y
		arrays[Mesh.ARRAY_VERTEX] = verts
		var name: String = (src as ArrayMesh).surface_get_name(i) if src is ArrayMesh else ""
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _material(SURFACE_TEXTURES.get(name, "Plant1.png")), name)
	if lods:
		im.generate_lods(25.0, 60.0, [])
	out = im.get_mesh()
	return out


func _material(texture: String) -> StandardMaterial3D:
	if _materials.has(texture):
		return _materials[texture]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + texture)
	m.albedo_color = TINTS.get(texture, Color.WHITE)
	m.roughness = 0.95
	if texture != "Bark1.png":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var path := "res://assets/foliage/materials/" + texture.get_basename().to_snake_case() + ".tres"
	ResourceSaver.save(m, path)
	m = load(path)
	_materials[texture] = m
	return m


func _blake() -> void:
	if not ResourceLoader.exists("res://assets/Blake/Materials/blake.material"):
		return   # already converted
	var body: BaseMaterial3D = load("res://assets/Blake/Materials/blake.material").duplicate()
	ResourceSaver.save(body, "res://assets/Blake/Materials/blake.tres")
	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.13, 0.13, 0.12)
	gun.metallic = 0.6
	gun.roughness = 0.45
	ResourceSaver.save(gun, "res://assets/Blake/Materials/gun.tres")
	# Resave so the meshes use the current surface format; the gun material
	# fails to load (missing texture) and drops out, soldier.gd sets gun.tres.
	var path := "res://assets/Blake/blake.tscn"
	ResourceSaver.save(load(path), path)
	var text := FileAccess.get_file_as_string(path).replace("Materials/blake.material", "Materials/blake.tres")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("Blake: text materials, scene resaved")


const PSX_SRC := "res://assets/psx_characters/source/"
const PSX_OUT := "res://assets/psx_characters/"


func _psx() -> void:
	if not DirAccess.dir_exists_absolute(PSX_SRC):
		return
	for file in DirAccess.get_files_at(PSX_SRC):
		if not file.ends_with(".fbx"):
			continue
		var name := file.get_basename()
		var src: Node = load(PSX_SRC + file).instantiate()
		var src_skel: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
		var src_mesh: MeshInstance3D = src_skel.find_children("*", "MeshInstance3D", true, false)[0]
		var root := Node3D.new()
		root.name = name
		var skel := src_skel.duplicate() as Skeleton3D
		for child in skel.get_children():
			skel.remove_child(child)
			child.free()
		skel.name = "GeneralSkeleton"
		root.add_child(skel)
		skel.owner = root
		skel.unique_name_in_owner = true
		var mi := MeshInstance3D.new()
		mi.name = "Body"
		mi.mesh = src_mesh.mesh
		mi.skin = src_mesh.skin
		mi.transform = src_mesh.transform
		skel.add_child(mi)
		mi.owner = root
		mi.skeleton = NodePath("..")
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(PSX_SRC + name + ".png")
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.roughness = 0.9
		mi.material_override = mat
		var packed := PackedScene.new()
		packed.pack(root)
		var path := PSX_OUT + name + ".scn"
		ResourceSaver.save(packed, path)
		print("%s -> %s" % [file, path])
		root.free()
		src.free()
