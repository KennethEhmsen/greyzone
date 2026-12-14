extends MissionScript
## Mission 12, "The Square": the end of Act 2. Take the town square from the
## squad holding the town hall side, then hold it with Wolf Three against
## three counter-attacks: infantry, then infantry with an IFV, then a full
## assault with a tank behind mortar fire. If they get a foothold on the
## square (four of them by the monument for 20 seconds), it is lost.

const FriendlyScene := preload("res://scenes/friendly.tscn")
const SQUARE := Vector3(0, 0, -198)
const SQUARE_RADIUS := 24.0
const WAVES := 3
const WAVE_GAP := 25.0        ## quiet seconds between waves
const WAVE_LIMIT := 120.0     ## the next wave comes after this however it goes
const OVERRUN_COUNT := 4
const OVERRUN_TIME := 20.0
## Armour comes down the east street, then turns west onto the square.
const ARMOUR_ROUTE := [Vector3(56, 0, -318), Vector3(56, 0, -226), Vector3(24, 0, -212)]

var wave := 0
var overrun := 0.0
var _next_wave := 30.0
var _wave_age := 0.0
var _vehicles: Array[ArmouredVehicle] = []
var _vehicle_leg := {}
var _mortar_timer := 0.0


func setup(_m: Main) -> void:
	objectives = ["Take the town square", "Hold the square (wave 1 of 3)"]
	farmland_civilians = false
	intro_line = "m12_start"
	radio_lines = {
		"m12_start": "Wolf Two, Anvil. The square is the heart of Ironbridge. Take it, and Wolf Three will join you to hold it.",
		"m12_taken": "Square's ours. Dig in, they'll want it back.",
		"m12_wave": "Here they come!",
		"m12_armour": "Armour on the east street! Get a rocket on it!",
		"m12_mortar": "Incoming mortars on the square!",
		"m12_overrun": "They're on the square! Push them back!",
		"m12_home": "Ironbridge is ours. That's Act Two done, Wolf Two. Anvil out.",
	}
	outro_line = "m12_home"
	armour_total = 2
	main.first_enemy_drone_delay = 90.0


func start() -> void:
	city_civilians()
	garrison(building("TownHall"), "hold", 1, 1, 2)
	for p: Vector3 in [SQUARE + Vector3(-14, 0.1, -10), SQUARE + Vector3(12, 0.1, -12), SQUARE + Vector3(-4, 0.1, 6), SQUARE + Vector3(30, 0.1, -4), SQUARE + Vector3(-32, 0.1, 2)]:
		enemy(p, Enemy.Role.RIFLEMAN, "hold", 0.0)
	enemy(SQUARE + Vector3(0, 0.1, -16), Enemy.Role.MACHINE_GUNNER, "hold", 0.0)


func on_square() -> Array[Enemy]:
	return alive().filter(func(e: Enemy) -> bool:
		return Vector2(e.global_position.x - SQUARE.x, e.global_position.z - SQUARE.z).length() < SQUARE_RADIUS * 0.6)


func tick(delta: float) -> void:
	_drive_armour(delta)
	if step() == 0:
		update_objective("Take the town square (%d left)" % alive("hold").size())
		return
	# Holding.
	var near := on_square().size()
	if near >= OVERRUN_COUNT:
		if overrun == 0.0:
			say("m12_overrun")
			message("They're on the square! Push them back!", 2.5)
		overrun += delta
		if overrun >= OVERRUN_TIME:
			fail("MISSION FAILED: THE SQUARE WAS OVERRUN")
			return
	else:
		overrun = maxf(0.0, overrun - delta * 0.5)
	_wave_age += delta
	if wave < WAVES and (alive("wave_%d" % wave).is_empty() or _wave_age > WAVE_LIMIT):
		_next_wave -= delta
		if _next_wave <= 0.0:
			send_wave()
	if wave == WAVES:
		_mortar_timer -= delta
		if _mortar_timer <= 0.0 and not wave_alive().is_empty():
			_mortar_timer = randf_range(30.0, 40.0)
			say("m12_mortar")
			MortarBarrage.fire_on(main, SQUARE + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10)), 5, 16.0)
	var left := maxi(0, WAVES - wave)
	if wave == 0:
		update_objective("Hold the square: get ready (%d s)" % ceili(_next_wave))
	else:
		update_objective("Hold the square (wave %d of %d, %d enemies%s)" % [wave, WAVES, wave_alive().size(), "" if left == 0 else ", more coming"])


func wave_alive() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for i in range(1, wave + 1):
		out.append_array(alive("wave_%d" % i))
	return out


func send_wave() -> void:
	wave += 1
	_wave_age = 0.0
	_next_wave = WAVE_GAP
	say("m12_wave")
	message("Wave %d of %d!" % [wave, WAVES], 3.0)
	var tag := "wave_%d" % wave
	for i in 5 + wave * 2:
		var role := Enemy.Role.RIFLEMAN
		if i == 0:
			role = Enemy.Role.MACHINE_GUNNER
		elif i == 1 and wave >= 2:
			role = Enemy.Role.SNIPER
		var x: float = [-56.0, 0.0, 56.0][i % 3] + randf_range(-6, 6)
		var e := enemy(Vector3(x, 0.1, randf_range(-300, -288)), role, tag, 0.0)
		if role == Enemy.Role.RIFLEMAN:
			e.assault_point = SQUARE + Vector3(randf_range(-16, 16), 0, randf_range(-14, 10))
	if wave >= 2:
		say("m12_armour")
		var kind := ArmouredVehicle.Kind.IFV if wave == 2 else ArmouredVehicle.Kind.TANK_HEAVY
		var v := armour(kind, ARMOUR_ROUTE[0], 0.0)
		v.add_to_group(tag)
		_vehicles.append(v)
		_vehicle_leg[v] = 1
		v.advance_to = ARMOUR_ROUTE[1]


func _drive_armour(_delta: float) -> void:
	for v in _vehicles:
		if not is_instance_valid(v) or v.dead:
			continue
		var leg: int = _vehicle_leg[v]
		if leg < ARMOUR_ROUTE.size() - 1:
			var to: Vector3 = ARMOUR_ROUTE[leg] - v.global_position
			if Vector2(to.x, to.z).length() < 3.0:
				leg += 1
				_vehicle_leg[v] = leg
				v.advance_to = ARMOUR_ROUTE[leg]


func armour_left() -> int:
	return _vehicles.filter(func(v: ArmouredVehicle) -> bool: return is_instance_valid(v) and not v.dead).size()


func objective_met(s: int) -> bool:
	if s == 0:
		return alive("hold").is_empty()
	return wave == WAVES and wave_alive().is_empty() and armour_left() == 0


func on_objective(s: int) -> void:
	if s == 1:
		say("m12_taken")
		message("The square is ours. Wolf Three is moving up to help hold it.", 3.0)
		_next_wave = 30.0
		for i in 3:
			var f: Friendly = FriendlyScene.instantiate()
			f.callsign = "Wolf Three-%d" % (i + 1)
			f.position = SQUARE + Vector3(-6 + i * 6, 0.1, 14)
			main.add_child(f)


func objective_position(s: int) -> Variant:
	if s == 0:
		return nearest_enemy("hold")
	for v in _vehicles:
		if is_instance_valid(v) and not v.dead:
			return v.global_position
	var e: Variant = nearest_enemy()
	return e if e != null else SQUARE
