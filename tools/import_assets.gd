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
	for file: String in MODELS:
		var scene: Node = load(SRC + file).instantiate()
		var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var mesh := _bake(mi.mesh, mi.transform)
		var path: String = OUT + MODELS[file] + ".res"
		ResourceSaver.save(mesh, path)
		print("%s: %d surfaces, %.2f m tall -> %s" % [file, mesh.get_surface_count(), mesh.get_aabb().size.y, path])
		scene.free()
	_blake()
	quit()


## Bakes the node transform (scale 100, Z-up) into the vertices and sits the
## model on y = 0.
func _bake(src: Mesh, xform: Transform3D) -> ArrayMesh:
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
	for i in surfaces.size():
		var arrays: Array = surfaces[i]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts.size():
			verts[v].y -= min_y
		arrays[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var name: String = (src as ArrayMesh).surface_get_name(i) if src is ArrayMesh else ""
		out.surface_set_name(i, name)
		out.surface_set_material(i, _material(SURFACE_TEXTURES.get(name, "Plant1.png")))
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
