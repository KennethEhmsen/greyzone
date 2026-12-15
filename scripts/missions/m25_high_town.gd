extends MissionScript
## Mission 25, "High Town": the last town in the Greyspine before the
## border, built up the mountainside in five terraces. Fight up through
## it level by level, by the stone stairs in the retaining walls or the
## road up the east flank: the lower town, the middle terraces, then the
## monastery at the top. Finish on the roof of the bell tower, where
## everyone in the valley can see who holds it.

var tower: CityBuilding


func setup(_m: Main) -> void:
	objectives = ["Clear the lower town", "Clear the middle terraces", "Storm the monastery", "Climb the bell tower"]
	farmland_civilians = false
	intro_line = "m25_start"
	radio_lines = {
		"m25_start": "Wolf Two, Anvil. High Town is the last thing between us and the border. Every terrace looks down on the one below. Take it one wall at a time.",
		"m25_lower": "Lower town is clear. Up the stairs.",
		"m25_middle": "Middle terraces are ours. The monastery is all that's left.",
		"m25_citadel": "Monastery is clear. Get up that bell tower and let them see you.",
		"m25_home": "Wolf Two is on the bell tower. The Greyspine is ours. Anvil out.",
	}
	outro_line = "m25_home"


func start() -> void:
	city_civilians()
	for p in numbered("Lower", [Vector3(-40, 0.1, 0)]):
		enemy(p, Enemy.Role.RIFLEMAN, "lower", PI)
	for p in numbered("Level1_", [Vector3(-20, 10.1, -80)]):
		enemy(p, Enemy.Role.RIFLEMAN, "lower", PI)
	enemy(spot("Level1_MG", Vector3(4, 10.1, -62)), Enemy.Role.MACHINE_GUNNER, "lower", PI)
	garrison(building("Inn"), "lower", 1, 1)
	garrison(building("PostOffice"), "lower", 1, 2)
	for p in numbered("Level2_", [Vector3(-50, 20.1, -130)]) + numbered("Level3_", [Vector3(-30, 30.1, -186)]):
		enemy(p, Enemy.Role.RIFLEMAN, "middle", PI)
	enemy(spot("Level3_Sniper", Vector3(-60, 30.1, -170)), Enemy.Role.SNIPER, "middle", PI)
	garrison(building("OldSchool"), "middle", 1, 1)
	garrison(building("TownHall"), "middle", 1, 2)
	for p in numbered("Citadel", [Vector3(-24, 42.1, -232)]):
		enemy(p, Enemy.Role.RIFLEMAN, "citadel", PI)
	garrison(building("Monastery"), "citadel", 2, 1)
	tower = building("BellTower")
	garrison(tower, "citadel", 1, 4, 6)


func tick(_delta: float) -> void:
	match step():
		0:
			update_objective("Clear the lower town (%d left)" % alive("lower").size())
		1:
			update_objective("Clear the middle terraces (%d left)" % alive("middle").size())
		2:
			update_objective("Storm the monastery (%d left)" % alive("citadel").size())


func objective_met(s: int) -> bool:
	match s:
		0:
			return alive("lower").is_empty()
		1:
			return alive("middle").is_empty()
		2:
			return alive("citadel").is_empty()
		_:
			return on_roof_of(tower)


func on_objective(s: int) -> void:
	match s:
		1:
			say("m25_lower")
		2:
			say("m25_middle")
		3:
			say("m25_citadel")


func objective_position(s: int) -> Variant:
	match s:
		0:
			return nearest_enemy("lower")
		1:
			return nearest_enemy("middle")
		2:
			return nearest_enemy("citadel")
		_:
			return tower.global_position + Vector3(0, tower.roof_y(), 0) if tower else null
