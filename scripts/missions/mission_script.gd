class_name MissionScript
extends Node
## Base for the scripted missions (Mission 3 onwards). main.gd loads the
## mission's map, the player and the squad as usual, then hands the mission
## over to one of these: it spawns the enemies and props, defines the
## objectives and says when each is done. Subclasses live next to this file,
## one per mission, and override what they need.
##
## Call order: setup() before anything spawns (set the flags below there),
## then start() once the map, player, weather and radio are in place, then
## tick() every frame until the round is over.

var main: Main
## Objective texts, in order (set them in setup()).
var objectives: Array[String] = []
## Radio lines this mission adds: id -> subtitle. A line plays as text with
## squelches until someone records assets/audio/radio/<id>.wav.
var radio_lines := {}
## Radio line said a moment after the start, and at the end.
var intro_line := ""
var outro_line := "home"
## The farmland map's villagers and aid post crews.
var farmland_civilians := true
## Hostile drones turning up every 45 to 75 s.
var enemy_drones := true
## Where the player starts (Vector3), or null for the map's own start.
var player_start: Variant = null
## Armour you're expected to knock out (results screen).
var armour_total := 0


## Before anything spawns: set objectives and flags here.
func setup(_main: Main) -> void:
	pass


## The world is ready: spawn enemies and props.
func start() -> void:
	pass


func tick(_delta: float) -> void:
	pass


## Whether objective `step` (0-based) is done.
func objective_met(_step: int) -> bool:
	return false


## Where the compass and the map should point for objective `step`, or null.
func objective_position(_step: int) -> Variant:
	return nearest_enemy()


## Objective `step` has just become the current one.
func on_objective(_step: int) -> void:
	pass


# --- Helpers for subclasses -------------------------------------------------

func player() -> Player:
	return main.player


## Co-op aware versions of player(): see Main.players().
func players() -> Array[Node3D]:
	return main.players()


func nearest_player(p: Vector3) -> Vector3:
	return main.nearest_player(p).global_position


func any_player(test: Callable) -> bool:
	return main.any_player(test)


func every_player(test: Callable) -> bool:
	return main.every_player(test)


func step() -> int:
	return main.mission.index


## Spawns an enemy and tags it with `tag` (a group) if given.
func enemy(at: Vector3, role: Enemy.Role = Enemy.Role.RIFLEMAN, tag := "", facing := PI, patrol: Array[Vector3] = []) -> Enemy:
	var e := main.spawn_enemy(at, role)
	e.rotation.y = facing
	if not patrol.is_empty():
		e.patrol_points = patrol
	if tag != "":
		e.add_to_group(tag)
	return e


## Live enemies in group `tag` (all live enemies for "").
func alive(tag := "") -> Array[Enemy]:
	var out: Array[Enemy] = []
	for n in main.get_tree().get_nodes_in_group(tag if tag != "" else "enemy"):
		var e := n as Enemy
		if e and e.state != Enemy.State.DEAD and e.is_in_group("enemy"):
			out.append(e)
	return out


func nearest_enemy(tag := "") -> Variant:
	var best: Variant = null
	var best_d := INF
	for e in alive(tag):
		var d := e.global_position.distance_to(player().global_position)
		if d < best_d:
			best_d = d
			best = e.global_position
	return best


func armour(kind: ArmouredVehicle.Kind, at: Vector3, yaw: float) -> ArmouredVehicle:
	var v := ArmouredVehicle.new()
	v.kind = kind
	v.position = at
	v.rotation.y = yaw
	main.add_child(v)
	main._register(v)
	v.destroyed.connect(func() -> void:
		main._net_destroyed(v)
		main.armour_destroyed += 1
		main.hud.show_message("Enemy armour destroyed", 2.5))
	return v


## Adds a damageable objective (a mortar pit, a jammer...) to the world and
## to co-op sync. Spawn things in the same order on every machine.
func place(node: Node3D, at: Vector3) -> Node3D:
	node.position = at
	main.add_child(node)
	main._register(node)
	if node.has_signal("destroyed"):
		node.connect("destroyed", func() -> void: main._net_destroyed(node))
	return node


func message(text: String, seconds := 3.0) -> void:
	main.hud.show_message(text, seconds)
	if main.coop:
		main.coop.mission_message(text, seconds)


func say(id: String) -> void:
	main.radio.say(id)


# --- City map helpers ------------------------------------------------------

func city() -> CityLevel:
	return main.city


## A climbable building on the city map, or on any map that has them
## (the rail junction's station, signal box, grain elevator...).
func building(building_name: String) -> CityBuilding:
	if main.city:
		return main.city.building(building_name)
	return main.find_child(building_name, true, false) as CityBuilding


## Whether the view (binoculars, scope or drone camera) is held on `p`: in
## range, near the middle of the screen and not hidden behind something.
func looking_at(p: Vector3, max_range := 250.0, centre := 0.18) -> bool:
	if main.drone == null and player().optic == Player.Optic.NONE:
		return false
	var cam := main.get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(p) > max_range or cam.is_position_behind(p):
		return false
	var size := main.get_viewport().get_visible_rect().size
	if (cam.unproject_position(p) - size * 0.5).length() > size.y * centre:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p)
	q.exclude = [player().get_rid()]
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(p) < 4.0


## Whether a player (anyone, in co-op) is on the roof of building `b`.
func on_roof_of(b: CityBuilding) -> bool:
	if b == null:
		return false
	return any_player(func(p: Vector3) -> bool:
		var local := b.to_local(p)
		return p.y > b.global_position.y + b.roof_y() - 0.6 and absf(local.x) < b.width / 2.0 + 1.0 and absf(local.z) < b.depth / 2.0 + 1.0)


## The city map's own civilians: the aid post crews and the people still in
## the yards (the markers Tower Block uses).
func city_civilians() -> void:
	if main.city == null:
		# A generated town map: villagers at its Civ1, Civ2... spots.
		for p in numbered("Civ", []):
			var v := Civilian.new()
			v.position = p
			v.wander_radius = 4.0
			v.rotation.y = randf() * TAU
			main.add_child(v)
			v.harmed.connect(main._on_civilian_harmed)
			main._register_civilian(v)
		return
	for m in main.city.markers("civilian_spawn"):
		var civ := Civilian.new()
		civ.position = m.global_position
		civ.role = m.get_meta("role", Civilian.Role.VILLAGER)
		civ.wander_radius = m.get_meta("wander", 3.0)
		civ.rotation.y = randf() * TAU
		main.add_child(civ)
		civ.harmed.connect(main._on_civilian_harmed)
		main._register_civilian(civ)


## Fills a building: riflemen in rooms on each floor (up to `per_floor`),
## and a machine gunner at a front window on floor `mg_floor` (-1 for none).
## All tagged `tag`. Returns how many.
func garrison(b: CityBuilding, tag: String, per_floor := 1, mg_floor := 1, floors := 99) -> int:
	if b == null:
		return 0
	var n := 0
	for k in mini(b.floors, floors):
		var pts := b.room_points(k)
		for i in mini(per_floor, pts.size()):
			var p: Vector3 = pts[(i * 3 + k) % pts.size()]
			var e := enemy(p, Enemy.Role.RIFLEMAN, tag, b.rotation.y + PI, [p] as Array[Vector3])
			e.add_to_group("tag_" + tag)
			n += 1
	if mg_floor >= 0 and mg_floor < b.floors:
		var w := b.window_points(mg_floor, 1)
		if not w.is_empty():
			var e := enemy(w[w.size() / 2], Enemy.Role.MACHINE_GUNNER, tag, b.rotation.y + PI, [w[w.size() / 2]] as Array[Vector3])
			e.add_to_group("tag_" + tag)
			n += 1
	return n


## Updates the text of the current objective on screen.
func update_objective(text: String) -> void:
	main.mission.set_current_text(text)
	main.hud.set_objective(main.mission.current_text())
	if main.coop:
		main.coop.objective_text(text)


func fail(title: String) -> void:
	main._end_round(title)


## Whether the player is in the home trench (the map's home line; on the
## farmland, the start trench).
func in_trench(p: Vector3) -> bool:
	var gl := level()
	if gl:
		return gl.in_home(p)
	return p.z > -3.0 and p.z < 4.0 and absf(p.x) < 45.0


## The point of the home line nearest the player (for the objective marker).
func home_point() -> Vector3:
	var gl := level()
	var p := player().global_position
	if gl:
		var r := gl.home_rect
		return Vector3(clampf(p.x, r.position.x + 2.0, r.end.x - 2.0), p.y, clampf(p.z, r.position.y + 1.0, r.end.y - 1.0))
	return Vector3(clampf(p.x, -40.0, 40.0), 0.0, 0.0)


## The generated map this mission plays on (null on the farmland and city).
func level() -> GenLevel:
	return main.get_tree().get_first_node_in_group("level") as GenLevel if main else null


## A named spot on the map (its "Markers"), or `fallback` if it has none.
func spot(spot_name: String, fallback := Vector3.ZERO) -> Vector3:
	var gl := level()
	return gl.spot(spot_name, fallback) if gl else fallback


## The map's spots prefix1, prefix2... in order, or `fallback` where the
## map has none (the farmland).
func numbered(prefix: String, fallback: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var gl := level()
	if gl:
		var i := 1
		while gl.has_spot(prefix + str(i)):
			out.append(gl.spot(prefix + str(i)))
			i += 1
	return out if not out.is_empty() else fallback


## The river on this map: its centre z at x (the river map's, unless a
## generated map has its own).
func river_z(x: float) -> float:
	var sp := _river_spec()
	return sp.river_z(x) if sp else RiverLayout.river_z(x)


func river_half_width() -> float:
	var sp := _river_spec()
	return sp.river_half_width if sp else RiverLayout.RIVER_HALF_WIDTH


## Where the road bridge crosses the river (x).
func bridge_x() -> float:
	var sp := _river_spec()
	return sp.bridge_x if sp and not is_nan(sp.bridge_x) else RiverLayout.BRIDGE_X


## The forest road, far end first (x/z).
func road_points() -> Array[Vector2]:
	var sp := level().get_spec() if level() else null
	if sp and not sp.road.is_empty():
		return sp.road
	var out: Array[Vector2] = []
	for i in range(RiverLayout.ROAD.size() - 1, -1, -1):
		out.append(RiverLayout.ROAD[i])
	return out


func _river_spec() -> MapSpec:
	var gl := level()
	if gl == null:
		return null
	var sp := gl.get_spec()
	return sp if sp and sp.has_river() else null


## All spots whose names start with `prefix` ("Patrol" -> Patrol1, Patrol2...).
func spots(prefix: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var gl := level()
	if gl == null:
		return out
	var holder := gl.get_node_or_null("Markers")
	if holder == null:
		return out
	var names: Array[String] = []
	for c in holder.get_children():
		if String(c.name).begins_with(prefix):
			names.append(String(c.name))
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for n in names:
		out.append((holder.get_node(n) as Node3D).global_position)
	return out


## The ground at `p`, for props: the Terrain3D surface where there is one,
## otherwise whatever is below.
func ground(p: Vector3) -> Vector3:
	var terrain := main.find_child("Terrain3D", true, false)
	if terrain:
		var h: float = terrain.get("data").call("get_height", p)
		if not is_nan(h):
			return Vector3(p.x, h, p.z)
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 50.0, p + Vector3.DOWN * 50.0)
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p
