class_name CraterGround
extends RefCounted
## Makes craters solid, so you can get down into one for cover.
##
## Rebuilding Terrain3D's collision after every blast takes most of a second,
## so the terrain collision stays flat. Each crater gets its own small
## height-field patch instead (sampled from the dug terrain), and a soldier
## standing in a crater stops colliding with the flat terrain there and stands
## on the patch. The flat surface still blocks rays: anyone low in a crater is
## hidden from shots and blasts that come in along the ground, which is the
## point of getting into one.
##
## Player, Enemy, Friendly and Civilian call fit(self) every physics frame.

const STEP := 1.0           ## metres between height samples (the terrain's own spacing)
const ZONE := 1.6           ## you're "in" a crater within ZONE x its radius
const PATCH := 1.9          ## the patch reaches PATCH x the radius (past the zone)
const MAX_CRATERS := 48     ## the oldest patch goes when there are more

## [{"pos": Vector3, "radius": float, "body": StaticBody3D}]
static var craters: Array = []
## The flat ground a crater sits in: Terrain3D's collision and any static
## bodies beside it under the map's Ground node (the battlefield floor).
static var _ground_rids: Array[RID] = []


## The RIDs a soldier in a crater stops colliding with (for ray exclusions).
static func ground_rids() -> Array[RID]:
	return _ground_rids


## Called by Effects.crater once the terrain has been dug.
static func add(world: Node3D, terrain: Node, pos: Vector3, radius: float) -> StaticBody3D:
	var data: Object = terrain.get("data")
	var col: Object = terrain.get("collision")
	if _ground_rids.is_empty():
		if col and col.has_method("get_rid"):
			_ground_rids.append(col.call("get_rid"))
		for n in terrain.get_parent().get_children():
			if n is StaticBody3D:
				_ground_rids.append((n as StaticBody3D).get_rid())
	var half := ceilf(radius * PATCH)
	var n := int(ceil(half * 2.0 / STEP)) + 1
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for iz in n:
		for ix in n:
			var p := Vector3(pos.x - half + ix * STEP, 0.0, pos.z - half + iz * STEP)
			var h: float = data.call("get_height", p)
			if is_nan(h):
				h = pos.y
			heights[iz * n + ix] = h
	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	shape.map_data = heights
	var body := StaticBody3D.new()
	body.name = "CraterGround"
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	# A HeightMapShape3D is centred on its node; its heights are absolute.
	body.position = Vector3(pos.x, 0.0, pos.z)
	world.add_child(body)
	craters.append({"pos": pos, "radius": radius, "body": body})
	while craters.size() > MAX_CRATERS:
		var old: Dictionary = craters.pop_front()
		if is_instance_valid(old["body"]):
			(old["body"] as Node).queue_free()
	return body


## Puts `body` on the crater patch when it's in a crater, back on the terrain
## when it isn't.
static func fit(body: CollisionObject3D) -> void:
	if _ground_rids.is_empty():
		return
	var inside := in_crater(body.global_position)
	var was: bool = body.get_meta("in_crater", false)
	if inside == was:
		return
	body.set_meta("in_crater", inside)
	for rid in _ground_rids:
		if inside:
			PhysicsServer3D.body_add_collision_exception(body.get_rid(), rid)
		else:
			PhysicsServer3D.body_remove_collision_exception(body.get_rid(), rid)


static func in_crater(p: Vector3) -> bool:
	for c: Dictionary in craters:
		if not is_instance_valid(c["body"]):
			continue
		var d := Vector2(p.x - c["pos"].x, p.z - c["pos"].z).length()
		if d < float(c["radius"]) * ZONE:
			return true
	return false


## Forget all craters (a new mission).
static func clear() -> void:
	for c: Dictionary in craters:
		if is_instance_valid(c["body"]):
			(c["body"] as Node).queue_free()
	craters.clear()
	_ground_rids.clear()
