class_name Sounds
extends RefCounted
## Sound effects (synthesized by tools/gen_sounds.py) and helpers that play a
## one-shot sound and clean up after it. Several sounds come in variants so
## repeated shots don't sound like a machine.

const RIFLE_SHOTS: Array[AudioStream] = [
	preload("res://assets/audio/rifle_shot.wav"),
	preload("res://assets/audio/rifle_shot_2.wav"),
	preload("res://assets/audio/rifle_shot_3.wav"),
]
const ENEMY_SHOTS: Array[AudioStream] = [
	preload("res://assets/audio/enemy_shot.wav"),
	preload("res://assets/audio/enemy_shot_2.wav"),
	preload("res://assets/audio/enemy_shot_3.wav"),
]
## The supersonic snap of a round passing close to you.
const BULLET_CRACKS: Array[AudioStream] = [
	preload("res://assets/audio/bullet_crack_1.wav"),
	preload("res://assets/audio/bullet_crack_2.wav"),
	preload("res://assets/audio/bullet_crack_3.wav"),
]
const IMPACT_DIRT := preload("res://assets/audio/impact_dirt.wav")
const IMPACT_HARD := preload("res://assets/audio/impact_hard.wav")
const IMPACT_METAL := preload("res://assets/audio/impact_metal.wav")
const AMBIENCE_WIND := preload("res://assets/audio/ambience_wind.wav")
const ARTILLERY: Array[AudioStream] = [
	preload("res://assets/audio/artillery_1.wav"),
	preload("res://assets/audio/artillery_2.wav"),
]
const RADIO_ON := preload("res://assets/audio/radio_on.wav")
const RADIO_OFF := preload("res://assets/audio/radio_off.wav")
const RADIO_STATIC := preload("res://assets/audio/radio_static.wav")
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


## Picks an impact sound from what the bullet hit: metal for the truck and
## wrecks, hard for walls, roofs and wood, dirt for everything else.
static func impact_for(collider: Object) -> AudioStream:
	if collider is SupplyTruck:
		return IMPACT_METAL
	if collider is Node:
		for child in (collider as Node).get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).material_override:
				var path := (child as MeshInstance3D).material_override.resource_path
				if path.contains("rust") or path.contains("rubber"):
					return IMPACT_METAL
				if path.contains("brick") or path.contains("plaster") or path.contains("planks") or path.contains("roof") or path.contains("bark"):
					return IMPACT_HARD
	return IMPACT_DIRT


## A copy of a sound that loops, for ambience and radio static.
static func looped(stream: AudioStreamWAV) -> AudioStreamWAV:
	var s := stream.duplicate() as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s
