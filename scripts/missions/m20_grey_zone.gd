extends MissionScript
## Mission 20, "Grey Zone": the finale. With the whole of Wolf company behind
## you, take the junction: the station first, then through the yard past
## their armour, then the depot. Then hold it against everything they have
## left, two waves under mortar fire and drones, until the last of them
## breaks. Lose the depot (five of them inside its yard for 20 s) and it fails.

const FriendlyScene := preload("res://scenes/friendly.tscn")
const DEPOT := Vector3(100, 0, -172)
const WAVES := 2
const OVERRUN_COUNT := 5
const OVERRUN_TIME := 20.0

var wave := 0
var overrun := 0.0
var _next_wave := 25.0
var _mortar_timer := 20.0
var _yard_armour: Array[ArmouredVehicle] = []
var _wave_armour: Array[ArmouredVehicle] = []


func setup(_m: Main) -> void:
	objectives = ["Take the station", "Push through the yard: knock out their armour (0/2)", "Take the depot", "Hold the junction (wave 1 of 2)"]
	farmland_civilians = false
	intro_line = "m20_start"
	radio_lines = {
		"m20_start": "All Wolf callsigns, Anvil. This is it. The junction, then the depot. Everything we've got is with you, Wolf Two.",
		"m20_station": "Station's ours. Armour in the yard, get rockets on it.",
		"m20_yard": "Yard is clear. Push on to the depot!",
		"m20_depot": "Depot taken. Dig in. They're throwing everything at us.",
		"m20_wave": "Here they come again!",
		"m20_mortar": "Incoming!",
		"m20_overrun": "They're in the depot yard! Push them out!",
		"m20_home": "It's over. The junction is ours. The grey zone is ours. Go home, Wolf Two. Anvil out.",
	}
	outro_line = "m20_home"
	armour_total = 5
	main.first_enemy_drone_delay = 60.0


## Where the depot's ground is on this map (DEPOT on the rail junction).
var depot := DEPOT


func start() -> void:
	depot = spot("DepotYard", DEPOT)
	var home := player().global_position
	# Wolf One and Wolf Three on your flanks.
	for i in 4:
		var f: Friendly = FriendlyScene.instantiate()
		f.callsign = ["Wolf One-One", "Wolf One-Two", "Wolf Three-One", "Wolf Three-Two"][i]
		f.leader = player()
		f.slot_offset = Vector3(-7.5 + i * 5.0, 0, 6.0)
		f.position = home + Vector3(-7.5 + i * 5.0, 0.1, 6.0)
		main.add_child(f)
	garrison(building("Station"), "station", 2, 1)
	for p in numbered("StationGuard", [Vector3(-20, 0.1, -58), Vector3(20, 0.1, -58), Vector3(-46, 0.1, -54), Vector3(0, 0.1, -80), Vector3(-26, 0.1, -80)]):
		enemy(p, Enemy.Role.RIFLEMAN, "station", PI)
	# The yard: armour between the wagons and infantry with it.
	_yard_armour.append(armour(ArmouredVehicle.Kind.TANK_HEAVY, spot("YardTank", Vector3(-70, 0.1, -110)) - Vector3(0, 0.1, 0), PI))
	_yard_armour.append(armour(ArmouredVehicle.Kind.IFV, spot("YardIFV", Vector3(56, 0.1, -120)) - Vector3(0, 0.1, 0), PI))
	for v in _yard_armour:
		v.hold = true
	for p in numbered("Yard", [Vector3(-50, 0.1, -100), Vector3(-80, 0.1, -128), Vector3(0, 0.1, -112), Vector3(30, 0.1, -128), Vector3(70, 0.1, -100), Vector3(50, 0.1, -140)]):
		enemy(p, Enemy.Role.RIFLEMAN, "yard", PI)
	enemy(spot("YardMG", Vector3(-10, 0.1, -128)), Enemy.Role.MACHINE_GUNNER, "yard", PI)
	var tower := building("Elevator")
	if tower:
		var w := tower.window_points(7, 1)
		if not w.is_empty():
			enemy(w[0], Enemy.Role.SNIPER, "yard", PI, [w[0]] as Array[Vector3])
	garrison(building("Depot"), "depot", 3, 0)
	garrison(building("SignalBox"), "depot", 1, 2)
	for p in numbered("DepotGuard", [Vector3(86, 0.1, -168), Vector3(116, 0.1, -168), Vector3(100, 0.1, -160)]):
		enemy(p, Enemy.Role.RIFLEMAN, "depot", PI)


func armour_left(list: Array[ArmouredVehicle]) -> int:
	return list.filter(func(v: ArmouredVehicle) -> bool: return is_instance_valid(v) and not v.dead).size()


func wave_alive() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for i in range(1, wave + 1):
		out.append_array(alive("wave_%d" % i))
	return out


func in_depot() -> int:
	return alive().filter(func(e: Enemy) -> bool:
		return Vector2(e.global_position.x - depot.x, e.global_position.z - depot.z).length() < 22.0).size()


func tick(delta: float) -> void:
	match step():
		0:
			update_objective("Take the station (%d left)" % alive("station").size())
		1:
			update_objective("Push through the yard: knock out their armour (%d/2)" % (2 - armour_left(_yard_armour)))
		2:
			update_objective("Take the depot (%d left)" % alive("depot").size())
		3:
			_hold(delta)


func _hold(delta: float) -> void:
	if in_depot() >= OVERRUN_COUNT:
		if overrun == 0.0:
			say("m20_overrun")
			message("They're in the depot yard! Push them out!", 2.5)
		overrun += delta
		if overrun >= OVERRUN_TIME:
			fail("MISSION FAILED: THE DEPOT WAS OVERRUN")
			return
	else:
		overrun = maxf(0.0, overrun - delta * 0.5)
	if wave < WAVES and wave_alive().is_empty() and armour_left(_wave_armour) == 0:
		_next_wave -= delta
		if _next_wave <= 0.0:
			send_wave()
	if wave >= 1 and not wave_alive().is_empty():
		_mortar_timer -= delta
		if _mortar_timer <= 0.0:
			_mortar_timer = randf_range(28.0, 40.0)
			say("m20_mortar")
			MortarBarrage.fire_on(main, depot + Vector3(randf_range(-14, 14), 0, randf_range(-10, 10)), 6, 18.0)
	if wave == 0:
		update_objective("Hold the junction: get ready (%d s)" % ceili(_next_wave))
	else:
		update_objective("Hold the junction (wave %d of %d, %d enemies)" % [wave, WAVES, wave_alive().size() + armour_left(_wave_armour)])


func send_wave() -> void:
	wave += 1
	_next_wave = 25.0
	say("m20_wave")
	message("Wave %d of %d!" % [wave, WAVES], 3.0)
	var tag := "wave_%d" % wave
	for i in 8 + wave * 3:
		var role := Enemy.Role.MACHINE_GUNNER if i % 6 == 0 else Enemy.Role.RIFLEMAN
		var e := enemy(spot("WaveFrom", Vector3(95, 0.1, -238)) + Vector3(randf_range(-55, 55), 0, randf_range(-7, 7)), role, tag, 0.0)
		if role == Enemy.Role.RIFLEMAN:
			e.assault_point = depot + Vector3(randf_range(-14, 14), 0, randf_range(-6, 10))
	var kinds := [ArmouredVehicle.Kind.IFV] if wave == 1 else [ArmouredVehicle.Kind.TANK_HEAVY, ArmouredVehicle.Kind.IFV]
	for k in kinds.size():
		var v := armour(kinds[k], spot("ArmourFrom", Vector3(70, 0.1, -240)) + Vector3(k * 30, -0.1, 0), 0.0)
		v.advance_to = depot + Vector3(-20 + k * 30, 0, -30)
		_wave_armour.append(v)
	for k in wave:
		main.spawn_enemy_drone()


func objective_met(s: int) -> bool:
	match s:
		0:
			return alive("station").is_empty()
		1:
			return armour_left(_yard_armour) == 0
		2:
			return alive("depot").is_empty()
		_:
			return wave == WAVES and wave_alive().is_empty() and armour_left(_wave_armour) == 0


func on_objective(s: int) -> void:
	match s:
		1:
			say("m20_station")
		2:
			say("m20_yard")
		3:
			say("m20_depot")
			message("Depot taken. Dig in: they'll throw everything at it.", 3.0)


func objective_position(s: int) -> Variant:
	match s:
		0:
			return nearest_enemy("station")
		1:
			for v in _yard_armour:
				if is_instance_valid(v) and not v.dead:
					return v.global_position
			return null
		2:
			return nearest_enemy("depot")
		_:
			for v in _wave_armour:
				if is_instance_valid(v) and not v.dead:
					return v.global_position
			var e: Variant = nearest_enemy()
			return e if e != null else depot
