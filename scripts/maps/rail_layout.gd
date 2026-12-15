class_name RailLayout
extends RefCounted
## Where everything is on the rail junction map (scenes/maps/rail_junction.tscn),
## shared by the terrain generator, the scene builder, the woods, the yard and
## the missions. North is -Z: we start in the south and the junction lies
## ahead, six tracks running east-west across the map with the station on
## their south side and the signal box, depot and grain elevator beyond them.

const PLAY := Rect2(-160, -260, 320, 320)
## The level ground of the yard: ballast and gravel, no bumps.
const YARD := Rect2(-150, -205, 300, 160)
const START := Vector3(0, 0, 40)
## Centre line (z) of each track, south to north.
const TRACKS := [-88.0, -96.0, -104.0, -116.0, -124.0, -132.0]
const TRACK_LENGTH := 360.0   ## east to west, centred on x = 0
const GAUGE := 1.52
## The station platform, between the station and the first track.
const PLATFORM := Rect2(-34, -84, 68, 9)
const PLATFORM_HEIGHT := 0.9

## Climbable buildings: [name, position, yaw, width, depth, floors, style].
## Style: 0 panel, 1 brick, 2 plaster (CityBuilding.Style).
const BUILDINGS := [
	["Station", Vector3(0, 0, -68), 0.0, 32.0, 12.0, 2, 1],
	["SignalBox", Vector3(62, 0, -146), 0.0, 10.0, 10.0, 3, 1],
	["Elevator", Vector3(-84, 0, -178), 0.0, 14.0, 14.0, 10, 2],
	["ElevatorShed", Vector3(-56, 0, -172), 0.0, 22.0, 12.0, 2, 0],
	["Depot", Vector3(100, 0, -186), 0.0, 40.0, 18.0, 1, 1],
	["Offices", Vector3(-110, 0, -66), PI * 0.5, 20.0, 12.0, 3, 0],
]
## Wagons on the tracks, cover in the yard: [x, track index, length, kind]
## (kind 0 box wagon, 1 tank wagon, 2 flat wagon).
const WAGONS := [
	[-120.0, 0, 14.0, 0], [-104.0, 0, 14.0, 0], [-60.0, 1, 12.0, 1], [-46.0, 1, 12.0, 1],
	[-32.0, 1, 12.0, 1], [24.0, 2, 14.0, 2], [40.0, 2, 14.0, 0], [96.0, 0, 14.0, 0],
	[112.0, 0, 14.0, 0], [-88.0, 3, 14.0, 2], [-10.0, 4, 14.0, 0], [6.0, 4, 14.0, 0],
	[22.0, 4, 14.0, 0], [70.0, 3, 12.0, 1], [130.0, 5, 14.0, 0], [-136.0, 5, 14.0, 2],
	[-40.0, 5, 14.0, 0], [86.0, 5, 12.0, 1],
]
## Open ground with no trees: [x, z, radius].
const CLEARINGS := [[0.0, 40.0, 26.0], [-120.0, -30.0, 18.0], [120.0, -30.0, 18.0]]
## The access road from our side, up the west of the station to the yard.
const ROAD := [Vector2(-30, 70), Vector2(-30, 10), Vector2(-46, -40), Vector2(-46, -84)]
const ROAD_HALF_WIDTH := 3.0


static func noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = 1717
	n.frequency = 0.008
	n.fractal_octaves = 3
	return n


## How far (m) a point is outside the yard (0 inside).
static func outside_yard(x: float, z: float) -> float:
	var dx := maxf(maxf(YARD.position.x - x, x - YARD.end.x), 0.0)
	var dz := maxf(maxf(YARD.position.y - z, z - YARD.end.y), 0.0)
	return Vector2(dx, dz).length()


static func _distance_outside(p: Vector2) -> float:
	var dx := maxf(maxf(PLAY.position.x - p.x, p.x - PLAY.end.x), 0.0)
	var dz := maxf(maxf(PLAY.position.y - p.y, p.y - PLAY.end.y), 0.0)
	return Vector2(dx, dz).length()


static func road_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := INF
	for i in ROAD.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, ROAD[i], ROAD[i + 1])))
	return best


static func on_track(x: float, z: float, margin := 2.0) -> bool:
	if absf(x) > TRACK_LENGTH / 2.0:
		return false
	for tz: float in TRACKS:
		if absf(z - tz) < margin:
			return true
	return false


## Ground height: flat in the yard, gently rolling fields to the south and
## low wooded hills rising around the edges.
static func height(x: float, z: float, hills: FastNoiseLite) -> float:
	var out := outside_yard(x, z)
	var roll := hills.get_noise_2d(x, z) * 1.6 * smoothstep(0.0, 20.0, out)
	var rise := smoothstep(0.0, 120.0, _distance_outside(Vector2(x, z))) * 14.0 * (0.6 + 0.4 * hills.get_noise_2d(x * 0.5, z * 0.5))
	var h := roll + rise
	# Our start and the road stay walkable.
	if Vector2(x, z).distance_to(Vector2(START.x, START.z)) < 20.0:
		h = lerpf(0.3, h, smoothstep(14.0, 20.0, Vector2(x, z).distance_to(Vector2(START.x, START.z))))
	return h
