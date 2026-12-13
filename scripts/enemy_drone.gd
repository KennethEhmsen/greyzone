class_name EnemyDrone
extends CharacterBody3D
## Hostile FPV drone. Loiters at altitude, dives at the soldier once it spots
## them, and explodes on contact. One hit brings it down. It plays a
## procedural motor buzz in 3D, so you hear it before you see it.

@export var cruise_speed := 12.0
@export var dive_speed := 22.0
@export var detect_range := 70.0
@export var cruise_altitude := 25.0
@export var blast_radius := 4.5
@export var blast_damage := 90.0
@export var lifetime := 150.0

var _target: Node3D
var _dead := false
var _life := 0.0
var _orbit_center := Vector3.ZERO
var _orbit_angle := 0.0

var _audio: AudioStreamPlayer3D
var _playback: AudioStreamGeneratorPlayback
var _phase := 0.0
const MIX_RATE := 22050.0


func _ready() -> void:
	add_to_group("enemy_drone")
	add_to_group("damageable")
	_orbit_center = global_position
	_orbit_angle = randf() * TAU

	var shape := SphereShape3D.new()
	shape.radius = 0.3
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.4, 0.1, 0.4)
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.1, 0.1)
	mesh.material_override = mat
	add_child(mesh)

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.2
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = gen
	_audio.unit_size = 14.0
	_audio.max_distance = 160.0
	add_child(_audio)
	_audio.play()
	_playback = _audio.get_stream_playback() as AudioStreamGeneratorPlayback


func _process(_delta: float) -> void:
	_fill_audio()


## Sawtooth motor whine plus a little noise; pitch rises with speed.
func _fill_audio() -> void:
	if _playback == null:
		return
	var hz := 170.0 + velocity.length() * 5.0
	for i in _playback.get_frames_available():
		_phase = fmod(_phase + hz / MIX_RATE, 1.0)
		var s := (_phase * 2.0 - 1.0) * 0.22 + sin(_phase * TAU * 2.0) * 0.1 + randf_range(-0.04, 0.04)
		_playback.push_frame(Vector2(s, s))


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_life += delta
	if _life > lifetime:
		_blow_up()
		return

	if not _target_valid():
		_target = _find_target()

	var desired: Vector3
	if _target_valid():
		var aim := _target.global_position + Vector3.UP * 1.0
		var to := aim - global_position
		if to.length() < 2.0:
			_blow_up()
			return
		var flat := Vector2(to.x, to.z).length()
		if flat > 25.0:
			# Approach at altitude, then dive.
			var cruise_point := Vector3(aim.x, aim.y + cruise_altitude * 0.6, aim.z)
			desired = (cruise_point - global_position).normalized() * cruise_speed * 1.4
		else:
			desired = to.normalized() * dive_speed
	else:
		_orbit_angle += delta * 0.15
		var orbit := _orbit_center + Vector3(cos(_orbit_angle), 0.0, sin(_orbit_angle)) * 30.0
		orbit.y = cruise_altitude
		desired = (orbit - global_position).normalized() * cruise_speed

	velocity = velocity.lerp(desired, clampf(2.0 * delta, 0.0, 1.0))
	var dir := velocity.normalized()
	if velocity.length() > 0.5 and absf(dir.dot(Vector3.UP)) < 0.98:
		look_at(global_position + dir, Vector3.UP)
	if move_and_collide(velocity * delta):
		_blow_up()


func _find_target() -> Node3D:
	for p in get_tree().get_nodes_in_group("player"):
		var player := p as Node3D
		if player and player.get("is_dead") != true and global_position.distance_to(player.global_position) < detect_range:
			return player
	return null


func _target_valid() -> bool:
	return _target != null and is_instance_valid(_target) and _target.get("is_dead") != true


func _blow_up() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("damageable")
	Effects.explode(get_parent() as Node3D, global_position, blast_radius, blast_damage, self)
	queue_free()


func damage(_amount: float, _source: Node = null) -> void:
	if _dead:
		return
	# Shot down: the warhead goes off with a much smaller effect.
	_dead = true
	remove_from_group("damageable")
	Effects.explode(get_parent() as Node3D, global_position, 2.0, 20.0, self)
	queue_free()
