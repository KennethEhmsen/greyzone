extends SceneTree
## Headless test for civilians: villagers in the village, a medic and
## firefighter aid post behind the trench; they hide from gunfire, and the
## mission fails if the player hurts one (but not if the enemy does).
## Run: godot --headless --path . -s tests/civilian_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(90)

	var civs: Array = get_nodes_in_group("civilian")
	var villagers := civs.filter(func(c: Civilian) -> bool: return c.role == Civilian.Role.VILLAGER)
	var crews := civs.filter(func(c: Civilian) -> bool: return c.role != Civilian.Role.VILLAGER)
	_check(villagers.size() == 6 and crews.size() == 4, "six villagers and four medics and firefighters (%d, %d)" % [villagers.size(), crews.size()])
	_check(villagers.all(func(c: Civilian) -> bool: return c.global_position.z < -70.0 and c.global_position.z > -115.0),
			"the villagers are in the village")
	_check(civs.all(func(c: Civilian) -> bool: return c.is_on_floor()), "everyone stands on the ground")
	var nav_map: RID = main.get_world_3d().navigation_map
	_check(civs.all(func(c: Civilian) -> bool:
			return NavigationServer3D.map_get_closest_point(nav_map, c.global_position).distance_to(c.global_position) < 0.6),
			"everyone stands on walkable ground (navigation mesh)")
	var skinned: Array = []
	for c: Civilian in civs:
		skinned.append_array(c.find_children("*", "MeshInstance3D", true, false).filter(func(mi: MeshInstance3D) -> bool: return mi.skin != null))
	_check(skinned.size() == civs.size() and skinned.all(func(mi: MeshInstance3D) -> bool: return mi.get_node_or_null(mi.skeleton) is Skeleton3D),
			"each civilian is a skinned PSX character bound to its skeleton")
	_check(crews.any(func(c: Civilian) -> bool: return c._model.character in CivilianModel.MEDICS)
			and crews.any(func(c: Civilian) -> bool: return c._model.character in CivilianModel.FIREFIGHTERS),
			"medics and firefighters wear their uniforms")
	_check(civs.all(func(c: Civilian) -> bool: return c._model.current() in ["idle", "walk"]), "calm civilians stand or stroll")

	# Gunfire close by: a villager runs and hides out of the shooter's sight.
	var v: Civilian = villagers[0]
	var shooter := v.global_position + Vector3(0, 0, 25)
	Civilian.alarm_near(self, shooter, 40.0)
	await _frames(10)
	var fled := v.state == Civilian.State.FLEE and v._model.current() == "run"
	for i in 40:
		await _frames(15)
		if v.state == Civilian.State.HIDE:
			break
	await _frames(20)
	_check(fled, "gunfire nearby sends a villager running")
	_check(v.state == Civilian.State.HIDE and v._model.current() == "cower", "they crouch down once hidden")
	_check(not v._visible_from(v.global_position, shooter), "where the shooting can't see them")

	# Enemy fire hurting a civilian is not the player's fault.
	var enemy: Enemy = get_nodes_in_group("enemy")[0]
	var c2: Civilian = villagers[1]
	c2.damage(10.0, enemy)
	_check(not main._round_over and c2.state != Civilian.State.DEAD, "a civilian hurt by the enemy doesn't end the mission")
	_check(not Civilian.by_player(enemy) and Civilian.by_player(main.player), "the game tells the player's fire from the enemy's")
	var rocket := Rocket.new()
	rocket.shooter = main.player
	_check(Civilian.by_player(rocket), "and counts the player's rockets as theirs")
	rocket.free()

	# The player shooting a civilian fails the mission.
	var c3: Civilian = villagers[2]
	c3.damage(100.0, main.player)
	await _frames(3)
	_check(c3.state == Civilian.State.DEAD and not c3.is_in_group("damageable"), "a shot civilian dies")
	_check(main._round_over and main.civilians_harmed >= 2, "and hitting one fails the mission")

	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	paused = false
	quit(1 if _failures else 0)
