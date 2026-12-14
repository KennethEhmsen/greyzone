class_name Sounds
extends RefCounted
## Placeholder sound effects (synthesized by tools/gen_sounds.py) and helpers
## that play a one-shot sound and clean up after it.

const RIFLE_SHOT := preload("res://assets/audio/rifle_shot.wav")
const ENEMY_SHOT := preload("res://assets/audio/enemy_shot.wav")
const EXPLOSION := preload("res://assets/audio/explosion.wav")
const RELOAD := preload("res://assets/audio/reload.wav")
const FOOTSTEPS: Array[AudioStream] = [
	preload("res://assets/audio/footstep_1.wav"),
	preload("res://assets/audio/footstep_2.wav"),
	preload("res://assets/audio/footstep_3.wav"),
	preload("res://assets/audio/footstep_4.wav"),
]


## Positional one-shot, e.g. an enemy rifle or an explosion.
static func play_3d(world: Node3D, stream: AudioStream, pos: Vector3, volume_db := 0.0, pitch_jitter := 0.05, max_distance := 400.0) -> void:
	if world == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.unit_size = 12.0
	p.max_distance = max_distance
	world.add_child(p)
	p.global_position = pos
	p.play()
	_free_later(p, stream.get_length())


## Non-positional one-shot for the listener's own sounds (own rifle, footsteps).
static func play_2d(parent: Node, stream: AudioStream, volume_db := 0.0, pitch_jitter := 0.05) -> void:
	if parent == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	parent.add_child(p)
	p.play()
	_free_later(p, stream.get_length())


static func _free_later(node: Node, seconds: float) -> void:
	node.get_tree().create_timer(seconds + 0.5).timeout.connect(node.queue_free)
