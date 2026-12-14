class_name SignalMast
extends StaticBody3D
## A field radio post: a guyed antenna mast on a tripod, a transmitter case
## and a battery box. Drone teams fly from these (Mission 15), and a bigger
## one is the jammer in the signal box (Mission 18). Bullets, blasts and
## melee all count; `health` sets how much it takes. Built from simple shapes.

signal destroyed

@export var health := 90.0
@export var mast_height := 6.0
## A jammer hums and blinks red.
@export var jammer := false

var is_destroyed := false
var _mast: Node3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("signal_mast")
	set_meta("metal", true)
	_build()


func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = self, solid := true) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	if solid:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		col.position = pos
		add_child(col)


func _build() -> void:
	var olive := _mat(Color(0.25, 0.28, 0.2))
	var black := _mat(Color(0.08, 0.08, 0.08), 0.5)
	var steel := _mat(Color(0.45, 0.46, 0.44), 0.5)
	_box(Vector3(0.7, 0.45, 0.45), Vector3(0, 0.23, 0), olive)          # transmitter case
	_box(Vector3(0.5, 0.3, 0.35), Vector3(0.75, 0.15, 0.1), black)      # battery box
	_box(Vector3(0.45, 0.03, 0.32), Vector3(-0.1, 0.47, 0), black)      # laptop
	_mast = Node3D.new()
	_mast.position = Vector3(-0.9, 0, -0.4)
	add_child(_mast)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.04
	cyl.height = mast_height
	pole.mesh = cyl
	pole.position.y = mast_height / 2.0
	pole.material_override = steel
	_mast.add_child(pole)
	for i in 3:
		var a := i * TAU / 3.0
		var leg := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = 0.015
		lc.bottom_radius = 0.015
		lc.height = 1.3
		leg.mesh = lc
		leg.position = Vector3(cos(a) * 0.35, 0.55, sin(a) * 0.35)
		leg.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
		leg.material_override = steel
		_mast.add_child(leg)
	for i in (4 if jammer else 2):
		_box(Vector3(0.9 if jammer else 0.5, 0.04, 0.04), Vector3(0, mast_height * (0.7 + i * 0.08), 0), steel, _mast, false)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.15, 0.1) if jammer else Color(0.3, 1.0, 0.3)
	_light.light_energy = 0.8
	_light.omni_range = 3.0
	_light.position = Vector3(-0.9, mast_height + 0.1, -0.4)
	add_child(_light)


func _process(_delta: float) -> void:
	if _light and not is_destroyed:
		_light.visible = int(Time.get_ticks_msec() / 500) % 2 == 0


func damage(amount: float, _source: Node = null) -> void:
	if is_destroyed:
		return
	health -= amount
	if health > 0.0:
		return
	is_destroyed = true
	remove_from_group("damageable")
	remove_from_group("signal_mast")
	_mast.rotation = Vector3(0.0, 0.0, deg_to_rad(80.0))   # the mast topples
	_light.visible = false
	var charred := _mat(Color(0.07, 0.065, 0.06), 1.0)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = charred
	Effects.burn(self, Vector3(0, 0.4, 0), 0.5, 40.0)
	Sounds.play_3d(get_parent() as Node3D, Sounds.BREAK_METAL, global_position, 0.0)
	destroyed.emit()


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 0.4
