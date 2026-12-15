extends MissionScript
## Mission 10, "Supply Run": at night, get a supply truck from our start
## line through the streets to Wolf Three's platoon, cut off at a crossroads
## west of the square. The truck drives itself along the route but stops
## when you fall 35 m behind or an enemy is close in front of it. Anti-tank
## teams in the side streets fire rockets at it: two hits and it burns.

const FriendlyScene := preload("res://scenes/friendly.tscn")
const ROUTE := [Vector3(4, 0, 20), Vector3(4, 0, -58), Vector3(-56, 0, -58), Vector3(-56, 0, -114), Vector3(-56, 0, -166)]
const SPEED := 3.5
const STAY_WITH := 35.0
const AT_RANGE := 80.0
const HITS_TO_KILL := 2

var truck: SupplyTruck
var leg := 0
var hits := 0
var _at_timers := {}
var _waiting_shown := false


func setup(_m: Main) -> void:
	objectives = ["Escort the supply truck to the crossroads by the square", "Help Wolf Three's platoon unload: clear the crossroads"]
	farmland_civilians = false
	intro_line = "m10_start"
	radio_lines = {
		"m10_start": "Wolf Two, Anvil. Wolf Three is out of ammo and water west of the square. Get that truck to them. It's dark, so listen for drones.",
		"m10_rpg": "R-P-G on the truck!",
		"m10_hit": "The truck's hit! One more and it's gone!",
		"m10_there": "Truck's at the crossroads. Clear the area so they can unload.",
		"m10_home": "Wolf Three is resupplied. Well done, Wolf Two. Anvil out.",
	}
	outro_line = "m10_home"
	main.first_enemy_drone_delay = 25.0


func start() -> void:
	truck = SupplyTruck.new()
	main.add_child(truck)
	main._register(truck)
	truck.remove_from_group("objective_truck")
	truck.global_position = ROUTE[0]
	# Wolf Three, dug in at the crossroads.
	for i in 3:
		var f: Friendly = FriendlyScene.instantiate()
		f.callsign = "Wolf Three-%d" % (i + 1)
		f.position = ROUTE[ROUTE.size() - 1] + Vector3(-4 + i * 4, 0.1, 6)
		main.add_child(f)
	# Anti-tank teams in the side streets, riflemen along the way, and a
	# force pressing Wolf Three.
	for p: Vector3 in [Vector3(-30, 0.1, -64), Vector3(-62, 0.1, -96), Vector3(-48, 0.1, -140)]:
		enemy(p, Enemy.Role.RIFLEMAN, "at_team", PI)
	for p: Vector3 in [Vector3(10, 0.1, -40), Vector3(-20, 0.1, -52), Vector3(-66, 0.1, -80), Vector3(-50, 0.1, -110), Vector3(-64, 0.1, -128)]:
		enemy(p, Enemy.Role.RIFLEMAN, "route", PI)
	for i in 6:
		var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
		enemy(ROUTE[ROUTE.size() - 1] + Vector3(randf_range(-20, 20), 0.1, randf_range(-30, -18)), role, "siege", 0.0)


func tick(delta: float) -> void:
	if truck == null or not is_instance_valid(truck):
		return
	var p := nearest_player(truck.global_position)
	var gap := Vector2(p.x - truck.global_position.x, p.z - truck.global_position.z).length()
	var blocked := false
	for e in alive():
		if e.global_position.distance_to(truck.global_position) < 18.0:
			blocked = true
			break
	var hold := gap > STAY_WITH or blocked
	if hold and gap > STAY_WITH and not _waiting_shown:
		message("The truck waits for you. Stay with it.", 2.5)
	_waiting_shown = hold and gap > STAY_WITH
	if not hold and leg < ROUTE.size() - 1:
		var to: Vector3 = ROUTE[leg + 1] - truck.global_position
		to.y = 0.0
		if to.length() < 0.6:
			leg += 1
		else:
			truck.global_position += to.normalized() * minf(SPEED * delta, to.length())
			truck.rotation.y = atan2(-to.x, -to.z)
	for e in alive("at_team"):
		if not _at_timers.has(e):
			_at_timers[e] = randf_range(3.0, 6.0)
		if e.global_position.distance_to(truck.global_position) > AT_RANGE or not _sees(e):
			continue
		_at_timers[e] -= delta
		if _at_timers[e] <= 0.0:
			_at_timers[e] = randf_range(12.0, 18.0)
			fire_at_truck(e)


func _sees(e: Enemy) -> bool:
	var q := PhysicsRayQueryParameters3D.create(e.global_position + Vector3.UP * 1.5, truck.global_position + Vector3.UP * 1.2)
	q.exclude = [e.get_rid()]
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit["collider"] == truck


func fire_at_truck(e: Enemy) -> void:
	say("m10_rpg")
	message("RPG! They're firing on the truck!", 2.0)
	var from := e.global_position + Vector3.UP * 1.5
	var to := truck.global_position + Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1))
	var rocket := Rocket.new()
	rocket.shooter = e
	rocket.blast_damage = 80.0
	rocket.wall_damage = 0.0
	main.add_child(rocket)
	rocket.remove_from_group("player_rocket")
	rocket.global_position = from
	rocket.look_at(to, Vector3.UP)
	rocket.launch(to - from)
	var lands := randf() < 0.7
	main.get_tree().create_timer(from.distance_to(to) / rocket.speed, false).timeout.connect(func() -> void:
		if lands:
			hit_truck())


func hit_truck() -> void:
	if truck == null or truck.is_destroyed:
		return
	hits += 1
	if hits >= HITS_TO_KILL:
		var src := Node.new()
		src.add_to_group("player_rocket")   # SupplyTruck only burns for a rocket
		main.add_child(src)
		truck.damage(1000.0, src)
		src.queue_free()
		fail("MISSION FAILED: THE SUPPLY TRUCK WAS DESTROYED")
		return
	say("m10_hit")
	message("The truck is hit! One more and it's gone.", 3.0)
	Effects.burn(truck, Vector3(0, 1.8, 1.0), 0.6, 600.0)


func objective_met(s: int) -> bool:
	if truck == null:
		return false
	if s == 0:
		return leg >= ROUTE.size() - 1
	return alive("siege").filter(func(e: Enemy) -> bool: return e.global_position.distance_to(ROUTE[ROUTE.size() - 1]) < 45.0).is_empty()


func on_objective(s: int) -> void:
	if s == 1:
		say("m10_there")


func objective_position(s: int) -> Variant:
	if s == 0:
		return truck.global_position if truck else null
	return nearest_enemy("siege")
