class_name MapBuilder
extends RefCounted
## What a MapSpec's build() uses to put props into a generated map (run by
## tools/build_maps.gd). Every prop sits on the spec's ground at its x/z and
## is owned by the scene root, so it's saved with the scene.

const HOUSE := preload("res://scenes/props/house.tscn")
const SANDBAGS := preload("res://scenes/props/sandbag_wall.tscn")
const CRATE := preload("res://scenes/props/ammo_crate.tscn")
const FENCE := preload("res://scenes/props/fence.tscn")
const HAY := preload("res://scenes/props/hay_bale.tscn")
const TRENCH := preload("res://scenes/props/trench_segment.tscn")
const WRECK := preload("res://scenes/props/wreck.tscn")
const TANK_WRECK := preload("res://scenes/props/tank_wreck.tscn")
const TREE := preload("res://scenes/props/tree.tscn")

var root: Node3D
var spec: MapSpec


func _init(scene_root: Node3D, map_spec: MapSpec) -> void:
	root = scene_root
	spec = map_spec


## A named group node (props inside it rebake as one navigation tile area).
func group(group_name: String) -> Node3D:
	var g := root.get_node_or_null(group_name) as Node3D
	if g == null:
		g = Node3D.new()
		g.name = group_name
		g.set_meta("container", true)
		add(root, g)
	return g


func add(parent: Node, n: Node) -> Node:
	parent.add_child(n, true)
	n.owner = root
	return n


func ground(x: float, z: float) -> float:
	return spec.height(x, z)


## Puts `prop` on the ground at x/z, turned `yaw`.
func place(parent: Node, prop: Node3D, at: Vector3, yaw := 0.0, lift := 0.0) -> Node3D:
	prop.position = Vector3(at.x, ground(at.x, at.z) + lift, at.z)
	prop.rotation.y = yaw
	return add(parent, prop) as Node3D


## Puts `prop` at `at` exactly (inside a tunnel, on a ledge), turned `yaw`.
func place_at(parent: Node, prop: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	prop.position = at
	prop.rotation.y = yaw
	return add(parent, prop) as Node3D


func house(parent: Node, at: Vector3, yaw: float, w := 8.0, d := 6.0, damaged := false, walls := 0) -> Node3D:
	var h: Node3D = HOUSE.instantiate()
	h.set("width", w)
	h.set("depth", d)
	h.set("damaged", damaged)
	h.set("walls", walls)
	return place(parent, h, at, yaw)


## A straight trench from `a` to `b` (x/z), in segments of up to 18 m.
func trench(parent: Node, a: Vector3, b: Vector3, sandbags := true) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var length := flat.length()
	var n := maxi(1, ceili(length / 18.0))
	var yaw := atan2(-flat.x, -flat.z) + PI / 2.0
	for i in n:
		var t: Node3D = TRENCH.instantiate()
		t.set("length", length / n)
		t.set("sandbags", sandbags)
		place(parent, t, a + flat * ((i + 0.5) / n), yaw)


## A row of `count` copies of `scene` from `a` towards `b`.
func row(parent: Node, scene: PackedScene, a: Vector3, b: Vector3, count: int, yaw_offset := 0.0) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var yaw := atan2(-flat.x, -flat.z) + PI / 2.0 + yaw_offset
	for i in count:
		var t := 0.5 if count == 1 else float(i) / (count - 1)
		place(parent, scene.instantiate(), a + flat * t, yaw)


func sandbags(parent: Node, at: Vector3, yaw := 0.0) -> Node3D:
	return place(parent, SANDBAGS.instantiate(), at, yaw)


func crate(parent: Node, at: Vector3, yaw := 0.0) -> Node3D:
	return place(parent, CRATE.instantiate(), at, yaw)


func hay(parent: Node, at: Vector3, yaw := 0.0) -> Node3D:
	return place(parent, HAY.instantiate(), at, yaw)


func wreck(parent: Node, at: Vector3, yaw := 0.0) -> Node3D:
	return place(parent, WRECK.instantiate(), at, yaw)


func tank_wreck(parent: Node, at: Vector3, yaw := 0.0, burned := true) -> Node3D:
	var t: Node3D = TANK_WRECK.instantiate()
	t.set("burned", burned)
	return place(parent, t, at, yaw)


## A broadleaf (or juniper) tree you can hide behind and blow over.
func tree(parent: Node, at: Vector3, tree_height := 7.0, kind := 0, shape_seed := 1) -> Node3D:
	var t: Node3D = TREE.instantiate()
	t.set("kind", kind)
	t.set("height", tree_height)
	t.set("shape_seed", shape_seed)
	return place(parent, t, at, randf() * TAU)


## A multi-storey block (CityBuilding) with its front facing +Z turned by yaw.
func block(parent: Node, at: Vector3, yaw: float, w: float, d: float, floors: int, style := 0, damage := 0.0, block_seed := 1) -> Node3D:
	var b := CityBuilding.new()
	b.width = w
	b.depth = d
	b.floors = floors
	b.style = style
	b.damage = damage
	b.seed = block_seed
	return place(parent, b, at, yaw)


## A named spot for the mission (Markers/<name>), on the ground.
func marker(spot_name: String, at: Vector3, lift := 0.1) -> Marker3D:
	var m := Marker3D.new()
	m.name = spot_name
	place(group_markers(), m, at, 0.0, lift)
	return m


## A named spot at its own height (inside a tunnel, on a ledge).
func marker_at(spot_name: String, at: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = spot_name
	m.position = at
	add(group_markers(), m)
	return m


func group_markers() -> Node3D:
	var g := root.get_node_or_null("Markers") as Node3D
	if g == null:
		g = Node3D.new()
		g.name = "Markers"
		add(root, g)
	return g


## A plain solid box (a wall, a culvert roof, a platform), with a material.
func box(parent: Node, at: Vector3, size: Vector3, yaw := 0.0, material: Material = null, lift := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position.y = size.y / 2.0
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position.y = size.y / 2.0
	if material:
		mi.material_override = material
	body.add_child(mi)
	place(parent, body, at, yaw, lift)
	col.owner = root
	mi.owner = root
	return body


var _materials := {}


## A plain matte material in `colour`, shared by every prop that asks for it.
func paint(colour: Color) -> StandardMaterial3D:
	if not _materials.has(colour):
		var m := StandardMaterial3D.new()
		m.albedo_color = colour
		m.roughness = 0.95
		_materials[colour] = m
	return _materials[colour]


## A row of `count` lock-up garages (3.2 m wide each) from `at`, doors
## facing +Z turned by `yaw`. Some doors hang open or are gone.
func garages(parent: Node, at: Vector3, count: int, yaw := 0.0, garage_seed := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = garage_seed
	var along := Vector3(cos(yaw), 0, -sin(yaw))
	var front := Vector3(sin(yaw), 0, cos(yaw))
	var concrete := paint(Color(0.55, 0.53, 0.5))
	for i in count:
		var c := at + along * (i * 3.2)
		box(parent, c, Vector3(3.1, 2.4, 6.0), yaw, concrete)
		var door := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(2.6, 2.0, 0.06)
		door.mesh = mesh
		var colours := [Color(0.25, 0.32, 0.22), Color(0.3, 0.2, 0.15), Color(0.22, 0.27, 0.35), Color(0.4, 0.38, 0.33)]
		door.material_override = paint(colours[rng.randi() % colours.size()])
		var open := rng.randf() < 0.25
		var p := c + front * 3.02
		door.position = Vector3(p.x, ground(p.x, p.z) + (2.15 if open else 1.0), p.z)
		door.rotation = Vector3(-PI / 2.0 if open else 0.0, yaw, 0.0)
		if rng.randf() > 0.1:
			add(parent, door)


## A low wall (yard walls, the clinic's fence base) from `a` to `b`.
func wall(parent: Node, a: Vector3, b: Vector3, height := 1.6, colour := Color(0.62, 0.6, 0.56)) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var yaw := atan2(-flat.x, -flat.z) + PI / 2.0
	var n := maxi(1, ceili(flat.length() / 12.0))
	for i in n:
		box(parent, a + flat * ((i + 0.5) / n), Vector3(flat.length() / n, height, 0.3), yaw, paint(colour))


## A straight track from `a` to `b`: two rails on timber sleepers. Drawn
## only (you walk over it); the sleepers are one MultiMesh.
func rails(parent: Node, a: Vector3, b: Vector3, gauge := 1.52) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var length := flat.length()
	var dir := flat / length
	var side := Vector3(-dir.z, 0, dir.x)
	var yaw := atan2(-dir.x, -dir.z)
	var steel := paint(Color(0.36, 0.3, 0.26))
	var n := maxi(1, ceili(length / 20.0))
	for i in n:
		var mid := a + flat * ((i + 0.5) / n)
		for s: float in [-0.5, 0.5]:
			var rail := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.08, 0.16, length / n + 0.02)
			rail.mesh = mesh
			rail.material_override = steel
			var p := mid + side * gauge * s
			rail.position = Vector3(p.x, ground(p.x, p.z) + 0.2, p.z)
			rail.rotation.y = yaw
			add(parent, rail)
	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(2.6, 0.12, 0.24)
	sleeper.material = paint(Color(0.27, 0.21, 0.16))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sleeper
	var count := int(length / 0.75)
	mm.instance_count = count
	for i in count:
		var p := a + dir * (i * 0.75 + 0.375)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, ground(p.x, p.z) + 0.06, p.z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add(parent, mmi)


## A goods wagon standing at `at` along `yaw` (0 = along x): kind 0 box
## wagon, 1 tank wagon, 2 flat wagon. Solid: cover from bullets.
func wagon(parent: Node, at: Vector3, yaw: float, length := 14.0, kind := 0) -> void:
	var colours := [Color(0.42, 0.24, 0.17), Color(0.2, 0.2, 0.21), Color(0.33, 0.3, 0.26)]
	var heights := [3.6, 3.2, 1.3]
	var body := box(parent, at, Vector3(length, heights[kind], 2.9), yaw, paint(colours[kind]), 0.0)
	body.set_meta("ground", 2)   # hollow underfoot
	if kind == 1:   # the tank's dome and walkway
		box(parent, at, Vector3(1.2, 0.6, 1.2), yaw, paint(colours[1]), heights[1])
