class_name Main
extends Node3D
## Runs a mission: loads the map scene, spawns the soldier, enemies and enemy
## drones from their scenes in scenes/, switches control between soldier and
## drone, tracks the objectives and shows the pause menu and results screen.

const MapScene := preload("res://scenes/maps/farmland_village.tscn")   ## Missions 1 and 2 (see Mission.MAPS)
const PlayerScene := preload("res://scenes/player.tscn")
const EnemyScene := preload("res://scenes/enemy.tscn")
const FriendlyScene := preload("res://scenes/friendly.tscn")
## Your squad: [callsign, place in the wedge behind you (+Z behind), role].
## The lobby takes the first N (2 to 8). A medic always comes along; a second one joins from six up.
const SQUAD := [
	["Wolf Three", Vector3(-3.5, 0, 3.5), Friendly.Role.RIFLEMAN],
	["Doc", Vector3(0.5, 0, 7.5), Friendly.Role.MEDIC],
	["Wolf Four", Vector3(3.5, 0, 4.5), Friendly.Role.RIFLEMAN],
	["Wolf Five", Vector3(-7.0, 0, 7.0), Friendly.Role.RIFLEMAN],
	["Wolf Six", Vector3(7.0, 0, 8.0), Friendly.Role.RIFLEMAN],
	["Patch", Vector3(-1.5, 0, 11.0), Friendly.Role.MEDIC],
	["Wolf Seven", Vector3(-10.5, 0, 10.5), Friendly.Role.RIFLEMAN],
	["Wolf Eight", Vector3(10.5, 0, 11.5), Friendly.Role.RIFLEMAN],
]
const SQUAD_MIN := 2
const SQUAD_MAX := 8
static var squad_enabled := true   ## tests that need a quiet field turn the squad off
## Training (main menu > Training): the training ground with
## scripts/missions/m00_training.gd (Campaign.TRAINING), solo, nothing scored
## or saved. Everything that starts a campaign or co-op mission sets this
## back to false.
static var training := false
const TRAINING_SCRIPT := "res://scripts/missions/m00_training.gd"
static var squad_size := 3          ## how many squad mates come along (0 = solo, else 2 to 8; picked in the lobby)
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
## Mission 1 specialists: [role, position]. A machine gunner covering the
## village edge, and a sniper far back on the rise beyond it.
const SPECIAL_SPAWNS := [
	[Enemy.Role.MACHINE_GUNNER, Vector3(-4, 0.1, -70)],
	[Enemy.Role.SNIPER, Vector3(30, 0.1, -150)],   # out of sight of the start trench
]
## First mortar barrage this long after first contact; then every MORTAR_REPEAT.
const MORTAR_DELAY := 75.0
const MORTAR_REPEAT := Vector2(70.0, 100.0)
var _mortar_timer := -1.0   ## < 0: not armed yet
var barrages := 0

@export var drones_left := 3
@export var bombers_left := 1   ## the bomb-drop drone: fly it back (F near home) to use again
var _thermal_refresh := 0.0
@export var first_enemy_drone_delay := 40.0
## Set by a mission while an enemy jammer stands: our drones can't fly.
var drones_jammed := false

var player: Player
var score: Score
var score_hud: ScoreHud
var new_best := false
var board_place := -1       ## where this run landed on the mission's scoreboard (0 = top), -1 off it
var coop: CoopSync = null   ## set in online co-op games
var downs := 0              ## co-op: times you went down and came back
var _end_title := ""
var catalog_index := 0   ## which MissionCatalog entry this is (scores are saved under its id)
var hud: Hud
var drone: FpvDrone = null
var enemies_alive := 0

var mission: Mission
var kills := 0
var squad: Array[Friendly] = []
var squad_orders: SquadOrders
var enemies_total := 0
## Checkpoint: where and with what you come back after being killed.
const CONTINUES := 3
var continues_left := CONTINUES
var _checkpoint := Transform3D.IDENTITY
var _checkpoint_kit := {}
## Mission 2's waves.
const WAVE_SIZES: Array[int] = [4, 6, 7]
const WAVE_BREAK := 15.0
var wave := 0               ## waves sent so far
var _wave_timer := 12.0
var ifv: ArmouredVehicle
var weather: Weather
var night_vision: NightVision
var civilians_harmed := 0
var armour_destroyed := 0
var elapsed := 0.0
var truck: SupplyTruck
var _drones_at_start := 0

var _enemy_drone_timer := 0.0
## Scripted missions (3 onwards): the mission's own script, or null.
var director: MissionScript
var _round_over := false

var radio: Radio
var _contact_reported := false
var _hit_reported := false
var _contact_check := 0.0
var _crates := PackedVector3Array()
var _artillery_timer := 12.0
var _wind: AudioStreamPlayer
## Mission 3's map (null on the farmland): spawns come from its markers.
var city: CityLevel
var armour_total := 0


func _ready() -> void:
	GameSettings.ensure_loaded()
	Music.mission(get_tree())
	CraterGround.clear()
	ThermalView.on = false
	if Coop.active:
		# Every machine builds the same mission from the same seed, so the
		# enemies line up with the host's before the first update arrives.
		seed(Coop.game_seed)
		Mission.selected = Coop.mission_index
		GameSettings.difficulty = Coop.difficulty
		coop = CoopSync.new()
		coop.main = self
		add_child(coop)
	director = _load_director(Mission.selected)
	# The hand-coded mission (0, 1, 2), or -1 for a scripted one. A mission
	# that isn't built yet falls back to Mission 1.
	var mission_id := maxi(0, Campaign.builtin(clampi(Mission.selected, 0, Campaign.count() - 1))) if director == null else -1
	var map_path: String = Mission.MAPS[mission_id] if mission_id < Mission.MAPS.size() else Mission.MAPS[0]
	if training:
		map_path = Campaign.TRAINING["map"]
	elif director or Mission.selected in range(Campaign.count()):
		var campaign_map: String = Campaign.MISSIONS[clampi(Mission.selected, 0, Campaign.count() - 1)]["map"]
		if ResourceLoader.exists(campaign_map):
			map_path = campaign_map
	var map: Node = MapScene.instantiate() if map_path == MapScene.resource_path else (load(map_path) as PackedScene).instantiate()
	add_child(map)
	city = map as CityLevel
	TacticalMap.area = map.get("map_area") if map.get("map_area") is Rect2 else TacticalMap.AREA
	TacticalMap.aid_post = map.get("aid_post") if map.get("aid_post") is Vector3 else TacticalMap.AID_POST
	# Where you start: a generated map's own start (it was laid out for its
	# mission), else the mission's choice, else the map's, else the trench.
	var start := PLAYER_SPAWN
	if map.get("player_start") is Vector3:
		start = map.get("player_start")
	if director and director.player_start is Vector3 and not (map is GenLevel):
		start = director.player_start

	hud = HudScript.new()
	add_child(hud)

	player = PlayerScene.instantiate()
	player.position = start
	if map is GenLevel:
		player.rotation.y = (map as GenLevel).start_yaw
	if city and not (director and director.player_start is Vector3):
		player.transform = city.player_spawn()
	if coop:
		player.position += Coop.SPAWN_OFFSETS[clampi(Coop.players.get(multiplayer.get_unique_id(), {}).get("slot", 0), 0, Coop.SPAWN_OFFSETS.size() - 1)]
	add_child(player)
	player.died.connect(_on_player_died)
	player.damaged.connect(_on_player_damaged)

	if squad_enabled and coop == null and not training:   # in co-op your squad is the other players; training is solo
		for m: Array in SQUAD.slice(0, clampi(squad_size, 0, SQUAD.size())):
			var f: Friendly = FriendlyScene.instantiate()
			f.callsign = m[0]
			f.slot_offset = m[1]
			f.role = m[2]
			f.leader = player
			f.position = player.position + Vector3(m[1].x * 0.65, 0, 0.3 + maxf(m[1].z - 5.0, 0.0) * 0.3)   # beside you in the trench
			add_child(f)
			squad.append(f)
		if not squad.is_empty():
			squad_orders = SquadOrders.new()
			squad_orders.player = player
			squad_orders.squad = squad
			add_child(squad_orders)

	catalog_index = Mission.selected
	for p: Vector3 in (ENEMY_SPAWNS if mission_id == 0 else []):
		spawn_enemy(p, Enemy.Role.RIFLEMAN).rotation.y = randf_range(-0.6, 0.6)
	for sp: Array in (SPECIAL_SPAWNS if mission_id == 0 else []):
		spawn_enemy(sp[1], sp[0])

	var civilians: Array = CIVILIAN_SPAWNS if director == null or director.farmland_civilians else []
	if map is GenLevel and not civilians.is_empty():
		# Other maps: only the aid post's medics and firefighters, at its post.
		civilians = []
		var post := (map as GenLevel).aid_post
		for c: Array in CIVILIAN_SPAWNS:
			if c[1] != Civilian.Role.VILLAGER:
				civilians.append([post + (c[0] as Vector3) - Vector3(0, 0, 14) + Vector3.UP * 0.1, c[1], c[2]])
	var armour: Array = ARMOUR_SPAWNS if mission_id == 0 else []
	if city and mission_id == 2:
		# Tower Block spawns from the city map's markers; the scripted city
		# missions place their own.
		civilians = []
		armour = []
		for m in city.markers("enemy_spawn"):
			var patrol: PackedVector3Array = m.get_meta("patrol", PackedVector3Array())
			if patrol.is_empty() and m.global_position.y > 1.0:
				patrol = PackedVector3Array([m.global_position])   # upstairs: hold the room
			var e := spawn_enemy(m.global_position, m.get_meta("role", Enemy.Role.RIFLEMAN), null, patrol)
			e.rotation.y = m.global_rotation.y
			var tag: String = m.get_meta("tag", "")
			if tag != "":
				e.set_meta("tag", tag)
				e.add_to_group("tag_" + tag)
		for m in city.markers("civilian_spawn"):
			civilians.append([m.global_position, m.get_meta("role", Civilian.Role.VILLAGER), m.get_meta("wander", 3.0)])
		for m in city.markers("armour_spawn"):
			armour.append([m.get_meta("kind", ArmouredVehicle.Kind.IFV), m.global_position, m.global_rotation.y])
	elif city:
		civilians = []
	for c: Array in civilians:
		var civ := Civilian.new()
		civ.position = c[0]
		civ.role = c[1]
		civ.wander_radius = c[2]
		civ.rotation.y = randf() * TAU
		add_child(civ)
		civ.harmed.connect(_on_civilian_harmed)
		_register_civilian(civ)

	armour_total = armour.size() if mission_id != 1 else 1
	for v: Array in armour:
		var vehicle := ArmouredVehicle.new()
		vehicle.kind = v[0]
		vehicle.position = v[1]
		vehicle.rotation.y = v[2]
		add_child(vehicle)
		_register(vehicle)
		if city and vehicle.kind == ArmouredVehicle.Kind.IFV:
			ifv = vehicle
		vehicle.destroyed.connect(func() -> void:
			_net_destroyed(vehicle)
			armour_destroyed += 1
			score.add_armour()
			hud.show_message("Enemy armour destroyed", 2.5))

	truck = get_tree().get_first_node_in_group("objective_truck") as SupplyTruck
	if truck:
		_register(truck)
		truck.destroyed.connect(func() -> void: _net_destroyed(truck))
	Loadout.apply(self)
	_drones_at_start = drones_left

	score = Score.new()
	score.difficulty = GameSettings.difficulty
	score.par_time = float(MissionCatalog.mission(catalog_index)["par_time"])
	score_hud = ScoreHud.new()
	add_child(score_hud)
	score.changed.connect(score_hud.show_score)

	mission = Mission.new(mission_id) if director == null else Mission.new()
	if training:
		mission.id = -1   # scripted: the training script's steps
	if director:
		mission.set_objectives(director.objectives)
	add_child(mission)
	mission.objective_changed.connect(_on_objective_changed)
	mission.completed.connect(_on_mission_completed)
	if coop:
		for w in player.guns():
			w.fired.connect(coop.local_fired)
	hud.set_objective(mission.current_text())

	hud.resume_pressed.connect(func() -> void: set_paused(false))
	hud.restart_pressed.connect(restart)
	hud.menu_pressed.connect(quit_to_menu)
	hud.continue_pressed.connect(continue_from_checkpoint)
	hud.next_pressed.connect(next_mission)
	hud.scoreboard_pressed.connect(func() -> void: hud.open_scoreboard(catalog_index, board_place))
	_save_checkpoint.call_deferred()
	weather = Weather.new()
	add_child(weather)
	if director:
		weather.setup_for_mission(self, mission.info())
	else:
		weather.setup(self, Weather.resolve(GameSettings.weather), mission_id == 1)
	night_vision = NightVision.new()
	add_child(night_vision)
	if weather.night:
		get_tree().create_timer(3.0, false).timeout.connect(func() -> void:
			hud.show_message("Night. Press %s for night vision goggles." % KeyBindings.hint("night_vision"), 6.0))

	radio = Radio.new()
	radio.process_mode = Node.PROCESS_MODE_ALWAYS   # the sign-off plays over the results screen
	add_child(radio)
	radio.message_started.connect(func(id: String, text: String) -> void:
		Music.duck(get_tree(), true)
		if Radio.shows_subtitle(id):
			hud.show_radio(text))
	radio.message_finished.connect(func(_id: String) -> void:
		Music.duck(get_tree(), false)
		hud.show_radio(""))
	if coop and Coop.hosting:
		radio.message_started.connect(func(id: String, _text: String) -> void: coop.radio_line(id))
	if director:
		radio.custom = director.radio_lines
	get_tree().create_timer(2.0, false).timeout.connect(func() -> void: radio.say(director.intro_line if director else "start"))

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
	if director:
		director.start()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if training:
		return   # the training steps give their own hints
	var k := KeyBindings.hint
	hud.show_message("%s scope   %s binoculars   %s prone   %s bandage   %s map   %s reload   %s/%s/%s rifle/launcher/sniper   %s grenade   %s FPV drone   Esc pause" % [
			k.call("aim"), k.call("binoculars"), k.call("prone"), k.call("bandage"), k.call("map"), k.call("reload"),
			k.call("weapon_rifle"), k.call("weapon_launcher"), k.call("weapon_sniper"), k.call("grenade"), k.call("toggle_drone")], 7.0)
	get_tree().create_timer(8.0, false).timeout.connect(func() -> void:
		hud.show_message(mission.briefing() if mission.campaign_index > 0 else "Civilians are still in the village. Check your target: hitting one fails the mission.", 6.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not hud.is_end_screen_open():
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_drone") and drone == null:
		launch_drone()
	elif event.is_action_pressed("toggle_bomber") and drone == null:
		launch_drone(true)
	elif event.is_action_pressed("map") and drone == null and not get_tree().paused:
		hud.toggle_map()


func set_paused(on: bool) -> void:
	get_tree().paused = on and coop == null   # co-op games keep running behind the menu
	hud.show_pause(on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func restart() -> void:
	get_tree().paused = false
	if coop:
		quit_to_menu()   # the host starts the next one from the co-op lobby
		return
	get_tree().reload_current_scene()


func quit_to_menu() -> void:
	get_tree().paused = false
	if Coop.active:
		get_tree().change_scene_to_file(CoopLobby.SCENE)
		return
	get_tree().change_scene_to_file(MENU_SCENE)


func _process(delta: float) -> void:
	_music_check(delta)
	if drone:
		var fire := KeyBindings.hint("fire")
		var aim := KeyBindings.hint("aim")
		var exit_key := KeyBindings.hint("toggle_drone")
		var controls := "[%s] detonate   [%s] thermal   [%s] abandon" % [fire, aim, exit_key]
		if drone.bomber:
			controls = "[%s] drop bomb (%d left)   [%s] thermal   [%s] %s" % [fire, drone.bombs, aim, exit_key, "land it" if drone.can_recover() else "abandon"]
		hud.update_drone(drone.throttle, drone.battery, drone.signal_quality, drone.speed(), drone.altitude(), controls)
		if ThermalView.on:
			_thermal_refresh -= delta
			if _thermal_refresh <= 0.0:
				_thermal_refresh = 1.0
				ThermalView.apply(get_tree(), true)   # catch anything that spawned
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
		hud.update_soldier(player.health, w.ammo, w.reserve_ammo, w.reloading, drones_left, line, player.grenades, player.bandages, bombers_left)
		hud.set_view(player.global_position, player.rotation.y, objective_position(), _crates, _incoming_grenade())
		var sniper_scope := player.optic == Player.Optic.SCOPE and player.slot == Player.Slot.SNIPER
		hud.set_optic(OpticsOverlay.Mode.SNIPER if sniper_scope else player.optic, player.zoom_level() if sniper_scope else 0.0)
		hud.set_breath(player.breath / Player.BREATH_MAX)
		hud.combat.stamina = player.stamina / Player.STAMINA_MAX
		hud.combat.exhausted = player.exhausted
		hud.combat.suppression = player.suppression
		var tags := []
		for f in squad:
			if is_instance_valid(f) and f.state != Friendly.State.DEAD:
				tags.append({"pos": f.global_position + Vector3.UP * (0.4 if f.is_down() else 1.85), "name": f.callsign, "down": f.is_down()})
		hud.combat.friendlies = tags

	if not _round_over:
		elapsed += delta
		var runs_world := not Coop.is_client()   # a joined player follows the host
		if mission.id == 1 and runs_world:
			_update_waves(delta)
		if director and runs_world:
			director.tick(delta)
		if runs_world:
			_check_objective()
		_enemy_drone_timer -= delta
		if _enemy_drone_timer <= 0.0 and runs_world and (director == null or director.enemy_drones):
			_enemy_drone_timer = randf_range(45.0, 75.0)
			spawn_enemy_drone()
			radio.say("drone_warning")
		_contact_check -= delta
		if _contact_check <= 0.0 and not _contact_reported:
			_contact_check = 0.5
			_check_contact()
		if runs_world:
			_update_mortars(delta)
		_artillery_timer -= delta
		if _artillery_timer <= 0.0:
			_artillery_timer = randf_range(15.0, 35.0)
			_distant_artillery()


## Launches an FPV strike drone, or with `bomber` the bomb-drop drone.
func launch_drone(bomber := false) -> void:
	if player.is_dead or _round_over:
		return
	if drones_jammed:
		hud.show_message("Drone link jammed", 2.0)
		return
	if bomber and bombers_left <= 0:
		hud.show_message("Bomber drone lost", 2.0)
		return
	if not bomber and drones_left <= 0:
		hud.show_message("No drones left", 2.0)
		return
	if bomber:
		bombers_left -= 1
	else:
		drones_left -= 1
	drone = FpvDroneScene.instantiate()
	drone.bomber = bomber
	drone.thermal_changed.connect(_on_thermal_changed)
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
	elif city:
		# Somewhere north of you over the rooftops, out of sight.
		var p := player.global_position + Vector3(randf_range(-60, 60), 0, randf_range(-130, -90))
		d.position = Vector3(clampf(p.x, city.map_area.position.x, city.map_area.end.x), 45, clampf(p.z, city.map_area.position.y, city.map_area.end.y))
	else:
		d.position = Vector3(randf_range(-60, 60), 30, randf_range(-160, -120))
	add_child(d)
	if coop and Coop.hosting:
		coop.spawn_drone(d)
	return d


## The MissionScript for campaign mission `index`, or null for the
## hand-coded missions (and for ones not built yet).
func _load_director(index: int) -> MissionScript:
	index = clampi(index, 0, Campaign.count() - 1)
	var path: String = TRAINING_SCRIPT if training else ""
	if path == "":
		if Campaign.builtin(index) >= 0 or not Campaign.available(index):
			return null
		path = Campaign.MISSIONS[index]["script"]
	var d: MissionScript = load(path).new()
	d.name = "MissionScript"
	d.main = self
	add_child(d)
	d.setup(self)
	return d


func _on_drone_ended(reason: String) -> void:
	if reason == "recovered":
		bombers_left += 1
	if ThermalView.on:
		_on_thermal_changed(false)
	drone = null
	hud.set_drone_mode(false)
	player.camera.current = true
	player.controls_enabled = not player.is_dead
	hud.show_message("Drone: %s" % reason, 2.5)


func _on_thermal_changed(on: bool) -> void:
	ThermalView.apply(get_tree(), on)
	hud.set_thermal(on)
	_thermal_refresh = 1.0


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
	if director:
		return director.objective_position(mission.index)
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
		Mission.Goal.CITY_REACH:
			return CITY_CROSSROADS
		Mission.Goal.CITY_CLEAR_BLOCK:
			return _nearest_tagged("block14", city.building("Block14").global_position if city and city.building("Block14") else null)
		Mission.Goal.CITY_TAKE_TOWER:
			var tower := city.building("Tower") if city else null
			return tower.global_position + Vector3.UP * tower.roof_y() if tower else null
		Mission.Goal.CITY_DESTROY_IFV:
			return ifv.global_position if ifv and not ifv.dead else null
		Mission.Goal.CITY_CLEAR_SQUARE:
			return _nearest_tagged("square", Vector3(0, 0, -198))
		Mission.Goal.HOLD_1, Mission.Goal.HOLD_2, Mission.Goal.HOLD_3:
			if ifv and not ifv.dead:
				return ifv.global_position
			var best: Variant = null
			var best_d := INF
			for e in get_tree().get_nodes_in_group("enemy"):
				var d := (e as Node3D).global_position.distance_to(player.global_position)
				if d < best_d:
					best_d = d
					best = (e as Node3D).global_position
			return best
	return null


## Advances the mission while the current objective's condition holds.
func _check_objective() -> void:
	while not mission.done and _objective_met(mission.current()):
		mission.advance()


# --- Everyone in the mission (co-op aware) ------------------------------------

## The soldiers still standing: you, and in co-op your team mates as this
## machine sees them (RemoteSoldiers). Enemy drones, mortars and armour pick
## from these, and objectives check them.
func players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if player and not player.is_dead:
		out.append(player)
	for r in get_tree().get_nodes_in_group("remote_player"):
		var rs := r as RemoteSoldier
		if rs and not rs.is_dead:
			out.append(rs)
	return out


## The live soldier nearest `p` (you if everyone is down).
func nearest_player(p: Vector3) -> Node3D:
	var best: Node3D = player
	var best_d := INF
	for s in players():
		var d := s.global_position.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = s
	return best


## A live soldier picked at random (you if everyone is down).
func random_player() -> Node3D:
	var all := players()
	return all.pick_random() if not all.is_empty() else player


## Whether any live soldier's position passes `test` (a func(Vector3) -> bool).
func any_player(test: Callable) -> bool:
	for s in players():
		if test.call(s.global_position):
			return true
	return false


## Whether every live soldier's position passes `test`: "everybody back in
## the trench". False when nobody is left standing.
func every_player(test: Callable) -> bool:
	var all := players()
	if all.is_empty():
		return false
	for s in all:
		if not test.call(s.global_position):
			return false
	return true


func _objective_met(goal: Mission.Goal) -> bool:
	if director:
		return director.objective_met(mission.index)
	match goal:
		Mission.Goal.REACH_TREE_LINE:
			return any_player(func(p: Vector3) -> bool: return p.z < -36.0)
		Mission.Goal.DESTROY_TRUCK:
			return truck == null or truck.is_destroyed
		Mission.Goal.CLEAR_VILLAGE:
			return enemies_alive <= 0
		Mission.Goal.HOLD_1:
			return wave >= 1 and enemies_alive <= 0
		Mission.Goal.HOLD_2:
			return wave >= 2 and enemies_alive <= 0
		Mission.Goal.HOLD_3:
			return wave >= 3 and enemies_alive <= 0 and (ifv == null or ifv.dead)
		Mission.Goal.RETURN_TO_TRENCH:
			return every_player(func(p: Vector3) -> bool: return p.z > -3.0 and p.z < 4.0 and absf(p.x) < 45.0)
		Mission.Goal.CITY_REACH:
			return any_player(func(p: Vector3) -> bool: return Vector2(p.x - CITY_CROSSROADS.x, p.z - CITY_CROSSROADS.z).length() < 12.0)
		Mission.Goal.CITY_CLEAR_BLOCK:
			return tagged_alive("block14") == 0
		Mission.Goal.CITY_TAKE_TOWER:
			var tower := city.building("Tower") if city else null
			if tower == null:
				return true
			return any_player(func(p: Vector3) -> bool:
				var local := tower.to_local(p)
				return local.y > tower.roof_y() - 0.5 and absf(local.x) < tower.width / 2.0 and absf(local.z) < tower.depth / 2.0)
		Mission.Goal.CITY_DESTROY_IFV:
			return ifv == null or ifv.dead
		Mission.Goal.CITY_CLEAR_SQUARE:
			return tagged_alive("square") == 0
	return false


## Mission 3: the street crossing north of the private houses.
const CITY_CROSSROADS := Vector3(0, 0, -58)


## How many enemies spawned with mission `tag` are still standing.
func tagged_alive(tag: String) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("tag_" + tag):
		if (e as Enemy).state != Enemy.State.DEAD:
			n += 1
	return n


func _nearest_tagged(tag: String, fallback: Variant) -> Variant:
	var best: Variant = fallback
	var best_d := INF
	for e in get_tree().get_nodes_in_group("tag_" + tag):
		if (e as Enemy).state == Enemy.State.DEAD:
			continue
		var d := (e as Node3D).global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = (e as Node3D).global_position
	return best


func _on_objective_changed(text: String) -> void:
	score.add_objective()
	if coop:
		coop.objective_reached(mission.index)
	hud.set_objective(text)
	_save_checkpoint()
	hud.show_message("New objective", 2.0)
	if director:
		director.on_objective(mission.index)
		return
	match mission.current():
		Mission.Goal.DESTROY_TRUCK:
			radio.say("truck")
		Mission.Goal.CLEAR_VILLAGE:
			radio.say("truck_hit")
		Mission.Goal.RETURN_TO_TRENCH:
			radio.say("village_clear")


## Mission 2: send the next wave once the last is beaten and the break is
## over. Losing the trench to the IFV fails the mission.
func _update_waves(delta: float) -> void:
	if ifv and not ifv.dead and ifv.global_position.z > _spot("IFVGoal", Vector3(0, 0, -6)).z - 3.0:
		_end_round("MISSION FAILED: THE LINE WAS BROKEN")
		return
	if wave >= WAVE_SIZES.size() or enemies_alive > 0:
		return
	if wave > 0 and mission.index < wave:
		return   # the objective for the wave just beaten hasn't ticked over yet
	var before := _wave_timer
	_wave_timer -= delta
	if wave > 0 and ceili(before) != ceili(_wave_timer) and ceili(_wave_timer) in [15, 10, 5]:
		hud.show_message("Next wave in %d s" % ceili(_wave_timer), 2.0)
	if _wave_timer <= 0.0:
		_wave_timer = WAVE_BREAK
		if coop:
			coop.start_wave()   # the same wave on every machine
		else:
			send_wave()


## Mission 2: riflemen come out of the village and push for the trench. The
## third wave brings an IFV down the track.
func send_wave() -> void:
	var count: int = WAVE_SIZES[mini(wave, WAVE_SIZES.size() - 1)]
	for i in count:
		# Wave 2 brings a machine gunner, wave 3 a sniper; they hang back and
		# shoot rather than charge.
		var role := Enemy.Role.RIFLEMAN
		if i == 0 and wave == 1:
			role = Enemy.Role.MACHINE_GUNNER
		elif i == 0 and wave == 2:
			role = Enemy.Role.SNIPER
		var a := _spot("WaveFrom1", Vector3(-45, 0.1, -122))
		var b := _spot("WaveFrom2", Vector3(45, 0.1, -100))
		var at := Vector3(randf_range(minf(a.x, b.x), maxf(a.x, b.x)), maxf(a.y, b.y) + 0.1, randf_range(minf(a.z, b.z), maxf(a.z, b.z)))
		var assault: Variant = null
		if role == Enemy.Role.RIFLEMAN:
			var c := _spot("WaveTo1", Vector3(-30, 0, -14))
			var d := _spot("WaveTo2", Vector3(30, 0, -7))
			assault = Vector3(randf_range(minf(c.x, d.x), maxf(c.x, d.x)), 0.0, randf_range(minf(c.z, d.z), maxf(c.z, d.z)))
		elif role == Enemy.Role.MACHINE_GUNNER:
			at = _spot("WaveMG", Vector3(0, 0.1, -72)) + Vector3(randf_range(-15.0, 15.0), 0.1, 0.0)
		spawn_enemy(at, role, assault).rotation.y = PI
	wave += 1
	if wave >= 2:
		# The enemy walks mortar fire onto the trench while the wave closes in.
		_mortar_timer = 20.0
	if wave == 3:
		ifv = ArmouredVehicle.new()
		ifv.kind = ArmouredVehicle.Kind.IFV
		ifv.position = _spot("IFVStart", Vector3(2, 0, -125))
		ifv.rotation.y = PI   # facing south, at the trench
		ifv.advance_to = _spot("IFVGoal", Vector3(0, 0, -6))
		add_child(ifv)
		_register(ifv)
		ifv.destroyed.connect(func() -> void:
			_net_destroyed(ifv)
			armour_destroyed += 1
			score.add_armour()
			hud.show_message("IFV destroyed", 2.5))
		hud.show_message("Wave 3: infantry and an IFV coming down the track. Stop it!", 4.0)
	else:
		hud.show_message("Wave %d: enemy infantry advancing" % wave, 3.0)
	radio.say("contact")


## A named spot on a generated map, else `fallback` (farmland numbers).
func _spot(spot_name: String, fallback: Vector3) -> Vector3:
	var gl := get_tree().get_first_node_in_group("level") as GenLevel
	return gl.spot(spot_name, fallback) if gl else fallback


## Puts an enemy on the nearest walkable spot to `at` and counts it.
## `patrol`: points it walks between (just its post when there's one).
func spawn_enemy(at: Vector3, role: Enemy.Role = Enemy.Role.RIFLEMAN, assault: Variant = null, patrol := PackedVector3Array()) -> Enemy:
	var nav := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav) > 0:
		at = NavigationServer3D.map_get_closest_point(nav, at) + Vector3.UP * 0.1
	var enemy: Enemy = EnemyScene.instantiate()
	enemy.role = role
	enemy.position = at
	for p in patrol:
		enemy.patrol_points.append(p)
	if assault is Vector3:
		enemy.assault_point = assault
	add_child(enemy)
	_register(enemy)
	enemy.killed.connect(_on_enemy_killed.bind(enemy))
	enemies_alive += 1
	enemies_total += 1
	return enemy


## Mortars: armed by first contact in mission 1, by the second wave in mission 2.
func _update_mortars(delta: float) -> void:
	if _mortar_timer < 0.0:
		if mission.id != 1 and _contact_reported:
			_mortar_timer = MORTAR_DELAY
		return
	_mortar_timer -= delta
	if _mortar_timer > 0.0:
		return
	if mission.id == 1 and (wave < 2 or (wave >= WAVE_SIZES.size() and enemies_alive <= 0)):
		_mortar_timer = -1.0
		return
	_mortar_timer = randf_range(MORTAR_REPEAT.x, MORTAR_REPEAT.y) * (0.6 if mission.id == 1 else 1.0)
	fire_mortars()


## A barrage walking in around the player: not dead on target, but close
## enough that you want to be in a hole when it lands.
func fire_mortars() -> MortarBarrage:
	var target := random_player().global_position
	var off := Vector2.from_angle(randf() * TAU) * randf_range(8.0, 16.0)
	barrages += 1
	hud.show_message("INCOMING! Mortars, get down!", 3.0)
	return MortarBarrage.fire_on(self, target + Vector3(off.x, 0.0, off.y), 6, 16.0)


func _save_checkpoint() -> void:
	if player and not player.is_dead:
		_checkpoint = player.global_transform
		_checkpoint_kit = player.snapshot()


## Killed: back at the last checkpoint (mission start or the last objective
## reached) with the kit you had then. The battlefield stays as it is.
func continue_from_checkpoint() -> void:
	if continues_left <= 0:
		return
	continues_left -= 1
	_round_over = false
	hud.hide_end_screen()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.respawn(_checkpoint, _checkpoint_kit)
	# Nobody is standing on top of you when you come back.
	for e in get_tree().get_nodes_in_group("enemy"):
		var en := e as Node3D
		if en.global_position.distance_to(player.global_position) < 15.0:
			en.global_position += (en.global_position - player.global_position).normalized() * 15.0
	hud.show_message("Back at the checkpoint (%d left)" % continues_left, 3.0)


func _on_player_damaged(_amount: float) -> void:
	hud.flash_damage()
	Music.pulse(get_tree())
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
	score.add_objective()   # the last objective
	if coop:
		coop.objective_reached(mission.order().size())
	radio.say(director.outro_line if director else "home")
	_end_round("TRAINING COMPLETE" if training else "MISSION COMPLETE")


func _on_enemy_killed(enemy: Enemy = null) -> void:
	enemies_alive -= 1
	kills += 1
	if enemy == null:
		return
	_net_destroyed(enemy)
	if enemy.killed_by is RemoteSoldier and coop:
		coop.award_kill((enemy.killed_by as RemoteSoldier).peer_id, enemy.killed_by_headshot, enemy.role != Enemy.Role.RIFLEMAN)
		return
	match Score.credit_for(enemy.killed_by):
		Score.Credit.PLAYER:
			score.add_kill(enemy.killed_by_headshot, enemy.role != Enemy.Role.RIFLEMAN)
		Score.Credit.SQUAD:
			score.add_squad_kill()


## Civilians are never targets: if the player hurts one, the mission fails.
func _on_civilian_harmed(by_player: bool) -> void:
	civilians_harmed += 1
	if by_player:
		if Coop.is_client():
			coop.report_failure("MISSION FAILED: CIVILIAN HIT")
		else:
			_end_round("MISSION FAILED: CIVILIAN HIT")


func _on_player_died() -> void:
	if drone:
		drone.abandon("operator down")
	if coop:
		# Co-op: the mission goes on; you're back at the checkpoint shortly.
		downs += 1
		hud.show_message("You're down. Back at the checkpoint in %d s" % int(CoopSync.DOWN_TIME), CoopSync.DOWN_TIME)
		get_tree().create_timer(CoopSync.DOWN_TIME, false).timeout.connect(func() -> void:
			if not _round_over and player.is_dead:
				player.respawn(_checkpoint, _checkpoint_kit))
		return
	_end_round("KILLED IN ACTION")


## Ends the mission (also called by the host in co-op).
func end_round(title: String) -> void:
	_end_round(title)


func _end_round(title: String) -> void:
	if _round_over:
		return
	_round_over = true
	_end_title = title
	if coop:
		coop.end_round(title)
	hud.set_objective(mission.current_text())
	finish_score()
	if training:
		new_best = false   # training isn't scored on the board
		board_place = -1
	else:
		new_best = ScoreBoard.record(MissionCatalog.id_of(catalog_index), score)
		board_place = ScoreBoard.last_place
	refresh_end_screen()
	if coop:
		coop.share_score(score)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play(get_tree(), Music.THEME)


## The results screen: stats, your score and, in co-op, the team's.
func refresh_end_screen() -> void:
	if not _round_over:
		return
	var can_continue := player.is_dead and continues_left > 0 and not mission.done and coop == null
	var text := stats_text() + "\n\n" + score.summary_text(new_best)
	if board_place >= 0:
		text += "\nScoreboard: #%d of %d runs on this mission" % [board_place + 1, ScoreBoard.top_runs(MissionCatalog.id_of(catalog_index)).size()]
	if training:
		text = stats_text()
	var debrief := Story.debrief(MissionCatalog.id_of(catalog_index)) if mission.done and not training else ""
	if debrief != "":
		text = "\"%s\"\n\n%s" % [debrief, text]
	if coop and coop.team_text() != "":
		text += "\n\n" + coop.team_text()
	var next := next_mission_index()
	var next_text := Campaign.title(next) if next >= 0 else ""
	if ending_next():
		next_text = "Epilogue"
	hud.show_end_screen(_end_title, text, continues_left if can_continue else 0, next_text)


## The campaign mission after this one, when you've just won this one and
## the next is built and now open; otherwise -1. Not in co-op: the host
## picks the next mission in the co-op lobby.
func next_mission_index() -> int:
	if not mission.done or coop != null or training:
		return -1
	var next := catalog_index + 1
	if next >= Campaign.count() or not Campaign.available(next) or not ScoreBoard.is_unlocked(next):
		return -1
	return next


## Results screen > Next mission: the lobby opens on it, so you can change
## your kit before you deploy.
## After winning the last campaign mission (not in co-op), "Next" plays the ending.
func ending_next() -> bool:
	return mission.done and coop == null and not training and catalog_index >= 0 and Story.is_final(catalog_index)


func next_mission() -> void:
	if ending_next():
		get_tree().paused = false
		StoryCards.play(get_tree(), Story.ending_cards(), StoryCards.After.COMPLETE)
		return
	var next := next_mission_index()
	if next < 0:
		return
	get_tree().paused = false
	Lobby.preselect = next
	get_tree().change_scene_to_file(Lobby.SCENE)


func _register(node: Node) -> void:
	if coop:
		coop.register(node)


## Co-op: a civilian follows the host's copy on every screen, and one
## killed on the host (in the crossfire) falls everywhere.
func _register_civilian(civ: Civilian) -> void:
	if coop == null:
		return
	_register(civ)
	if Coop.hosting:
		civ.harmed.connect(func(_by_player: bool) -> void:
			if civ.state == Civilian.State.DEAD:
				_net_destroyed(civ))


func _net_destroyed(node: Node) -> void:
	if coop:
		coop.node_destroyed(node)


## Fills in the end-of-mission facts: accuracy, time, who's still alive.
func finish_score() -> void:
	score.completed = mission.done
	score.shots = 0
	score.hits = 0
	for w in player.guns():
		score.shots += w.shots_fired
		score.hits += w.hits
	score.elapsed = elapsed
	score.civilians_total = get_tree().get_nodes_in_group("civilian").size() + civilians_harmed
	score.civilians_harmed = civilians_harmed
	score.squad_total = squad.size()
	score.squad_alive = squad.filter(func(f: Friendly) -> bool: return is_instance_valid(f) and f.state != Friendly.State.DEAD).size()
	score.checkpoints_used = CONTINUES - continues_left + downs
	score.enemies_total = maxi(enemies_total, int(MissionCatalog.mission(catalog_index)["enemies"]))
	score.armour_total = ARMOUR_SPAWNS.size() if mission.id == 0 else 1
	score.objectives_total = mission.order().size()


func stats_text() -> String:
	var shots := 0
	var hits := 0
	for w in player.guns():
		shots += w.shots_fired
		hits += w.hits
	var accuracy := 0.0 if shots == 0 else 100.0 * hits / shots
	if training:
		var steps := mission.index if not mission.done else mission.order().size()
		return "Training\nTime %d:%02d    Steps %d/%d    Shots fired %d" % [int(elapsed) / 60, int(elapsed) % 60, steps, mission.order().size(), shots]
	var armour := director.armour_total if director else armour_total
	return "%s\nTime %d:%02d    Kills %d/%d    Armour %d/%d    Accuracy %d%%    Drones used %d\nObjectives %d/%d    Checkpoints used %d" % [
		mission.title(), int(elapsed) / 60, int(elapsed) % 60, kills, enemies_total, armour_destroyed, armour, roundi(accuracy),
		_drones_at_start - drones_left, mission.index if not mission.done else mission.order().size(), mission.order().size(),
		CONTINUES - continues_left]


var _music_timer := 0.0


## Twice a second: is anyone fighting? Enemies shooting or taking cover,
## armour with a target, or the player under fire bring in the combat music.
func _music_check(delta: float) -> void:
	_music_timer -= delta
	if _music_timer > 0.0:
		return
	_music_timer = 0.5
	if _round_over:
		return
	if player and player.suppression > 0.2:
		Music.pulse(get_tree())
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and not (e as Enemy).puppet and (e as Enemy).state in [Enemy.State.COMBAT, Enemy.State.COVER, Enemy.State.FLANK]:
			Music.pulse(get_tree())
			return
