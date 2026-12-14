extends MissionScript
## Mission 4, "Casevac": two soldiers from Wolf One are down in the shelled
## houses on the west side of the village. Take the two medics from the aid
## post to them (they follow you and keep going under fire), hold while they
## work, then bring everyone back. Losing both medics fails the mission.

const FriendlyScene := preload("res://scenes/friendly.tscn")
const CASUALTY := Vector3(-19, 0.1, -96)
const TREAT_TIME := 60.0

var medics: Array[Civilian] = []
var wounded: Array[Friendly] = []
var treat_left := TREAT_TIME
var _wave_sent := false
var _shown_seconds := -1


func setup(_m: Main) -> void:
	objectives = ["Lead the medics to the wounded in the shelled houses", "Hold while the medics work: 60 s", "Bring the medics and the wounded back to the trench"]
	intro_line = "m04_start"
	radio_lines = {
		"m04_start": "Wolf Two, Anvil. Two of Wolf One are down in the west houses. Take the medics in and bring them all home.",
		"m04_there": "Medics are working. Hold that position, Wolf Two.",
		"m04_wave": "Enemy moving on the houses from the north!",
		"m04_done": "They're stable. Get everyone back to the trench.",
		"m04_home": "All home. Good job, Wolf Two. Anvil out.",
	}
	outro_line = "m04_home"


func start() -> void:
	# The aid post's two medics come with you.
	for c in main.get_tree().get_nodes_in_group("civilian"):
		var civ := c as Civilian
		if civ.role == Civilian.Role.MEDIC and medics.size() < 2:
			medics.append(civ)
			civ.follow = player()
			civ.follow_distance = 3.0 + medics.size() * 1.5
			civ.harmed.connect(_on_medic_harmed.bind(civ))
	# Wolf One's wounded.
	for i in 2:
		var f: Friendly = FriendlyScene.instantiate()
		f.callsign = ["Wolf One-Two", "Wolf One-Four"][i]
		f.slot_offset = Vector3(-2.5 + i * 5.0, 0, 6)
		f.position = CASUALTY + Vector3(i * 1.6, 0, i * 0.8)
		main.add_child(f)
		f.start_wounded()
		wounded.append(f)
	# The enemy holding the village.
	for p: Vector3 in [Vector3(-12, 0.1, -76), Vector3(6, 0.1, -80), Vector3(20, 0.1, -74), Vector3(2, 0.1, -98), Vector3(-30, 0.1, -108)]:
		enemy(p, Enemy.Role.RIFLEMAN, "garrison", PI + randf_range(-0.6, 0.6))
	enemy(Vector3(-4, 0.1, -70), Enemy.Role.MACHINE_GUNNER, "garrison", PI)


func _medics_alive() -> Array[Civilian]:
	return medics.filter(func(m: Civilian) -> bool: return is_instance_valid(m) and m.state != Civilian.State.DEAD)


func _on_medic_harmed(_by_player: bool, medic: Civilian) -> void:
	if medic.state == Civilian.State.DEAD and _medics_alive().is_empty():
		fail("MISSION FAILED: BOTH MEDICS WERE KILLED")


func tick(delta: float) -> void:
	if step() == 1:
		var working := _medics_alive().filter(func(m: Civilian) -> bool: return m.working)
		if not working.is_empty():
			treat_left = maxf(0.0, treat_left - delta * (1.0 if working.size() == 1 else 1.4))
		if ceili(treat_left) != _shown_seconds:
			_shown_seconds = ceili(treat_left)
			update_objective("Hold while the medics work: %d s" % _shown_seconds)
		if not _wave_sent and treat_left < TREAT_TIME - 8.0:
			_wave_sent = true
			say("m04_wave")
			message("Enemy counter-attack from the north!", 3.0)
			for i in 7:
				var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
				var e := enemy(Vector3(randf_range(-45, 10), 0.1, randf_range(-140, -125)), role, "wave")
				if role == Enemy.Role.RIFLEMAN:
					e.assault_point = CASUALTY + Vector3(randf_range(-10, 10), 0, randf_range(-14, -6))


func objective_met(s: int) -> bool:
	match s:
		0:
			var near := _medics_alive().filter(func(m: Civilian) -> bool: return _flat_dist(m.global_position, CASUALTY) < 8.0)
			return not near.is_empty() and any_player(func(p: Vector3) -> bool: return _flat_dist(p, CASUALTY) < 15.0)
		1:
			return treat_left <= 0.0
		2:
			if not every_player(in_trench):
				return false
			for m in _medics_alive():
				if _flat_dist(m.global_position, player().global_position) > 20.0:
					return false
			for f in wounded:
				if f.state != Friendly.State.DEAD and _flat_dist(f.global_position, player().global_position) > 20.0:
					return false
			return true
	return false


func on_objective(s: int) -> void:
	match s:
		1:
			say("m04_there")
			for i in _medics_alive().size():
				var m := _medics_alive()[i]
				m.follow = null
				m.working = true
				m.global_position = wounded[i].global_position + Vector3(0.9, 0.1, 0.0)
		2:
			say("m04_done")
			for m in _medics_alive():
				m.working = false
				m.follow = player()
			for f in wounded:
				if f.state == Friendly.State.DOWN:
					f.revive()
				f.leader = player()
				main.squad.append(f)


func objective_position(s: int) -> Variant:
	match s:
		0:
			return CASUALTY
		1:
			return nearest_enemy()
	return Vector3(clampf(player().global_position.x, -40.0, 40.0), 0.0, 0.0)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
