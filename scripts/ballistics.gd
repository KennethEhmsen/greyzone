class_name BallisticsHelper
extends RefCounted
## Bullet paths with gravity and air drag. Uses the Rust `Ballistics` class
## from rust/ when the library is built, and this GDScript version otherwise.
## Both use the same maths, so results match.

static var _rust: Object = null
static var _checked := false


## True when the Rust extension is loaded.
static func using_rust() -> bool:
	if not _checked:
		_checked = true
		if ClassDB.class_exists("Ballistics"):
			_rust = ClassDB.instantiate("Ballistics")
	return _rust != null


static func trajectory(origin: Vector3, velocity: Vector3, drag: float, gravity: float, step: float, max_distance: float) -> PackedVector3Array:
	if using_rust():
		return _rust.call("trajectory", origin, velocity, drag, gravity, step, max_distance)
	return trajectory_gd(origin, velocity, drag, gravity, step, max_distance)


## GDScript reference version of rust/src/ballistics.rs.
static func trajectory_gd(origin: Vector3, velocity: Vector3, drag: float, gravity: float, step: float, max_distance: float) -> PackedVector3Array:
	var points := PackedVector3Array([origin])
	if step <= 0.0:
		return points
	var pos := origin
	var vel := velocity
	var travelled := 0.0
	while travelled < max_distance and points.size() < 10000:
		var speed := vel.length()
		vel += (Vector3(0.0, -gravity, 0.0) - drag * speed * vel) * step
		var next := pos + vel * step
		travelled += next.distance_to(pos)
		pos = next
		points.append(pos)
	return points
