extends MissionScript
## Mission 5, "Counterbattery": at dawn, three enemy mortar teams on the
## rise past the village shell the trench line. Each team is a mortar pit
## and two crew: wreck the pit (grenade, rocket, drone, bomb) or kill the
## crew. Every barrage wears the line down, and each team still firing makes
## the barrages bigger and quicker. If the line is shelled flat, it's over.

## [pit position]
const TEAMS := [Vector3(-42, 0, -136), Vector3(8, 0, -142), Vector3(46, 0, -130)]
## Line damage per barrage, for each team still firing.
const WEAR_PER_TEAM := 4.0

var pits: Array[MortarPit] = []
var line := 100.0   ## the trench line's state, %
var barrages_fired := 0
var _barrage_timer := 25.0
var _last_left := 3


func setup(_m: Main) -> void:
	objectives = ["Knock out the mortar teams (0/3). Line holding: 100%", "Fall back to the trench"]
	intro_line = "m05_start"
	radio_lines = {
		"m05_start": "Wolf Two, Anvil. Three mortar teams on the rise are walking fire onto our line. Go and shut them up.",
		"m05_team": "Mortar team down. Good work.",
		"m05_line": "Anvil to Wolf Two, the line is taking a beating. Hurry!",
		"m05_done": "All mortars silent. Come on home, Wolf Two.",
		"m05_home": "The line holds. Well done, Wolf Two. Anvil out.",
	}
	outro_line = "m05_home"
	armour_total = 1


func start() -> void:
	for i in TEAMS.size():
		var at: Vector3 = spot("Team%d" % (i + 1), TEAMS[i])
		var pit := place(MortarPit.new(), ground(at)) as MortarPit
		pit.destroyed.connect(_on_team_hit)
		pits.append(pit)
		enemy(at + Vector3(-1.6, 0.1, 1.4), Enemy.Role.RIFLEMAN, "crew_%d" % i, 0.0)
		enemy(at + Vector3(1.6, 0.1, 1.2), Enemy.Role.RIFLEMAN, "crew_%d" % i, 0.0)
	# Covering them: the village garrison, an MG, a sniper and a dug-in IFV.
	for p in numbered("Garrison", [Vector3(-12, 0.1, -78), Vector3(14, 0.1, -82), Vector3(-26, 0.1, -96), Vector3(4, 0.1, -100)]):
		enemy(p, Enemy.Role.RIFLEMAN, "garrison", PI + randf_range(-0.5, 0.5))
	enemy(spot("MGPost", Vector3(-4, 0.1, -70)), Enemy.Role.MACHINE_GUNNER, "garrison", PI)
	enemy(spot("Sniper", Vector3(30, 0.1, -150)), Enemy.Role.SNIPER, "garrison", PI)
	var ifv_at := spot("IFV", Vector3(24, 0, -114))
	armour(ArmouredVehicle.Kind.IFV, ifv_at - Vector3(0, 0.1, 0), PI - 0.2)


## A team is out when its pit is wrecked or its crew is dead.
func team_out(i: int) -> bool:
	return pits[i].is_destroyed or alive("crew_%d" % i).is_empty()


func teams_left() -> int:
	var n := 0
	for i in pits.size():
		if not team_out(i):
			n += 1
	return n


func _on_team_hit() -> void:
	_refresh()


func _refresh() -> void:
	if step() == 0:
		update_objective("Knock out the mortar teams (%d/3). Line holding: %d%%" % [3 - teams_left(), ceili(line)])


func tick(delta: float) -> void:
	var left := teams_left()
	if left < _last_left:
		_last_left = left
		say("m05_team")
		message("Mortar team knocked out (%d/3)" % (3 - left), 2.5)
		_refresh()
	if left == 0:
		return
	_barrage_timer -= delta
	if _barrage_timer <= 0.0:
		_barrage_timer = maxf(18.0, 42.0 - barrages_fired * 3.0) * (1.0 + (3 - left) * 0.3)
		fire_barrage()


## A barrage on the line: on you if you're near it, otherwise somewhere along it.
func fire_barrage() -> void:
	var left := teams_left()
	barrages_fired += 1
	var p := main.random_player().global_position
	var at := Vector3(p.x, 0.0, 0.0) if p.z > -25.0 else Vector3(randf_range(-40.0, 40.0), 0.0, randf_range(-2.0, 2.0))
	MortarBarrage.fire_on(main, at, 2 + left * 2, 14.0)
	line = maxf(0.0, line - WEAR_PER_TEAM * left * (1.0 + barrages_fired * 0.1))
	_refresh()
	if p.z > -25.0:
		message("INCOMING! Mortars on the line!", 3.0)
	if line <= 40.0 and line + WEAR_PER_TEAM * left * 1.5 > 40.0:
		say("m05_line")
	if line <= 0.0:
		fail("MISSION FAILED: THE LINE WAS SHELLED FLAT")


func objective_met(s: int) -> bool:
	if s == 0:
		return teams_left() == 0
	return every_player(in_trench)


func on_objective(s: int) -> void:
	if s == 1:
		say("m05_done")


func objective_position(s: int) -> Variant:
	if s == 1:
		return home_point()
	var best: Variant = null
	var best_d := INF
	for i in pits.size():
		if not team_out(i):
			var d := player().global_position.distance_to(pits[i].global_position)
			if d < best_d:
				best_d = d
				best = pits[i].global_position
	return best
