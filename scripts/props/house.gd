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
## Hit points of one wall section. Grenades crack plaster, rockets and FPV
## drones go through anything. Lose two sections and the roof comes down.
const WALL_HP := {Walls.PLASTER: 220.0, Walls.BRICK: 320.0}
const ROOF_HP := 300.0
const WALLS_BEFORE_COLLAPSE := 2

var _walls_broken := 0
var _roof_parts: Array[Node] = []


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	_walls_broken = 0
	_roof_parts.clear()
	var w := width
	var d := depth
	var h := HEIGHT
	var t := THICK
	var mat := "brick" if walls == Walls.BRICK else "plaster"
	var side_w := (w - DOOR) / 2.0

	# Wooden floor, low enough to step onto.
	PropBuilder.box(self, Vector3(0, 0.05, 0), Vector3(w - t, 0.1, d - t), "planks")
	# Front wall with a door gap and a lintel high enough to walk under.
	var left := _wall(Vector3(-(DOOR / 2.0 + side_w / 2.0), h / 2.0, d / 2.0), Vector3(side_w, h, t), mat)
	var right := _wall(Vector3(DOOR / 2.0 + side_w / 2.0, h / 2.0, d / 2.0), Vector3(side_w, h, t), mat)
	_wall(Vector3(0, h - 0.2, d / 2.0), Vector3(DOOR, 0.4, t), mat)
	# Door frame.
	for side: Array in [[left, -DOOR / 2.0 - 0.05], [right, DOOR / 2.0 + 0.05]]:
		_trim(side[0], Vector3(side[1], (h - 0.4) / 2.0, d / 2.0 + 0.12), Vector3(0.12, h - 0.4, 0.08))
	# Back wall: shot through on damaged houses.
	if damaged:
		_wall(Vector3(-w / 4.0, h / 2.0, -d / 2.0), Vector3(w / 2.0, h, t), mat)
		_wall(Vector3(w / 4.0, 0.6, -d / 2.0), Vector3(w / 2.0, 1.2, t), mat)
	else:
		_wall(Vector3(-w / 4.0, h / 2.0, -d / 2.0), Vector3(w / 2.0, h, t), mat)
		_wall(Vector3(w / 4.0, h / 2.0, -d / 2.0), Vector3(w / 2.0, h, t), mat)
	# Side walls with a window, a sill and open shutters.
	for sx: float in [-w / 2.0, w / 2.0]:
		var back := _wall(Vector3(sx, h / 2.0, -d / 4.0 - 0.4), Vector3(t, h, d / 2.0 - 0.8), mat)
		var front := _wall(Vector3(sx, h / 2.0, d / 4.0 + 0.4), Vector3(t, h, d / 2.0 - 0.8), mat)
		var below := _wall(Vector3(sx, 0.5, 0), Vector3(t, 1.0, 1.6), mat)
		_wall(Vector3(sx, h - 0.4, 0), Vector3(t, 0.8, 1.6), mat)
		var out := signf(sx) * 0.2
		_trim(below, Vector3(sx + out, 1.02, 0), Vector3(0.12, 0.06, 1.8))
		if not damaged:
			_trim(back, Vector3(sx + out, 1.6, -1.15), Vector3(0.05, 1.2, 0.7))
			_trim(front, Vector3(sx + out, 1.6, 1.15), Vector3(0.05, 1.2, 0.7))

	if damaged:
		_ruin(w, d, h)
	else:
		_roof(w, d, h)


func _roof(w: float, d: float, h: float) -> void:
	# Ceiling, so the inside is in shade.
	_roof_parts.append(PropBuilder.box(self, Vector3(0, h + 0.05, 0), Vector3(w, 0.1, d), "planks"))
	# Pitched roof; the ridge runs along the width, gables face the side walls.
	var prism := PrismMesh.new()
	prism.size = Vector3(d + 0.8, ROOF_HEIGHT, w + 0.6)
	_roof_parts.append(PropBuilder.add(self, Vector3(0, h + 0.1 + ROOF_HEIGHT / 2.0, 0), prism, "roof_tiles",
			Vector3(0, PI / 2.0, 0), prism.create_convex_shape()))
	_roof_parts.append(PropBuilder.box(self, Vector3(w * 0.25, h + ROOF_HEIGHT * 0.8, -d * 0.15), Vector3(0.6, 1.6, 0.6), "brick"))
	for part in _roof_parts:
		Destruction.make_breakable(part, ROOF_HP)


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


## A breakable wall section.
func _wall(pos: Vector3, size: Vector3, mat: String) -> Node3D:
	var body := PropBuilder.box(self, pos, size, mat)
	Destruction.make_breakable(body, WALL_HP[walls])
	body.set_meta("on_break", _on_wall_broken)
	return body


## Wooden trim (frames, sills, shutters) that belongs to a wall and goes with it.
func _trim(wall: Node3D, pos: Vector3, size: Vector3) -> void:
	PropBuilder.box(wall, pos - wall.position, size, "planks", Vector3.ZERO, false)


func _on_wall_broken() -> void:
	_walls_broken += 1
	if _walls_broken < WALLS_BEFORE_COLLAPSE:
		return
	for part in _roof_parts:
		if is_instance_valid(part) and part is StaticBody3D:
			Destruction.shatter(part as StaticBody3D, part.global_position + Vector3.UP * 2.0)
	_roof_parts.clear()
