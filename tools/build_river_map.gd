extends SceneTree
## Builds scenes/maps/forest_river.tscn: the Terrain3D ground from
## res://terrain/river_data (make it first with tools/build_river_terrain.gd),
## the river, the bridge, the woods, grass and the props in the clearings,
## each set on the ground at its height. The sky and light are copied from
## the farmland map. After this first build, edit the scene in the editor.
##
## Run: godot --headless --path . -s tools/build_river_map.gd

const OUT := "res://scenes/maps/forest_river.tscn"
const HOUSE := preload("res://scenes/props/house.tscn")
const SANDBAGS := preload("res://scenes/props/sandbag_wall.tscn")
const CRATE := preload("res://scenes/props/ammo_crate.tscn")
const FENCE := preload("res://scenes/props/fence.tscn")
const HAY := preload("res://scenes/props/hay_bale.tscn")
const TRENCH := preload("res://scenes/props/trench_segment.tscn")

var _hills := RiverLayout.noise()
var _root: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_root = Node3D.new()
	_root.name = "ForestRiver"
	_root.set_script(load("res://scripts/maps/river_level.gd"))

	var farmland: Node3D = load("res://scenes/maps/farmland_village.tscn").instantiate()
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = (farmland.find_child("WorldEnvironment") as WorldEnvironment).environment.duplicate(true)
	env.environment.fog_density = 0.0036   # a little more haze among the trees
	_add(_root, env)
	var sun := (farmland.find_child("Sun") as DirectionalLight3D).duplicate() as DirectionalLight3D
	_add(_root, sun)
	farmland.free()

	var ground := _add(_root, _named(Node3D.new(), "Ground"))
	var terrain: Node3D = ClassDB.instantiate("Terrain3D")
	terrain.name = "Terrain3D"
	terrain.set("data_directory", "res://terrain/river_data")
	terrain.set("material", load("res://terrain/terrain_material.tres"))
	terrain.set("assets", load("res://terrain/terrain_assets.tres"))
	terrain.set("collision_mode", 3)
	_add(ground, terrain)

	_add(_root, _named(RiverWater.new(), "River"))
	_add(_root, _named(RiverBridge.new(), "Bridge"))

	# Our side: a short dug-in line at the start, facing the river.
	var start := _add(_root, _named(Node3D.new(), "StartLine"))
	for x in [-12.0, 6.0]:
		var t: Node3D = TRENCH.instantiate()
		t.set("length", 14.0)
		_place(start, t, Vector3(x, 0, 42), 0.0)
	_place(start, CRATE.instantiate(), Vector3(2, 0, 54), 0.3)

	# Forester's camp on the north bank.
	var camp := _add(_root, _named(Node3D.new(), "ForesterCamp"))
	_place(camp, _house(8.0, 6.0, false, 0), Vector3(-44, 0, -136), 0.2)
	_place(camp, _house(6.0, 5.0, true, 0), Vector3(-30, 0, -124), -0.4)
	for p: Array in [[Vector3(-46, 0, -116), 0.1], [Vector3(-36, 0, -114), -0.2], [Vector3(-54, 0, -126), 1.4]]:
		_place(camp, SANDBAGS.instantiate(), p[0], p[1])
	_place(camp, CRATE.instantiate(), Vector3(-38, 0, -132), 0.0)
	for i in 3:
		_place(camp, HAY.instantiate(), Vector3(-26 + i * 1.6, 0, -138), 0.4 * i)

	# The sawmill: three sheds by the road, fenced yard, timber stacks.
	var mill := _add(_root, _named(Node3D.new(), "Sawmill"))
	_place(mill, _house(12.0, 8.0, false, 1), Vector3(62, 0, -178), 0.0)
	_place(mill, _house(9.0, 7.0, false, 1), Vector3(76, 0, -162), -1.57)
	_place(mill, _house(7.0, 6.0, true, 0), Vector3(46, 0, -166), 1.57)
	for i in 5:
		_place(mill, FENCE.instantiate(), Vector3(48 + i * 5.0, 0, -150), 0.0)
	for i in 4:
		_place(mill, HAY.instantiate(), Vector3(66 + i * 1.7, 0, -158), 0.0)
	_place(mill, SANDBAGS.instantiate(), Vector3(52, 0, -150), 0.0)
	_place(mill, CRATE.instantiate(), Vector3(70, 0, -172), 0.0)

	# Their bridge guard: sandbags either side of the north end.
	var guard := _add(_root, _named(Node3D.new(), "BridgeGuard"))
	var north_end := RiverLayout.river_z(RiverLayout.BRIDGE_X) - 26.0
	_place(guard, SANDBAGS.instantiate(), Vector3(32, 0, north_end), 0.0)
	_place(guard, SANDBAGS.instantiate(), Vector3(48, 0, north_end), 0.0)
	_place(guard, SANDBAGS.instantiate(), Vector3(28, 0, north_end - 6.0), 1.57)

	# Hides in the west and east woods (drone teams in Mission 15).
	for c: Array in [[-120.0, -110.0], [110.0, -95.0]]:
		var hide := _add(_root, _named(Node3D.new(), "Hide%s" % ("West" if c[0] < 0 else "East")))
		for k in 3:
			var a := k * TAU / 3.0
			_place(hide, SANDBAGS.instantiate(), Vector3(c[0] + cos(a) * 4.0, 0, c[1] + sin(a) * 4.0), -a + PI / 2.0)

	var woods := RiverWoods.new()
	woods.name = "Woods"
	woods.copse_trees = 0
	woods.forest_trees = 2200
	woods.forest_depth = 140.0
	_add(_root, woods)
	var grass := GrassField.new()
	grass.name = "Grass"
	grass.area = Rect2(-200, -300, 400, 420)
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
	at.y = RiverLayout.height(at.x, at.z, _hills)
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
