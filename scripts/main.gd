extends Node3D
## Runs a mission: loads the map scene, spawns the soldier, enemies and enemy
## drones from their scenes in scenes/, switches control between soldier and
## drone, tracks the objectives and shows the pause menu and results screen.

const MapScene := preload("res://scenes/maps/farmland_village.tscn")
const PlayerScene := preload("res://scenes/player.tscn")
const EnemyScene := preload("res://scenes/enemy.tscn")
const FriendlyScene := preload("res://scenes/friendly.tscn")
## Your squad: [callsign, spot next to you in your local space (+Z behind)].
const SQUAD := [["Wolf Three", Vector3(-3, 0, 3)], ["Wolf Four", Vector3(3, 0, 4)]]
static var squad_enabled := true   ## tests that need a quiet field turn the squad off
const EnemyDroneScene := preload("res://scenes/enemy_drone.tscn")
const FpvDroneScene := preload("res://scenes/fpv_drone.tscn")
const HudScript := preload("res://scripts/hud.gd")
const MENU_SCENE := "res://scenes/menu.tscn"

const PLAYER_SPAWN := Vector3(0, 0.1, 0)
## [position, role, how far they stroll]. Villagers in the village the enemy
## holds; medics and firefighters at an aid post behind our trench.
const CIVILIAN_SPAWNS := [
	[Vector3(-20, 0.1, -105), Civilian.Role.VILLAGER, 5.0],
	[Vector3(12, 0.1, -108), Civilian.Role.VILLAGER, 5.0],
	[Vector3(-8, 0.1, -101), Civilian.Role.VILLAGER, 4.0],
	[Vector3(31, 0.1, -103), Civilian.Role.VILLAGER, 4.0],
	[Vector3(-31, 0.1, -92), Civilian.Role.VILLAGER, 4.0],
	[Vector3(26, 0.1, -76), Civilian.Role.VILLAGER, 4.0],
	[Vector3(7, 0.1, 13), Civilian.Role.MEDIC, 0.0],
	[Vector3(9, 0.1, 14.5), Civilian.Role.MEDIC, 0.0],
	[Vector3(-7, 0.1, 13), Civilian.Role.FIREFIGHTER, 0.0],
	[Vector3(-9, 0.1, 14.5), Civilian.Role.FIREFIGHTER, 0.0],
]
## Enemy armour dug in on the village edge: [kind, position, yaw]. Rifle
## fire won't stop them; use rockets or the FPV drone.
const ARMOUR_SPAWNS := [
	[ArmouredVehicle.Kind.TANK_HEAVY, Vector3(-22, 0, -116), PI + 0.15],
	[ArmouredVehicle.Kind.IFV, Vector3(24, 0, -114), PI - 0.2],
]
const ENEMY_SPAWNS := [
	Vector3(-12, 0.1, -76), Vector3(6, 0.1, -80), Vector3(20, 0.1, -74),
	Vector3(-24, 0.1, -92), Vector3(2, 0.1, -98),
]

@export var drones_left := 3
@export var first_enemy_drone_delay := 40.0

var player: Player
var hud: Hud
var drone: FpvDrone = null
var enemies_alive := 0

var mission: Mission
var kills := 0
var squad: Array[Friendly] = []
var civilians_harmed := 0
var armour_destroyed := 0
var elapsed := 0.0
var truck: SupplyTruck
var _drones_at_start := 0

var _enemy_drone_timer := 0.0
var _round_over := false

var radio: Radio
var _contact_reported := false
var _hit_reported := false
var _contact_check := 0.0
var _crates := PackedVector3Array()
var _artillery_timer := 12.0
var _wind: AudioStreamPlayer


func _ready() -> void:
	GameSettings.ensure_loaded()
	add_child(MapScene.instantiate())

	hud = HudScript.new()
	add_child(hud)

	player = PlayerScene.instantiate()
	player.position = PLAYER_SPAWN
	add_child(player)
	player.died.connect(_on_player_died)
	player.damaged.connect(_on_player_damaged)

	if squad_enabled:
		for m: Array in SQUAD:
			var f: Friendly = FriendlyScene.instantiate()
			f.callsign = m[0]
			f.slot_offset = m[1]
			f.leader = player
			f.position = PLAYER_SPAWN + Vector3(signf(m[1].x) * 2.2, 0, 0.3)   # beside you in the trench
			add_child(f)
			squad.append(f)

	for p: Vector3 in ENEMY_SPAWNS:
		var enemy: Enemy = EnemyScene.instantiate()
		enemy.position = p
		enemy.rotation.y = randf_range(-0.6, 0.6)
		add_child(enemy)
		enemy.killed.connect(_on_enemy_killed)
		enemies_alive += 1

	for c: Array in CIVILIAN_SPAWNS:
		var civ := Civilian.new()
		civ.position = c[0]
		civ.role = c[1]
		civ.wander_radius = c[2]
		civ.rotation.y = randf() * TAU
		add_child(civ)
		civ.harmed.connect(_on_civilian_harmed)

	for v: Array in ARMOUR_SPAWNS:
		var vehicle := ArmouredVehicle.new()
		vehicle.kind = v[0]
		vehicle.position = v[1]
		vehicle.rotation.y = v[2]
		add_child(vehicle)
		vehicle.destroyed.connect(func() -> void:
			armour_destroyed += 1
			hud.show_message("Enemy armour destroyed", 2.5))

	truck = get_tree().get_first_node_in_group("objective_truck") as SupplyTruck
	_drones_at_start = drones_left

	mission = Mission.new()
	add_child(mission)
	mission.objective_changed.connect(_on_objective_changed)
	mission.completed.connect(_on_mission_completed)
	hud.set_objective(mission.current_text())

	hud.resume_pressed.connect(func() -> void: set_paused(false))
	hud.restart_pressed.connect(restart)
	hud.menu_pressed.connect(quit_to_menu)

	radio = Radio.new()
	radio.process_mode = Node.PROCESS_MODE_ALWAYS   # the sign-off plays over the results screen
	add_child(radio)
	radio.message_started.connect(func(_id: String, text: String) -> void: hud.show_radio(text))
	radio.message_finished.connect(func(_id: String) -> void: hud.show_radio(""))
	get_tree().create_timer(2.0, false).timeout.connect(func() -> void: radio.say("start"))

	_wind = AudioStreamPlayer.new()
	_wind.stream = Sounds.looped(Sounds.AMBIENCE_WIND)
	_wind.volume_db = -18.0
	add_child(_wind)
	_wind.play()
	GameSettings.apply_graphics.call_deferred(get_tree())

	_crates = PackedVector3Array()
	for c in find_children("*", "AmmoCrate", true, false):
		_crates.append((c as Node3D).global_position)
	# Aerial photo for the map, once everything has spawned and settled.
	get_tree().create_timer(0.5, false).timeout.connect(func() -> void: TacticalMap.capture(self))

	_enemy_drone_timer = first_enemy_drone_delay
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_message("RMB scope   B binoculars   Z prone   H bandage   M map   R reload   1/2/3 rifle/launcher/sniper   G grenade   F FPV drone   Esc pause", 7.0)
	get_tree().create_timer(8.0, false).timeout.connect(func() -> void:
		hud.show_message("Civilians are still in the village. Check your target: hitting one fails the mission.", 6.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not hud.is_end_screen_open():
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_drone") and drone == null:
		launch_drone()
	elif event.is_action_pressed("map") and drone == null and not get_tree().paused:
		hud.toggle_map()


func set_paused(on: bool) -> void:
	get_tree().paused = on
	hud.show_pause(on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func quit_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _process(delta: float) -> void:
	if drone:
		hud.update_drone(drone.throttle, drone.battery, drone.signal_quality, drone.speed(), drone.altitude())
	else:
		var w := player.weapon
		var line := ""
		var ammo := "RELOADING" if w.reloading else "%d / %d" % [w.ammo, w.reserve_ammo]
		if player.slot == Player.Slot.RIFLE:
			line = "[1] RIFLE  %s   [3] sniper   [2] launcher x%d" % [ammo, player.launcher.total()]
		elif player.slot == Player.Slot.SNIPER:
			line = "[3] SNIPER  %s   [1] rifle   [2] launcher x%d" % [ammo, player.launcher.total()]
		else:
			var l := player.launcher
			line = "[2] LAUNCHER  %s   rockets %d   [1] rifle   [3] sniper" % ["RELOADING" if l.reloading else ("READY" if l.loaded and l.total() > 0 else "EMPTY"), l.total()]
		if player.bandaging > 0.0:
			line = "BANDAGING...  %.1f s" % player.bandaging
		hud.update_soldier(player.health, w.ammo, w.reserve_ammo, w.reloading, drones_left, line, player.grenades, player.bandages)
		hud.set_view(player.global_position, player.rotation.y, objective_position(), _crates, _incoming_grenade())
		var sniper_scope := player.optic == Player.Optic.SCOPE and player.slot == Player.Slot.SNIPER
		hud.set_optic(OpticsOverlay.Mode.SNIPER if sniper_scope else player.optic, player.zoom_level() if sniper_scope else 0.0)
		hud.set_breath(player.breath / Player.BREATH_MAX)
		hud.combat.stamina = player.stamina / Player.STAMINA_MAX
		hud.combat.exhausted = player.exhausted
		var tags := []
		for f in squad:
			if is_instance_valid(f) and f.state != Friendly.State.DEAD:
				tags.append({"pos": f.global_position + Vector3.UP * (0.4 if f.is_down() else 1.85), "name": f.callsign, "down": f.is_down()})
		hud.combat.friendlies = tags

	if not _round_over:
		elapsed += delta
		_check_objective()
		_enemy_drone_timer -= delta
		if _enemy_drone_timer <= 0.0:
			_enemy_drone_timer = randf_range(45.0, 75.0)
			spawn_enemy_drone()
			radio.say("drone_warning")
		_contact_check -= delta
		if _contact_check <= 0.0 and not _contact_reported:
			_contact_check = 0.5
			_check_contact()
		_artillery_timer -= delta
		if _artillery_timer <= 0.0:
			_artillery_timer = randf_range(15.0, 35.0)
			_distant_artillery()


func launch_drone() -> void:
	if player.is_dead or _round_over:
		return
	if drones_left <= 0:
		hud.show_message("No drones left", 2.0)
		return
	drones_left -= 1
	drone = FpvDroneScene.instantiate()
	var forward := -player.global_basis.z
	drone.position = player.global_position + Vector3.UP * 1.7 + forward * 0.8
	drone.rotation.y = player.rotation.y
	add_child(drone)
	drone.add_collision_exception_with(player)
	drone.ended.connect(_on_drone_ended)
	player.controls_enabled = false
	hud.set_optic(0)
	hud.set_drone_mode(true)


## Spawns a hostile drone somewhere north, out of sight. Listen for it.
func spawn_enemy_drone(at: Variant = null) -> EnemyDrone:
	var d: EnemyDrone = EnemyDroneScene.instantiate()
	if at is Vector3:
		d.position = at
	else:
		d.position = Vector3(randf_range(-60, 60), 30, randf_range(-160, -120))
	add_child(d)
	return d


func _on_drone_ended(reason: String) -> void:
	drone = null
	hud.set_drone_mode(false)
	player.camera.current = true
	player.controls_enabled = not player.is_dead
	hud.show_message("Drone: %s" % reason, 2.5)


## The nearest live grenade someone else threw within 12 m of you, or null.
func _incoming_grenade() -> Variant:
	var best: Variant = null
	var best_d := 12.0
	for g in get_tree().get_nodes_in_group("grenade"):
		var grenade := g as Grenade
		if grenade == null or grenade.thrower is Player:
			continue
		var d := grenade.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = grenade.global_position
	return best


## Where the current objective is, for the compass and the map; null when
## there's nothing to point at.
func objective_position() -> Variant:
	if mission == null or mission.done:
		return null
	match mission.current():
		Mission.Goal.REACH_TREE_LINE:
			return Vector3(clampf(player.global_position.x, -30.0, 30.0), 0.0, -40.0)
		Mission.Goal.DESTROY_TRUCK:
			return truck.global_position if truck else null
		Mission.Goal.CLEAR_VILLAGE:
			# The nearest rifleman still standing.
			var best: Variant = null
			var best_d := INF
			for e in get_tree().get_nodes_in_group("enemy"):
				var d := (e as Node3D).global_position.distance_to(player.global_position)
				if d < best_d:
					best_d = d
					best = (e as Node3D).global_position
			return best if best != null else Vector3(0, 0, -95)
		Mission.Goal.RETURN_TO_TRENCH:
			return Vector3(clampf(player.global_position.x, -40.0, 40.0), 0.0, 0.0)
	return null


## Advances the mission while the current objective's condition holds.
func _check_objective() -> void:
	while not mission.done and _objective_met(mission.current()):
		mission.advance()


func _objective_met(goal: Mission.Goal) -> bool:
	match goal:
		Mission.Goal.REACH_TREE_LINE:
			return player.global_position.z < -36.0
		Mission.Goal.DESTROY_TRUCK:
			return truck == null or truck.is_destroyed
		Mission.Goal.CLEAR_VILLAGE:
			return enemies_alive <= 0
		Mission.Goal.RETURN_TO_TRENCH:
			return player.global_position.z > -3.0 and player.global_position.z < 4.0 and absf(player.global_position.x) < 45.0
	return false


func _on_objective_changed(text: String) -> void:
	hud.set_objective(text)
	hud.show_message("New objective", 2.0)
	match mission.current():
		Mission.Goal.DESTROY_TRUCK:
			radio.say("truck")
		Mission.Goal.CLEAR_VILLAGE:
			radio.say("truck_hit")
		Mission.Goal.RETURN_TO_TRENCH:
			radio.say("village_clear")


func _on_player_damaged(_amount: float) -> void:
	hud.flash_damage()
	if not _hit_reported and not player.is_dead and player.health < 50.0:
		_hit_reported = true
		radio.say("hit")


## The first time any rifleman starts a firefight, command calls the contact.
func _check_contact() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if (e as Enemy).state == Enemy.State.COMBAT:
			_contact_reported = true
			radio.say("contact")
			return


## Rumble of a far-off barrage, somewhere beyond the horizon.
func _distant_artillery() -> void:
	var angle := randf_range(-PI * 0.8, PI * 0.8)
	var pos := Vector3(sin(angle), 0.0, -cos(angle)) * randf_range(300.0, 600.0) + Vector3(0, 20, 0)
	var shell: Array = Sounds.ARTILLERY.pick_random()
	Sounds.play_3d(self, shell[0], pos, shell[1], 0.15, 3000.0)


func _on_mission_completed() -> void:
	radio.say("home")
	_end_round("MISSION COMPLETE")


func _on_enemy_killed() -> void:
	enemies_alive -= 1
	kills += 1


## Civilians are never targets: if the player hurts one, the mission fails.
func _on_civilian_harmed(by_player: bool) -> void:
	civilians_harmed += 1
	if by_player:
		_end_round("MISSION FAILED: CIVILIAN HIT")


func _on_player_died() -> void:
	if drone:
		drone.abandon("operator down")
	_end_round("KILLED IN ACTION")


func _end_round(title: String) -> void:
	if _round_over:
		return
	_round_over = true
	hud.set_objective(mission.current_text())
	hud.show_end_screen(title, stats_text())
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func stats_text() -> String:
	var shots := 0
	var hits := 0
	for w in player.guns():
		shots += w.shots_fired
		hits += w.hits
	var accuracy := 0.0 if shots == 0 else 100.0 * hits / shots
	return "Time %d:%02d    Kills %d/%d    Armour %d/%d    Accuracy %d%%    Drones used %d\nObjectives %d/%d" % [
		int(elapsed) / 60, int(elapsed) % 60, kills, ENEMY_SPAWNS.size(), armour_destroyed, ARMOUR_SPAWNS.size(), roundi(accuracy),
		_drones_at_start - drones_left, mission.index if not mission.done else Mission.ORDER.size(), Mission.ORDER.size()]
