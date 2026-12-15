extends MissionScript
## Mission 6, "Breakout": we go forward. Our IFV drives from the trench to
## the tree line, through the village and up onto the rise, and its machine
## gun helps you. Enemy anti-tank teams fire rockets at it whenever they see
## it within 110 m: three hits and it's gone, and so is the mission. It waits
## for you if you fall more than 45 m behind.

## Where the IFV goes, leg by leg.
const ROUTE := [Vector3(2, 0, -38), Vector3(10, 0, -70), Vector3(12, 0, -112), Vector3(6, 0, -140)]
## Which leg ends each objective: tree line, through the village, the rise.
const LEG_FOR_STEP := [0, 2, 3]
const AT_RANGE := 110.0
const AT_RELOAD := Vector2(13.0, 19.0)
const HITS_TO_KILL := 3
const STAY_WITH := 45.0

var ifv: ArmouredVehicle
var route: Array[Vector3] = []
var leg := 0
var hits := 0
var _at_timers := {}   ## Enemy -> seconds to its next rocket
var _waiting_shown := false


func setup(_m: Main) -> void:
	objectives = ["Move up to the tree line with the IFV", "Push through the village: kill the anti-tank teams (0/3 left)", "Take the rise with the IFV"]
	intro_line = "m06_start"
	radio_lines = {
		"m06_start": "Wolf Two, Anvil. Iron Six is rolling. Stay with it and keep their rockets off it.",
		"m06_rpg": "R-P-G! Anti-tank team on the IFV!",
		"m06_hit": "Iron Six is hit! Find that team!",
		"m06_village": "Tree line reached. Push into the village with Iron Six.",
		"m06_rise": "Village is ours. Take the rise.",
		"m06_home": "The rise is ours. That's a breakout, Wolf Two. Anvil out.",
	}
	outro_line = "m06_home"
	armour_total = 1


func start() -> void:
	route.clear()
	for i in ROUTE.size():
		route.append(spot("Route%d" % (i + 1), ROUTE[i]))
	ifv = ArmouredVehicle.new()
	ifv.kind = ArmouredVehicle.Kind.IFV
	ifv.friendly = true
	ifv.health = 10000.0   # rockets are counted as hits instead
	ifv.engage_range = 90.0
	ifv.advance_speed = 3.0
	ifv.position = spot("IFVStart", Vector3(4, 0.1, 10)) - Vector3(0, 0.1, 0)
	ifv.rotation.y = 0.0   # facing north
	main.add_child(ifv)
	main._register(ifv)
	ifv.advance_to = route[0]
	# Riflemen in the fields and along the tree line.
	for p in numbered("Field", [Vector3(-20, 0.1, -50), Vector3(24, 0.1, -55), Vector3(-6, 0.1, -60)]):
		enemy(p, Enemy.Role.RIFLEMAN, "field", PI)
	# The village: three anti-tank teams with riflemen and an MG.
	for p in numbered("AT", [Vector3(-10, 0.1, -84), Vector3(18, 0.1, -96), Vector3(-22, 0.1, -104)]):
		enemy(p, Enemy.Role.RIFLEMAN, "at_team", PI)
	for p in numbered("Village", [Vector3(-14, 0.1, -76), Vector3(8, 0.1, -80), Vector3(28, 0.1, -88), Vector3(0, 0.1, -98)]):
		enemy(p, Enemy.Role.RIFLEMAN, "village", PI + randf_range(-0.5, 0.5))
	enemy(spot("VillageMG", Vector3(-4, 0.1, -70)), Enemy.Role.MACHINE_GUNNER, "village", PI)
	# The rise: dug in, with one more anti-tank team and a sniper.
	for p in numbered("Rise", [Vector3(-12, 0.1, -140), Vector3(18, 0.1, -144), Vector3(30, 0.1, -136)]):
		enemy(p, Enemy.Role.RIFLEMAN, "rise", PI)
	enemy(spot("RiseAT", Vector3(-2, 0.1, -146)), Enemy.Role.RIFLEMAN, "at_team_rise", PI).add_to_group("rise")
	enemy(spot("RiseSniper", Vector3(30, 0.1, -150)), Enemy.Role.SNIPER, "rise", PI)



func at_teams() -> Array[Enemy]:
	var out := alive("at_team")
	out.append_array(alive("at_team_rise"))
	return out


func tick(delta: float) -> void:
	if ifv == null or ifv.dead:
		return
	# Waits for you.
	var gap := Vector2(player().global_position.x - ifv.global_position.x, player().global_position.z - ifv.global_position.z).length()
	ifv.hold = gap > STAY_WITH
	if ifv.hold and not _waiting_shown:
		message("Iron Six is waiting for you. Stay with the IFV.", 3.0)
	_waiting_shown = ifv.hold
	# Next leg once this one is done and the objective allows it.
	if leg < route.size() and _arrived():
		var last_leg_now: int = LEG_FOR_STEP[mini(step(), LEG_FOR_STEP.size() - 1)]
		if leg < last_leg_now:
			leg += 1
			ifv.advance_to = route[leg]
	_update_at_teams(delta)
	if step() == 1:
		update_objective("Push through the village: kill the anti-tank teams (%d/3 left)" % alive("at_team").size())


func _arrived() -> bool:
	var to: Vector3 = route[leg] - ifv.global_position
	return Vector2(to.x, to.z).length() < 1.0


func _update_at_teams(delta: float) -> void:
	for e in at_teams():
		if not _at_timers.has(e):
			_at_timers[e] = randf_range(4.0, 8.0)
		var d := e.global_position.distance_to(ifv.global_position)
		if d > AT_RANGE or not _sees_ifv(e):
			continue
		_at_timers[e] -= delta
		if _at_timers[e] <= 0.0:
			_at_timers[e] = randf_range(AT_RELOAD.x, AT_RELOAD.y)
			fire_at_ifv(e)


func _sees_ifv(e: Enemy) -> bool:
	var q := PhysicsRayQueryParameters3D.create(e.global_position + Vector3.UP * 1.5, ifv.aim_point())
	q.exclude = [e.get_rid()]
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and ((hit["collider"] as Node).get_parent() == ifv or hit["collider"] == ifv)


## An anti-tank team fires: a rocket streaks at the IFV and, most of the
## time, hits it.
func fire_at_ifv(e: Enemy) -> void:
	say("m06_rpg")
	message("RPG! Anti-tank team firing on the IFV!", 2.0)
	var from := e.global_position + Vector3.UP * 1.5
	var to := ifv.aim_point() + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.3), randf_range(-0.6, 0.6))
	var rocket := Rocket.new()
	rocket.shooter = e
	rocket.blast_damage = 90.0
	rocket.wall_damage = 0.0
	main.add_child(rocket)
	rocket.remove_from_group("player_rocket")
	rocket.global_position = from
	rocket.look_at(to, Vector3.UP)
	rocket.launch(to - from)
	Sounds.play_3d(main, Sounds.ENEMY_SHOTS.pick_random(), from, 4.0, 0.1)
	var flight := from.distance_to(to) / rocket.speed
	var lands := randf() < 0.75
	main.get_tree().create_timer(flight, false).timeout.connect(func() -> void:
		if lands:
			hit_ifv())


func hit_ifv() -> void:
	if ifv == null or ifv.dead:
		return
	hits += 1
	if hits >= HITS_TO_KILL:
		ifv.damage(ifv.health + ArmouredVehicle.ARMOUR, null)
		fail("MISSION FAILED: THE IFV WAS DESTROYED")
		return
	say("m06_hit")
	message("The IFV is hit! (%d of %d)" % [hits, HITS_TO_KILL], 3.0)
	Effects.burn(ifv, Vector3(0, 2.0, 1.0), 0.8 * hits, 600.0)


func objective_met(s: int) -> bool:
	if ifv == null or ifv.dead:
		return false
	var at_end: bool = leg == LEG_FOR_STEP[s] and _arrived()
	match s:
		0:
			return at_end
		1:
			return at_end and alive("at_team").is_empty()
		2:
			return at_end and alive("rise").is_empty()
	return false


func on_objective(s: int) -> void:
	say(["", "m06_village", "m06_rise"][s])


func objective_position(s: int) -> Variant:
	if s == 1 and not alive("at_team").is_empty():
		return nearest_enemy("at_team")
	if s == 2 and not alive("rise").is_empty():
		return nearest_enemy("rise")
	return ifv.global_position if ifv else null
