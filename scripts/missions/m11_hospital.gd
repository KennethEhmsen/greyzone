extends MissionScript
## Mission 11, "Hospital": an enemy squad has pushed into the yard of the old
## clinic west of the square, where the town's wounded are sheltering. Clear
## them out without hitting a patient, hold the clinic until the ambulance
## gets through, then cover the patients while they walk out to it.
## Lose three patients and the mission fails.

const CLINIC := "B31_N"
const YARD := Vector3(-86, 0, -196)
const EVAC := Vector3(-84, 0, -172)     ## the street on the clinic's south side
const HOLD_TIME := 90.0
const WAVE_EVERY := 30.0
const PATIENTS := 6
const MAX_LOST := 3

var yard := YARD
var evac := EVAC
var patients: Array[Civilian] = []
var ambulance: SupplyTruck
var hold_left := HOLD_TIME
var waves := 0
var loaded := 0
var _wave_timer := 8.0
var _lost_shown := 0


func setup(_m: Main) -> void:
	objectives = ["Retake the clinic: clear the raiders", "Hold the clinic until the ambulance arrives", "Cover the patients out to the ambulance"]
	farmland_civilians = false
	intro_line = "m11_start"
	radio_lines = {
		"m11_start": "Wolf Two, Anvil. Enemy squad in the clinic yard west of the square. There are wounded civilians in there. Check every target.",
		"m11_clear": "Yard's clear. Ambulance is on its way, hold the clinic.",
		"m11_wave": "More of them from the north!",
		"m11_ambulance": "Ambulance is outside. Get those people moving.",
		"m11_lost": "We've lost a patient!",
		"m11_home": "Ambulance is out. Every one of them owes you, Wolf Two. Anvil out.",
	}
	outro_line = "m11_home"
	main.first_enemy_drone_delay = 60.0


func start() -> void:
	yard = spot("Yard", YARD)
	evac = spot("Evac", EVAC)
	city_civilians()
	# The wounded, lying low in the yard, and two medics with them.
	for i in PATIENTS + 2:
		var civ := Civilian.new()
		civ.role = Civilian.Role.MEDIC if i >= PATIENTS else Civilian.Role.VILLAGER
		civ.wander_radius = 0.0
		civ.position = yard + Vector3(-6 + (i % 4) * 4, 0.1, -3 + (i / 4) * 5)
		civ.rotation.y = randf() * TAU
		main.add_child(civ)
		civ.harmed.connect(main._on_civilian_harmed)
		main._register_civilian(civ)
		civ.working = true
		if i < PATIENTS:
			civ.add_to_group("patient")
			patients.append(civ)
	# Raiders: in the yard and on the two lower floors of the clinic.
	for p in numbered("Raider", [YARD + Vector3(10, 0.1, 4), YARD + Vector3(-12, 0.1, 6), YARD + Vector3(2, 0.1, 12), EVAC + Vector3(8, 0.1, 0)]):
		enemy(p, Enemy.Role.RIFLEMAN, "raiders", PI)
	garrison(building("Clinic") if level() else building(CLINIC), "raiders", 1, 1, 2)


func patients_alive() -> Array[Civilian]:
	var out: Array[Civilian] = []
	for c in patients:
		if is_instance_valid(c) and c.state != Civilian.State.DEAD:
			out.append(c)
	return out


func lost() -> int:
	return PATIENTS - patients_alive().size() - loaded


func tick(delta: float) -> void:
	var n := lost()
	if n > _lost_shown:
		_lost_shown = n
		say("m11_lost")
		message("A patient was killed (%d of %d lost)" % [n, MAX_LOST], 3.0)
	if n >= MAX_LOST:
		fail("MISSION FAILED: THE PATIENTS WERE KILLED")
		return
	match step():
		0:
			update_objective("Retake the clinic: clear the raiders (%d left)" % alive("raiders").size())
		1:
			hold_left = maxf(0.0, hold_left - delta)
			_wave_timer -= delta
			if _wave_timer <= 0.0 and hold_left > 10.0:
				_wave_timer = WAVE_EVERY
				send_wave()
			update_objective("Hold the clinic until the ambulance arrives (%d s)" % ceili(hold_left))
		2:
			_load_patients()
			update_objective("Cover the patients out to the ambulance (%d/%d aboard)" % [loaded, PATIENTS - lost()])


func send_wave() -> void:
	waves += 1
	say("m11_wave")
	message("Enemy coming from the north!", 2.5)
	for i in 4 + waves:
		var role := Enemy.Role.MACHINE_GUNNER if i == 0 and waves >= 2 else Enemy.Role.RIFLEMAN
		var e := enemy(spot("WaveFrom", Vector3(-84, 0.1, -233)) + Vector3(randf_range(-30, 30), 0, randf_range(-3, 3)), role, "wave", 0.0)
		if role == Enemy.Role.RIFLEMAN:
			e.assault_point = yard + Vector3(randf_range(-12, 12), 0, randf_range(-8, 4))


func _load_patients() -> void:
	if ambulance == null:
		return
	for c in patients_alive():
		if c.global_position.distance_to(ambulance.global_position) < 5.0:
			patients.erase(c)
			loaded += 1
			c.queue_free()


func objective_met(s: int) -> bool:
	match s:
		0:
			return alive("raiders").is_empty()
		1:
			return hold_left <= 0.0
		_:
			return ambulance != null and patients_alive().is_empty() and loaded > 0


func on_objective(s: int) -> void:
	if s == 1:
		say("m11_clear")
		message("Yard clear. Hold until the ambulance gets here.", 3.0)
	elif s == 2:
		say("m11_ambulance")
		message("The ambulance is here. Cover the patients!", 3.0)
		ambulance = SupplyTruck.new()
		main.add_child(ambulance)
		main._register(ambulance)
		ambulance.remove_from_group("objective_truck")
		ambulance.global_position = evac
		ambulance.rotation.y = PI * 0.5
		for c in patients_alive():
			c.working = false
			c.follow = ambulance
			c.follow_distance = 2.0
		for c in main.get_children():
			if c is Civilian and c.role == Civilian.Role.MEDIC and c.global_position.distance_to(yard) < 20.0:
				(c as Civilian).working = false
				(c as Civilian).follow = ambulance
				(c as Civilian).follow_distance = 4.0


func objective_position(s: int) -> Variant:
	match s:
		0:
			return nearest_enemy("raiders")
		1:
			var e: Variant = nearest_enemy("wave")
			return e if e != null else yard
		_:
			return evac
