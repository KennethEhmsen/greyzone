class_name RiverLayout
extends RefCounted
## The forest and river map's ground plan, shared by the terrain generator
## (tools/build_river_terrain.gd) and the map itself (scripts/maps/river_level.gd),
## so the water, the bridge and the props sit exactly where the ground was
## shaped for them. North is -Z.
##
##   south bank (z > -45): our side, woods, the start at (0, 50)
##   the river: west to east, meandering around z = -60, about 18 m wide
##   a ford at x = -90 where it's only knee deep
##   the road bridge at x = 40, on the forest road
##   north bank: their side, a forester's camp, a sawmill, and the forest road
##   bending west towards the far woods

## The area the missions use (x, z). Hills rise outside it.
const PLAY := Rect2(-160, -260, 320, 340)
const WATER_LEVEL := -1.2
const BED := -2.2           ## riverbed depth
const FORD_BED := -1.55     ## at the ford you wade knee deep
const RIVER_HALF_WIDTH := 9.0
const BANK := 7.0           ## metres over which the bank slopes down
const FORD_X := -90.0
const BRIDGE_X := 40.0
const BRIDGE_DECK := 0.9    ## deck height
const START := Vector3(0, 0, 50)
## The forest road: south edge, over the bridge, north, then west.
const ROAD: Array[Vector2] = [Vector2(40, 90), Vector2(38, 30), Vector2(40, -30), Vector2(40, -90),
		Vector2(30, -140), Vector2(-20, -175), Vector2(-90, -200), Vector2(-170, -215)]
const ROAD_HALF_WIDTH := 3.0
## Flattened open ground: [x, z, radius, height]
const CLEARINGS: Array = [
	[0.0, 50.0, 18.0, 0.5],        # our start, a dugout line in the woods
	[-40.0, -130.0, 22.0, 1.5],    # forester's camp
	[60.0, -170.0, 26.0, 2.0],     # sawmill
	[-120.0, -110.0, 16.0, 1.0],   # drone team hide (west)
	[110.0, -95.0, 14.0, 1.0],     # drone team hide (east)
]


## Centre line of the river at x.
static func river_z(x: float) -> float:
	return -60.0 + 12.0 * sin(x / 40.0) + 5.0 * sin(x / 17.0 + 1.3)


## How far (m) a point is from the middle of the river, across it.
static func river_offset(x: float, z: float) -> float:
	return absf(z - river_z(x))


static func in_river(x: float, z: float) -> bool:
	return river_offset(x, z) < RIVER_HALF_WIDTH


static func road_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := INF
	for i in ROAD.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, ROAD[i], ROAD[i + 1]).distance_to(p))
	return best


static func clearing_at(x: float, z: float) -> Array:
	for c: Array in CLEARINGS:
		if Vector2(x, z).distance_to(Vector2(c[0], c[1])) < c[2]:
			return c
	return []


## Ground height before the river is cut in: gentle forest hills that get
## steeper outside the play area. `hills` is a FastNoiseLite.
static func land_height(x: float, z: float, hills: FastNoiseLite) -> float:
	var n := hills.get_noise_2d(x, z) * 0.5 + 0.5
	var h := 0.5 + n * 6.0
	var out := _distance_outside(Vector2(x, z))
	h += smoothstep(0.0, 80.0, out) * (6.0 + n * 18.0)
	# Rises gently away from the river on both sides.
	h += clampf(river_offset(x, z) - 30.0, 0.0, 60.0) * 0.03
	# Clearings are levelled.
	for c: Array in CLEARINGS:
		var d := Vector2(x, z).distance_to(Vector2(c[0], c[1]))
		h = lerpf(c[3], h, smoothstep(c[2] * 0.7, c[2] + 10.0, d))
	# The road is graded smooth: pulled towards a gentle version of the land.
	var road := road_distance(x, z)
	if road < ROAD_HALF_WIDTH + 6.0:
		var flat := 0.6 + n * 2.0
		h = lerpf(flat, h, smoothstep(ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + 6.0, road))
	return h


## Final ground height, river cut in.
static func height(x: float, z: float, hills: FastNoiseLite) -> float:
	var h := land_height(x, z, hills)
	var off := river_offset(x, z)
	var bed := BED
	var ford := 1.0 - smoothstep(6.0, 14.0, absf(x - FORD_X))
	bed = lerpf(BED, FORD_BED, ford)
	if off < RIVER_HALF_WIDTH + BANK:
		var t := smoothstep(RIVER_HALF_WIDTH - 2.0, RIVER_HALF_WIDTH + BANK, off)
		# The banks come down to just above the water, then into it.
		var bank_top := minf(h, 0.4)
		h = lerpf(bed, lerpf(bank_top, h, smoothstep(RIVER_HALF_WIDTH + 2.0, RIVER_HALF_WIDTH + BANK, off)), t)
	return h


static func noise() -> FastNoiseLite:
	var hills := FastNoiseLite.new()
	hills.seed = 1313
	hills.frequency = 0.008
	hills.fractal_octaves = 4
	return hills


static func _distance_outside(p: Vector2) -> float:
	var dx := maxf(maxf(PLAY.position.x - p.x, p.x - PLAY.end.x), 0.0)
	var dz := maxf(maxf(PLAY.position.y - p.y, p.y - PLAY.end.y), 0.0)
	return Vector2(dx, dz).length()
