extends MissionScript
## Mission 24, "Gorge Bridge": the road bridge over the gorge is the only
## way on for our armour, and they have wired it to blow. Take the south
## end, then get out onto the bridge and cut the three demolition charges
## before their engineers fire them, take the checkpoint on the north rim,
## and hold it when their tank comes down the road. A goat path down the
## cliffs and across the ford is the quiet way round to the north side.

const TIME_LIMIT := 480.0
const CUT_TIME := 3.0
const NORTH_END := Vector3(0, 84.5, -372)

var charges: Array[Vector3] = []
var cut: Array[bool] = [false, false, false]
var time_left := TIME_LIMIT
var _cutting: Array[float] = [0.0, 0.0, 0.0]
var _props: Array[Node3D] = []
var _counter_sent := false
var _blown := false


func setup(_m: Main) -> void:
	objectives = ["Take the south end of the bridge", "Cut the demolition charges on the bridge (0/3)", "Take the checkpoint on the north rim", "Hold the north end against their tank"]
	farmland_civilians = false
	intro_line = "m24_start"
	radio_lines = {
		"m24_start": "Wolf Two, Anvil. That bridge is the only way across for our tanks, and they've wired it. Get out there and cut those charges before they fire them. You have about eight minutes.",
		"m24_cut": "Charge is safe.",
		"m24_all": "All three charges are cut. The bridge stands. Now take their checkpoint.",
		"m24_tank": "Tank on the north road! Hold the end of the bridge!",
		"m24_home": "The bridge is ours and it's still standing. Our armour is rolling across. Anvil out.",
	}
	outro_line = "m24_home"
	armour_total = 1


func start() -> void:
	for i in 3:
		charges.append(spot("Charge%d" % (i + 1), Vector3(0, 84.6, -200 - 54 * i)))
		var box: Node3D = MapBuilder.CRATE.instantiate()
		box.position = charges[i] - Vector3(0, 0.1, 0)
		main.add_child(box)
		_props.append(box)
	for p in numbered("SouthGuard", [Vector3(-14, 84, -150)]):
		enemy(p, Enemy.Role.RIFLEMAN, "south", PI)
	enemy(spot("Span", Vector3(0, 84.6, -260)) + Vector3(-2, 0, -4), Enemy.Role.RIFLEMAN, "bridge", PI)
	for p in numbered("North", [Vector3(-20, 84, -365)]):
		enemy(p, Enemy.Role.RIFLEMAN, "north", PI)
	enemy(spot("NorthMG", Vector3(8, 84, -358)), Enemy.Role.MACHINE_GUNNER, "north", PI)
	enemy(spot("NorthSniper", Vector3(80, 84, -362)), Enemy.Role.SNIPER, "north", PI)
	garrison(building("CustomsHouse"), "north", 1, 1)
	enemy(spot("Ford", Vector3(-150, 0.1, -277)) + Vector3(4, 0, -8), Enemy.Role.RIFLEMAN, "ford", PI)


func tick(delta: float) -> void:
	if step() <= 1 and not _blown:
		time_left = maxf(0.0, time_left - delta)
		if time_left <= 0.0:
			blow_bridge()
			return
	if step() == 1:
		for i in 3:
			if cut[i]:
				continue
			if any_player(func(p: Vector3) -> bool: return p.distance_to(charges[i]) < 2.5):
				_cutting[i] += delta
				if _cutting[i] >= CUT_TIME:
					cut_charge(i)
		update_objective("Cut the demolition charges on the bridge (%d/3)  %d:%02d" % [cut.count(true), int(time_left) / 60, int(time_left) % 60])


func cut_charge(i: int) -> void:
	if cut[i]:
		return
	cut[i] = true
	say("m24_cut")
	message("Charge %d cut (%d/3)" % [i + 1, cut.count(true)], 2.5)
	if is_instance_valid(_props[i]):
		_props[i].queue_free()


func blow_bridge() -> void:
	_blown = true
	for i in 3:
		if not cut[i]:
			Effects.explode(main, charges[i], 8.0, 400.0, null, 0.0)
	message("They blew the bridge.", 3.0)
	fail("The bridge is down")


func objective_met(s: int) -> bool:
	match s:
		0:
			return alive("south").is_empty()
		1:
			return cut.all(func(b: bool) -> bool: return b)
		2:
			return alive("north").is_empty()
		_:
			return _counter_sent and alive("counter").is_empty() and main.armour_destroyed >= armour_total


func on_objective(s: int) -> void:
	if s == 2:
		say("m24_all")
	elif s == 3 and not _counter_sent:
		_counter_sent = true
		say("m24_tank")
		message("Enemy tank on the north road!", 3.0)
		var from := spot("CounterFrom", Vector3(0, 90, -470))
		for i in 5:
			var e := enemy(from + Vector3(randf_range(-15, 15), 0, randf_range(-6, 6)), Enemy.Role.RIFLEMAN, "counter", 0.0)
			e.assault_point = NORTH_END + Vector3(randf_range(-12, 12), 0, randf_range(-10, 4))
		var tank := armour(ArmouredVehicle.Kind.TANK_HEAVY, ground(spot("Tank", from + Vector3(0, 0, 25))), 0.0)
		tank.advance_to = NORTH_END + Vector3(0, 0, -30)


func objective_position(s: int) -> Variant:
	match s:
		0:
			return nearest_enemy("south")
		1:
			var best: Variant = null
			for i in 3:
				if not cut[i] and (best == null or player().global_position.distance_to(charges[i]) < player().global_position.distance_to(best)):
					best = charges[i]
			return best
		2:
			return nearest_enemy("north")
		_:
			var c: Variant = nearest_enemy("counter")
			return c if c != null else NORTH_END
