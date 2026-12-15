class_name Player
extends CharacterBody3D
## First-person soldier: movement, mouse look, crouch, health, the rifle (1),
## the shoulder-fired launcher (2), the sniper rifle (3) and hand grenades (G).
## `weapon` is whichever gun is in your hands (the rifle or the sniper).
## Scene: scenes/player.tscn. The body mesh is on render layer 2, which the
## first-person camera hides, so you only see yourself from the drone.
## While the FPV drone is flown, `controls_enabled` is false and the body
## stays where it is, still exposed to enemies.

signal died
signal damaged(amount: float)

@export var walk_speed := 4.0
@export var sprint_speed := 7.0
@export var crouch_speed := 2.0
@export var jump_velocity := 4.5
@export var max_health := 100.0
@export var grenades := 4
## Bandages (H / D-pad left): 4 s with your hands busy, then +40 health.
@export var bandages := 3
const BANDAGE_TIME := 4.0
const BANDAGE_HEAL := 40.0
var start_bandages := 3
var bandaging := 0.0   ## seconds left on the bandage being applied
var _patient: Node3D    ## the downed squad mate being bandaged, or null for yourself
## Sniper scope sway, and holding your breath (sprint key while scoped).
const BREATH_MAX := 5.0
var breath := BREATH_MAX   ## seconds of held breath left
var holding_breath := false
var _gasp := 0.0           ## after running out: shakier for a while
var _sway_t := 0.0
## Lean (Q / E): -1 left, 0 upright, 1 right, eased. Your head slides out
## sideways and tilts; a wall right beside you stops it.
## Sprinting and jumping tire you; run out and you can't sprint until you've
## got some of it back.
const STAMINA_MAX := 8.0
const STAMINA_REGEN := 1.4      ## per second, once you've stopped sprinting for a moment
const JUMP_STAMINA := 0.8
var stamina := STAMINA_MAX
var exhausted := false
var _stamina_rest := 0.0
## Vaulting: jump at a low wall, sandbags or a fence and you climb over it.
const VAULT_MIN := 0.35
const VAULT_MAX := 1.3
const VAULT_TIME := 0.5
var vaulting := 0.0   ## seconds left in a vault
var _vault_from := Vector3.ZERO
var _vault_to := Vector3.ZERO
var _vault_top := 0.0
## Melee (T / right stick click): a rifle-butt strike at whoever is right in front of you.
const MELEE_RANGE := 2.0
const MELEE_DAMAGE := 120.0
const MELEE_COOLDOWN := 0.9
var _melee_cooldown := 0.0
var _melee_anim := 0.0
## Being suppressed: near misses (bullets cracking past) shake your aim and
## darken the screen edges. 0..1, decays when the fire stops.
const SUPPRESS_DECAY := 0.6
var suppression := 0.0
const LEAN_OFFSET := 0.4
const LEAN_ROLL := 0.2
var lean := 0.0
var _toggled := {}       ## toggle aim/crouch/sprint: what's on
var _toggle_frame := {}  ## the frame each was last flipped (just_pressed lasts a frame)
## Rifle scope (aim with a gun: 4x rifle, 8x sniper) and binoculars (hold B / D-pad up).
enum Optic { NONE, SCOPE, BINOCULARS }
const SCOPE_ZOOM := 4.0
const SNIPER_ZOOMS: Array[float] = [8.0, 12.0, 18.0]   ## V / mouse wheel / D-pad right switches
var sniper_zoom := 8.0
const BINOCULAR_ZOOM := 8.0
var optic := Optic.NONE
var start_grenades := 4   ## what an ammo crate tops you up to
@export var throw_speed := 15.0

enum Slot { RIFLE, LAUNCHER, SNIPER }

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const STAND_EYE := 1.6
const CROUCH_EYE := 0.95
const PRONE_HEIGHT := 0.7   ## capsule can't be shorter than its 0.35 m radius x 2
const PRONE_EYE := 0.35
const GRAVITY := 9.8

var health := 100.0
var controls_enabled := true
## The squad orders menu is open: number keys pick an order, not a weapon.
var orders_open := false
var is_dead := false
var crouching := false   ## true when crouched or prone (enemies find you harder to hit)
var prone := false       ## Z / D-pad down: lie down and stay down
@export var prone_speed := 0.9

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera

## Your own body (your avatar), seen in third person, from drones and in
## shadows; the first-person camera doesn't draw it.
const BODY_LAYER := 1 << 10
## The first-person guns and hands; the third-person camera doesn't draw them.
const VIEW_LAYER := 1 << 11
const THIRD_PERSON_OFFSET := Vector3(0.6, 0.35, 3.2)
var third_person := false
var body_model: SoldierModel
var _tp_cam: Camera3D
var _body_dead := false
@onready var rifle: Weapon = $Head/Camera/Weapon
@onready var weapon: Weapon = rifle
var sniper: Weapon
var has_sniper := true   ## false when the lobby loadout leaves it behind
@onready var _collider: CollisionShape3D = $Collision
var _shape: CapsuleShape3D
var _recoil_to_recover := 0.0
var _stride := 0.0
var _fall_speed := 0.0
var _terrain: Node
var launcher: Launcher
var slot := Slot.RIFLE
var _throw_cooldown := 0.0
var _throw_anim := 0.0   ## seconds the throwing arm is up (guns lowered)



## Where you're looking (for the squad: stepping out of your line of fire).
func aim_direction() -> Vector3:
	return -camera.global_basis.z


## The point you're looking at, up to `reach` metres (or that far along the
## view if nothing is hit). Squad orders use it.
func look_point(reach := 200.0) -> Vector3:
	var from := camera.global_position
	var to := from + aim_direction() * reach
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else to

func _ready() -> void:
	add_to_group("player")
	start_grenades = grenades
	start_bandages = bandages
	add_to_group("damageable")
	health = max_health
	_shape = _collider.shape as CapsuleShape3D
	rifle.owner_body = self
	sniper = Weapon.make_sniper()
	sniper.owner_body = self
	sniper.visible = false
	camera.add_child(sniper)
	# Hands on the guns (positions in each gun model's own space).
	_add_hands(rifle, Vector3(0.0, -0.07, 0.12), Vector3(0.0, -0.035, -0.2))
	_add_hands(sniper, Vector3(0.0, -0.06, 0.24), Vector3(0.0, -0.04, -0.12))
	camera.current = true
	launcher = Launcher.new()
	launcher.owner_body = self
	launcher.visible = false
	camera.add_child(launcher)
	camera.cull_mask &= ~BODY_LAYER
	_tp_cam = Camera3D.new()
	_tp_cam.name = "ThirdPersonCamera"
	_tp_cam.cull_mask &= ~VIEW_LAYER
	add_child(_tp_cam)
	_make_body()


## Your avatar's body, on its own layer.
func _make_body() -> void:
	if body_model:
		body_model.queue_free()
	body_model = Avatar.make_model()
	body_model.name = "Body"
	body_model.combat_ready = true
	add_child(body_model)
	_set_layers(body_model, BODY_LAYER)
	_body_dead = false


static func _set_layers(n: Node, mask: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = mask
	for c in n.get_children():
		_set_layers(c, mask)


## F5: third-person view (aiming always looks down your own sights).
func set_third_person(on: bool) -> void:
	third_person = on
	if on:
		for c in camera.get_children():
			_set_layers(c, VIEW_LAYER)


func _update_body(delta: float, aiming: bool) -> void:
	if body_model == null:
		return
	if is_dead and not _body_dead:
		_body_dead = true
		body_model.play_death()
	elif not is_dead and _body_dead:
		_make_body()
	if is_dead:
		return
	body_model.crouched = crouching
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 0.4:
		body_model.play_move(speed)
	elif aiming:
		body_model.play_aim()
	else:
		body_model.play_idle()
	# Which camera: yours unless a drone or a cutscene has taken over.
	var cam := get_viewport().get_camera_3d()
	if cam != camera and cam != _tp_cam:
		return
	var want_tp := third_person and not aiming
	if want_tp:
		var pivot := head.global_position
		var b := head.global_basis
		var to := pivot + b * THIRD_PERSON_OFFSET
		var q := PhysicsRayQueryParameters3D.create(pivot, to)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			to = pivot + (hit["position"] - pivot) * 0.85
		_tp_cam.global_position = _tp_cam.global_position.lerp(to, clampf(delta * 14.0, 0.0, 1.0)) if _tp_cam.current else to
		_tp_cam.global_basis = b
		_tp_cam.fov = camera.fov
		if not _tp_cam.current:
			_tp_cam.current = true
	elif _tp_cam.current:
		camera.current = true

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * GameSettings.mouse_sensitivity * look_scale())
		head.rotate_x(-motion.relative.y * GameSettings.mouse_sensitivity * look_scale())
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))


func _process(delta: float) -> void:
	var active := controls_enabled and not is_dead
	var binoculars := active and Input.is_action_pressed("binoculars")
	var aiming := active and not binoculars and held("aim")
	if active and InputMap.has_action("third_person") and Input.is_action_just_pressed("third_person"):
		set_third_person(not third_person)
	_update_body(delta, aiming or binoculars)
	var gun := slot != Slot.LAUNCHER
	rifle.aiming = aiming and slot == Slot.RIFLE
	sniper.aiming = aiming and slot == Slot.SNIPER
	launcher.aiming = aiming and slot == Slot.LAUNCHER
	if binoculars:
		optic = Optic.BINOCULARS
	elif aiming and gun:
		optic = Optic.SCOPE
	else:
		optic = Optic.NONE
	var zoom := 1.0 / zoom_level()
	if aiming and slot == Slot.LAUNCHER:
		zoom = 0.8
	# Snap into the optic (a scope doesn't slide in), ease back out.
	var want := GameSettings.fov * zoom
	camera.fov = want if optic != Optic.NONE else lerpf(camera.fov, want, clampf(10.0 * delta, 0.0, 1.0))
	# Through glass you see the view, not your gun.
	_throw_anim = maxf(_throw_anim - delta, 0.0)
	var hands_free := _throw_anim <= 0.0 and bandaging <= 0.0
	weapon.get_node("Model").visible = optic == Optic.NONE and hands_free
	launcher.visible = slot == Slot.LAUNCHER and optic == Optic.NONE and hands_free
	_update_bandage(delta, active)
	_update_sway(delta, active)
	_throw_cooldown -= delta
	_melee_cooldown -= delta
	# The gun jabs forward and comes back during a melee strike.
	_melee_anim = maxf(_melee_anim - delta, 0.0)
	var jab := sin(clampf(_melee_anim / 0.35, 0.0, 1.0) * PI)
	weapon.get_node("Model").position.z = -0.3 * jab
	weapon.get_node("Model").rotation.x = 0.5 * jab
	if active:
		var look := GameSettings.stick_look(delta) * look_scale()
		if look != Vector2.ZERO:
			rotate_y(-look.x)
			head.rotation.x = clampf(head.rotation.x - look.y, deg_to_rad(-85.0), deg_to_rad(85.0))
			if aiming and GameSettings.aim_assist:
				_assist_pull(delta)
		if Input.is_action_just_pressed("switch_weapon"):
			next_weapon()
		if orders_open:
			pass
		elif Input.is_action_just_pressed("weapon_rifle"):
			select(Slot.RIFLE)
		elif Input.is_action_just_pressed("weapon_launcher"):
			select(Slot.LAUNCHER)
		elif Input.is_action_just_pressed("weapon_sniper"):
			select(Slot.SNIPER)
		if slot == Slot.SNIPER and Input.is_action_just_pressed("scope_zoom"):
			cycle_sniper_zoom()
		if Input.is_action_just_pressed("bandage"):
			start_bandage()
		if optic == Optic.BINOCULARS or bandaging > 0.0:
			pass   # hands full: no firing through binoculars or while bandaging
		elif gun:
			if Input.is_action_pressed("fire") if weapon.automatic else Input.is_action_just_pressed("fire"):
				weapon.try_fire()
			if Input.is_action_just_pressed("reload"):
				weapon.reload()
		else:
			if Input.is_action_just_pressed("fire"):
				launcher.try_fire()
			if Input.is_action_just_pressed("reload"):
				launcher.reload()
		if Input.is_action_just_pressed("grenade"):
			throw_grenade()
		if Input.is_action_just_pressed("melee"):
			melee()

	# Recover part of the recoil so sustained fire climbs but single shots settle.
	if _recoil_to_recover > 0.0:
		var step := minf(_recoil_to_recover, delta * 0.25)
		head.rotation.x -= step
		_recoil_to_recover -= step


func _physics_process(delta: float) -> void:
	CraterGround.fit(self)
	if vaulting > 0.0:
		_update_vault(delta)
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var input_dir := Vector2.ZERO
	var wants_sprint := false
	if controls_enabled and not is_dead:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("prone"):
			set_prone(not prone)
		elif prone and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch")):
			set_prone(false)   # get up: jump stands, crouch rises to a crouch
		if not prone:
			_set_crouch(held("crouch"))
		if input_dir.y >= 0.0 or exhausted:
			_toggled["sprint"] = false   # a toggled sprint ends when you stop running forward
		wants_sprint = held("sprint") and input_dir.y < 0.0 and not prone and not exhausted
		if Input.is_action_just_pressed("jump") and is_on_floor() and not crouching and not prone:
			if not try_vault():
				velocity.y = jump_velocity
				_use_stamina(JUMP_STAMINA)
	var steady := 0.45 if prone else (0.75 if crouching else 1.0)
	steady *= 1.0 + suppression * 1.5
	suppression = maxf(suppression - SUPPRESS_DECAY * delta, 0.0)
	rifle.steady = steady
	sniper.steady = steady

	var speed := walk_speed
	if prone:
		speed = prone_speed
	elif crouching:
		speed = crouch_speed
	elif wants_sprint and not weapon.aiming:
		speed = sprint_speed
	_update_stamina(delta, speed == sprint_speed and input_dir != Vector2.ZERO)

	var dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var accel := 12.0 if is_on_floor() else 2.0
	var t := clampf(accel * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, dir.x * speed, t)
	velocity.z = lerpf(velocity.z, dir.z * speed, t)
	var was_on_floor := is_on_floor()
	_fall_speed = -velocity.y
	move_and_slide()
	if not was_on_floor and is_on_floor() and _fall_speed > 4.0:
		Sounds.play_2d(self, Sounds.LAND, -14.0 + minf(_fall_speed - 4.0, 8.0), 0.08)
	_footsteps(delta)

	var eye := PRONE_EYE if prone else (CROUCH_EYE if crouching else STAND_EYE)
	head.position.y = lerpf(head.position.y, eye, clampf(10.0 * delta, 0.0, 1.0))
	_update_lean(delta, controls_enabled and not is_dead and not prone and not wants_sprint)


func _use_stamina(amount: float) -> void:
	stamina = maxf(stamina - amount, 0.0)
	_stamina_rest = 1.0
	if stamina <= 0.0:
		exhausted = true


func _update_stamina(delta: float, sprinting: bool) -> void:
	if sprinting:
		_use_stamina(delta)
		return
	_stamina_rest -= delta
	if _stamina_rest <= 0.0:
		stamina = minf(stamina + STAMINA_REGEN * delta * (1.6 if crouching else 1.0), STAMINA_MAX)
	if exhausted and stamina >= STAMINA_MAX * 0.35:
		exhausted = false


## Jump pressed in front of something low (sandbags, a fence, a low wall):
## climb over it instead of jumping into it. Returns true if a vault started.
func try_vault() -> bool:
	var space := get_world_3d().direct_space_state
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var feet := global_position
	var ex: Array[RID] = [get_rid()]
	# Something in front at knee height...
	var q := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * (VAULT_MIN + 0.05), feet + Vector3.UP * (VAULT_MIN + 0.05) + fwd * 1.1, 1, ex)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (hit["collider"] as Node).is_in_group("damageable"):
		return false
	var dist: float = (hit["position"] - feet).dot(fwd)
	# ...but nothing at head height above it...
	q = PhysicsRayQueryParameters3D.create(feet + Vector3.UP * (VAULT_MAX + 0.5), feet + Vector3.UP * (VAULT_MAX + 0.5) + fwd * (dist + 1.4), 1, ex)
	if not space.intersect_ray(q).is_empty():
		return false
	# ...find its top, and solid ground on the far side.
	q = PhysicsRayQueryParameters3D.create(feet + fwd * (dist + 0.25) + Vector3.UP * (VAULT_MAX + 0.4), feet + fwd * (dist + 0.25), 1, ex)
	var top := space.intersect_ray(q)
	if top.is_empty():
		return false
	var height: float = top["position"].y - feet.y
	if height < VAULT_MIN or height > VAULT_MAX:
		return false
	var land_xz := feet + fwd * (dist + 1.3)
	q = PhysicsRayQueryParameters3D.create(land_xz + Vector3.UP * (height + 0.5), land_xz + Vector3.DOWN * 3.0, 1, ex)
	var land := space.intersect_ray(q)
	if land.is_empty() or land["position"].y > feet.y + height - 0.2:
		return false   # no room on the other side (or it's a thick block, not a wall)
	_vault_from = feet
	_vault_to = land["position"] + Vector3.UP * 0.02
	_vault_top = feet.y + height + 0.25
	vaulting = VAULT_TIME
	velocity = Vector3.ZERO
	_use_stamina(JUMP_STAMINA)
	Sounds.play_2d(self, Sounds.THROW, -10.0, 0.1)
	return true


func _update_vault(delta: float) -> void:
	vaulting = maxf(vaulting - delta, 0.0)
	var t := 1.0 - vaulting / VAULT_TIME
	var p := _vault_from.lerp(_vault_to, smoothstep(0.0, 1.0, t))
	# Up over the top, then down the other side.
	var arc := sin(clampf(t * 1.25, 0.0, 1.0) * PI * 0.5) if t < 0.8 else 1.0 - (t - 0.8) / 0.2
	p.y = lerpf(lerpf(_vault_from.y, _vault_to.y, t), _vault_top, clampf(arc, 0.0, 1.0))
	global_position = p
	head.position.y = lerpf(head.position.y, CROUCH_EYE, clampf(10.0 * delta, 0.0, 1.0))
	if vaulting <= 0.0:
		global_position = _vault_to
		velocity = -global_basis.z * 2.0


## Rifle-butt strike at the first person or breakable thing right in front.
## Returns what was hit, or null.
func melee() -> Node:
	if _melee_cooldown > 0.0 or bandaging > 0.0 or vaulting > 0.0:
		return null
	_melee_cooldown = MELEE_COOLDOWN
	_melee_anim = 0.35
	Sounds.play_2d(self, Sounds.THROW, -6.0, 0.1)
	var from := camera.global_position
	var space := get_world_3d().direct_space_state
	# A fan of short rays, so you don't have to aim it exactly.
	for yaw in [0.0, -0.25, 0.25]:
		for pitch in [0.0, -0.35]:
			var dir := (-camera.global_basis.z).rotated(Vector3.UP, yaw).rotated(camera.global_basis.x, pitch)
			var q := PhysicsRayQueryParameters3D.create(from, from + dir * MELEE_RANGE, 0xFFFFFFFF, [get_rid()])
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var target := hit["collider"] as Node
			while target and not target.has_method("damage"):
				target = target.get_parent()
			if target == null:
				continue
			target.call("damage", MELEE_DAMAGE, self)
			Sounds.play_3d(get_parent() as Node3D, Sounds.BREAK_SOFT, hit["position"], 0.0, 0.1, 30.0)
			if target.is_in_group("enemy") or target.is_in_group("friendly"):
				get_tree().call_group("hud", "hit_marker", float(target.get("health")) <= 0.0)
			return target
	return null


## One footstep per stride, matched to the ground (grass, mud, wooden floors);
## quieter when crouching.
func _footsteps(delta: float) -> void:
	var horizontal := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or horizontal < 0.5:
		_stride = 0.0
		return
	_stride += horizontal * delta
	var stride_length := 1.6 if horizontal > walk_speed + 0.5 else 1.2
	if _stride >= stride_length:
		_stride = 0.0
		Sounds.play_2d(self, Sounds.steps_for(_ground()).pick_random(), -20.0 if crouching else -12.0, 0.08)


func _ground() -> Sounds.Ground:
	if _terrain == null and is_inside_tree():
		_terrain = get_tree().current_scene.find_child("Terrain3D", true, false) if get_tree().current_scene else null
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.6)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	return Sounds.ground_at(hit.get("collider"), global_position, _terrain)


func _set_crouch(value: bool) -> void:
	if value == crouching:
		return
	crouching = value
	_set_height(CROUCH_HEIGHT if crouching else STAND_HEIGHT)


func _set_height(h: float) -> void:
	_shape.height = h
	_collider.position.y = h / 2.0


## Lie down (and stay down until Z, jump or crouch) or get up. Prone you crawl
## slowly, can't sprint or jump, are a small target and shoot steadier.
func set_prone(value: bool) -> void:
	if value == prone or is_dead:
		return
	prone = value
	if prone:
		crouching = true
		_set_height(PRONE_HEIGHT)
	else:
		crouching = held("crouch")
		_set_height(CROUCH_HEIGHT if crouching else STAND_HEIGHT)


## Starts putting on a bandage. Returns false when you have none, are at full
## health, or are already bandaging.
func start_bandage() -> bool:
	if bandages <= 0 or bandaging > 0.0 or is_dead:
		return false
	# A downed squad mate right here comes first: patch him up instead.
	_patient = null
	for f in get_tree().get_nodes_in_group("friendly"):
		if f.call("is_down") and f.get("needs_medic") != true and global_position.distance_to((f as Node3D).global_position) < 2.5:
			_patient = f
			break
	if _patient == null and health >= max_health:
		return false
	bandages -= 1
	bandaging = BANDAGE_TIME
	Sounds.play_2d(self, Sounds.RELOAD, -10.0, 0.0, 0.6)
	return true


func _update_bandage(delta: float, active: bool) -> void:
	if bandaging <= 0.0:
		return
	if not active:
		bandaging = 0.0   # interrupted (drone flight, death): the bandage is lost
		return
	if _patient and (not is_instance_valid(_patient) or global_position.distance_to(_patient.global_position) > 3.0):
		bandaging = 0.0   # walked off (or he's gone): the bandage is lost
		_patient = null
		return
	bandaging -= delta
	if bandaging <= 0.0:
		bandaging = 0.0
		if _patient:
			_patient.call("revive")
			_patient = null
		else:
			health = minf(health + BANDAGE_HEAL, max_health)


## A bullet cracked past you. Lying down or crouching takes the edge off.
func suppress(amount: float) -> void:
	if is_dead:
		return
	amount *= 0.5 if prone else (0.8 if crouching else 1.0)
	suppression = minf(suppression + amount, 1.0)


## Sniper scope sway: a slow figure-eight drift that grows with the zoom.
## Lying down cuts it a lot; holding your breath (sprint key) nearly stops it
## for 5 s, after which you gasp and shake more for 3 s.
func _update_sway(delta: float, active: bool) -> void:
	var scoped := active and optic == Optic.SCOPE and slot == Slot.SNIPER
	holding_breath = scoped and breath > 0.0 and _gasp <= 0.0 and Input.is_action_pressed("sprint")
	if holding_breath:
		breath = maxf(breath - delta, 0.0)
		if breath <= 0.0:
			_gasp = 3.0
	else:
		breath = minf(breath + delta * 0.8, BREATH_MAX)
	_gasp = maxf(_gasp - delta, 0.0)
	if not scoped:
		camera.rotation = Vector3.ZERO
		return
	_sway_t += delta
	var amount := 0.0035 * (zoom_level() / 8.0) * (1.0 + suppression * 2.0)
	amount *= 0.35 if prone else (0.7 if crouching else 1.0)
	if holding_breath:
		amount *= 0.1
	elif _gasp > 0.0:
		amount *= 2.5
	camera.rotation = Vector3(sin(_sway_t * 1.1) * amount * 0.6, sin(_sway_t * 0.55) * amount, 0.0)


func _update_lean(delta: float, can_lean: bool) -> void:
	var want := 0.0
	if can_lean:
		want = Input.get_action_strength("lean_right") - Input.get_action_strength("lean_left")
	if want != 0.0:
		# Don't lean into a wall: shorten the lean to what fits.
		var side := global_basis.x * signf(want)
		var from := global_position + Vector3.UP * head.position.y
		var query := PhysicsRayQueryParameters3D.create(from, from + side * (LEAN_OFFSET + 0.2))
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var room := maxf(from.distance_to(hit["position"]) - 0.2, 0.0)
			want *= clampf(room / LEAN_OFFSET, 0.0, 1.0)
	lean = move_toward(lean, want, delta * 5.0)
	head.position.x = lean * LEAN_OFFSET
	head.rotation.z = -lean * LEAN_ROLL


## Sniper scope: 8x, 12x, 18x, then back to 8x.
func cycle_sniper_zoom() -> void:
	var i := SNIPER_ZOOMS.find(sniper_zoom)
	sniper_zoom = SNIPER_ZOOMS[(i + 1) % SNIPER_ZOOMS.size()]


## Called by the weapon after each shot.
func add_recoil(pitch: float, yaw: float) -> void:
	head.rotation.x = clampf(head.rotation.x + pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
	rotate_y(yaw)
	_recoil_to_recover += pitch * 0.6


## Point enemies aim at: chest height, lower when crouching or prone.
func aim_point() -> Vector3:
	return global_position + Vector3.UP * (0.3 if prone else (0.8 if crouching else 1.3))


func _add_hands(gun: Weapon, right_hand: Vector3, left_hand: Vector3) -> void:
	var model: Node3D = gun.get_node("Model")
	var rest := model.transform
	rest.origin = Weapon.HIP_POS
	FPHands.attach(model, rest, right_hand, left_hand)


## Switches between the rifle, the launcher and the sniper rifle.
func select(new_slot: Slot) -> void:
	if new_slot == Slot.LAUNCHER and launcher.total() <= 0:
		return
	if new_slot == Slot.SNIPER and not has_sniper:
		return
	slot = new_slot
	if slot != Slot.LAUNCHER:
		weapon = sniper if slot == Slot.SNIPER else rifle
	rifle.visible = slot == Slot.RIFLE
	sniper.visible = slot == Slot.SNIPER
	launcher.visible = slot == Slot.LAUNCHER


## X / left bumper: rifle, then sniper, then launcher (skipped when empty).
func next_weapon() -> void:
	match slot:
		Slot.RIFLE:
			if has_sniper:
				select(Slot.SNIPER)
			elif launcher.total() > 0:
				select(Slot.LAUNCHER)
		Slot.SNIPER:
			select(Slot.LAUNCHER if launcher.total() > 0 else Slot.RIFLE)
		_:
			select(Slot.RIFLE)


## Both guns, for ammo crates and stats.
func guns() -> Array[Weapon]:
	return [rifle, sniper]


## How much the current view is magnified.
func zoom_level() -> float:
	match optic:
		Optic.SCOPE:
			return sniper_zoom if slot == Slot.SNIPER else SCOPE_ZOOM
		Optic.BINOCULARS:
			return BINOCULAR_ZOOM
	return 1.0


## Throws a grenade where you're looking. Returns null when out of grenades.
func throw_grenade() -> Grenade:
	if grenades <= 0 or _throw_cooldown > 0.0 or is_dead:
		return null
	grenades -= 1
	_throw_cooldown = 1.0
	var forward := -camera.global_basis.z
	var from := camera.global_position + forward * 0.5 + Vector3.UP * 0.1
	var vel := forward * throw_speed + Vector3.UP * 3.0 + velocity
	_throw_anim = 0.5
	FPHands.throw_swing(camera)
	return Grenade.throw(get_parent() as Node3D, from, vel, self)


func damage(amount: float, source: Node = null) -> void:
	if is_dead:
		return
	health = maxf(health - amount, 0.0)
	if source is Node3D and source != self and is_instance_valid(source):
		get_tree().call_group("hud", "damage_from", (source as Node3D).global_position)
	damaged.emit(amount)
	if health <= 0.0:
		is_dead = true
		controls_enabled = false
		if body_model and not _body_dead:
			_body_dead = true
			body_model.play_death()
		died.emit()


## What you carry, for a checkpoint.
func snapshot() -> Dictionary:
	return {
		"rifle": [rifle.ammo, rifle.reserve_ammo], "sniper": [sniper.ammo, sniper.reserve_ammo],
		"rockets": launcher.rockets, "grenades": grenades, "bandages": bandages,
	}


## Back on your feet at a checkpoint: full health, and the kit you had then.
func respawn(at: Transform3D, kit: Dictionary) -> void:
	global_transform = at
	velocity = Vector3.ZERO
	health = max_health
	is_dead = false
	if _body_dead:
		_make_body()
	controls_enabled = true
	bandaging = 0.0
	_patient = null
	vaulting = 0.0
	stamina = STAMINA_MAX
	exhausted = false
	set_prone(false)
	if kit.has("rifle"):
		rifle.ammo = kit["rifle"][0]
		rifle.reserve_ammo = kit["rifle"][1]
		sniper.ammo = kit["sniper"][0]
		sniper.reserve_ammo = kit["sniper"][1]
		launcher.rockets = kit["rockets"]
		launcher.loaded = launcher.rockets > 0
		grenades = kit["grenades"]
		bandages = kit["bandages"]


## Slower turning while zoomed, so the view moves the same on screen.
## Aim, crouch and sprint: held, or (Settings > Accessibility) toggled by a
## press. Safe to ask more than once a frame.
func held(action: String) -> bool:
	var toggle := false
	match action:
		"aim":
			toggle = GameSettings.toggle_aim
		"crouch":
			toggle = GameSettings.toggle_crouch
		"sprint":
			toggle = GameSettings.toggle_sprint
	if not toggle:
		return Input.is_action_pressed(action)
	if Input.is_action_just_pressed(action) and _toggle_frame.get(action, -1) != Engine.get_process_frames():
		_toggle_frame[action] = Engine.get_process_frames()
		_toggled[action] = not _toggled.get(action, false)
	if is_dead or not controls_enabled:
		_toggled[action] = false
	return _toggled.get(action, false)


## Controller aim assist (Settings > Accessibility): the view turns slower
## while the crosshair is over an enemy, so the stick doesn't overshoot.
## 1.0 with the mouse, with it off, or with nobody under the crosshair.
func aim_assist_scale() -> float:
	if not GameSettings.aim_assist or not using_stick():
		return 1.0
	return 0.55 if enemy_near_crosshair() != null else 1.0


## Controller aim assist while aiming: ease the view a little towards the
## enemy under the crosshair (never all the way: you still have to aim).
func _assist_pull(delta: float) -> void:
	var e := enemy_near_crosshair()
	if e == null:
		return
	var target := e.global_position + Vector3.UP * (0.5 if e.get("crouching") == true else 1.2)
	var to := (target - camera.global_position).normalized()
	var want_yaw := atan2(-to.x, -to.z)
	var want_pitch := asin(clampf(to.y, -1.0, 1.0))
	var k := clampf(2.5 * delta, 0.0, 1.0)
	rotation.y += wrapf(want_yaw - rotation.y, -PI, PI) * k
	head.rotation.x += (want_pitch - head.rotation.x) * k


## Whether the right stick is turning the view right now.
func using_stick() -> bool:
	return Input.get_vector("look_left", "look_right", "look_up", "look_down") != Vector2.ZERO


## The live enemy closest to the middle of the view, within a few degrees
## (wider when not zoomed) and in sight, or null.
func enemy_near_crosshair(max_range := 300.0) -> Node3D:
	var cam := camera
	if cam == null or not is_inside_tree():
		return null
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var cone := deg_to_rad(4.0) / maxf(zoom_level(), 1.0)
	var best: Node3D = null
	var best_angle := cone
	for e in get_tree().get_nodes_in_group("enemy"):
		var n := e as Node3D
		if n == null or float(n.get("health")) <= 0.0:
			continue
		var target := n.global_position + Vector3.UP * (0.5 if n.get("crouching") == true else 1.2)
		var to := target - eye
		var dist := to.length()
		if dist > max_range or dist < 0.5:
			continue
		var angle := fwd.angle_to(to / dist)
		if angle >= best_angle:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, target, 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit["collider"] != n:
			continue
		best = n
		best_angle = angle
	return best


func look_scale() -> float:
	if optic != Optic.NONE:
		return 1.0 / zoom_level() * aim_assist_scale()
	return (0.5 if held("aim") else 1.0) * aim_assist_scale()
