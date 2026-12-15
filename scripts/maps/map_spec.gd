class_name MapSpec
extends RefCounted
## One generated map: its ground (height and mud), its size, where you start,
## your home line, the named spots missions use, and the props. Each map has
## a spec in scripts/maps/specs/<id>.gd; tools/build_maps.gd turns it into
## res://terrain/maps/<id> (Terrain3D) and scenes/maps/<id>.tscn, whose root
## is a GenLevel. +Z is home, the enemy is towards -Z, like the farmland.
##
## Override height(), mud(), tree_density() and build().

const SPECS := "res://scripts/maps/specs/"

var id := ""
## The terrain square: world x/z of its north-west corner and its side in
## metres (a multiple of 256; 1 pixel = 1 m).
var origin := Vector2i(-384, -512)
var size := 768
## Where you start, and which way you face (yaw, 0 = towards -Z).
var start := Vector3.ZERO
var start_yaw := 0.0
## Your home line (x/z rectangle): "back to the trench" objectives.
var home := Rect2(-45, -3, 90, 7)
## The map screen's photo (square) and the aid post marker.
var map_area := Rect2(-170, -270, 340, 340)
var aid_post := Vector3(0, 0, 14)
## Where the navigation mesh goes (keep it to where the fighting is).
var nav_bounds := AABB(Vector3(-160, -6, -260), Vector3(320, 50, 320))
var nav_cell := 0.25   ## 0.25 or 0.5 only (see GenLevel: tiles join exactly)
var fog_density := 0.0025
## Woods: trees inside `woods_area` (thinned by tree_density()), more on the
## hills `woods_depth` around it.
var woods_area := Rect2()
var woods_trees := 0
var woods_outer_trees := 0
var woods_depth := 150.0
## Grass grows around the camera inside this rectangle.
var grass_area := Rect2(-200, -300, 400, 420)
## Named spots: name -> Vector3 (x/z; y is put on the ground when built).
var markers := {}
## Kept clear of trees: [x, z, radius].
var clearings: Array = []
## Sunflower fields (x/z Rect2s), drawn by GenCrops at run time.
var crops: Array = []
## A river across the map, west to east (see river_z()); none by default.
var river_half_width := 9.0
var river_bank := 7.0          ## metres over which the bank slopes down
var water_level := -1.2
var river_bed := -2.2
var ford_x := NAN              ## knee deep here (NAN: no ford)
var bridge_x := NAN            ## a RiverBridge carries the road over here
var bridge_deck := 0.9
## The main road, as x/z points from its far (enemy) end to its home end.
var road: Array[Vector2] = []
## Mountain maps: ground steeper than this (|dh/dx| + |dh/dz| per metre) is
## bare rock, and above `snow_line` (metres) the flatter ground is snow.
## INF (the default) keeps the plain grass, mud and dry grass.
var rock_slope := INF
var snow_line := INF
## Spots at their own height instead of on the ground (tunnels, ledges):
## name -> Vector3.
var fixed_markers := {}
## Lamps (OmniLight3D) at these points: tunnels, a base at night.
var lamps: Array = []


static func load_spec(spec_id: String) -> MapSpec:
	var s: Script = load(SPECS + spec_id + ".gd")
	var spec: MapSpec = s.new()
	spec.id = spec_id
	return spec


## Ground height (metres) at x/z.
func height(_x: float, _z: float) -> float:
	return 0.0


## How muddy the ground is, 0 (grass) to 1 (mud): roads, trenches, yards.
func mud(_x: float, _z: float) -> float:
	return 0.0


## 0..1: how likely a tree is to grow here (1 = wherever there's room).
func tree_density(_x: float, _z: float) -> float:
	return 1.0


## The river's centre line (z) at x, or NAN where the map has no river.
func river_z(_x: float) -> float:
	return NAN


func has_river() -> bool:
	return not is_nan(river_z(0.0))


## `h` (dry ground) with the river's bed and banks cut in.
func cut_river(h: float, x: float, z: float) -> float:
	var rz := river_z(x)
	if is_nan(rz):
		return h
	var off := absf(z - rz)
	if off >= river_half_width + river_bank:
		return h
	var bed := river_bed
	if not is_nan(ford_x):
		bed = lerpf(river_bed, water_level - 0.35, 1.0 - smoothstep(6.0, 14.0, absf(x - ford_x)))
	var t := smoothstep(river_half_width - 2.0, river_half_width + river_bank, off)
	var bank_top := minf(h, water_level + 1.6)
	return lerpf(bed, lerpf(bank_top, h, smoothstep(river_half_width + 2.0, river_half_width + river_bank, off)), t)


## Whether the ground has a hole at x/z (a tunnel mouth): no ground drawn
## and nothing to stand on there.
func is_hole(_x: float, _z: float) -> bool:
	return false


## Solid structures built from boxes (tunnels, stairs, retaining walls, a
## long bridge): part name -> Array of [centre Vector3, size Vector3,
## material name (assets/materials), Basis]. Each part becomes a
## SpecStructure node that builds itself from this when the map loads, so
## the boxes aren't stored in the scene.
func structures() -> Dictionary:
	return {}


## Puts the houses, trenches, wrecks and so on into the map.
func build(_b: MapBuilder) -> void:
	pass


## A smooth noise for hills; `seed_value` picks the shape.
static func hills(seed_value: int, frequency := 0.004, octaves := 4) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = frequency
	n.fractal_octaves = octaves
	return n


## Distance from p to the polyline through `points` (Vector2s).
static func line_distance(p: Vector2, points: Array) -> float:
	var best := INF
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


## Distance from p to the rectangle (0 inside).
static func rect_distance(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
	return Vector2(dx, dz).length()


## 1 at the centre of the line, fading to 0 at `half + fade`.
static func band(distance: float, half: float, fade := 2.0) -> float:
	return 1.0 - smoothstep(half, half + fade, distance)


func in_clearing(x: float, z: float, extra := 0.0) -> bool:
	for c: Array in clearings:
		if Vector2(x, z).distance_to(Vector2(c[0], c[1])) < float(c[2]) + extra:
			return true
	return false
