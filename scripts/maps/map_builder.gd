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
