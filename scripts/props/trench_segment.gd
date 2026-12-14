@tool
class_name TrenchSegment
extends Node3D
## A straight trench 2 m wide: an earth parapet topped with sandbags on the
## -Z (enemy) side, a lower parados behind, and plank revetments holding the
## walls. Crouch to drop below the parapet. Set the length in the Inspector.

@export_range(2.0, 60.0, 0.5) var length := 18.0:
	set(v):
		length = v
		_rebuild()
@export var sandbags := true:
	set(v):
		sandbags = v
		_rebuild()
## Width of an opening in the middle of the parados, where a communication
## trench joins from behind. 0 means no opening.
@export_range(0.0, 6.0, 0.1) var rear_opening := 0.0:
	set(v):
		rear_opening = v
		_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	var l := length
	PropBuilder.box(self, Vector3(0, 0.55, -1.6), Vector3(l, 1.1, 1.2), "mud")        # parapet
	if rear_opening > 0.0:
		var part := (l - rear_opening) / 2.0
		for sx: float in [-1.0, 1.0]:
			PropBuilder.box(self, Vector3(sx * (rear_opening + part) / 2.0, 0.5, 1.6), Vector3(part, 1.0, 1.2), "mud")
	else:
		PropBuilder.box(self, Vector3(0, 0.5, 1.6), Vector3(l, 1.0, 1.2), "mud")      # parados
	if sandbags:
		PropBuilder.box(self, Vector3(0, 1.22, -1.75), Vector3(l, 0.24, 0.8), "sandbag")
	# Plank revetments on the inner faces (visual only, the earth is the collider).
	PropBuilder.box(self, Vector3(0, 0.5, -0.98), Vector3(l, 1.0, 0.05), "planks", Vector3.ZERO, false)
	if rear_opening <= 0.0:
		PropBuilder.box(self, Vector3(0, 0.45, 0.98), Vector3(l, 0.9, 0.05), "planks", Vector3.ZERO, false)
	# Posts holding the revetments.
	var x := -l / 2.0 + 0.5
	while x < l / 2.0:
		for z: float in [-0.94, 0.94]:
			PropBuilder.box(self, Vector3(x, 0.5, z), Vector3(0.1, 1.0, 0.08), "planks", Vector3.ZERO, false)
		x += 2.0
