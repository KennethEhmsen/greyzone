extends MissionScript
## Mission 14, "The Bridge": take the road bridge from its guard, plant
## demolition charges on both piers (stand on the spot for a few seconds),
## then hold until their armour comes down the forest road. Get back across
## to the south bank and the charges go off. If a tank gets across first,
## the mission fails.

const PLANT_TIME := 4.0
const PLANT_RADIUS := 2.5

var bridge: RiverBridge
var _bx := RiverLayout.BRIDGE_X
var charges: Array[Vector3] = []
var planted: Array[bool] = [false, false]
var _plant_progress: Array[float] = [0.0, 0.0]
var tanks: Array[ArmouredVehicle] = []
var _armour_sent := false
var _armour_timer := 40.0
var _rz := 0.0


func setup(_m: Main) -> void:
	objectives = ["Take the bridge: clear the guard on the north bank", "Plant charges on both piers (0/2): stand on each marked spot", "Their armour is coming. Get back over to the south bank to blow the bridge"]
	farmland_civilians = false
	player_start = Vector3(30, 1.0, -10)
	intro_line = "m14_start"
	radio_lines = {
		"m14_start": "Wolf Two, Anvil. Take the road bridge and wire it. Their armour must not cross.",
		"m14_taken": "Bridge is yours. Get the charges on both piers.",
		"m14_planted": "Charges set. Armour reported on the forest road, coming your way.",
		"m14_armour": "Tanks on the road! Get across and blow it!",
		"m14_blown": "Bridge is down! Bridge is down!",
		"m14_home": "They're stuck on the far bank. Outstanding, Wolf Two. Anvil out.",
	}
	outro_line = "m14_home"
	armour_total = 2


func start() -> void:
	bridge = main.get_tree().get_first_node_in_group("bridge") as RiverBridge
	_bx = bridge_x()
	_rz = river_z(_bx)
	var deck_y := bridge.span_mid.y if bridge else RiverLayout.BRIDGE_DECK
	charges = [Vector3(_bx, deck_y, _rz + RiverBridge.PIER_GAP), Vector3(_bx, deck_y, _rz - RiverBridge.PIER_GAP)]
	# The guard on the north bank, around the bridge's end.
	var nz := _rz - 25.0
	enemy(Vector3(_bx - 6, 0.5, nz), Enemy.Role.MACHINE_GUNNER, "guard", 0.0)
	for p: Vector3 in [Vector3(_bx + 6, 0.5, nz - 2), Vector3(_bx - 12, 0.5, nz - 8), Vector3(_bx + 10, 0.5, nz - 10), Vector3(_bx - 2, 0.5, nz - 16), Vector3(_bx - 16, 0.5, nz + 2)]:
		enemy(p, Enemy.Role.RIFLEMAN, "guard", 0.0)
	enemy(spot("SniperPost", Vector3(_bx - 30, 0.8, nz - 30)), Enemy.Role.SNIPER, "guard", 0.0)


func tick(delta: float) -> void:
	for v in tanks:
		if v.dead:
			continue
		# Blocked by the broken bridge: it stops at the near end.
		if bridge and bridge.is_destroyed and v.advance_to is Vector3 and (v.advance_to as Vector3).z > _rz - 22.0:
			v.advance_to = Vector3(v.global_position.x, 0, minf(v.global_position.z, _rz - 24.0))
		if v.global_position.z > _rz + 4.0:
			fail("MISSION FAILED: ENEMY ARMOUR CROSSED THE RIVER")
			return
	if step() == 1:
		for i in charges.size():
			if planted[i]:
				continue
			var p := nearest_player(charges[i])
			if Vector2(p.x - charges[i].x, p.z - charges[i].z).length() < PLANT_RADIUS and absf(p.y - charges[i].y) < 2.5:
				_plant_progress[i] += delta
				if int(_plant_progress[i] * 2.0) != int((_plant_progress[i] - delta) * 2.0):
					message("Planting charge... %d%%" % mini(100, roundi(_plant_progress[i] / PLANT_TIME * 100.0)), 0.6)
				if _plant_progress[i] >= PLANT_TIME:
					plant(i)
			else:
				_plant_progress[i] = 0.0
	if step() == 2:
		if not _armour_sent:
			_armour_timer -= delta
			if _armour_timer <= 0.0:
				send_armour()
		# The charges go off once you're on the south bank and armour is near.
		if bridge and not bridge.is_destroyed and _armour_sent and every_player(_south_bank):
			blow()


func plant(i: int) -> void:
	if planted[i]:
		return
	planted[i] = true
	var n := planted.count(true)
	message("Charge set (%d/2)" % n, 2.0)
	update_objective("Plant charges on both piers (%d/2): stand on each marked spot" % n)
	_add_charge_model(charges[i])


func _add_charge_model(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.5, 0.25, 0.35)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.3, 0.18)
	mi.material_override = mat
	mi.position = at + Vector3(2.8, 0.12, 0)
	mi.add_to_group("demo_charge")
	main.add_child(mi)


func send_armour() -> void:
	_armour_sent = true
	say("m14_armour")
	message("Enemy armour coming down the forest road!", 3.5)
	var road_n := spot("ArmourFrom", Vector3(_bx, 0, -150))
	for i in 2:
		var v := armour_at(ArmouredVehicle.Kind.TANK_HEAVY if i == 0 else ArmouredVehicle.Kind.IFV, road_n + Vector3(0, 0, -18.0 * i))
		v.advance_to = Vector3(_bx, 0, _rz + 30.0)
		v.advance_speed = 3.2
		tanks.append(v)
	for i in 6:
		var e := enemy(road_n + Vector3(randf_range(-12, 12), 1.0, randf_range(-30, 0)), Enemy.Role.RIFLEMAN, "assault")
		e.assault_point = Vector3(_bx + randf_range(-8, 8), 0.5, _rz - 22.0)


func armour_at(kind: ArmouredVehicle.Kind, at: Vector3) -> ArmouredVehicle:
	var v := armour(kind, at, PI)   # facing south, down the road
	return v


func blow() -> void:
	if bridge == null or bridge.is_destroyed:
		return
	bridge.blow()
	for c in main.get_tree().get_nodes_in_group("demo_charge"):
		c.queue_free()
	say("m14_blown")
	message("The bridge is down!", 3.0)


func _south_bank(p: Vector3) -> bool:
	return p.z > _rz + RiverBridge.REACH - 2.0


func objective_met(s: int) -> bool:
	match s:
		0:
			return alive("guard").is_empty()
		1:
			return planted.count(true) == 2
		2:
			# Blown, and nothing that came down the road is still on its way.
			return bridge != null and bridge.is_destroyed and alive("assault").filter(func(e: Enemy) -> bool: return e.global_position.z > _rz - 40.0).is_empty()
	return false


func on_objective(s: int) -> void:
	match s:
		1:
			say("m14_taken")
		2:
			say("m14_planted")


func objective_position(s: int) -> Variant:
	match s:
		0:
			return nearest_enemy("guard")
		1:
			for i in charges.size():
				if not planted[i]:
					return charges[i]
		2:
			if bridge and not bridge.is_destroyed:
				return Vector3(_bx, 0, _rz + RiverBridge.REACH + 4.0)
			return nearest_enemy("assault")
	return null
