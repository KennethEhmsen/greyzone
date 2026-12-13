@tool
class_name House
extends Node3D
## A village house you can walk into: door on the +Z side, a window in each
## side wall, a tiled pitched roof and a chimney. Damaged houses lose the roof,
## half the back wall and leave rubble and charred beams.
## Change the size and look in the Inspector; the model rebuilds in the editor.

enum Walls { PLASTER, BRICK }

@export_range(5.0, 14.0, 0.5) var width := 8.0:
	set(v):
		width = v
		_rebuild()
@export_range(5.0, 12.0, 0.5) var depth := 6.0:
	set(v):
		depth = v
		_rebuild()
@export var damaged := false:
	set(v):
		damaged = v
		_rebuild()
@export var walls := Walls.PLASTER:
	set(v):
		walls = v
		_rebuild()

const HEIGHT := 3.0
const THICK := 0.3
const DOOR := 1.8
const ROOF_HEIGHT := 1.8


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	var w := width
	var d := depth
	var h := HEIGHT
	var t := THICK
	var mat := "brick" if walls == Walls.BRICK else "plaster"
	var side_w := (w - DOOR) / 2.0

	# Wooden floor, low enough to step onto.
	PropBuilder.box(self, Vector3(0, 0.05, 0), Vector3(w - t, 0.1, d - t), "planks")
	# Front wall with a door gap and a lintel high enough to walk under.
	PropBuilder.box(self, Vector3(-(DOOR / 2.0 + side_w / 2.0), h / 2.0, d / 2.0), Vector3(side_w, h, t), mat)
	PropBuilder.box(self, Vector3(DOOR / 2.0 + side_w / 2.0, h / 2.0, d / 2.0), Vector3(side_w, h, t), mat)
	PropBuilder.box(self, Vector3(0, h - 0.2, d / 2.0), Vector3(DOOR, 0.4, t), mat)
	# Door frame.
	for sx: float in [-DOOR / 2.0 - 0.05, DOOR / 2.0 + 0.05]:
		PropBuilder.box(self, Vector3(sx, (h - 0.4) / 2.0, d / 2.0 + 0.12), Vector3(0.12, h - 0.4, 0.08), "planks", Vector3.ZERO, false)
	# Back wall: shot through on damaged houses.
	if damaged:
		PropBuilder.box(self, Vector3(-w / 4.0, h / 2.0, -d / 2.0), Vector3(w / 2.0, h, t), mat)
		PropBuilder.box(self, Vector3(w / 4.0, 0.6, -d / 2.0), Vector3(w / 2.0, 1.2, t), mat)
	else:
		PropBuilder.box(self, Vector3(0, h / 2.0, -d / 2.0), Vector3(w, h, t), mat)
	# Side walls with a window, a sill and open shutters.
	for sx: float in [-w / 2.0, w / 2.0]:
		PropBuilder.box(self, Vector3(sx, h / 2.0, -d / 4.0 - 0.4), Vector3(t, h, d / 2.0 - 0.8), mat)
		PropBuilder.box(self, Vector3(sx, h / 2.0, d / 4.0 + 0.4), Vector3(t, h, d / 2.0 - 0.8), mat)
		PropBuilder.box(self, Vector3(sx, 0.5, 0), Vector3(t, 1.0, 1.6), mat)
		PropBuilder.box(self, Vector3(sx, h - 0.4, 0), Vector3(t, 0.8, 1.6), mat)
		var out := signf(sx) * 0.2
		PropBuilder.box(self, Vector3(sx + out, 1.02, 0), Vector3(0.12, 0.06, 1.8), "planks", Vector3.ZERO, false)
		if not damaged:
			for sz: float in [-1.15, 1.15]:
				PropBuilder.box(self, Vector3(sx + out, 1.6, sz), Vector3(0.05, 1.2, 0.7), "planks", Vector3.ZERO, false)

	if damaged:
		_ruin(w, d, h)
	else:
		_roof(w, d, h)


func _roof(w: float, d: float, h: float) -> void:
	# Ceiling, so the inside is in shade.
	PropBuilder.box(self, Vector3(0, h + 0.05, 0), Vector3(w, 0.1, d), "planks")
	# Pitched roof; the ridge runs along the width, gables face the side walls.
	var prism := PrismMesh.new()
	prism.size = Vector3(d + 0.8, ROOF_HEIGHT, w + 0.6)
	PropBuilder.add(self, Vector3(0, h + 0.1 + ROOF_HEIGHT / 2.0, 0), prism, "roof_tiles",
			Vector3(0, PI / 2.0, 0), prism.create_convex_shape())
	PropBuilder.box(self, Vector3(w * 0.25, h + ROOF_HEIGHT * 0.8, -d * 0.15), Vector3(0.6, 1.6, 0.6), "brick")


func _ruin(w: float, d: float, h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2(w, d))
	# Rubble spilling out of the broken back wall.
	for i in 7:
		var p := Vector3(w / 4.0 + rng.randf_range(-1.5, 1.5), 0.15, -d / 2.0 + rng.randf_range(-1.2, 1.2))
		var s := Vector3(rng.randf_range(0.4, 0.9), rng.randf_range(0.15, 0.4), rng.randf_range(0.3, 0.7))
		PropBuilder.box(self, p, s, "brick" if walls == Walls.BRICK else "plaster",
				Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
	# Charred roof beams, some still resting on the walls.
	for i in 3:
		var z := -d / 2.0 + d * (i + 1) / 4.0
		var drop := rng.randf_range(0.0, 1.0)
		PropBuilder.box(self, Vector3(0, h - drop, z), Vector3(w * 0.95, 0.18, 0.18), "rust",
				Vector3(0, rng.randf_range(-0.1, 0.1), atan2(drop * 1.6, w) * (1 if i % 2 else -1)), false)
