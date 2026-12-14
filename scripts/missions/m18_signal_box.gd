extends MissionScript
## Mission 18, "Signal Box": at night. A jammer on the signal box roof grounds
## our drones (pressing the drone key only says the link is jammed). Get to
## it and wreck it: climb the stairs and shoot it, or hit it with a rocket or
## grenade. With the link back, knock out the IFV dug in by the depot (a
## drone is the easy way), then hold the signal box until relieved.

const HOLD_TIME := 75.0
const IFV_AT := Vector3(104, 0, -168)

var jammer: SignalMast
var ifv: ArmouredVehicle
var hold_left := HOLD_TIME
var _counter_sent := false


func setup(_m: Main) -> void:
	objectives = ["Destroy the jammer on the signal box roof", "Knock out the IFV at the depot", "Hold the signal box until relieved"]
	farmland_civilians = false
	intro_line = "m18_start"
	radio_lines = {
		"m18_start": "Wolf Two, Anvil. Something in that signal box is jamming every drone we have. Find it and shut it down. Then the depot.",
		"m18_jammed": "No link. The jammer's still up.",
		"m18_jammer": "Link's back! Drones are good to fly.",
		"m18_ifv": "IFV's burning. Hold the signal box, relief is coming.",
		"m18_counter": "They want the box back. Here they come!",
		"m18_home": "Relief is in. The junction's half ours, Wolf Two. Anvil out.",
	}
	outro_line = "m18_home"
	armour_total = 1
	main.first_enemy_drone_delay = 50.0


func start() -> void:
	main.drones_jammed = true
	var box := building("SignalBox")
	var roof := box.roof_points() if box else PackedVector3Array()
	var at: Vector3 = roof[0] if not roof.is_empty() else Vector3(62, 9.0, -146)
	var mast := SignalMast.new()
	mast.jammer = true
	mast.health = 160.0
	mast.mast_height = 7.0
	jammer = place(mast, at) as SignalMast
	jammer.destroyed.connect(_on_jammer_down)
	garrison(box, "box", 2, 1)
	# Guards round the box and along the tracks, the depot crew.
	for p in numbered("Guard", [Vector3(56, 0.1, -136), Vector3(70, 0.1, -136), Vector3(40, 0.1, -112), Vector3(86, 0.1, -112), Vector3(20, 0.1, -128)]):
		enemy(p, Enemy.Role.RIFLEMAN, "guard", PI)
	var path: Array[Vector3] = [spot("PatrolA", Vector3(-40, 0.1, -110)), spot("PatrolB", Vector3(60, 0.1, -110))]
	enemy(path[0], Enemy.Role.RIFLEMAN, "guard", 0.0, path)
	for p in numbered("DepotGuard", [Vector3(90, 0.1, -170), Vector3(118, 0.1, -170), Vector3(100, 0.1, -162)]):
		enemy(p, Enemy.Role.RIFLEMAN, "depot", PI)
	ifv = armour(ArmouredVehicle.Kind.IFV, spot("IFV", IFV_AT + Vector3(0, 0.1, 0)) - Vector3(0, 0.1, 0), 0.0)
	ifv.hold = true


func _on_jammer_down() -> void:
	main.drones_jammed = false
	say("m18_jammer")
	message("Jammer destroyed: drones can fly again.", 3.0)


func tick(delta: float) -> void:
	if step() == 2:
		hold_left = maxf(0.0, hold_left - delta)
		update_objective("Hold the signal box until relieved (%d s)" % ceili(hold_left))
		if not _counter_sent and hold_left < HOLD_TIME - 5.0:
			_counter_sent = true
			send_counter()


func send_counter() -> void:
	say("m18_counter")
	message("Counter-attack on the signal box!", 3.0)
	var box := building("SignalBox")
	var target := box.global_position if box else Vector3(62, 0, -146)
	for i in 8:
		var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
		var e := enemy(spot("CounterFrom", Vector3(70, 0.1, -230)) + Vector3(randf_range(-50, 50), 0, randf_range(-5, 5)), role, "counter", 0.0)
		if role == Enemy.Role.RIFLEMAN:
			e.assault_point = target + Vector3(randf_range(-10, 10), 0, randf_range(4, 12))


func objective_met(s: int) -> bool:
	match s:
		0:
			return jammer == null or not is_instance_valid(jammer) or jammer.is_destroyed
		1:
			return ifv == null or not is_instance_valid(ifv) or ifv.dead
		_:
			return hold_left <= 0.0


func on_objective(s: int) -> void:
	if s == 2:
		say("m18_ifv")


func objective_position(s: int) -> Variant:
	match s:
		0:
			return jammer.global_position if jammer and is_instance_valid(jammer) else null
		1:
			return ifv.global_position if ifv and is_instance_valid(ifv) else null
		_:
			var e: Variant = nearest_enemy("counter")
			return e if e != null else building("SignalBox").global_position
