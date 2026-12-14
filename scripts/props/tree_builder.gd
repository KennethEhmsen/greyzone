class_name TreeBuilder
extends RefCounted
## Grows broadleaf tree meshes in code: a slightly crooked trunk that forks
## into limbs and twigs, with crossed leaf cards (assets/textures/
## leaf_cluster.png) clumped round the branch ends. Built once per variant at
## REF_HEIGHT metres and shared by every tree of that variant; TreeProp scales
## it to the height it wants.
## Surface 0 is bark, surface 1 leaves (assets/shaders/leaves.gdshader).

const REF_HEIGHT := 8.0
const VARIANTS := 6
const SIDES := 6

static var _cache := {}   # variant -> ArrayMesh
static var _leaf_material: ShaderMaterial


static func broadleaf(variant: int) -> ArrayMesh:
	variant = posmod(variant, VARIANTS)
	if not _cache.has(variant):
		_cache[variant] = _grow(variant)
	return _cache[variant]


static func leaf_material() -> ShaderMaterial:
	if _leaf_material == null:
		_leaf_material = ShaderMaterial.new()
		_leaf_material.shader = preload("res://assets/shaders/leaves.gdshader")
		_leaf_material.set_shader_parameter("leaf_texture", preload("res://assets/textures/leaf_cluster.png"))
	return _leaf_material


static func _grow(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + variant * 7919
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := REF_HEIGHT
	var crown_centre := Vector3(0, h * 0.68, 0)
	var crown := Vector3(h * rng.randf_range(0.3, 0.4), h * 0.28, h * rng.randf_range(0.3, 0.4))

	# Trunk: up to where it forks, leaning a little.
	var fork := h * rng.randf_range(0.38, 0.5)
	var lean := Vector3(rng.randf_range(-0.06, 0.06), 1, rng.randf_range(-0.06, 0.06)).normalized()
	var trunk_r := h * 0.032
	var trunk_top := _branch(bark, Vector3.ZERO, lean, fork, trunk_r * 1.25, trunk_r * 0.8, rng, 0.0, true)
	# Limbs out of the fork, each with a few twigs, leaf clumps along and at the ends.
	var limbs := rng.randi_range(4, 6)
	for i in limbs:
		var yaw := TAU * i / limbs + rng.randf_range(-0.35, 0.35)
		var up := rng.randf_range(0.45, 0.85)
		var dir := Vector3(cos(yaw) * (1.0 - up), up, sin(yaw) * (1.0 - up)).normalized()
		var length := h * rng.randf_range(0.3, 0.42)
		var start := trunk_top + Vector3(0, rng.randf_range(-0.6, 0.4), 0)
		var end := _branch(bark, start, dir, length, trunk_r * 0.55, trunk_r * 0.2, rng, 0.3, false)
		_clump(leaves, end, crown_centre, crown, rng, h * rng.randf_range(0.2, 0.26), 3)
		for j in rng.randi_range(2, 3):
			var at := start.lerp(end, rng.randf_range(0.35, 0.8))
			var twig_dir := (dir + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.1, 0.5), rng.randf_range(-0.8, 0.8))).normalized()
			var twig_end := _branch(bark, at, twig_dir, length * rng.randf_range(0.35, 0.55), trunk_r * 0.22, trunk_r * 0.08, rng, 0.6, false)
			_clump(leaves, twig_end, crown_centre, crown, rng, h * rng.randf_range(0.17, 0.22), 3)
	# A few clumps to fill the middle of the crown.
	for i in 6:
		var p := crown_centre + Vector3(rng.randf_range(-1, 1) * crown.x * 0.5, rng.randf_range(-0.3, 0.6) * crown.y, rng.randf_range(-1, 1) * crown.z * 0.5)
		_clump(leaves, p, crown_centre, crown, rng, h * 0.22, 2)

	var mesh := ArrayMesh.new()
	bark.generate_tangents()
	bark.commit(mesh)
	leaves.commit(mesh)
	mesh.surface_set_material(0, PropBuilder.material("bark"))
	mesh.surface_set_material(1, leaf_material())
	return mesh


## A tapered, slightly bent tube from `start` along `dir`. Returns its tip.
## `flex` is stored in COLOR.r (how much the wind moves it).
static func _branch(st: SurfaceTool, start: Vector3, dir: Vector3, length: float, r0: float, r1: float,
		rng: RandomNumberGenerator, flex: float, flare: bool) -> Vector3:
	const SEGS := 4
	var points: Array[Vector3] = [start]
	var d := dir
	for s in SEGS:
		d = (d + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.05, 0.1), rng.randf_range(-0.15, 0.15))).normalized()
		points.append(points[-1] + d * length / SEGS)
	var rings: Array = []
	for s in SEGS + 1:
		var t := float(s) / SEGS
		var r := lerpf(r0, r1, t)
		if flare and s == 0:
			r *= 1.5   # roots spreading at the base
		var along := (points[mini(s + 1, SEGS)] - points[maxi(s - 1, 0)]).normalized()
		var side := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
		var side2 := along.cross(side)
		var ring: Array = []
		for k in SIDES + 1:
			var a := TAU * k / SIDES
			var n := side * cos(a) + side2 * sin(a)
			ring.append([points[s] + n * r, n, Vector2(float(k) / SIDES, t * length * 0.5)])
		rings.append(ring)
	var c := Color(flex, 0, 0)
	for s in SEGS:
		for k in SIDES:
			var a: Array = rings[s][k]
			var b: Array = rings[s][k + 1]
			var e: Array = rings[s + 1][k]
			var f: Array = rings[s + 1][k + 1]
			for v in [a, e, b, b, e, f]:
				st.set_color(c)
				st.set_normal(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	return points[-1]


## `cards` crossed leaf cards of `size` metres round `at`. Their normals point
## away from the middle of the crown.
static func _clump(st: SurfaceTool, at: Vector3, centre: Vector3, crown: Vector3, rng: RandomNumberGenerator,
		size: float, cards: int) -> void:
	var out := ((at - centre) / crown).normalized()
	if out.is_zero_approx():
		out = Vector3.UP
	for i in cards:
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.9, 0.9)))
		var half := size * rng.randf_range(0.8, 1.15) / 2.0
		var corners := [Vector3(-half, -half, 0), Vector3(half, -half, 0), Vector3(half, half, 0), Vector3(-half, half, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var verts: Array[Vector3] = []
		var normals: Array[Vector3] = []
		for corner: Vector3 in corners:
			var p: Vector3 = at + basis * corner
			verts.append(p)
			normals.append(((p - centre) / crown).normalized().lerp(out, 0.3).normalized())
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(1, 0, 0))
			st.set_normal(normals[idx])
			st.set_uv(uvs[idx])
			st.add_vertex(verts[idx])
