class_name MountainSpec
extends MapSpec
## Shared parts of the mountain maps (Act 5): high ground shaped by
## ground_shape(), then levelled pads for buildings, trails and roads cut
## into the slopes at their own grade, and stone stair flights whose notch
## is cut into the ground so the steps sit on it. Steep ground is bare rock
## and the peaks carry snow (MapSpec.rock_slope / snow_line).
##
## Override ground_shape(), then add pads, trails and flights in _init().

## [Rect2 x/z, height, fade metres]: level ground (a town square, a yard).
var pads: Array = []
## [points (Vector3, y = the trail's own height), half width, bounds Rect2]:
## the ground follows the trail across its width and blends back outside.
var trails: Array = []
## [bottom Vector3, top Vector3, width]: stone steps (part "Stairs").
var flights: Array = []
## Above this the ground grows no trees.
var tree_line := 140.0


func _init() -> void:
	rock_slope = 1.05
	snow_line = 170.0


## The mountains before pads, trails and stairs are cut in.
func ground_shape(_x: float, _z: float) -> float:
	return 0.0


func height(x: float, z: float) -> float:
	var h := ground_shape(x, z)
	var p := Vector2(x, z)
	for pad: Array in pads:
		var r: Rect2 = pad[0]
		var fade: float = pad[2]
		if r.grow(fade).has_point(p):
			h = lerpf(h, pad[1], MapSpec.band(MapSpec.rect_distance(p, r), 0.0, fade))
	for t: Array in trails:
		if not (t[2] as Rect2).has_point(p):
			continue
		var hit := nearest(p, t[0])
		h = lerpf(h, hit.y, MapSpec.band(hit.x, t[1], 2.5))
	for f: Array in flights:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var hit := nearest(p, [a, b])
		if hit.x < f[2] / 2.0 + 1.5:
			# The notch: just under the steps, with a short steep side.
			h = minf(h, lerpf(hit.y - 0.3, h, smoothstep(f[2] / 2.0, f[2] / 2.0 + 1.5, hit.x)))
	return h


## A trail through `points` (x, own height, z), `half` metres either side.
func add_trail(points: Array, half := 2.0) -> void:
	var r := Rect2(points[0].x, points[0].z, 0, 0)
	for q: Vector3 in points:
		r = r.expand(Vector2(q.x, q.z))
	trails.append([points, half, r.grow(half + 3.0)])


## A trail whose height at each point is the bare ground's (plus `lift`),
## so it follows the slope but smooths it.
func add_path(points: Array, half := 2.0, lift := 0.0) -> void:
	var pts: Array = []
	for q: Vector2 in points:
		pts.append(Vector3(q.x, ground_shape(q.x, q.y) + lift, q.y))
	add_trail(pts, half)


## (distance, height) from p to the polyline of Vector3s, the height read
## off the line where it is nearest.
static func nearest(p: Vector2, points: Array) -> Vector2:
	var best := INF
	var y := 0.0
	for i in points.size() - 1:
		var a3: Vector3 = points[i]
		var b3: Vector3 = points[i + 1]
		var a := Vector2(a3.x, a3.z)
		var ab := Vector2(b3.x, b3.z) - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
			y = lerpf(a3.y, b3.y, t)
	return Vector2(best, y)


## Trees thin out on steep ground and stop at the tree line.
func mountain_trees(x: float, z: float, base := 0.6) -> float:
	var h := height(x, z)
	if h > tree_line:
		return 0.0
	var slope := absf(height(x + 1.5, z) - h) + absf(height(x, z + 1.5) - h)
	return base * (1.0 - smoothstep(0.9, 1.5, slope / 1.5)) * (1.0 - smoothstep(tree_line - 40.0, tree_line, h))


## The stair flights as boxes (call from structures()).
func flight_boxes() -> Array:
	var out: Array = []
	for f: Array in flights:
		stairs(out, f[0], f[1], f[2])
	return out


# --- box helpers for structures() ------------------------------------------------

## A box as structures() wants it.
static func bx(centre: Vector3, size: Vector3, mat := "concrete", basis := Basis.IDENTITY) -> Array:
	return [centre, size, mat, basis]


## Stone steps from `a` (bottom) up to `b` (top), each step a block down to
## below the bottom so there are no gaps, with a low wall either side.
static func stairs(out: Array, a: Vector3, b: Vector3, width := 2.4, mat := "paving", walls := true) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var run_len := flat.length()
	var n := maxi(1, ceili((b.y - a.y) / 0.22))
	var rise := (b.y - a.y) / n
	var run := run_len / n
	var dir := flat / run_len
	var basis := Basis(Vector3.UP, atan2(-dir.x, -dir.z))
	var base := a.y - 0.6
	for i in n:
		var top := a.y + rise * (i + 1)
		var c := a + dir * (run * (i + 0.5))
		out.append(bx(Vector3(c.x, (top + base) / 2.0, c.z), Vector3(width, top - base, run + 0.02), mat, basis))
		if walls:
			for s: float in [-1.0, 1.0]:
				var side := basis * Vector3(s * (width / 2.0 + 0.15), 0, 0)
				out.append(bx(Vector3(c.x, (top + 0.9 + base) / 2.0, c.z) + side, Vector3(0.3, top + 0.9 - base, run + 0.02), "concrete", basis))


## A wall from `a` to `b` (x/z), from `bottom` up to `top`.
static func wall_box(out: Array, a: Vector3, b: Vector3, bottom: float, top: float, thick := 0.6, mat := "concrete") -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var basis := Basis(Vector3.UP, atan2(-flat.x, -flat.z))
	var mid := (a + b) / 2.0
	out.append(bx(Vector3(mid.x, (top + bottom) / 2.0, mid.z), Vector3(thick, top - bottom, flat.length()), mat, basis))


## A slab from `a` to `b` (its top surface on the line), `width` wide.
static func slab(out: Array, a: Vector3, b: Vector3, width: float, thick := 0.5, mat := "concrete") -> void:
	var d := b - a
	var flat := Vector2(d.x, d.z).length()
	var basis := Basis(Vector3.UP, atan2(-d.x, -d.z)) * Basis(Vector3.RIGHT, atan2(d.y, flat))
	var mid := (a + b) / 2.0 + basis * Vector3(0, -thick / 2.0, 0)
	out.append(bx(mid, Vector3(width, thick, d.length() + 0.05), mat, basis))
