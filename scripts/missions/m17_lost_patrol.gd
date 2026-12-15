extends MissionScript
## Mission 17, "Lost Patrol": Wolf Four went quiet in the rail yard during the
## night. In thick morning fog, find the three of them (each is wounded and
## lying low: stay beside one for a few seconds to patch him up), then bring
## whoever is left back to our line. Enemy patrols walk the yard; in the fog
## they see no further than you do. Lose all three and it fails.

const FriendlyScene := preload("res://scenes/friendly.tscn")
const TREAT_TIME := 3.0
const TREAT_RANGE := 2.6
const HOME_RADIUS := 22.0

var lost: Array[Friendly] = []
var found := 0
var _treat := {}


func setup(_m: Main) -> void:
	objectives = ["Find Wolf Four in the yard (0/3)", "Bring them back to our line"]
	farmland_civilians = false
	intro_line = "m17_start"
	radio_lines = {
		"m17_start": "Wolf Two, Anvil. Wolf Four went quiet in the yard last night. Last position by the wagons. Find them. Fog's thick, so they can't see you either.",
		"m17_found": "Wolf Four here... glad to see you. I can walk.",
		"m17_all": "That's all of Wolf Four. Get them home.",
		"m17_home": "Wolf Four is back. Good work in the fog, Wolf Two. Anvil out.",
	}
	outro_line = "m17_home"
	main.first_enemy_drone_delay = 120.0


func _spots() -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(-20, 0.1, -92), Vector3(54, 0.1, -137)]
	var shed := building("ElevatorShed")
	if shed and not shed.room_points(0).is_empty():
		out.append(shed.room_points(0)[0])
	else:
		out.append(Vector3(-56, 0.1, -160))
	return out


func start() -> void:
	var spots := _spots()
	for i in 3:
		var f: Friendly = FriendlyScene.instantiate()
		f.callsign = "Wolf Four-%d" % (i + 1)
		f.position = spots[i]
		main.add_child(f)
		f.start_wounded()   # down; no bleeding out while they lie low
		f.add_to_group("lost_patrol")
		lost.append(f)
		_treat[f] = 0.0
	# Patrols walking the yard and men posted round it.
	var routes := [
		[Vector3(-90, 0.1, -110), Vector3(-10, 0.1, -110)],
		[Vector3(10, 0.1, -110), Vector3(90, 0.1, -110)],
		[Vector3(-60, 0.1, -140), Vector3(40, 0.1, -140)],
		[Vector3(-40, 0.1, -60), Vector3(40, 0.1, -60)],
	]
	for r: Array in routes:
		var path: Array[Vector3] = [r[0], r[1]]
		enemy(r[0], Enemy.Role.RIFLEMAN, "patrol", 0.0, path)
		enemy(r[0] + Vector3(2, 0, 1), Enemy.Role.RIFLEMAN, "patrol", 0.0, path)
	for p: Vector3 in [Vector3(-20, 0.1, -60), Vector3(20, 0.1, -60), Vector3(60, 0.1, -132), Vector3(-66, 0.1, -158), Vector3(90, 0.1, -168)]:
		enemy(p, Enemy.Role.RIFLEMAN, "post", PI)
	enemy(Vector3(70, 0.1, -134), Enemy.Role.MACHINE_GUNNER, "post", PI)
	garrison(building("Station"), "post", 1, -1, 2)


func alive_patrol() -> Array[Friendly]:
	var out: Array[Friendly] = []
	for f in lost:
		if is_instance_valid(f) and f.state != Friendly.State.DEAD:
			out.append(f)
	return out


func tick(delta: float) -> void:
	if alive_patrol().is_empty():
		fail("MISSION FAILED: WOLF FOUR WAS LOST")
		return
	for f in lost:
		if not is_instance_valid(f) or not f.needs_medic:
			continue
		if f.global_position.distance_to(nearest_player(f.global_position)) < TREAT_RANGE:
			_treat[f] += delta
			if _treat[f] >= TREAT_TIME:
				treat(f)
		else:
			_treat[f] = maxf(0.0, _treat[f] - delta)


## Patches up one of Wolf Four: he gets up and follows you.
func treat(f: Friendly) -> void:
	if not f.needs_medic:
		return
	f.revive()
	found += 1
	message("Found %s (%d/3)" % [f.callsign, found], 2.5)
	say("m17_found")
	f.leader = player()
	f.slot_offset = Vector3(-4.0 + found * 2.5, 0, 5.0)
	if step() == 0:
		update_objective("Find Wolf Four in the yard (%d/3)" % found)


func objective_met(s: int) -> bool:
	if s == 0:
		return lost.all(func(f: Friendly) -> bool: return not is_instance_valid(f) or f.state == Friendly.State.DEAD or not f.needs_medic)
	var home := RailLayout.START
	if not every_player(func(p: Vector3) -> bool: return p.distance_to(home) <= HOME_RADIUS):
		return false
	return alive_patrol().all(func(f: Friendly) -> bool: return f.global_position.distance_to(home) < HOME_RADIUS + 6.0)


func on_objective(s: int) -> void:
	if s == 1:
		say("m17_all")


func objective_position(s: int) -> Variant:
	if s == 0:
		var best: Variant = null
		var d := INF
		for f in lost:
			if is_instance_valid(f) and f.needs_medic:
				var dist := f.global_position.distance_to(player().global_position)
				if dist < d:
					d = dist
					best = f.global_position
		return best
	return RailLayout.START
