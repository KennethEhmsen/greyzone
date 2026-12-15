class_name PracticeTarget
extends StaticBody3D
## A training-range target. PLATE is a man-sized steel silhouette on a post
## that falls back when hit and stands up again after `reset_time` (0: stays
## down). HULK is an old car body for blasts (launcher, drone, grenade):
## it takes `health` worth of damage, burns, and stays burnt.
## Every hit is counted with how it was made (aimed, which gun, blast or not)
## so the training mission can check you did what it asked.

signal hit(info: Dictionary)
signal knocked_down

enum Kind { PLATE, HULK }

@export var kind := Kind.PLATE
@export var health := 60.0
@export var reset_time := 0.0
@export var colour := Color(0.42, 0.45, 0.33)

var is_down := false
var hits := 0
var last_hit := {}
var _pivot: Node3D
var _up_in := 0.0
var _hp := 0.0


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("practice_target")
	set_meta("metal", true)
	_hp = health
	_build()


func _mat(c: Color, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, shape := true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if shape:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos
		add_child(cs)   # stays put; a fallen plate just turns its shapes off


func _build() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	if kind == Kind.PLATE:
		var steel := _mat(colour, 0.5)
		_box(_pivot, Vector3(0.5, 0.9, 0.05), Vector3(0, 0.75, 0), steel)      # body
		_box(_pivot, Vector3(0.26, 0.3, 0.05), Vector3(0, 1.38, 0), steel)     # head
		_box(_pivot, Vector3(0.5, 0.06, 0.06), Vector3(0, 1.0, 0.03), _mat(Color(0.85, 0.82, 0.7)), false)   # paint band
		var post := _mat(Color(0.3, 0.28, 0.24), 0.9)
		_box(self, Vector3(0.08, 0.3, 0.08), Vector3(0, 0.15, -0.08), post, false)
		_box(self, Vector3(0.7, 0.08, 0.4), Vector3(0, 0.04, 0), post, false)
	else:
		var rust := _mat(colour.darkened(0.2), 0.95)
		_box(_pivot, Vector3(1.8, 0.9, 4.2), Vector3(0, 0.75, 0), rust)
		_box(_pivot, Vector3(1.6, 0.6, 2.0), Vector3(0, 1.5, -0.2), rust)
		var tyre := _mat(Color(0.08, 0.08, 0.08), 1.0)
		for x in [-0.85, 0.85]:
			for z in [-1.3, 1.3]:
				_box(_pivot, Vector3(0.25, 0.6, 0.6), Vector3(x, 0.3, z), tyre, false)
		# A painted white cross so it's easy to point people at.
		var paint := _mat(Color(0.9, 0.9, 0.85))
		_box(_pivot, Vector3(1.62, 0.12, 1.2), Vector3(0, 1.81, -0.2), paint, false)
		_box(_pivot, Vector3(0.3, 0.12, 1.9), Vector3(0, 1.81, -0.2), paint, false)


func damage(amount: float, source: Node = null) -> void:
	if is_down or amount <= 0.0:
		return
	var p := source as Player
	if p == null:
		p = get_tree().get_first_node_in_group("player") as Player
	last_hit = {
		"amount": amount,
		"aimed": p != null and p.optic == Player.Optic.SCOPE,
		"slot": p.slot if p else -1,
		"position": global_position,
	}
	hits += 1
	hit.emit(last_hit)
	if kind == Kind.PLATE:
		Sounds.play_3d(self, Sounds.IMPACT_METAL, global_position + Vector3.UP, 2.0)
		_fall()
		return
	_hp -= amount
	if _hp <= 0.0:
		is_down = true
		for mi in _pivot.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _mat(Color(0.07, 0.065, 0.06), 1.0)
		Effects.burn(self, Vector3(0, 1.0, 0), 1.0, 30.0)
		knocked_down.emit()


func _fall() -> void:
	is_down = true
	knocked_down.emit()
	var t := create_tween()
	t.tween_property(_pivot, "rotation:x", deg_to_rad(-85.0), 0.18)
	for cs in get_children():
		if cs is CollisionShape3D:
			(cs as CollisionShape3D).disabled = true
	if reset_time > 0.0:
		_up_in = reset_time


## Stands it up again (the training mission resets a lane).
func stand_up() -> void:
	if kind != Kind.PLATE:
		return
	is_down = false
	_up_in = 0.0
	var t := create_tween()
	t.tween_property(_pivot, "rotation:x", 0.0, 0.3)
	for cs in get_children():
		if cs is CollisionShape3D:
			(cs as CollisionShape3D).disabled = false


func _process(delta: float) -> void:
	if _up_in > 0.0:
		_up_in -= delta
		if _up_in <= 0.0:
			stand_up()


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (1.0 if kind == Kind.PLATE else 1.2)
