@tool
class_name RailYard
extends Node3D
## The tracks of the rail junction: steel rails on timber sleepers, the
## station platform and the goods wagons standing in the yard (solid cover:
## they stop you, bullets and the navigation mesh). All from RailLayout,
## merged into a few meshes. Place it at the origin.

const RAIL_HEIGHT := 0.16
const SLEEPER_GAP := 0.75
const WAGON_WIDTH := 2.9

var wagon_count := 0


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		c.free()
	wagon_count = 0
	var hills := RailLayout.noise()
	var batch := BoxBatch.new()
	var half := RailLayout.TRACK_LENGTH / 2.0
	for tz: float in RailLayout.TRACKS:
		for side in [-1.0, 1.0]:
			batch.box(Vector3(0, RAIL_HEIGHT * 0.5 + 0.12, tz + side * RailLayout.GAUGE / 2.0), Vector3(RailLayout.TRACK_LENGTH, RAIL_HEIGHT, 0.12), "rust", Basis.IDENTITY, true)
		var x := -half
		while x < half:
			batch.box(Vector3(x, 0.06, tz), Vector3(0.26, 0.14, 2.6), "planks", Basis.IDENTITY, true)
			x += SLEEPER_GAP
	var body := StaticBody3D.new()
	body.name = "Solid"
	add_child(body)
	# Station platform: a concrete step up along the first track.
	var pf := RailLayout.PLATFORM
	var pf_center := Vector3(pf.get_center().x, RailLayout.PLATFORM_HEIGHT / 2.0, pf.get_center().y)
	var pf_size := Vector3(pf.size.x, RailLayout.PLATFORM_HEIGHT, pf.size.y)
	batch.box(pf_center, pf_size, "concrete")
	_shape(body, pf_center, pf_size)
	# Steps at both ends.
	for sx in [-1.0, 1.0]:
		for k in 3:
			var h := RailLayout.PLATFORM_HEIGHT * (k + 1) / 4.0
			var c := Vector3(pf_center.x + sx * (pf.size.x / 2.0 + 0.6 + (2 - k) * 0.6), h / 2.0, pf_center.z)
			batch.box(c, Vector3(0.6, h, pf.size.y), "concrete")
			_shape(body, c, Vector3(0.6, h, pf.size.y))
	for w: Array in RailLayout.WAGONS:
		_wagon(batch, body, w[0], RailLayout.TRACKS[w[1]], w[2], w[3], hills)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = batch.commit()
	add_child(mesh)


func _wagon(batch: BoxBatch, body: StaticBody3D, x: float, z: float, length: float, kind: int, _hills: FastNoiseLite) -> void:
	wagon_count += 1
	var floor_y := 1.15
	# Bogies and the frame.
	for bx in [-length * 0.32, length * 0.32]:
		batch.box(Vector3(x + bx, 0.55, z), Vector3(2.4, 0.7, 2.2), "rubber")
	batch.box(Vector3(x, floor_y - 0.15, z), Vector3(length, 0.3, WAGON_WIDTH), "rust")
	_shape(body, Vector3(x, 0.6, z), Vector3(length, 1.2, WAGON_WIDTH * 0.8))
	match kind:
		0:   # box wagon: tall, solid, a door each side
			var c := Vector3(x, floor_y + 1.35, z)
			batch.box(c, Vector3(length, 2.7, WAGON_WIDTH), "rust")
			batch.box(c + Vector3(0, 1.45, 0), Vector3(length + 0.1, 0.2, WAGON_WIDTH + 0.2), "panel")
			for s in [-1.0, 1.0]:
				batch.box(Vector3(x, floor_y + 1.2, z + s * (WAGON_WIDTH / 2.0 + 0.03)), Vector3(2.6, 2.3, 0.06), "planks")
			_shape(body, c, Vector3(length, 2.7, WAGON_WIDTH))
		1:   # tank wagon: a long drum (boxes in a rough octagon)
			var r := 1.3
			var c := Vector3(x, floor_y + r, z)
			for k in 4:
				batch.box(c, Vector3(length - 0.8, r * 2.0 * 0.83, r * 2.0 * 0.83), "panel", Basis(Vector3.RIGHT, k * PI / 4.0))
			batch.box(c + Vector3(0, r + 0.2, 0), Vector3(1.0, 0.4, 1.0), "rust")
			_shape(body, c, Vector3(length - 0.8, r * 2.0, r * 2.0))
		_:   # flat wagon with a load of timber or crates: waist-high cover
			batch.box(Vector3(x - length * 0.2, floor_y + 0.55, z), Vector3(length * 0.45, 1.1, WAGON_WIDTH - 0.3), "planks")
			batch.box(Vector3(x + length * 0.25, floor_y + 0.4, z), Vector3(length * 0.3, 0.8, WAGON_WIDTH - 0.5), "canvas")
			_shape(body, Vector3(x, floor_y + 0.5, z), Vector3(length * 0.9, 1.0, WAGON_WIDTH - 0.3))


func _shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	body.add_child(cs)


## Whether a point is inside a wagon's footprint (for placing things).
static func in_wagon(p: Vector3, margin := 1.0) -> bool:
	for w: Array in RailLayout.WAGONS:
		var tz: float = RailLayout.TRACKS[w[1]]
		if absf(p.x - w[0]) < w[2] / 2.0 + margin and absf(p.z - tz) < WAGON_WIDTH / 2.0 + margin:
			return true
	return false
