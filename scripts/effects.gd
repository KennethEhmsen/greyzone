class_name Effects
extends RefCounted
## Shared one-shot effects: explosions with area damage, and bullet impact marks.
##
## When the PYROLUX Lite addon is in addons/pyrolux_fx, explosions and burning
## wrecks use its shader effects (fireball, smoke, sparks, debris, shock ring,
## scorch mark). Without it, a simple fireball and burn mark stand in.

const PYRO_EXPLOSION := "res://addons/pyrolux_fx/nodes_3d/pyrolux_explosion_3d.gd"
const PYRO_FIRE := "res://addons/pyrolux_fx/nodes_3d/pyrolux_fire_3d.gd"
## Set false to force the simple built-in effects.
static var use_pyrolux := true


## Damages every node in the "damageable" group within `radius`, with linear
## falloff. Targets behind cover (no line of sight from the blast) take 25%,
## which is what makes trenches and walls worth hiding behind.
## `destruction` is the damage dealt to breakable scenery at the centre of the
## blast (see Destruction); 0 leaves walls and fences alone.
## `harm` false: the look, sound, crater and wall damage only, nobody hurt.
## Co-op team mates see the host's blasts that way (the host deals the damage).
static func explode(world: Node3D, pos: Vector3, radius: float, damage: float, source: Node = null, destruction := 0.0, harm := true) -> void:
	var space := world.get_world_3d().direct_space_state
	if harm:
		Civilian.alarm_near(world.get_tree(), pos, 90.0)
	for node in (world.get_tree().get_nodes_in_group("damageable") if harm else []):
		if node == source or not (node is Node3D):
			continue
		var target := node as Node3D
		# Aim at the middle of the body: lower when someone is crouched or
		# lying down, so a trench or a crater shields them.
		var body_h := 0.8
		if target.get("prone") == true:
			body_h = 0.3
		elif target.get("crouching") == true:
			body_h = 0.55
		var aim := target.global_position + Vector3.UP * body_h
		var dist := pos.distance_to(aim)
		if dist > radius:
			continue
		var amount := damage * (1.0 - dist / radius)
		var query := PhysicsRayQueryParameters3D.create(pos, aim)
		if source is CollisionObject3D:
			query.exclude = [(source as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(query)
		# Something in the way takes most of it, unless that's the target's
		# own collider (a vehicle's armour box).
		if not hit.is_empty() and hit["collider"] != target and (hit["collider"] as Node).get_parent() != target:
			amount *= 0.25
		var before: Variant = target.get("health")
		target.call("damage", amount, source)
		if (target.is_in_group("enemy") or target.is_in_group("enemy_vehicle")) and before is float \
				and float(target.get("health")) < before and Civilian.by_player(source):
			world.get_tree().call_group("hud", "hit_marker", float(target.get("health")) <= 0.0)
	if destruction > 0.0:
		# Walls only give way close to the blast; people get hurt much further out.
		Destruction.blast(world, pos, radius * 0.5, destruction)
	var big := destruction >= 250.0 or damage >= 300.0
	# Grenades, rockets and drones dig a crater where they hit open ground.
	if radius >= 4.0 and damage >= 60.0:
		var deep := big or radius >= 7.0   # mortars and heavier
		crater(world, pos, 2.6 if deep else 1.6, 0.65 if deep else 0.35)
	if has_pyrolux():
		_pyrolux_blast(world, pos, radius, big)
	else:
		_flash(world, pos, radius)
		_scorch(world, pos, radius)
	var boom: AudioStream = (Sounds.EXPLOSIONS_BIG if big else Sounds.EXPLOSIONS_SMALL).pick_random()
	Sounds.play_3d(world, boom, pos, (10.0 if big else 8.0) if radius > 3.0 else -4.0, 0.08, 900.0)


## Digs a crater into the Terrain3D ground at `pos`: a bowl `radius` metres
## across and `depth` deep with a low thrown-up rim, and darkens the soil.
## Only on the terrain itself (not on floors, trenches or in mid-air). The
## terrain's own collision stays flat; CraterGround gives the crater a solid
## floor of its own, so you can get down in it. Returns true when a crater
## was dug.
static func crater(world: Node3D, pos: Vector3, radius: float, depth: float) -> bool:
	var terrain := _terrain(world)
	if terrain == null:
		return false
	var data: Object = terrain.get("data")
	if data == null:
		return false
	var ground: float = data.call("get_height", pos)
	if is_nan(ground) or absf(ground - pos.y) > 1.2:
		return false   # in the air, on a roof or a floor: no crater
	var spacing: float = terrain.get("vertex_spacing")
	var reach := radius * 1.45
	var steps := int(ceil(reach / spacing))
	for ix in range(-steps, steps + 1):
		for iz in range(-steps, steps + 1):
			var p := Vector3(pos.x + ix * spacing, 0.0, pos.z + iz * spacing)
			var d := Vector2(p.x - pos.x, p.z - pos.z).length() / radius
			if d > 1.45:
				continue
			var h: float = data.call("get_height", p)
			if is_nan(h):
				continue
			var change := 0.0
			if d < 1.0:
				change = -depth * (1.0 - d * d)            # the bowl
			else:
				change = depth * 0.35 * sin((d - 1.0) / 0.45 * PI)   # the rim
			data.call("set_height", p, h + change)
			if d < 1.15:
				var c: Color = data.call("get_pixel", 2, p)   # TYPE_COLOR
				data.call("set_pixel", 2, p, c * Color(0.55, 0.5, 0.45, 1.0))
	data.call("update_maps", 0, false, false)   # TYPE_HEIGHT
	data.call("update_maps", 2, false, false)   # TYPE_COLOR
	craters_dug += 1
	CraterGround.add(world, terrain, pos, radius)
	world.get_tree().call_group("grass", "dig", pos, radius * 1.15)
	return true


static var craters_dug := 0
static var _terrain_ref: WeakRef


static func _terrain(world: Node3D) -> Node:
	var t: Node = _terrain_ref.get_ref() if _terrain_ref else null
	if t == null or not t.is_inside_tree():
		var scene := world.get_tree().current_scene
		t = scene.find_child("Terrain3D", true, false) if scene else null
		_terrain_ref = weakref(t) if t else null
	return t


static func has_pyrolux() -> bool:
	return use_pyrolux and ResourceLoader.exists(PYRO_EXPLOSION)


## A PYROLUX explosion sized to the blast. Close to the ground it throws up
## dust and leaves a scorch mark; higher up (a drone shot down) it's an air burst.
static func _pyrolux_blast(world: Node3D, pos: Vector3, radius: float, big: bool) -> Node3D:
	var fx: Node3D = load(PYRO_EXPLOSION).new()
	var space := world.get_world_3d().direct_space_state
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.3, pos + Vector3.DOWN * 1.5))
	fx.set("style", 0 if not ground.is_empty() else 1)   # GROUND or AIR
	fx.set("radius", clampf(radius * (0.26 if big else 0.16), 0.4, 3.5))
	fx.set("fireball", 40 if big else 26)
	fx.set("smoke", 36 if big else 22)
	fx.set("smoke_time", 7.0 if big else 3.5)
	fx.set("sparks", 70 if big else 45)
	fx.set("debris", 30 if big else 18)
	fx.set("scorch_time", 60.0)
	fx.set("light_energy", 14.0 if big else 9.0)
	fx.set("light_range", radius * 3.0)
	fx.set("autoplay", false)
	fx.set("free_when_done", true)
	fx.name = "Explosion"
	world.add_child(fx)
	fx.call("explode_at", pos if ground.is_empty() else ground["position"])
	return fx


## Sets `parent` on fire: flames, embers and a column of black smoke at
## `offset` (local), about `size` metres across. Burns for `seconds`, then
## dies down; 0 burns until the parent is freed. Returns null without PYROLUX.
static func burn(parent: Node3D, offset: Vector3, size: float, seconds := 90.0) -> Node3D:
	if not (use_pyrolux and ResourceLoader.exists(PYRO_FIRE)):
		return null
	var fire: Node3D = load(PYRO_FIRE).new()
	fire.set("size", Vector3(size, 0.2, size * 0.7))
	fire.set("flame_height", size * 0.8)
	fire.set("flame_width", size * 0.35)
	fire.set("tongues", 10)
	fire.set("puffs", 50)
	fire.set("embers", 30)
	fire.set("ember_height", size * 2.5)
	fire.set("smoke", 40)
	fire.set("smoke_height", 14.0)
	fire.set("smoke_opacity", 0.7)
	fire.set("light_energy", 3.5)
	fire.set("light_range", size * 4.0)
	fire.set("fade_time", 2.0)
	fire.name = "Fire"
	parent.add_child(fire)
	fire.position = offset
	if seconds > 0.0:
		fire.set("free_when_done", true)
		parent.get_tree().create_timer(seconds, false).timeout.connect(func():
			if is_instance_valid(fire):
				fire.call("extinguish"))
	return fire


## A dark burn mark on the ground under the blast. Removed after a minute.
static func _scorch(world: Node3D, pos: Vector3, radius: float) -> void:
	var space := world.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 3.0))
	if hit.is_empty() or not (hit["collider"] is StaticBody3D):
		return
	var mark := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius * 0.3
	disc.bottom_radius = radius * 0.3
	disc.height = 0.02
	disc.radial_segments = 14
	mark.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.05, 0.045)
	mat.roughness = 1.0
	mark.material_override = mat
	world.add_child(mark)
	mark.global_position = hit["position"] + Vector3.UP * 0.015
	world.get_tree().create_timer(60.0, false).timeout.connect(mark.queue_free)


static func _flash(world: Node3D, pos: Vector3, radius: float) -> void:
	var root := Node3D.new()
	world.add_child(root)
	root.global_position = pos

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.62, 0.25, 0.9)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	ball.mesh = sphere
	ball.material_override = mat
	ball.scale = Vector3.ONE * 0.2
	root.add_child(ball)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.4)
	light.omni_range = radius * 3.0
	light.light_energy = 8.0
	root.add_child(light)

	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * radius * 0.6, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.tween_property(light, "light_energy", 0.0, 0.5)
	tw.chain().tween_callback(root.queue_free)


## Small dark mark where a bullet hit the world. Removed after 8 seconds.
static func impact_mark(world: Node3D, pos: Vector3) -> void:
	var mark := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.04
	sphere.height = 0.08
	mark.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.09, 0.08)
	mark.material_override = mat
	world.add_child(mark)
	mark.global_position = pos
	world.get_tree().create_timer(8.0).timeout.connect(mark.queue_free)
