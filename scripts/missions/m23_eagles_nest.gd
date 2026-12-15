extends MissionScript
## Mission 23, "Eagle's Nest": the radar base on the plateau sees every
## drone we fly in these mountains. Fight up the mountain road under the
## eyes of its watchtowers, break in through the gate (or the breach in the
## west wall, up the goat path), destroy the radar mast, clear the
## headquarters and hold the base when they come down the pass behind it.

const BASE := Rect2(-100, -410, 200, 130)

var radar: SignalMast
var _counter_sent := false


func setup(_m: Main) -> void:
	objectives = ["Fight up the mountain road and break into the base", "Destroy the radar mast", "Clear the headquarters", "Hold the base against their counter-attack from the pass"]
	farmland_civilians = false
	intro_line = "m23_start"
	radio_lines = {
		"m23_start": "Wolf Two, Anvil. That radar on the plateau sees every drone we put up. The road is the only way up and they're watching it. Get in there and take it down.",
		"m23_inside": "You're inside the wire. The radar mast is in the north-west corner.",
		"m23_radar": "Radar is down. Our drones are flying. Now clear their headquarters.",
		"m23_counter": "Armour coming down the pass behind the base! Hold what you've got!",
		"m23_home": "Eagle's Nest is ours. They're blind in the whole range now. Anvil out.",
	}
	outro_line = "m23_home"
	armour_total = 2
	main.first_enemy_drone_delay = 60.0


func start() -> void:
	for p in numbered("Slope", [Vector3(-118, 18, -108), Vector3(88, 42, -168)]):
		enemy(p, Enemy.Role.RIFLEMAN, "slope", PI)
	enemy(spot("SlopeSniper", Vector3(-150, 60, -250)), Enemy.Role.SNIPER, "slope", PI)
	for p in numbered("Gate", [Vector3(-8, 70.1, -296), Vector3(8, 70.1, -296)]):
		enemy(p, Enemy.Role.RIFLEMAN, "gate", PI, [p] as Array[Vector3])
	enemy(spot("GateMG", Vector3(14, 70.1, -300)), Enemy.Role.MACHINE_GUNNER, "gate", PI)
	var towers := numbered("Tower", [])
	for i in towers.size():
		var role := Enemy.Role.SNIPER if i < 2 else Enemy.Role.RIFLEMAN
		enemy(towers[i], role, "gate", PI, [towers[i]] as Array[Vector3])
	for p in numbered("Yard", [Vector3(-30, 70.1, -352)]):
		enemy(p, Enemy.Role.RIFLEMAN, "yard", PI)
	garrison(building("BarracksWest"), "yard", 1, -1)
	garrison(building("BarracksEast"), "yard", 1, -1)
	garrison(building("HQ"), "hq", 2, 1)
	var mast := SignalMast.new()
	mast.mast_height = 14.0
	mast.jammer = true
	mast.health = 140.0
	radar = place(mast, spot("Radar", Vector3(-56, 70.4, -396)) + Vector3(0, 0.3, 0)) as SignalMast
	var ifv := armour(ArmouredVehicle.Kind.IFV, ground(spot("IFV", Vector3(40, 70, -320))), PI)
	ifv.hold = true


func inside(p: Vector3) -> bool:
	return BASE.grow(2.0).has_point(Vector2(p.x, p.z))


func tick(_delta: float) -> void:
	if step() == 2:
		update_objective("Clear the headquarters (%d left)" % alive("hq").size())


func objective_met(s: int) -> bool:
	match s:
		0:
			return alive("gate").is_empty() or any_player(func(p: Vector3) -> bool: return inside(p))
		1:
			return radar == null or not is_instance_valid(radar) or radar.is_destroyed
		2:
			return alive("hq").is_empty()
		_:
			return _counter_sent and alive("counter").is_empty() and main.armour_destroyed >= armour_total


func on_objective(s: int) -> void:
	match s:
		1:
			say("m23_inside")
		2:
			say("m23_radar")
			message("Radar destroyed: the sky is ours.", 3.0)
			main.first_enemy_drone_delay = 999.0
		3:
			if not _counter_sent:
				_counter_sent = true
				say("m23_counter")
				message("Counter-attack down the pass!", 3.0)
				var from := spot("CounterFrom", Vector3(0, 80, -505))
				for i in 7:
					var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
					var e := enemy(from + Vector3(randf_range(-20, 20), 0, randf_range(-8, 8)), role, "counter", 0.0)
					e.assault_point = Vector3(randf_range(-40, 40), 70.1, randf_range(-400, -330))
				var ifv := armour(ArmouredVehicle.Kind.IFV, ground(from + Vector3(6, 0, 12)), 0.0)
				ifv.advance_to = Vector3(0, 70, -420)


func objective_position(s: int) -> Variant:
	match s:
		0:
			var e: Variant = nearest_enemy("gate")
			return e if e != null else Vector3(0, 70, -292)
		1:
			return radar.global_position if radar and is_instance_valid(radar) else null
		2:
			return nearest_enemy("hq")
		_:
			return nearest_enemy("counter")
