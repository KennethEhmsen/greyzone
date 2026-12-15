extends MissionScript
## Mission 22, "The Mine": their ammunition for the whole valley is stored
## in an old ore mine. Take the yard, go into the adit and clear the upper
## level, go down the decline and take the command post on the lower
## level, set charges in the magazine, and get out of the mountain before
## they blow. Underground the drones can't reach you, and neither can help.

const FUSE := 75.0
const ARM_TIME := 4.0
const FACE_Z := -236.0
const MAGAZINE := Vector3(50, 12.1, -396)

var magazine := MAGAZINE
var fuse := FUSE
var armed := false
var blown := false
var _arming := 0.0


func setup(_m: Main) -> void:
	objectives = ["Take the mine yard", "Clear the upper level of the mine", "Go down the decline and take the command post", "Set the charges in the magazine", "Get out before the charges blow"]
	farmland_civilians = false
	enemy_drones = false
	intro_line = "m22_start"
	radio_lines = {
		"m22_start": "Wolf Two, Anvil. Their ammunition is in the old mine up that road. Take the yard, go in, and bring the mountain down on it.",
		"m22_in": "You're in the adit. Radio will be patchy in there. Good luck.",
		"m22_lower": "Command post is ours. The magazine is at the end of the east drive.",
		"m22_armed": "Charges set. Seventy-five seconds. Run!",
		"m22_home": "That's the whole hillside gone up. Their guns in this valley just went quiet. Anvil out.",
	}
	outro_line = "m22_home"


func start() -> void:
	magazine = spot("Magazine", MAGAZINE)
	for p in numbered("YardGuard", [Vector3(-30, 20.1, -210), Vector3(26, 20.1, -196)]):
		enemy(p, Enemy.Role.RIFLEMAN, "yard", 0.0 if p.x > 0 else PI)
	enemy(spot("YardMG", Vector3(-8, 20.1, -186)), Enemy.Role.MACHINE_GUNNER, "yard", PI)
	for p in numbered("RoadGuard", [Vector3(70, 11, -140)]):
		enemy(p, Enemy.Role.RIFLEMAN, "yard", PI)
	garrison(building("MineOffice"), "yard", 1, 1)
	for p in numbered("Tunnel", []) + numbered("Workings", []) + numbered("Depot", []):
		enemy(p, Enemy.Role.RIFLEMAN, "upper", 0.0, [p] as Array[Vector3])
	for p in [spot("Decline", Vector3(0, 16.1, -356))] + numbered("Lower", []):
		enemy(p, Enemy.Role.RIFLEMAN, "lower", 0.0, [p] as Array[Vector3])
	var cmd := numbered("Command", [])
	for i in cmd.size():
		var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
		enemy(cmd[i], role, "lower", 0.0, [cmd[i]] as Array[Vector3])
	var guard := spot("MagazineGuard", magazine + Vector3(-4, 0, 6))
	enemy(guard, Enemy.Role.RIFLEMAN, "lower", 0.0, [guard] as Array[Vector3])


func in_mine(p: Vector3) -> bool:
	return p.z < FACE_Z + 1.0 and p.y < 26.0


func tick(delta: float) -> void:
	match step():
		1:
			update_objective("Clear the upper level of the mine (%d left)" % alive("upper").size())
		2:
			update_objective("Go down the decline and take the command post (%d left)" % alive("lower").size())
		3:
			if any_player(func(p: Vector3) -> bool: return p.distance_to(magazine) < 3.5):
				_arming += delta
				update_objective("Set the charges in the magazine (%d%%)" % mini(100, int(_arming / ARM_TIME * 100.0)))
				if _arming >= ARM_TIME:
					armed = true
		4:
			fuse = maxf(0.0, fuse - delta)
			update_objective("Get out before the charges blow (%d s)" % ceili(fuse))
			if fuse <= 0.0 and not blown:
				blow()
				if any_player(func(p: Vector3) -> bool: return in_mine(p)):
					fail("Buried in the mine")


func blow() -> void:
	if blown:
		return
	blown = true
	Effects.explode(main, magazine + Vector3.UP, 10.0, 1000.0, null, 0.0)
	message("The mountain shakes.", 3.0)


func objective_met(s: int) -> bool:
	match s:
		0:
			return alive("yard").is_empty()
		1:
			return alive("upper").is_empty()
		2:
			return alive("lower").is_empty()
		3:
			return armed
		_:
			if every_player(func(p: Vector3) -> bool: return not in_mine(p) and p.z > FACE_Z + 4.0):
				blow()
				return true
			return false


func on_objective(s: int) -> void:
	match s:
		1:
			say("m22_in")
		3:
			say("m22_lower")
		4:
			say("m22_armed")
			message("Charges set: get out of the mine!", 3.0)


func objective_position(s: int) -> Variant:
	match s:
		0:
			return nearest_enemy("yard")
		1:
			var e: Variant = nearest_enemy("upper")
			return e if e != null else spot("Tunnel1")
		2:
			var e: Variant = nearest_enemy("lower")
			return e if e != null else spot("Decline")
		3:
			return magazine
		_:
			return spot("Portal", Vector3(0, 20, -232))
