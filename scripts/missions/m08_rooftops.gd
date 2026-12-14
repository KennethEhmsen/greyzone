extends MissionScript
## Mission 8, "Rooftops": get up on the roof of Block 14 (five storeys, by
## the stairwell) and cover Wolf One as they cross the boulevard northwards.
## Enemies sit in windows and on corners along the way. Wolf One moves when
## nobody is shooting near them, and goes to ground when someone is. Lose
## both of them and the mission fails.

const FriendlyScene := preload("res://scenes/friendly.tscn")
## Wolf One's route on the city map: up the boulevard from the crossroads to row 3.
const ROUTE := [Vector3(0, 0.1, -58), Vector3(0, 0.1, -86), Vector3(-6, 0.1, -114), Vector3(0, 0.1, -142), Vector3(0, 0.1, -168)]
const PIN_RANGE := 45.0
const SPEED := 2.2

var roof: CityBuilding
var route: Array[Vector3] = []
var guide: Node3D
var crossers: Array[Friendly] = []
var leg := 0
var pinned := false
var _pinned_shown := false


func setup(_m: Main) -> void:
	objectives = ["Get onto the roof of Block 14", "Cover Wolf One across the boulevard"]
	farmland_civilians = false
	intro_line = "m08_start"
	radio_lines = {
		"m08_start": "Wolf Two, Anvil. Get up on Block 14 and give Wolf One eyes and fire as they cross the boulevard.",
		"m08_up": "You're up. Wolf One, move when you're clear.",
		"m08_pinned": "Wolf One is pinned! Find the shooter!",
		"m08_home": "Wolf One is across. Good overwatch, Wolf Two. Anvil out.",
	}
	outro_line = "m08_home"


func start() -> void:
	route = numbered("Route", [])
	if route.is_empty():
		route.assign(ROUTE)
	city_civilians()
	roof = building("Block14")
	# Wolf One waits at the crossroads.
	guide = Node3D.new()
	guide.name = "WolfOneLead"
	main.add_child(guide)
	guide.global_position = route[0]
	for i in 2:
		var f: Friendly = FriendlyScene.instantiate()
		f.callsign = ["Wolf One-One", "Wolf One-Two"][i]
		f.slot_offset = Vector3(-1.5 + i * 3.0, 0, 2.0)
		f.leader = guide
		f.position = route[0] + Vector3(-1.5 + i * 3.0, 0, 3.0)
		main.add_child(f)
		crossers.append(f)
		f.killed.connect(_on_crosser_lost)
	# Shooters overlooking the boulevard: windows in the blocks either side,
	# riflemen on corners further up.
	for b_name: String in ["B31_N", "B21_E", "B22_N", "Tower_S"]:
		var b := building(b_name)
		if b == null:
			continue
		var w := b.window_points(mini(2, b.floors - 1), 1)
		if not w.is_empty():
			enemy(w[0], Enemy.Role.RIFLEMAN, "overlook", b.rotation.y + PI, [w[0]] as Array[Vector3])
	var tower := building("Tower")
	if tower:
		var tw := tower.window_points(6, 1)
		if not tw.is_empty():
			enemy(tw[0], Enemy.Role.SNIPER, "overlook", tower.rotation.y + PI, [tw[0]] as Array[Vector3])
	for p in numbered("Street", [Vector3(12, 0.1, -100), Vector3(-14, 0.1, -128), Vector3(10, 0.1, -150), Vector3(-10, 0.1, -160), Vector3(16, 0.1, -172)]):
		enemy(p, Enemy.Role.RIFLEMAN, "street", PI)
	enemy(spot("StreetMG", Vector3(-6, 0.1, -176)), Enemy.Role.MACHINE_GUNNER, "street", PI)


func _on_crosser_lost() -> void:
	if crossers.all(func(f: Friendly) -> bool: return f.state == Friendly.State.DEAD):
		fail("MISSION FAILED: WOLF ONE WAS WIPED OUT")


func on_roof() -> bool:
	if roof == null:
		return false
	return any_player(func(p: Vector3) -> bool:
		var local := roof.to_local(p)
		return p.y > roof.roof_y() - 0.6 and absf(local.x) < roof.width / 2.0 + 1.0 and absf(local.z) < roof.depth / 2.0 + 1.0)


func tick(delta: float) -> void:
	if step() != 1 or guide == null:
		return
	# Pinned while any enemy who could shoot them is close and alive.
	var was := pinned
	pinned = false
	for e in alive():
		if e.global_position.distance_to(guide.global_position) < PIN_RANGE and (e.state == Enemy.State.COMBAT or e.is_in_group("overlook")):
			pinned = true
			break
	if pinned and not was and not _pinned_shown:
		_pinned_shown = true
		say("m08_pinned")
		message("Wolf One is pinned down. Clear the shooters near them.", 3.0)
	if not pinned:
		_pinned_shown = false
		if leg < route.size() - 1:
			var to: Vector3 = route[leg + 1] - guide.global_position
			to.y = 0.0
			if to.length() < 0.5:
				leg += 1
			else:
				guide.global_position += to.normalized() * minf(SPEED * delta, to.length())
				guide.rotation.y = atan2(-to.x, -to.z)


func objective_met(s: int) -> bool:
	if s == 0:
		return on_roof()
	return leg >= route.size() - 1 and crossers.any(func(f: Friendly) -> bool: return f.state != Friendly.State.DEAD and f.global_position.distance_to(route[route.size() - 1]) < 12.0)


func on_objective(s: int) -> void:
	if s == 1:
		say("m08_up")


func objective_position(s: int) -> Variant:
	if s == 0:
		return roof.global_position if roof else null
	var threat: Variant = null
	var best := PIN_RANGE
	for e in alive():
		var d := e.global_position.distance_to(guide.global_position)
		if d < best:
			best = d
			threat = e.global_position
	return threat if threat != null else guide.global_position
