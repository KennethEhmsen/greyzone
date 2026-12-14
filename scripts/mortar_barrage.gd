class_name MortarBarrage
extends Node
## Enemy mortar fire: a string of rounds walking around an aim point. Each
## round whistles in for WARNING seconds before it lands, so you hear it coming
## and can get down. A round explodes like a heavy grenade and leaves a crater.

const WARNING := 1.6
const RADIUS := 7.0
const DAMAGE := 90.0
const DESTRUCTION := 150.0

signal round_landed(pos: Vector3)
signal finished

var center := Vector3.ZERO
var rounds := 6
var spread := 18.0
var interval := Vector2(1.4, 2.8)   ## seconds between rounds, min..max
var fired := 0
var landed := 0
var _next := 0.0


## Starts a barrage on `world` (the level) around `at`.
static func fire_on(world: Node3D, at: Vector3, round_count := 6, spread_m := 18.0) -> MortarBarrage:
	var b := MortarBarrage.new()
	b.center = at
	b.rounds = round_count
	b.spread = spread_m
	world.add_child(b)
	return b


func _process(delta: float) -> void:
	if fired >= rounds:
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = randf_range(interval.x, interval.y)
	fired += 1
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * spread
	var at := _ground(center + Vector3(off.x, 0.0, off.y))
	Sounds.play_3d(get_parent() as Node3D, Sounds.MORTAR_WHISTLE, at + Vector3.UP * 6.0, 4.0, 0.06, 250.0)
	Coop.sfx(get_tree(), "mortar_whistle", at + Vector3.UP * 6.0)
	get_tree().create_timer(WARNING, false).timeout.connect(_land.bind(at))


func _land(at: Vector3) -> void:
	var world := get_parent() as Node3D
	if world == null:
		return
	Effects.explode(world, at + Vector3.UP * 0.2, RADIUS, DAMAGE, self, DESTRUCTION)
	Coop.blast(get_tree(), at + Vector3.UP * 0.2, RADIUS, DAMAGE, DESTRUCTION)
	landed += 1
	round_landed.emit(at)
	if landed >= rounds:
		finished.emit()
		queue_free()


## The ground (terrain, a roof, a trench floor) under `p`.
func _ground(p: Vector3) -> Vector3:
	var world := get_parent() as Node3D
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 150.0, p.z), Vector3(p.x, -50.0, p.z))
	for i in 4:   # look past soldiers and loose objects to the ground itself
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		if hit["collider"] is StaticBody3D or not (hit["collider"] is CollisionObject3D):
			return hit["position"]
		q.exclude = q.exclude + [hit["rid"]]
	return Vector3(p.x, 0.0, p.z)
