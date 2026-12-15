extends MissionScript
## Mission 7, "Outskirts": into Ironbridge from the south. Three apartment
## buildings on the edge of town are held, a few men on every floor and a
## machine gunner at a window. Clear them room by room (people still live in
## the yards: check your targets), then hold the first crossroads when they
## counter-attack.

const TARGETS := ["B10_N", "B20_N", "B40_N"]
const CROSSROADS := Vector3(0, 0, -58)

var crossroads := CROSSROADS
var _counter_sent := false
var _last_cleared := 0


func setup(_m: Main) -> void:
	objectives = ["Clear the buildings on the edge of town (0/3)", "Hold the first crossroads against their counter-attack"]
	farmland_civilians = false
	intro_line = "m07_start"
	radio_lines = {
		"m07_start": "Wolf Two, Anvil. Welcome to Ironbridge. Three buildings on the edge are held. Clear them room by room. Civilians in the yards, watch your fire.",
		"m07_clear": "Building clear.",
		"m07_counter": "Enemy moving south on the boulevard! Hold the crossroads!",
		"m07_home": "Outskirts are ours. Good work, Wolf Two. Anvil out.",
	}
	outro_line = "m07_home"


func start() -> void:
	crossroads = spot("Crossroads", CROSSROADS)
	city_civilians()
	for i in TARGETS.size():
		garrison(building(TARGETS[i]), "bldg_%d" % i, 1, 1)
	# A patrol walking the street in front of them.
	var west := spot("PatrolW", CityLevel.block_center(1, 0) + Vector3(0, 0.1, 26))
	var east := spot("PatrolE", CityLevel.block_center(3, 0) + Vector3(0, 0.1, 26))
	enemy(west, Enemy.Role.RIFLEMAN, "patrol", 0.0, [west, east] as Array[Vector3])
	enemy(west + Vector3(2, 0, 0), Enemy.Role.RIFLEMAN, "patrol", 0.0, [west, east] as Array[Vector3])


func cleared() -> int:
	var n := 0
	for i in TARGETS.size():
		if alive("bldg_%d" % i).is_empty():
			n += 1
	return n


func tick(_delta: float) -> void:
	var n := cleared()
	if n != _last_cleared:
		_last_cleared = n
		say("m07_clear")
		message("Building clear (%d/3)" % n, 2.5)
		if step() == 0:
			update_objective("Clear the buildings on the edge of town (%d/3)" % n)


func objective_met(s: int) -> bool:
	if s == 0:
		return cleared() == TARGETS.size()
	return _counter_sent and alive("counter").is_empty()


func on_objective(s: int) -> void:
	if s == 1 and not _counter_sent:
		_counter_sent = true
		say("m07_counter")
		message("Counter-attack from the north!", 3.0)
		for i in 7:
			var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
			var e := enemy(spot("CounterFrom", Vector3(0, 0.1, -110)) + Vector3(randf_range(-30, 30), 0, randf_range(-10, 10)), role, "counter")
			if role == Enemy.Role.RIFLEMAN:
				e.assault_point = crossroads + Vector3(randf_range(-10, 10), 0, randf_range(-6, 6))


func objective_position(s: int) -> Variant:
	if s == 0:
		for i in TARGETS.size():
			if not alive("bldg_%d" % i).is_empty():
				return nearest_enemy("bldg_%d" % i)
		return null
	var e: Variant = nearest_enemy("counter")
	return e if e != null else crossroads
