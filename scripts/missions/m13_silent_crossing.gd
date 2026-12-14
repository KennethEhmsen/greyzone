extends MissionScript
## Mission 13, "Silent Crossing": night, forest and river map. Get across
## the river and into the forester's camp without raising the alarm, deal
## with their radio operator, and hold the camp while the platoon crosses.
##
## Stealth: an alert meter fills while any enemy is fighting or searching
## for you and drains when they settle. At 100% the alarm goes up: their
## reserve comes from the sawmill and drones start flying. That doesn't fail
## the mission, but it makes the hold much harder.

const CAMP := Vector3(-40, 1.5, -130)
const HOLD_TIME := 75.0

var alert := 0.0          ## 0..100
var alarm := false
var hold_left := HOLD_TIME
var _shown := ""
var _drone_timer := 30.0


func setup(_m: Main) -> void:
	objectives = ["Cross the river without being seen (knee deep at the ford, far west)", "Silence the radio operator at the forester's camp", "Hold the camp while the platoon crosses: 75 s"]
	farmland_civilians = false
	enemy_drones = false
	intro_line = "m13_start"
	radio_lines = {
		"m13_start": "Wolf Two, Anvil. Quiet crossing tonight. The ford is in the west. Nobody hears you, nobody sees you.",
		"m13_across": "You're across. Their radio post is in the forester's camp. Shut it down before he talks.",
		"m13_alarm": "They're on to you! The whole bank is waking up!",
		"m13_radio": "Radio's down. Platoon is crossing now. Hold that camp.",
		"m13_home": "Platoon is across. Nice and quiet, Wolf Two. Anvil out.",
	}
	outro_line = "m13_home"


func start() -> void:
	# Sentries walking the north bank.
	var bank_w: Array[Vector3] = [_bank(-110.0), _bank(-70.0), _bank(-40.0)]
	var bank_e: Array[Vector3] = [_bank(-10.0), _bank(20.0), _bank(70.0)]
	enemy(bank_w[0], Enemy.Role.RIFLEMAN, "sentry", 0.0, bank_w)
	enemy(bank_e[1], Enemy.Role.RIFLEMAN, "sentry", 0.0, bank_e)
	enemy(bank_e[2] + Vector3(4, 0, -3), Enemy.Role.RIFLEMAN, "sentry", 0.0, bank_e)
	# The bridge guard, wide awake (and an MG).
	var nz := RiverLayout.river_z(RiverLayout.BRIDGE_X) - 25.0
	enemy(Vector3(34, 0.5, nz), Enemy.Role.MACHINE_GUNNER, "guard", 0.0)
	enemy(Vector3(46, 0.5, nz - 2.0), Enemy.Role.RIFLEMAN, "guard", 0.0)
	# The camp: the radio operator and three more.
	enemy(CAMP + Vector3(2, 0, -6), Enemy.Role.RIFLEMAN, "radio", 0.0)
	for p: Vector3 in [CAMP + Vector3(-8, 0, 10), CAMP + Vector3(8, 0, 12), CAMP + Vector3(12, 0, -4)]:
		enemy(p, Enemy.Role.RIFLEMAN, "camp", 0.0)
	# A sniper watching the river from the woods.
	enemy(Vector3(-5, 1.0, -105), Enemy.Role.SNIPER, "watch", 0.0)
	for e in alive():
		e.sight_range *= 0.8   # tired, at night


func _bank(x: float) -> Vector3:
	return Vector3(x, 0.5, RiverLayout.river_z(x) - RiverLayout.RIVER_HALF_WIDTH - 9.0)


func tick(delta: float) -> void:
	var fighting := false
	var searching := false
	for e in alive():
		if e.state == Enemy.State.COMBAT or e.state == Enemy.State.FLANK:
			fighting = true
		elif e.state == Enemy.State.SEARCH or e.state == Enemy.State.COVER:
			searching = true
	if not alarm:
		if fighting:
			alert += 30.0 * delta
		elif searching:
			alert += 8.0 * delta
		else:
			alert -= 3.0 * delta
		alert = clampf(alert, 0.0, 100.0)
		if alert >= 100.0:
			raise_alarm()
	if alarm:
		_drone_timer -= delta
		if _drone_timer <= 0.0:
			_drone_timer = randf_range(35.0, 55.0)
			main.spawn_enemy_drone(Vector3(randf_range(-60, 80), 30, -200))
			say("drone_warning")
	if step() == 2:
		hold_left = maxf(0.0, hold_left - delta)
	_show()


func raise_alarm() -> void:
	if alarm:
		return
	alarm = true
	alert = 100.0
	say("m13_alarm")
	message("ALARM! Their reserve is coming from the sawmill.", 4.0)
	for i in 6:
		var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
		var e := enemy(Vector3(60 + randf_range(-10, 10), 2.0, -170 + randf_range(-8, 8)), role, "reserve")
		e.assault_point = CAMP + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))


func _show() -> void:
	var text := ""
	match step():
		0:
			text = "Cross the river without being seen. Alert: %d%%" % roundi(alert)
		1:
			text = "Silence the radio operator at the forester's camp. Alert: %s" % ("ALARM" if alarm else "%d%%" % roundi(alert))
		2:
			text = "Hold the camp while the platoon crosses: %d s" % ceili(hold_left)
	if text != _shown:
		_shown = text
		update_objective(text)


func objective_met(s: int) -> bool:
	match s:
		0:
			return every_player(func(p: Vector3) -> bool: return p.z < RiverLayout.river_z(p.x) - RiverLayout.RIVER_HALF_WIDTH - 4.0)
		1:
			return alive("radio").is_empty()
		2:
			return hold_left <= 0.0
	return false


func on_objective(s: int) -> void:
	match s:
		1:
			say("m13_across")
		2:
			say("m13_radio")
			# Without the alarm, only a patrol stumbles onto you.
			var n := 6 if alarm else 3
			for i in n:
				var e := enemy(Vector3(randf_range(-80, 0), 1.0, randf_range(-200, -180)), Enemy.Role.RIFLEMAN, "counter")
				e.assault_point = CAMP + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))


func objective_position(s: int) -> Variant:
	match s:
		0:
			return Vector3(RiverLayout.FORD_X, 0, RiverLayout.river_z(RiverLayout.FORD_X))
		1:
			var r: Variant = nearest_enemy("radio")
			return r if r != null else CAMP
	return CAMP
