extends SceneTree
## Builds scenes/maps/rail_junction.tscn: the Terrain3D ground from
## res://terrain/rail_data (make it first with tools/build_rail_terrain.gd),
## the tracks and wagons, the climbable buildings (station, signal box, grain
## elevator, depot, offices), our start line, sandbag posts, the woods and
## grass. Sky and light come from the farmland map, a little hazier.
## After this first build, edit the scene in the editor.
##
## Run: godot --headless --path . -s tools/build_rail_map.gd

const OUT := "res://scenes/maps/rail_junction.tscn"
const HOUSE := preload("res://scenes/props/house.tscn")
const SANDBAGS := preload("res://scenes/props/sandbag_wall.tscn")
const CRATE := preload("res://scenes/props/ammo_crate.tscn")
const FENCE := preload("res://scenes/props/fence.tscn")
const HAY := preload("res://scenes/props/hay_bale.tscn")
const TRENCH := preload("res://scenes/props/trench_segment.tscn")

var _hills := RailLayout.noise()
var _root: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_root = Node3D.new()
	_root.name = "RailJunction"
	_root.set_script(load("res://scripts/maps/rail_level.gd"))

	var farmland: Node3D = load("res://scenes/maps/farmland_village.tscn").instantiate()
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = (farmland.find_child("WorldEnvironment") as WorldEnvironment).environment.duplicate(true)
	env.environment.fog_density = 0.0042   # smoke and haze over the yard
	_add(_root, env)
	var sun := (farmland.find_child("Sun") as DirectionalLight3D).duplicate() as DirectionalLight3D
	_add(_root, sun)
	farmland.free()

	var ground := _add(_root, _named(Node3D.new(), "Ground"))
	var terrain: Node3D = ClassDB.instantiate("Terrain3D")
	terrain.name = "Terrain3D"
	terrain.set("data_directory", "res://terrain/rail_data")
	terrain.set("material", load("res://terrain/terrain_material.tres"))
	terrain.set("assets", load("res://terrain/terrain_assets.tres"))
	terrain.set("collision_mode", 3)
	_add(ground, terrain)

	_add(_root, _named(RailYard.new(), "Yard"))

	var buildings := _add(_root, _named(Node3D.new(), "Buildings"))
	for b: Array in RailLayout.BUILDINGS:
		var cb := CityBuilding.new()
		cb.name = b[0]
		cb.width = b[3]
		cb.depth = b[4]
		cb.floors = b[5]
		cb.style = b[6]
		cb.seed = hash(b[0]) % 1000
		cb.damage = 0.15 if b[0] != "Elevator" else 0.05
		cb.position = b[1]
		cb.rotation.y = b[2]
		_add(buildings, cb)

	# Our side: a dug-in line on the low rise south of the junction.
	var start := _add(_root, _named(Node3D.new(), "StartLine"))
	for x in [-16.0, 2.0]:
		var t: Node3D = TRENCH.instantiate()
		t.set("length", 14.0)
		_place(start, t, Vector3(x, 0, 30), 0.0)
	_place(start, CRATE.instantiate(), Vector3(6, 0, 44), 0.3)
	_place(start, _house(7.0, 6.0, true, 0), Vector3(-22, 0, 52), 0.3)

	# Their posts round the yard: sandbags by the station, the signal box
	# and the depot, a checkpoint on the road.
	var posts := _add(_root, _named(Node3D.new(), "Posts"))
	for p: Array in [[Vector3(-20, 0, -58), 0.0], [Vector3(20, 0, -58), 0.0], [Vector3(-46, 0, -52), 0.0],
			[Vector3(56, 0, -138), 0.0], [Vector3(70, 0, -138), 0.0], [Vector3(84, 0, -172), 0.0],
			[Vector3(116, 0, -172), 0.0], [Vector3(-70, 0, -162), 0.0], [Vector3(-96, 0, -166), 0.0]]:
		_place(posts, SANDBAGS.instantiate(), p[0], p[1])
	_place(posts, CRATE.instantiate(), Vector3(-60, 0, -160), 0.0)
	_place(posts, CRATE.instantiate(), Vector3(90, 0, -170), 0.0)

	# Sheds and a fenced yard on the fields east and west of the start.
	var farm := _add(_root, _named(Node3D.new(), "Sheds"))
	_place(farm, _house(9.0, 7.0, false, 1), Vector3(118, 0, -36), -0.2)
	_place(farm, _house(7.0, 6.0, true, 0), Vector3(-118, 0, -34), 0.4)
	for i in 4:
		_place(farm, FENCE.instantiate(), Vector3(104 + i * 5.0, 0, -22), 0.0)
		_place(farm, HAY.instantiate(), Vector3(-126 + i * 1.7, 0, -24), 0.3 * i)

	var woods := RailWoods.new()
	woods.name = "Woods"
	woods.copse_trees = 0
	woods.forest_trees = 1800
	woods.forest_depth = 130.0
	_add(_root, woods)
	var grass := GrassField.new()
	grass.name = "Grass"
	grass.area = Rect2(-200, -300, 400, 400)
	_add(_root, grass)

	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err != OK:
		push_error("pack failed: %d" % err)
	err = ResourceSaver.save(packed, OUT)
	print("saved %s: %s" % [OUT, error_string(err)])
	quit()


func _named(n: Node, node_name: String) -> Node:
	n.name = node_name
	return n


## Adds `n` under `parent` and makes the scene root its owner, so it's saved.
func _add(parent: Node, n: Node) -> Node:
	parent.add_child(n, true)
	n.owner = _root
	return n


## Sets a prop on the ground at x/z.
func _place(parent: Node, prop: Node3D, at: Vector3, yaw: float) -> Node3D:
	at.y = RailLayout.height(at.x, at.z, _hills)
	prop.position = at
	prop.rotation.y = yaw
	return _add(parent, prop) as Node3D


func _house(w: float, d: float, damaged: bool, walls: int) -> Node3D:
	var h: Node3D = HOUSE.instantiate()
	h.set("width", w)
	h.set("depth", d)
	h.set("damaged", damaged)
	h.set("walls", walls)
	return h
