@tool
class_name RiverBridge
extends Node3D
## The concrete road bridge on the forest road: ramps up from each bank onto
## a flat span over two piers, with low parapets. It sits where RiverLayout
## puts the road across the river, wherever this node is placed.
## blow() drops the middle span into the river (Mission 14's charges).

signal destroyed

const WIDTH := 7.0
const DECK := 0.5          ## slab thickness
const PARAPET := 0.9
const PIER_GAP := 7.0      ## piers this far either side of the river's centre
const REACH := 21.0        ## ends this far either side

## A generated map's spec to follow instead of RiverLayout ("" = the river map).
@export var spec_id := ""

var is_destroyed := false
var span_mid := Vector3.ZERO   ## middle of the span, on the deck (world)
var _span: Node3D
var _concrete: StandardMaterial3D
var _dark: StandardMaterial3D


func _ready() -> void:
	add_to_group("bridge")
	_concrete = StandardMaterial3D.new()
	_concrete.albedo_color = Color(0.55, 0.55, 0.52)
	_concrete.roughness = 0.95
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color(0.2, 0.19, 0.18)
	_dark.roughness = 1.0
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var spec := MapSpec.load_spec(spec_id) if spec_id != "" else null
	var hills := RiverLayout.noise()
	var x := spec.bridge_x if spec else RiverLayout.BRIDGE_X
	var rz := spec.river_z(x) if spec else RiverLayout.river_z(x)
	var z_s := rz + REACH
	var z_n := rz - REACH
	var h_s := spec.height(x, z_s) if spec else RiverLayout.height(x, z_s, hills)
	var h_n := spec.height(x, z_n) if spec else RiverLayout.height(x, z_n, hills)
	var deck := maxf(spec.bridge_deck if spec else RiverLayout.BRIDGE_DECK, maxf(h_s, h_n) + 0.2)
	var s_end := Vector3(x, h_s - 0.1, z_s)
	var s_pier := Vector3(x, deck, rz + PIER_GAP)
	var n_pier := Vector3(x, deck, rz - PIER_GAP)
	var n_end := Vector3(x, h_n - 0.1, z_n)
	span_mid = Vector3(x, deck, rz)
	_slab("SouthRamp", s_end, s_pier)
	_slab("NorthRamp", n_pier, n_end)
	_span = _slab("Span", s_pier, n_pier)
	for p: Vector3 in [s_pier, n_pier]:
		var top := p.y - DECK
		var bottom := (spec.river_bed if spec else RiverLayout.BED) - 0.5
		_box(self, "Pier", Vector3(WIDTH * 0.6, top - bottom, 1.4), Vector3(p.x, (top + bottom) / 2.0, p.z) - global_position, Vector3.ZERO, _dark, true)


## A tilted slab from a to b with parapets, as its own static body.
func _slab(slab_name: String, a: Vector3, b: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = slab_name
	body.set_meta("metal", false)
	add_child(body)
	var mid := (a + b) / 2.0
	var length := a.distance_to(b) + 0.3
	var pitch := atan2(b.y - a.y, -(b.z - a.z))   # rising towards -Z is positive pitch
	var rot := Vector3(pitch, 0, 0)
	var down := Basis.from_euler(rot) * Vector3(0, -DECK / 2.0, 0)
	_box(body, "Deck", Vector3(WIDTH, DECK, length), mid + down - global_position, rot, _concrete, true)
	for side in [-1.0, 1.0]:
		var up := Basis.from_euler(rot) * Vector3(side * (WIDTH / 2.0 - 0.15), PARAPET / 2.0, 0)
		_box(body, "Parapet", Vector3(0.3, PARAPET, length), mid + up - global_position, rot, _concrete, true)
	return body


func _box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, rot: Vector3, mat: Material, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos   # relative to this node
	mi.rotation = rot
	parent.add_child(mi)
	if solid:
		var target: Node3D = parent
		if not parent is StaticBody3D:
			target = StaticBody3D.new()
			target.name = box_name + "Body"
			parent.add_child(target)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		col.position = mi.position
		col.rotation = rot
		target.add_child(col)


## The charges go off: the middle span breaks in two and drops into the river.
func blow() -> void:
	if is_destroyed:
		return
	is_destroyed = true
	var world := get_parent() as Node3D
	if _span:
		_span.queue_free()
		_span = null
	var rz := span_mid.z
	var bx := span_mid.x
	var bed := MapSpec.load_spec(spec_id).river_bed if spec_id != "" else RiverLayout.BED
	for side in [-1.0, 1.0]:
		# Each half hangs from its pier and slopes down into the water.
		var hinge := Vector3(bx, span_mid.y, rz + side * PIER_GAP)
		var tip := Vector3(bx + side * 0.8, bed + 0.6, rz + side * 0.8)
		var body := StaticBody3D.new()
		body.name = "Broken"
		add_child(body)
		var mid := (hinge + tip) / 2.0
		var length := hinge.distance_to(tip)
		var rot := Vector3(atan2(tip.y - hinge.y, -(tip.z - hinge.z)), side * 0.06, side * 0.12)
		_box(body, "Rubble", Vector3(WIDTH, DECK, length), mid - global_position, rot, _dark, true)
	if world and is_inside_tree():
		Effects.explode(world, span_mid + Vector3.UP * 0.5, 9.0, 200.0, self, 400.0)
		Effects.burn(self, span_mid - global_position + Vector3(0, -1.0, 2.0), 1.6, 60.0)
		var level := get_tree().get_first_node_in_group("level")
		if level and level.has_method("request_rebake"):
			level.request_rebake()
	destroyed.emit()
