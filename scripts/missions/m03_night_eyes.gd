extends MissionScript
## Mission 3, "Night Eyes": night recon across the steppe (m03_steppe). Mark four enemy
## positions by holding binoculars, a scope or a drone camera on each for a
## couple of seconds, then get back to the trench. Artillery lands on what
## you marked. Being seen isn't a failure, but it brings a hunting party.

## Seconds a position has to stay in view to be marked.
const MARK_TIME := 2.0
## How far away you can make one out at night.
const MARK_RANGE := 230.0
## [name, map spot, fallback (the farmland), how high to look]
const TARGET_SPOTS := [
	["machine-gun nest", "Nest", Vector3(-4, 0, -70), 1.0],
	["dug-in tank", "Tank", Vector3(-22, 0, -116), 1.8],
	["mortar team", "Mortar", Vector3(12, 0, -132), 0.8],
	["observation post", "OP", Vector3(30, 0, -148), 1.2],
]

## [name, where to look], filled in from the map in start().
var TARGETS: Array = []

var marked: Array[bool] = [false, false, false, false]
var _progress: Array[float] = [0.0, 0.0, 0.0, 0.0]
var alerted := false
var _strike_timer := -1.0


func setup(_m: Main) -> void:
	objectives = ["Mark enemy positions: binoculars [B], scope or drone camera (0/4)", "Get back to the trench before the artillery lands"]
	enemy_drones = false   # nobody flies at night here
	intro_line = "m03_start"
	radio_lines = {
		"m03_start": "Wolf Two, Anvil. Eyes only tonight. Find their positions, mark them, come home. Don't start a fight.",
		"m03_marked": "Anvil copies. Position marked.",
		"m03_seen": "They've seen you! Patrol heading your way. Break contact!",
		"m03_all": "All four marked. Fire mission is on its way. Get clear of those positions and come home.",
		"m03_home": "Good work tonight, Wolf Two. Watch the fireworks. Anvil out.",
	}
	outro_line = "m03_home"


func start() -> void:
	for t: Array in TARGET_SPOTS:
		TARGETS.append([t[0], spot(t[1], t[2]) + Vector3.UP * float(t[3])])
	var nest := spot("Nest", Vector3(-4, 0, -70))
	var tank_at := spot("Tank", Vector3(-22, 0, -116))
	var mortar := spot("Mortar", Vector3(12, 0, -132))
	var op := spot("OP", Vector3(30, 0, -148))
	# The positions to find.
	enemy(nest, Enemy.Role.MACHINE_GUNNER, "nest", PI)
	var tank := armour(ArmouredVehicle.Kind.TANK_HEAVY, tank_at, PI + 0.15)
	tank.engage_range = 45.0   # buttoned up and half asleep
	place(MortarPit.new(), ground(mortar))
	enemy(mortar + Vector3(-2, 0, 2), Enemy.Role.RIFLEMAN, "crew", PI)
	enemy(mortar + Vector3(2, 0, -2), Enemy.Role.RIFLEMAN, "crew", PI)
	enemy(op, Enemy.Role.SNIPER, "op", 0.0)
	enemy(op + Vector3(-4, 0, 3), Enemy.Role.RIFLEMAN, "op", 0.0)
	# Patrols walking the fields, and sentries.
	var west := spots("PatrolW")
	var east := spots("PatrolE")
	if west.is_empty():
		west = [Vector3(-40, 0, -45), Vector3(-10, 0, -55), Vector3(-30, 0, -62)]
		east = [Vector3(35, 0, -48), Vector3(8, 0, -58), Vector3(28, 0, -66)]
	enemy(west[0], Enemy.Role.RIFLEMAN, "patrol", 0.0, west)
	enemy(west[0] + Vector3(2, 0, 1), Enemy.Role.RIFLEMAN, "patrol", 0.0, west)
	enemy(east[0], Enemy.Role.RIFLEMAN, "patrol", 0.0, east)
	enemy(east[0] + Vector3(-2, 0, 1), Enemy.Role.RIFLEMAN, "patrol", 0.0, east)
	enemy(spot("Sentry1", Vector3(8, 0, -95)), Enemy.Role.RIFLEMAN, "sentry", 0.0)
	enemy(spot("Sentry2", Vector3(-16, 0, -104)), Enemy.Role.RIFLEMAN, "sentry", 0.3)
	armour_total = 0


func tick(delta: float) -> void:
	if not alerted and _anyone_fighting():
		alerted = true
		say("m03_seen")
		message("You've been seen! A patrol is coming for you.", 3.5)
		for i in 3:
			var e := enemy(spot("HunterFrom", Vector3(0, 0, -100)) + Vector3(randf_range(-20, 20), 0.1, 0), Enemy.Role.RIFLEMAN, "hunters")
			e.assault_point = player().global_position
	if step() == 0:
		_update_marking(delta)
	if _strike_timer > 0.0:
		_strike_timer -= delta
		if _strike_timer <= 0.0:
			_fire_mission()


func _anyone_fighting() -> bool:
	for e in alive():
		if e.state == Enemy.State.COMBAT:
			return true
	return false


## Marks a position when it stays near the middle of whatever you're
## looking through (binoculars, a scope, a drone camera) with nothing in
## the way.
func _update_marking(delta: float) -> void:
	var looking := main.drone != null or player().optic != Player.Optic.NONE
	var cam := main.get_viewport().get_camera_3d()
	if not looking or cam == null:
		return
	for i in TARGETS.size():
		if marked[i]:
			continue
		if _in_view(cam, TARGETS[i][1]):
			_progress[i] += delta
			if _progress[i] >= MARK_TIME:
				mark(i)
		else:
			_progress[i] = maxf(0.0, _progress[i] - delta)


func _in_view(cam: Camera3D, p: Vector3) -> bool:
	var from := cam.global_position
	if from.distance_to(p) > MARK_RANGE or cam.is_position_behind(p):
		return false
	var screen := cam.unproject_position(p)
	var size := main.get_viewport().get_visible_rect().size
	if (screen - size * 0.5).length() > size.y * 0.18:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, p)
	q.exclude = [player().get_rid()]
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(p) < 4.0


func mark(i: int) -> void:
	if marked[i]:
		return
	marked[i] = true
	var n := marked.count(true)
	message("Marked: %s (%d/4)" % [TARGETS[i][0], n], 2.5)
	update_objective("Mark enemy positions: binoculars [B], scope or drone camera (%d/4)" % n)
	say("m03_marked")


func objective_met(s: int) -> bool:
	if s == 0:
		return marked.count(true) == TARGETS.size()
	return every_player(in_trench)


func on_objective(s: int) -> void:
	if s == 1:
		say("m03_all")
		message("Artillery on the marked positions in 30 s. Get clear!", 4.0)
		_strike_timer = 30.0


func objective_position(s: int) -> Variant:
	if s == 1:
		return home_point()
	# The nearest position not marked yet.
	var best: Variant = null
	var best_d := INF
	for i in TARGETS.size():
		if not marked[i]:
			var d := player().global_position.distance_to(TARGETS[i][1])
			if d < best_d:
				best_d = d
				best = TARGETS[i][1]
	return best


## The payoff: shells on every marked position.
func _fire_mission() -> void:
	for i in TARGETS.size():
		var at: Vector3 = TARGETS[i][1]
		main.get_tree().create_timer(i * 2.5, false).timeout.connect(func() -> void:
			MortarBarrage.fire_on(main, Vector3(at.x, 0.0, at.z), 6, 8.0))
