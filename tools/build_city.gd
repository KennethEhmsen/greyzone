extends SceneTree
## Generates the city map, scenes/maps/city.tscn, for Mission 3.
## Run: godot --headless --path . -s tools/build_city.gd
##
## Lays out a 6 x 6 grid of blocks (see CityLevel): private-sector houses in
## the south where you come in, courtyard blocks of 4-5 storey apartment
## buildings, a few 9-10 storey towers, ruined blocks, a square with a
## monument, the town hall on its north side and a park. Then places the
## Mission 3 spawns as Marker3D nodes. Everything it writes is ordinary
## nodes, so you can move buildings, change their storeys or add spawns in the
## editor afterwards; run this again only to start over (it overwrites).

const OUT := "res://scenes/maps/city.tscn"
const FARMLAND := "res://scenes/maps/farmland_village.tscn"
const HOUSE := preload("res://scenes/props/house.tscn")
const FENCE := preload("res://scenes/props/fence.tscn")
const TREE := preload("res://scenes/props/tree.tscn")
const CRATER := preload("res://scenes/props/crater.tscn")
const SANDBAGS := preload("res://scenes/props/sandbag_wall.tscn")
const TANK_WRECK := preload("res://scenes/props/tank_wreck.tscn")
const AMMO := preload("res://scenes/props/ammo_crate.tscn")
const WRECK := preload("res://scenes/props/wreck.tscn")

var rng := RandomNumberGenerator.new()
var city: CityLevel
var buildings: Node3D
var props: Node3D
var spawns: Node3D
var kinds := PackedStringArray()
var _count := 0


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	rng.seed = 2026
	var start := Time.get_ticks_msec()
	CityLevel.skip_nav = true
	city = CityLevel.new()
	city.name = "City"
	city.nav_bounds = AABB(Vector3(-184, -2, -350), Vector3(368, 50, 402))
	root.add_child(city)

	# Daylight and sky: the same as Mission 1's map.
	var farm := (load(FARMLAND) as PackedScene).instantiate()
	for n: String in ["WorldEnvironment", "Sun"]:
		var copy := farm.get_node(n).duplicate()
		if copy is WorldEnvironment:
			var env := (copy as WorldEnvironment).environment.duplicate(true) as Environment
			env.fog_density = 0.0045   # haze and smoke over the city
			(copy as WorldEnvironment).environment = env
		_own(copy, city)
	farm.free()
	var sun := city.get_node("Sun") as DirectionalLight3D
	sun.directional_shadow_max_distance = 140.0

	for r in CityLevel.ROWS:
		for c in CityLevel.COLS:
			kinds.append(_kind(c, r))

	var streets := CityStreets.new()
	streets.name = "Streets"
	streets.kinds = kinds
	_own(streets, city)

	buildings = _container("Buildings")
	props = _container("Props")
	spawns = Node3D.new()
	spawns.name = "Spawns"
	_own(spawns, city)

	for r in CityLevel.ROWS:
		for c in CityLevel.COLS:
			match kinds[r * CityLevel.COLS + c]:
				"private":
					_private_sector(c, r)
				"yard":
					_yard(c, r, false)
				"ruin":
					_yard(c, r, true)
				"park":
					_park(c, r)
	_landmarks()
	_mission_spawns()

	var packed := PackedScene.new()
	var err := packed.pack(city)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("city: %d buildings, %d nodes, saved %s (%s) in %d ms" % [buildings.get_child_count(), _count, OUT, error_string(err), Time.get_ticks_msec() - start])
	quit(0 if err == OK else 1)


## Adds `node` and makes it part of the saved scene. Generated geometry
## (children the props build themselves) has no owner, so it isn't saved.
func _own(node: Node, parent: Node) -> Node:
	parent.add_child(node)
	node.owner = city
	_count += 1
	return node


func _container(container_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = container_name
	n.set_meta("container", true)   # CityLevel parses only what's near a blast
	_own(n, city)
	return n


func _kind(c: int, r: int) -> String:
	if r == 0:
		return "private"
	if Vector2i(c, r) in [Vector2i(2, 1), Vector2i(4, 2)]:
		return "landmark"   # Block 14 and the tower: built by _landmarks()
	if r == 3 and (c == 2 or c == 3):
		return "square"
	if r == 4 and (c == 2 or c == 3):
		return "hall"
	if r == 5 and c <= 1:
		return "park"
	if Vector2i(c, r) in [Vector2i(1, 2), Vector2i(5, 4), Vector2i(5, 1), Vector2i(0, 4)]:
		return "ruin"
	return "yard"


func _building(building_name: String, pos: Vector3, yaw: float, w: float, d: float, floors: int,
		style: CityBuilding.Style, damage: float) -> CityBuilding:
	var b := CityBuilding.new()
	b.name = building_name
	b.width = w
	b.depth = d
	b.floors = floors
	b.style = style
	b.damage = damage
	b.seed = rng.randi() % 10000
	b.position = pos
	b.rotation.y = yaw
	_own(b, buildings)
	return b


func _prop(scene: PackedScene, pos: Vector3, yaw := 0.0, settings := {}) -> Node3D:
	var n := scene.instantiate() as Node3D
	for key: String in settings:
		n.set(key, settings[key])
	n.position = pos
	n.rotation.y = yaw
	_own(n, props)
	return n


func _tree(pos: Vector3, dead := false) -> void:
	var kind := TreeProp.Kind.DEAD if dead else (TreeProp.Kind.BROADLEAF if rng.randf() < 0.8 else TreeProp.Kind.PINE)
	_prop(TREE, pos, rng.randf() * TAU, {"kind": kind, "height": rng.randf_range(5.0, 9.0), "shape_seed": rng.randi() % 1000})


func _style() -> CityBuilding.Style:
	var roll := rng.randf()
	return CityBuilding.Style.PANEL if roll < 0.55 else (CityBuilding.Style.BRICK if roll < 0.8 else CityBuilding.Style.PLASTER)


## Courtyard block: apartment buildings round the edges with their doors on
## the yard, gaps at the corners to get in. Every fourth has a tower.
func _yard(c: int, r: int, ruined: bool) -> void:
	var at := CityLevel.block_center(c, r)
	var id := "B%d%d" % [r, c]
	var dmg := func() -> float: return rng.randf_range(0.55, 0.9) if ruined else (rng.randf_range(0.0, 0.35) if rng.randf() < 0.6 else 0.0)
	var floors := func() -> int: return rng.randi_range(4, 5) if rng.randf() < 0.8 else rng.randi_range(2, 3)
	if (c + r * 3) % 4 == 1 and not ruined:
		_building(id + "_Tower", at + Vector3(10, 0, -12), 0.0, 18, 16, rng.randi_range(9, 10), CityBuilding.Style.PANEL, dmg.call())
		_building(id + "_W", at + Vector3(-16, 0, 0), PI / 2.0, 18, 12, floors.call(), _style(), dmg.call())
		_building(id + "_S", at + Vector3(-2, 0, 16), PI, 24, 12, floors.call(), _style(), dmg.call())
	else:
		_building(id + "_N", at + Vector3(0, 0, -16), 0.0, 40, 12, floors.call(), _style(), dmg.call())
		if rng.randf() < 0.8:
			_building(id + "_S", at + Vector3(-5, 0, 16), PI, 30, 12, floors.call(), _style(), dmg.call())
		if rng.randf() < 0.5:
			_building(id + "_E", at + Vector3(16, 0, 1), -PI / 2.0, 18, 12, floors.call(), _style(), dmg.call())
		if rng.randf() < 0.5:
			_building(id + "_W", at + Vector3(-16, 0, 0), PI / 2.0, 18, 12, floors.call(), _style(), dmg.call())
	for i in rng.randi_range(2, 4):
		_tree(at + Vector3(rng.randf_range(-8, -2), 0, rng.randf_range(0, 8)), ruined or rng.randf() < 0.2)
	if ruined:
		for i in 2:
			_prop(CRATER, at + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)))


## Single-storey houses in fenced gardens, a couple of two-storey ones.
func _private_sector(c: int, r: int) -> void:
	var at := CityLevel.block_center(c, r)
	var two_storey := rng.randi() % 9
	for i in 3:
		for j in 3:
			var p := at + Vector3((i - 1) * 14.0, 0, (j - 1) * 14.0)
			var yaw := 0.0 if j == 2 else PI if j == 0 else (PI / 2.0 if i == 0 else -PI / 2.0)
			if i == 1 and j == 1:
				_tree(p + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))
				_tree(p + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), true)
				continue
			if i * 3 + j == two_storey:
				_building("P%d_%d%d" % [c, i, j], p, yaw, 12, 10, 2, CityBuilding.Style.BRICK, rng.randf_range(0.0, 0.4))
				continue
			_prop(HOUSE, p, yaw, {"width": rng.randf_range(7.0, 9.0), "depth": 6.0, "damaged": rng.randf() < 0.3,
					"walls": House.Walls.BRICK if rng.randf() < 0.4 else House.Walls.PLASTER})
			# A fence along the garden's street side.
			var out := Basis(Vector3.UP, yaw) * Vector3(0, 0, 6.0)
			if rng.randf() < 0.7:
				_prop(FENCE, p + out + Basis(Vector3.UP, yaw) * Vector3(-2.6, 0, 0), yaw)
			if rng.randf() < 0.5:
				_tree(p - out * 0.9 + Vector3(rng.randf_range(-3, 3), 0, 0))


func _park(c: int, r: int) -> void:
	var at := CityLevel.block_center(c, r)
	for i in 22:
		var p := at + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))
		if absf(p.x - at.x) < 2.5 or absf(p.z - at.z) < 2.5:
			continue   # the paths
		_tree(p, rng.randf() < 0.25)
	for i in 3:
		_prop(CRATER, at + Vector3(rng.randf_range(-16, 16), 0, rng.randf_range(-16, 16)))


## Block 14, the tower and the square with the town hall.
func _landmarks() -> void:
	# Block 14: a long five-storey panel block facing south over its yard.
	var b14 := CityLevel.block_center(2, 1)
	_building("Block14", b14 + Vector3(0, 0, -16), 0.0, 40, 12, 5, CityBuilding.Style.PANEL, 0.25)
	_building("Block14_W", b14 + Vector3(-16, 0, 2), PI / 2.0, 18, 12, 4, CityBuilding.Style.BRICK, 0.2)
	_building("Block14_S", b14 + Vector3(-8, 0, 16), PI, 24, 12, 4, CityBuilding.Style.PLASTER, 0.3)
	for i in 3:
		_tree(b14 + Vector3(rng.randf_range(4, 14), 0, rng.randf_range(-4, 8)))

	# The tower: ten storeys looking down on the boulevard and the square.
	var tw := CityLevel.block_center(4, 2)
	_building("Tower", tw + Vector3(0, 0, -6), 0.0, 18, 18, 10, CityBuilding.Style.PANEL, 0.15)
	_building("Tower_S", tw + Vector3(0, 0, 16), PI, 30, 12, 3, CityBuilding.Style.BRICK, 0.4)
	_prop(WRECK, tw + Vector3(-14, 0, 6), 0.4)

	# The square: sandbag positions, a burned tank, craters.
	var sq := (CityLevel.block_center(2, 3) + CityLevel.block_center(3, 3)) / 2.0
	for p: Array in [[Vector3(-14, 0, 8), 0.2], [Vector3(15, 0, -4), -0.3], [Vector3(-4, 0, -14), 0.0], [Vector3(20, 0, 14), 1.2],
			[Vector3(-26, 0, -10), 0.6], [Vector3(6, 0, 18), 0.1]]:
		_prop(SANDBAGS, sq + p[0], p[1])
	_prop(TANK_WRECK, sq + Vector3(-22, 0, 12), 0.7)
	for i in 4:
		_prop(CRATER, sq + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-16, 16)))
	# The town hall faces the square from the north.
	var hall := (CityLevel.block_center(2, 4) + CityLevel.block_center(3, 4)) / 2.0
	_building("TownHall", hall + Vector3(0, 0, 14), 0.0, 48, 16, 4, CityBuilding.Style.BRICK, 0.3)
	_building("Hall_NW", CityLevel.block_center(2, 4) + Vector3(-6, 0, -16), 0.0, 30, 12, 5, CityBuilding.Style.PANEL, 0.2)
	_building("Hall_NE", CityLevel.block_center(3, 4) + Vector3(6, 0, -16), 0.0, 30, 12, 5, CityBuilding.Style.PANEL, 0.35)


func _marker(group: String, pos: Vector3, yaw := 0.0, meta := {}) -> Marker3D:
	var m := Marker3D.new()
	m.name = "%s_%d" % [group, spawns.get_child_count()]
	m.position = pos
	m.rotation.y = yaw
	for k: String in meta:
		m.set_meta(k, meta[k])
	m.add_to_group(group, true)
	_own(m, spawns)
	return m


func _enemy(pos: Vector3, role: Enemy.Role, tag: String, yaw := 0.0, patrol := PackedVector3Array()) -> void:
	_marker("enemy_spawn", pos, yaw, {"role": role, "tag": tag, "patrol": patrol})


## Facing out of a building's front (+1) or back (-1) windows.
func _out_yaw(b: CityBuilding, side := 1) -> float:
	return b.rotation.y + (PI if side > 0 else 0.0)


## On the floor of the first back room of storey `k`, towards the back wall,
## clear of the doorways.
func _in_room(b: CityBuilding, k: int) -> Vector3:
	var local := b.to_local(b.room_points(k)[0])
	return b.to_global(Vector3(local.x, b.storey_y(k), local.z - 1.2))


func _mission_spawns() -> void:
	var start := Marker3D.new()
	start.name = "PlayerSpawn"
	start.position = Vector3(0, 0.1, 26)
	_own(start, spawns)
	_prop(AMMO, Vector3(5, 0, 27), 0.0)
	_prop(AMMO, Vector3(-30, 0, -4), 0.3)

	# Aid post behind the start line, a few people still in the yards.
	for p: Array in [[Vector3(9, 0.1, 33), Civilian.Role.MEDIC], [Vector3(11, 0.1, 34.5), Civilian.Role.MEDIC],
			[Vector3(-9, 0.1, 33), Civilian.Role.FIREFIGHTER], [Vector3(-11, 0.1, 34.5), Civilian.Role.FIREFIGHTER]]:
		_marker("civilian_spawn", p[0], 0.0, {"role": p[1], "wander": 0.0})
	for p: Vector3 in [CityLevel.block_center(0, 0) + Vector3(2, 0.1, 3), CityLevel.block_center(4, 0) + Vector3(-1, 0.1, 2),
			CityLevel.block_center(1, 1) + Vector3(-4, 0.1, 4), CityLevel.block_center(4, 1) + Vector3(-5, 0.1, 5),
			CityLevel.block_center(1, 3) + Vector3(-4, 0.1, 3), CityLevel.block_center(5, 2) + Vector3(-6, 0.1, 6)]:
		_marker("civilian_spawn", p, rng.randf() * TAU, {"role": Civilian.Role.VILLAGER, "wander": 3.0})

	# Objective 1: the private sector and the first crossroads.
	for p: Vector3 in [Vector3(-14, 0.1, -16), Vector3(18, 0.1, -30), Vector3(-42, 0.1, -38), Vector3(4, 0.1, -50)]:
		_enemy(p, Enemy.Role.RIFLEMAN, "approach", 0.0)

	# Objective 2: Block 14, floor by floor.
	var b14 := city.building("Block14")
	var f0 := b14.room_points(0)
	_enemy(f0[f0.size() - 1], Enemy.Role.RIFLEMAN, "block14", _out_yaw(b14), PackedVector3Array([f0[0], f0[f0.size() - 1]]))
	var f1 := b14.room_points(1)
	_enemy(f1[1], Enemy.Role.RIFLEMAN, "block14", _out_yaw(b14), PackedVector3Array([f1[1], f1[3]]))
	_enemy(f1[f1.size() - 3], Enemy.Role.RIFLEMAN, "block14", _out_yaw(b14))
	var f2 := b14.room_points(2)
	_enemy(f2[2], Enemy.Role.RIFLEMAN, "block14", _out_yaw(b14), PackedVector3Array([f2[2], f2[f2.size() - 2]]))
	var w3 := b14.window_points(3)
	_enemy(w3[w3.size() / 2], Enemy.Role.MACHINE_GUNNER, "block14", _out_yaw(b14), PackedVector3Array([w3[w3.size() / 2]]))
	var f4 := b14.room_points(4)
	_enemy(f4[3], Enemy.Role.RIFLEMAN, "block14", _out_yaw(b14))
	_enemy(b14.roof_points()[0], Enemy.Role.RIFLEMAN, "block14", _out_yaw(b14), PackedVector3Array([b14.roof_points()[0], b14.roof_points()[1]]))
	_prop(AMMO, _in_room(b14, 0), _out_yaw(b14))

	# Objective 3: the tower.
	var tower := city.building("Tower")
	_enemy(tower.room_points(0)[tower.room_points(0).size() - 1], Enemy.Role.RIFLEMAN, "tower", _out_yaw(tower))
	_enemy(tower.room_points(4)[0], Enemy.Role.RIFLEMAN, "tower", _out_yaw(tower), PackedVector3Array([tower.room_points(4)[0], tower.room_points(4)[2]]))
	_enemy(tower.room_points(7)[1], Enemy.Role.RIFLEMAN, "tower", _out_yaw(tower))
	var tw8 := tower.window_points(8)
	_enemy(tw8[0], Enemy.Role.MACHINE_GUNNER, "tower", _out_yaw(tower), PackedVector3Array([tw8[0]]))
	_enemy(tower.roof_points()[0], Enemy.Role.SNIPER, "tower", _out_yaw(tower) + 0.5, PackedVector3Array([tower.roof_points()[0]]))
	_prop(AMMO, _in_room(tower, 9), _out_yaw(tower))

	# Objectives 4-5: the square, the IFV and the town hall.
	var sq := (CityLevel.block_center(2, 3) + CityLevel.block_center(3, 3)) / 2.0
	_marker("armour_spawn", sq + Vector3(8, 0, -2), PI, {"kind": ArmouredVehicle.Kind.IFV})
	for p: Vector3 in [Vector3(-14, 0.1, 6.5), Vector3(15, 0.1, -5.5), Vector3(-4, 0.1, -15.5)]:
		_enemy(sq + p, Enemy.Role.RIFLEMAN, "square", PI)
	var hall := city.building("TownHall")
	var h1 := hall.window_points(1)
	_enemy(h1[1], Enemy.Role.RIFLEMAN, "square", _out_yaw(hall), PackedVector3Array([h1[1]]))
	_enemy(h1[h1.size() - 2], Enemy.Role.RIFLEMAN, "square", _out_yaw(hall), PackedVector3Array([h1[h1.size() - 2]]))
	var h2 := hall.window_points(2)
	_enemy(h2[h2.size() / 2], Enemy.Role.RIFLEMAN, "square", _out_yaw(hall), PackedVector3Array([h2[h2.size() / 2]]))
	_enemy(hall.roof_points()[1], Enemy.Role.MACHINE_GUNNER, "square", _out_yaw(hall), PackedVector3Array([hall.roof_points()[1]]))
	var west := buildings.get_node_or_null("B31_E") as CityBuilding
	if west == null:
		west = buildings.get_node("B31_N") as CityBuilding
	var wtop := west.window_points(west.floors - 1)
	_enemy(wtop[0], Enemy.Role.SNIPER, "square", _out_yaw(west), PackedVector3Array([wtop[0]]))
	_prop(AMMO, sq + Vector3(-40, 0, 30), 0.0)

	# Patrols in the streets elsewhere.
	for p: Array in [[Vector3(-112, 0.1, -60), Vector3(-112, 0.1, -130)], [Vector3(112, 0.1, -50), Vector3(112, 0.1, -110)],
			[Vector3(-60, 0.1, -170), Vector3(-130, 0.1, -170)], [Vector3(60, 0.1, -226), Vector3(140, 0.1, -226)],
			[Vector3(-56, 0.1, -240), Vector3(-56, 0.1, -300)], [Vector3(56, 0.1, -280), Vector3(130, 0.1, -282)]]:
		_enemy(p[0], Enemy.Role.RIFLEMAN, "patrol", 0.0, PackedVector3Array([p[0], p[1]]))
