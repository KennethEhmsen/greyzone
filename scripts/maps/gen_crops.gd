@tool
class_name GenCrops
extends Node3D
## Sunflower fields on a generated map (MapSpec.crops): late-summer stalks
## with drooping heads, in rows, as MultiMesh tiles that fade out with
## distance. They hide you from sight but stop nothing.

const TILE := 48.0
const ROW := 1.5      ## metres between rows
const STEP := 1.1     ## metres between plants in a row
const VIEW_RANGE := 190.0

@export var spec_id := "":
	set(v):
		spec_id = v
		if is_inside_tree():
			_rebuild.call_deferred()

var plant_count := 0
static var _mesh: ArrayMesh


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	for c in get_children():
		c.free()
	plant_count = 0
	if spec_id == "":
		return
	var spec := MapSpec.load_spec(spec_id)
	if spec.crops.is_empty():
		return
	var terrain := get_parent().find_child("Terrain3D", true, false) if get_parent() else null
	var data: Object = terrain.get("data") if terrain else null
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var tiles := {}
	for r: Rect2 in spec.crops:
		var z := r.position.y
		while z < r.end.y:
			var x := r.position.x
			while x < r.end.x:
				var p := Vector2(x + rng.randf_range(-0.15, 0.15), z + rng.randf_range(-0.1, 0.1))
				x += STEP
				if spec.mud(p.x, p.y) > 0.35 or rng.randf() < 0.06:
					continue   # tracks through the field, gaps
				var pos := Vector3(p.x, spec.height(p.x, p.y), p.y)
				if data:
					var h: float = data.call("get_height", pos)
					if not is_nan(h):
						pos.y = h
				var key := Vector2i(floori(p.x / TILE), floori(p.y / TILE))
				if not tiles.has(key):
					tiles[key] = []
				var s := rng.randf_range(0.8, 1.15)
				# Heads all droop roughly the same way (east), as real ones do.
				var b := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)).scaled(Vector3(s, s * rng.randf_range(0.9, 1.1), s))
				tiles[key].append(Transform3D(b, pos - global_position))
				plant_count += 1
			z += ROW
	for key: Vector2i in tiles:
		var list: Array = tiles[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = plant_mesh()
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Crops_%d_%d" % [key.x, key.y]
		mmi.multimesh = mm
		mmi.visibility_range_end = VIEW_RANGE
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## One sunflower: a stalk with two leaves and a heavy, drooping head.
static func plant_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var stalk := SurfaceTool.new()
	stalk.begin(Mesh.PRIMITIVE_TRIANGLES)
	stalk.set_color(Color(0.36, 0.42, 0.16))
	_prism(stalk, Vector3.ZERO, Vector3(0.12, 1.7, 0.0), 0.025, 4)
	stalk.set_color(Color(0.42, 0.45, 0.17))
	for leaf in [[0.6, 0.0], [1.05, PI]]:
		var y: float = leaf[0]
		var a: float = leaf[1]
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * 0.09
		var base := Vector3(0.04, y, 0)
		var tip := base + d * 0.32 + Vector3(0, -0.08, 0)
		var mid := base + d * 0.16 + Vector3(0, 0.03, 0)
		for t in [[base, mid + side, tip], [base, tip, mid - side]]:
			for v: Vector3 in t:
				stalk.add_vertex(v)
	stalk.generate_normals()
	var head := SurfaceTool.new()
	head.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := Vector3(0.2, 1.62, 0.0)
	var facing := Vector3(1.0, -0.55, 0.0).normalized()   # drooping east and down
	var u := facing.cross(Vector3.FORWARD).normalized()
	var v := facing.cross(u).normalized()
	var n := 6
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := centre + (u * cos(a0) + v * sin(a0)) * 0.15
		var p1 := centre + (u * cos(a1) + v * sin(a1)) * 0.15
		var q0 := centre + (u * cos(a0) + v * sin(a0)) * 0.24 - facing * 0.03
		var q1 := centre + (u * cos(a1) + v * sin(a1)) * 0.24 - facing * 0.03
		head.set_color(Color(0.22, 0.15, 0.08))   # the seed disc
		for w: Vector3 in [centre + facing * 0.02, p1, p0]:
			head.add_vertex(w)
		head.set_color(Color(0.78, 0.6, 0.12))    # withered yellow petals
		for w: Vector3 in [p0, p1, q1, p0, q1, q0]:
			head.add_vertex(w)
	head.generate_normals()
	_mesh = stalk.commit()
	head.commit(_mesh)
	for i in _mesh.get_surface_count():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.95
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mesh.surface_set_material(i, m)
	return _mesh


static func _prism(st: SurfaceTool, a: Vector3, b: Vector3, r: float, sides: int) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var o0 := Vector3(cos(a0), 0, sin(a0)) * r
		var o1 := Vector3(cos(a1), 0, sin(a1)) * r
		for w: Vector3 in [a + o0, b + o0, b + o1, a + o0, b + o1, a + o1]:
			st.add_vertex(w)
