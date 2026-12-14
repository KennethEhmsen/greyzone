extends MissionScript
## Mission 3, "Night Eyes": night recon on the farmland map. Mark four enemy
## positions by holding binoculars, a scope or a drone camera on each for a
## couple of seconds, then get back to the trench. Artillery lands on what
## you marked. Being seen isn't a failure, but it brings a hunting party.

## Seconds a position has to stay in view to be marked.
const MARK_TIME := 2.0
## How far away you can make one out at night.
const MARK_RANGE := 230.0
## [name, where to look]
const TARGETS := [
	["machine-gun nest", Vector3(-4, 1.0, -70)],
	["dug-in tank", Vector3(-22, 1.8, -116)],
	["mortar team", Vector3(12, 0.8, -132)],
	["observation post", Vector3(30, 1.2, -148)],
]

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
	# The positions to find.
	enemy(Vector3(-4, 0.1, -70), Enemy.Role.MACHINE_GUNNER, "nest", PI)
	var tank := armour(ArmouredVehicle.Kind.TANK_HEAVY, Vector3(-22, 0, -116), PI + 0.15)
	tank.engage_range = 45.0   # buttoned up and half asleep
	var pit := MortarPit.new()
	pit.position = ground(Vector3(12, 0, -132))
	main.add_child(pit)
	enemy(Vector3(10, 0.1, -130), Enemy.Role.RIFLEMAN, "crew", PI)
	enemy(Vector3(14, 0.1, -134), Enemy.Role.RIFLEMAN, "crew", PI)
	enemy(Vector3(30, 0.1, -150), Enemy.Role.SNIPER, "op", 0.0)
	enemy(Vector3(26, 0.1, -147), Enemy.Role.RIFLEMAN, "op", 0.0)
	# Patrols walking the fields between the tree lines, and village sentries.
	var west: Array[Vector3] = [Vector3(-40, 0, -45), Vector3(-10, 0, -55), Vector3(-30, 0, -62)]
	var east: Array[Vector3] = [Vector3(35, 0, -48), Vector3(8, 0, -58), Vector3(28, 0, -66)]
	enemy(west[0], Enemy.Role.RIFLEMAN, "patrol", 0.0, west)
	enemy(west[0] + Vector3(2, 0, 1), Enemy.Role.RIFLEMAN, "patrol", 0.0, west)
	enemy(east[0], Enemy.Role.RIFLEMAN, "patrol", 0.0, east)
	enemy(east[0] + Vector3(-2, 0, 1), Enemy.Role.RIFLEMAN, "patrol", 0.0, east)
	enemy(Vector3(8, 0.1, -95), Enemy.Role.RIFLEMAN, "sentry", 0.0)
	enemy(Vector3(-16, 0.1, -104), Enemy.Role.RIFLEMAN, "sentry", 0.3)
	armour_total = 0


func tick(delta: float) -> void:
	if not alerted and _anyone_fighting():
		alerted = true
		say("m03_seen")
		message("You've been seen! A patrol is coming for you.", 3.5)
		for i in 3:
			var e := enemy(Vector3(randf_range(-20, 20), 0.1, -100), Enemy.Role.RIFLEMAN, "hunters")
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
	return in_trench(player().global_position)


func on_objective(s: int) -> void:
	if s == 1:
		say("m03_all")
		message("Artillery on the marked positions in 30 s. Get clear!", 4.0)
		_strike_timer = 30.0


func objective_position(s: int) -> Variant:
	if s == 1:
		return Vector3(clampf(player().global_position.x, -40.0, 40.0), 0.0, 0.0)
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
