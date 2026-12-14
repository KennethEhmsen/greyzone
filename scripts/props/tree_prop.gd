@tool
class_name TreeProp
extends Node3D
## A tree: a solid trunk you can take cover behind and a canopy bullets pass
## through. Pick a kind and height in the Inspector; the seed varies the shape.

enum Kind { BROADLEAF, PINE, DEAD }

@export var kind := Kind.BROADLEAF:
	set(v):
		kind = v
		_rebuild()
@export_range(3.0, 14.0, 0.1) var height := 6.5:
	set(v):
		height = v
		_rebuild()
@export var shape_seed := 1:
	set(v):
		shape_seed = v
		_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var h := height
	var trunk_r := 0.12 + h * 0.025
	var trunk := PropBuilder.cylinder(self, Vector3(0, h / 2.0, 0), trunk_r * 0.6, trunk_r, h, "bark", Vector3.ZERO, true, 8)
	Destruction.make_breakable(trunk, 60.0 + h * 15.0)
	trunk.set_meta("on_break", _on_trunk_broken)
	match kind:
		Kind.BROADLEAF:
			var r := h * 0.28
			PropBuilder.sphere(self, Vector3(0, h * 0.95, 0), r, r * 1.6, "leaves")
			for i in 4:
				var a := TAU * i / 4.0 + rng.randf_range(-0.4, 0.4)
				var off := Vector3(cos(a), 0, sin(a)) * r * 0.7 + Vector3(0, rng.randf_range(-0.6, 0.3) * r, 0)
				var rr := r * rng.randf_range(0.6, 0.85)
				PropBuilder.sphere(self, Vector3(0, h * 0.9, 0) + off, rr, rr * 1.5, "leaves")
		Kind.PINE:
			for i in 4:
				var y := h * (0.35 + 0.2 * i)
				var r := h * (0.24 - 0.045 * i)
				PropBuilder.cylinder(self, Vector3(0, y, 0), 0.0, r, h * 0.32, "leaves", Vector3(0, rng.randf() * TAU, 0), false, 9)
		Kind.DEAD:
			for i in 3:
				var a := TAU * i / 3.0 + rng.randf_range(-0.5, 0.5)
				var len := h * rng.randf_range(0.25, 0.4)
				var tilt := rng.randf_range(0.6, 1.0)
				var dir := Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))
				var base := Vector3(0, h * rng.randf_range(0.55, 0.85), 0)
				var branch := PropBuilder.cylinder(self, base + dir * len / 2.0, trunk_r * 0.2, trunk_r * 0.45, len,
						"bark", Vector3.ZERO, false, 6)
				branch.basis = Basis(Quaternion(Vector3.UP, dir))


## A blast that snaps the trunk leaves a splintered stump.
func _on_trunk_broken() -> void:
	for child in get_children():
		if child.owner == null and not child.is_queued_for_deletion():
			child.queue_free()
	if is_inside_tree():
		var stump := PropBuilder.cylinder(self, Vector3(0, 0.4, 0), 0.12 + height * 0.02, 0.12 + height * 0.025, 0.8, "bark", Vector3.ZERO, true, 8)
		stump.rotation.z = 0.05
