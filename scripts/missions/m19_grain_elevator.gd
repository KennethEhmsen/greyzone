extends MissionScript
## Mission 19, "Grain Elevator": the tallest thing for miles. Clear the
## elevator and its shed, climb to the roof, then spot for the guns: hold
## your binoculars (or scope, or a drone's camera) on each of the three
## targets assembling north of the junction until it is marked, and our
## artillery lands on it a few seconds later. Then hold the roof while they
## come for their spotter.

const MARK_TIME := 2.0
const STRIKE_DELAY := 8.0
const HOLD_TIME := 60.0
## [name, where]: the enemy gathering north of the yard.
const TARGETS := [
	["Tank platoon", Vector3(36, 0, -238)],
	["Mortar line", Vector3(116, 0, -228)],
	["Truck park", Vector3(-30, 0, -248)],
]

var elevator: CityBuilding
var marked: Array[bool] = [false, false, false]
var struck: Array[bool] = [false, false, false]
var hold_left := HOLD_TIME
var _progress: Array[float] = [0.0, 0.0, 0.0]
var _target_nodes := {}   ## index -> Array of nodes destroyed by the strike
var _counter_sent := false


func setup(_m: Main) -> void:
	objectives = ["Clear the grain elevator", "Climb to the elevator roof", "Mark targets for the artillery (0/3)", "Hold the roof"]
	farmland_civilians = false
	intro_line = "m19_start"
	radio_lines = {
		"m19_start": "Wolf Two, Anvil. Get to the top of that elevator. From up there you can see everything they're bringing up. Our guns are waiting for you.",
		"m19_up": "You're on top. Binoculars out. Guns are ready.",
		"m19_marked": "Target received. Shot, over.",
		"m19_splash": "Splash. Good effect on target.",
		"m19_counter": "They know where the spotter is. Hold that roof!",
		"m19_home": "Their attack is broken before it started. Anvil out.",
	}
	outro_line = "m19_home"
	armour_total = 2
	main.first_enemy_drone_delay = 70.0


## TARGETS, where this map puts them.
var targets: Array = []


func start() -> void:
	targets.clear()
	for i in TARGETS.size():
		targets.append([TARGETS[i][0], spot(["TargetTanks", "TargetMortars", "TargetTrucks"][i], TARGETS[i][1])])
	elevator = building("Elevator")
	garrison(elevator, "elevator", 1, 3, 10)
	garrison(building("ElevatorShed"), "elevator", 1, 0)
	for p in numbered("ElevatorGuard", [Vector3(-70, 0.1, -160), Vector3(-98, 0.1, -164), Vector3(-80, 0.1, -150)]):
		enemy(p, Enemy.Role.RIFLEMAN, "elevator", PI)
	# Yard sentries between us and it.
	for p in numbered("Sentry", [Vector3(-60, 0.1, -96), Vector3(-30, 0.1, -110), Vector3(-90, 0.1, -128)]):
		enemy(p, Enemy.Role.RIFLEMAN, "yard", PI)
	# What they're gathering: tanks, a mortar line and trucks, each with men.
	_target_nodes[0] = [armour(ArmouredVehicle.Kind.TANK_HEAVY, targets[0][1], 0.0), armour(ArmouredVehicle.Kind.TANK_HEAVY, targets[0][1] + Vector3(12, 0, -4), 0.0)]
	for n: ArmouredVehicle in _target_nodes[0]:
		n.hold = true
	_target_nodes[1] = []
	for k in 2:
		_target_nodes[1].append(place(MortarPit.new(), targets[1][1] + Vector3(k * 8 - 4, 0, 0)))
	_target_nodes[2] = []
	for k in 3:
		var t := SupplyTruck.new()
		_target_nodes[2].append(place(t, targets[2][1] + Vector3(k * 7 - 7, 0, k % 2 * 3)))
		t.remove_from_group("objective_truck")
	for i in targets.size():
		for k in 3:
			enemy(targets[i][1] + Vector3(randf_range(-8, 8), 0.1, randf_range(4, 10)), Enemy.Role.RIFLEMAN, "target_%d" % i, PI)


func tick(delta: float) -> void:
	match step():
		0:
			update_objective("Clear the grain elevator (%d left)" % alive("elevator").size())
		2:
			for i in targets.size():
				if marked[i]:
					continue
				if looking_at(targets[i][1] + Vector3.UP * 1.5, 320.0):
					_progress[i] += delta
					if _progress[i] >= MARK_TIME:
						mark(i)
				else:
					_progress[i] = maxf(0.0, _progress[i] - delta)
		3:
			hold_left = maxf(0.0, hold_left - delta)
			update_objective("Hold the roof (%d s)" % ceili(hold_left))


func mark(i: int) -> void:
	if marked[i]:
		return
	marked[i] = true
	say("m19_marked")
	message("Marked: %s. Shot, over." % targets[i][0], 2.5)
	update_objective("Mark targets for the artillery (%d/3)" % marked.count(true))
	main.get_tree().create_timer(STRIKE_DELAY, false).timeout.connect(strike.bind(i))


## Our artillery lands on target `i`: a heavy barrage that wrecks what's there.
func strike(i: int) -> void:
	if struck[i] or not is_instance_valid(main):
		return
	struck[i] = true
	say("m19_splash")
	MortarBarrage.fire_on(main, targets[i][1], 10, 14.0)
	for n: Node in _target_nodes[i]:
		if not is_instance_valid(n):
			continue
		if n is ArmouredVehicle:
			(n as ArmouredVehicle).damage((n as ArmouredVehicle).health + ArmouredVehicle.ARMOUR + 1.0, null)
		elif n is SupplyTruck:
			var src := Node.new()
			src.add_to_group("player_rocket")   # SupplyTruck only burns for a rocket
			main.add_child(src)
			(n as SupplyTruck).damage(1000.0, src)
			src.queue_free()
		elif n.has_method("damage"):
			n.call("damage", 1000.0)
	for e in alive("target_%d" % i):
		e.damage(1000.0, null)


func send_counter() -> void:
	say("m19_counter")
	message("They're coming for the elevator!", 3.0)
	for i in 8:
		var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
		var e := enemy(spot("CounterFrom", Vector3(-90, 0.1, -232)) + Vector3(randf_range(-50, 50), 0, randf_range(-7, 7)), role, "counter", 0.0)
		if role == Enemy.Role.RIFLEMAN and elevator:
			var spots := elevator.room_points(0)
			e.assault_point = spots[i % spots.size()] if not spots.is_empty() else elevator.global_position


func objective_met(s: int) -> bool:
	match s:
		0:
			return alive("elevator").is_empty()
		1:
			return on_roof_of(elevator)
		2:
			return struck.all(func(b: bool) -> bool: return b)
		_:
			return hold_left <= 0.0


func on_objective(s: int) -> void:
	if s == 2:
		say("m19_up")
		message("Binoculars [B]: hold them on each target until it's marked.", 4.0)
	elif s == 3 and not _counter_sent:
		_counter_sent = true
		send_counter()


func objective_position(s: int) -> Variant:
	match s:
		0:
			return nearest_enemy("elevator")
		1:
			return elevator.global_position if elevator else null
		2:
			for i in targets.size():
				if not marked[i]:
					return targets[i][1]
			return null
		_:
			return nearest_enemy("counter")
