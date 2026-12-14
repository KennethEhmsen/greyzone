extends MissionScript
## Mission 16, "Forest Road": at first light a supply column (an IFV, two
## trucks and another IFV) drives the forest road from the west towards the
## bridge. Get into position at the bend before it arrives, then spring the
## ambush: once a shot is fired or a vehicle is hit, the column halts and
## its infantry piles out. Destroy all four vehicles. If one gets to the
## bridge, it's through and the mission fails.

const AMBUSH := Vector3(-5, 0, -146)
const COLUMN_DELAY := 70.0
const SPEED := 4.0
const GAP := 16.0
## The road, from the west edge to the bridge's north end.
var path: Array[Vector3] = []
var vehicles: Array[Node3D] = []
var progress: Array[float] = []   ## metres along the path, per vehicle
var halted := false
var _start_timer := COLUMN_DELAY
var _rolling := false
var _length := 0.0
var _last_destroyed := 0
var _terrain: Node


func setup(_m: Main) -> void:
	objectives = ["Get into the ambush position at the road bend before the column comes: %d s" % COLUMN_DELAY, "Spring the ambush: destroy the column (0/4)", "Fall back across the river"]
	farmland_civilians = false
	player_start = Vector3(-10, 1.0, -96)   # already across, in the woods north of the river
	intro_line = "m16_start"
	radio_lines = {
		"m16_start": "Wolf Two, Anvil. Supply column on the forest road at first light. Set up at the bend and stop it there.",
		"m16_coming": "Column is moving. Two IFVs, two trucks. Get set.",
		"m16_sprung": "Ambush! Take out the vehicles!",
		"m16_done": "Column stopped. Get back across the river before they come looking.",
		"m16_home": "That's their supplies gone. Good ambush, Wolf Two. Anvil out.",
	}
	outro_line = "m16_home"
	armour_total = 2


func start() -> void:
	_terrain = main.find_child("Terrain3D", true, false)
	var road := RiverLayout.ROAD
	for i in range(road.size() - 1, 0, -1):   # west end first
		path.append(Vector3(road[i].x, 0, road[i].y))
	path.append(Vector3(RiverLayout.BRIDGE_X, 0, RiverLayout.river_z(RiverLayout.BRIDGE_X) - 24.0))
	# Trim to the bridge's north end: the last two road points are south of it.
	while path.size() > 2 and path[path.size() - 2].z > path[path.size() - 1].z:
		path.remove_at(path.size() - 2)
	for i in path.size() - 1:
		_length += path[i].distance_to(path[i + 1])
	# The column waits out of sight at the west end, nose to tail.
	var kinds := ["ifv", "truck", "truck", "ifv"]
	for i in kinds.size():
		var v: Node3D
		if kinds[i] == "ifv":
			v = armour(ArmouredVehicle.Kind.IFV, Vector3.ZERO, 0.0)
		else:
			v = SupplyTruck.new()
			main.add_child(v)
			main._register(v)
		vehicles.append(v)
		progress.append(-GAP * i)
		_place_on_path(i)
	# Sawmill guards near the end of the road.
	for p: Vector3 in [Vector3(60, 2, -170), Vector3(50, 2, -160), Vector3(70, 2, -180)]:
		enemy(p, Enemy.Role.RIFLEMAN, "mill", 0.0)


func _dead(v: Node3D) -> bool:
	if v is ArmouredVehicle:
		return (v as ArmouredVehicle).dead
	return (v as SupplyTruck).is_destroyed


func destroyed_count() -> int:
	return vehicles.filter(func(v: Node3D) -> bool: return _dead(v)).size()


func _place_on_path(i: int) -> void:
	var d := maxf(progress[i], 0.0)
	var v := vehicles[i]
	var seg := 0
	while seg < path.size() - 2 and d > path[seg].distance_to(path[seg + 1]):
		d -= path[seg].distance_to(path[seg + 1])
		seg += 1
	var a := path[seg]
	var b := path[seg + 1]
	var dir := (b - a).normalized()
	var pos := a + dir * minf(d, a.distance_to(b)) + dir * minf(progress[i], 0.0)
	if _terrain:
		var h: float = _terrain.get("data").call("get_height", pos)
		if not is_nan(h):
			pos.y = h
	v.global_position = pos
	v.rotation.y = atan2(-dir.x, -dir.z)


func tick(delta: float) -> void:
	if not _rolling:
		_start_timer -= delta
		if step() == 0:
			update_objective("Get into the ambush position at the road bend before the column comes: %d s" % ceili(maxf(_start_timer, 0.0)))
		if _start_timer <= 0.0:
			_rolling = true
			say("m16_coming")
			message("The column is moving!", 3.0)
			for i in 3:
				var e := enemy(path[0] + Vector3(randf_range(-3, 3), 1, randf_range(-3, 3)), Enemy.Role.RIFLEMAN, "screen", 0.0, path.slice(1, 4))
				e.walk_speed = SPEED * 0.9
	if _rolling and not halted:
		for i in vehicles.size():
			if _dead(vehicles[i]):
				continue
			progress[i] += SPEED * delta
			_place_on_path(i)
			if progress[i] >= _length:
				fail("MISSION FAILED: THE COLUMN GOT THROUGH")
				return
		if _ambush_sprung():
			spring()
	var n := destroyed_count()
	if n != _last_destroyed:
		_last_destroyed = n
		message("Vehicle destroyed (%d/4)" % n, 2.0)
		if step() == 1:
			update_objective("Spring the ambush: destroy the column (%d/4)" % n)


func _ambush_sprung() -> bool:
	if destroyed_count() > 0:
		return true
	for e in alive():
		if e.state == Enemy.State.COMBAT or e.state == Enemy.State.COVER:
			return true
	for w in player().guns():
		if w.shots_fired > 0 and _rolling and progress[0] > 0.0:
			return true
	return false


## The column stops and the infantry in the back of the trucks dismount.
func spring() -> void:
	if halted:
		return
	halted = true
	say("m16_sprung")
	message("AMBUSH! The column halts and dismounts.", 3.0)
	for i in vehicles.size():
		if vehicles[i] is SupplyTruck:
			for k in 3:
				var at := vehicles[i].global_position + Vector3(randf_range(-4, 4), 1, randf_range(-4, 4))
				var e := enemy(at, Enemy.Role.MACHINE_GUNNER if k == 0 and i == 1 else Enemy.Role.RIFLEMAN, "dismount")
				e.assault_point = player().global_position


func objective_met(s: int) -> bool:
	match s:
		0:
			return halted or any_player(func(p: Vector3) -> bool: return Vector2(p.x - AMBUSH.x, p.z - AMBUSH.z).length() < 10.0)
		1:
			return destroyed_count() == vehicles.size()
		2:
			return every_player(func(p: Vector3) -> bool: return p.z > RiverLayout.river_z(p.x) + RiverLayout.RIVER_HALF_WIDTH + 4.0)
	return false


func on_objective(s: int) -> void:
	if s == 2:
		say("m16_done")


func objective_position(s: int) -> Variant:
	match s:
		0:
			return AMBUSH
		1:
			for v in vehicles:
				if not _dead(v):
					return v.global_position
	return Vector3(RiverLayout.BRIDGE_X, 0, RiverLayout.river_z(RiverLayout.BRIDGE_X) + 25.0)
