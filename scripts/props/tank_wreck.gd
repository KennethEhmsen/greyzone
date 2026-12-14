@tool
class_name TankWreck
extends Node3D
## A knocked-out tank from Quaternius' tank pack (CC0): solid cover that no
## blast moves. Burned wrecks are charred dark with a scorch mark under them;
## set burned off for an abandoned one. Bullets ring off it like metal.

enum Kind { GREEN, TAN }

const MESHES := {
	Kind.GREEN: preload("res://assets/quaternius/meshes/tank_green.res"),
	Kind.TAN: preload("res://assets/quaternius/meshes/tank_tan.res"),
}

@export var kind := Kind.GREEN:
	set(v):
		kind = v
		_rebuild()
@export var burned := true:
	set(v):
		burned = v
		_rebuild()
## Turret knocked askew, in degrees (the whole model is one mesh, so this
## tilts the wreck a little instead, as if it slid into a crater).
@export_range(-12.0, 12.0, 0.5) var tilt := 0.0:
	set(v):
		tilt = v
		_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	var mesh: Mesh = MESHES[kind]
	var body := StaticBody3D.new()
	body.set_meta("metal", true)
	body.rotation.z = deg_to_rad(tilt)
	add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	body.add_child(mi)
	if burned:
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i) as BaseMaterial3D
			if src:
				var m := src.duplicate() as BaseMaterial3D
				m.albedo_color = src.albedo_color.darkened(0.72).lerp(Color(0.12, 0.1, 0.08), 0.3)
				m.roughness = 1.0
				mi.set_surface_override_material(i, m)
		var scorch := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 4.5
		disc.bottom_radius = 4.5
		disc.height = 0.02
		scorch.mesh = disc
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.05, 0.045, 0.04, 0.75)
		dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		scorch.material_override = dark
		scorch.position.y = 0.02
		add_child(scorch)
	# Collision: hull box plus a smaller box for the turret.
	var box := mesh.get_aabb()
	var hull := CollisionShape3D.new()
	var hull_shape := BoxShape3D.new()
	hull_shape.size = Vector3(box.size.x * 0.92, box.size.y * 0.6, box.size.z * 0.85)
	hull.shape = hull_shape
	hull.position = Vector3(box.get_center().x, box.size.y * 0.3, box.get_center().z + box.size.z * 0.05)
	body.add_child(hull)
	var turret := CollisionShape3D.new()
	var turret_shape := BoxShape3D.new()
	turret_shape.size = Vector3(box.size.x * 0.45, box.size.y * 0.4, box.size.z * 0.35)
	turret.shape = turret_shape
	turret.position = Vector3(box.get_center().x, box.size.y * 0.8, box.get_center().z)
	body.add_child(turret)
