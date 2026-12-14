extends Node3D
## Wires the prototype together: builds the level, spawns the soldier,
## enemies and enemy drones from their scenes in scenes/, and switches control
## between soldier and drone.

const LevelScript := preload("res://scripts/level.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const EnemyScene := preload("res://scenes/enemy.tscn")
const EnemyDroneScene := preload("res://scenes/enemy_drone.tscn")
const FpvDroneScene := preload("res://scenes/fpv_drone.tscn")
const HudScript := preload("res://scripts/hud.gd")

const PLAYER_SPAWN := Vector3(0, 0.1, 0)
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

var _enemy_drone_timer := 0.0
var _round_over := false


func _ready() -> void:
	add_child(LevelScript.new())

	hud = HudScript.new()
	add_child(hud)

	player = PlayerScene.instantiate()
	player.position = PLAYER_SPAWN
	add_child(player)
	player.died.connect(_on_player_died)
	player.damaged.connect(func(_amount: float) -> void: hud.flash_damage())

	for p: Vector3 in ENEMY_SPAWNS:
		var enemy: Enemy = EnemyScene.instantiate()
		enemy.position = p
		enemy.rotation.y = randf_range(-0.6, 0.6)
		add_child(enemy)
		enemy.killed.connect(_on_enemy_killed)
		enemies_alive += 1

	_enemy_drone_timer = first_enemy_drone_delay
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_message("Clear the village to the north.\nRMB aim   R reload   Ctrl crouch   F launch FPV drone   Esc release mouse", 7.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_drone") and drone == null:
		launch_drone()


func _process(delta: float) -> void:
	if drone:
		hud.update_drone(drone.throttle, drone.battery, drone.signal_quality, drone.speed(), drone.altitude())
	else:
		var w := player.weapon
		hud.update_soldier(player.health, w.ammo, w.reserve_ammo, w.reloading, drones_left)

	if not _round_over:
		_enemy_drone_timer -= delta
		if _enemy_drone_timer <= 0.0:
			_enemy_drone_timer = randf_range(45.0, 75.0)
			spawn_enemy_drone()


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


func _on_enemy_killed() -> void:
	enemies_alive -= 1
	if enemies_alive <= 0 and not player.is_dead:
		_round_over = true
		hud.show_message("Area clear. Restarting in 8 seconds.", 8.0)
		_restart_after(8.0)


func _on_player_died() -> void:
	if drone:
		drone.abandon("operator down")
	_round_over = true
	hud.show_message("You were killed. Restarting...", 4.0)
	_restart_after(4.0)


func _restart_after(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	if is_inside_tree() and get_tree().current_scene == self:
		get_tree().reload_current_scene()
