extends SceneTree
## A top-down picture of a map spec without rendering anything: hill-shaded
## height, the ground's colours (grass, mud, rock, snow, holes in red), the
## box structures in grey and the named spots as dots. For checking a spec's
## layout quickly (rendering Terrain3D headless isn't possible here).
##   godot --headless --path . -s tools/map_preview.gd -- <id> [out.png] [metres per pixel]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var spec := MapSpec.load_spec(args[0])
	if spec == null:
		quit(1)
		return
	var out: String = args[1] if args.size() > 1 else "user://%s_preview.png" % args[0]
	var step := float(args[2]) if args.size() > 2 else 1.0
	var n := int(spec.size / step)
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var light := Vector3(-1, 1.4, -0.6).normalized()
	for py in n:
		for px in n:
			var x := spec.origin.x + px * step
			var z := spec.origin.y + py * step
			var h := spec.height(x, z)
			var dx := spec.height(x + step, z) - h
			var dz := spec.height(x, z + step) - h
			var normal := Vector3(-dx, step, -dz).normalized()
			var shade := clampf(normal.dot(light), 0.0, 1.0) * 0.75 + 0.25
			var slope := (absf(dx) + absf(dz)) / step
			var c := Color(0.36, 0.5, 0.27)
			var mud := spec.mud(x, z)
			c = c.lerp(Color(0.45, 0.36, 0.26), clampf(mud, 0, 1))
			if slope > spec.rock_slope:
				c = Color(0.5, 0.49, 0.46)
			if h > spec.snow_line and slope < spec.rock_slope * 1.2:
				c = Color(0.93, 0.95, 0.98)
			if spec.has_river() and h < spec.water_level:
				c = Color(0.2, 0.3, 0.38)
			# Height bands every 10 m, so terraces and grades read.
			if fmod(h + 1000.0, 10.0) < 0.35 * step and slope > 0.05:
				c = c.darkened(0.25)
			c = c * shade
			if spec.is_hole(x, z):
				c = Color(0.9, 0.1, 0.1)
			img.set_pixel(px, py, Color(c.r, c.g, c.b))
	for part: String in spec.structures():
		for b: Array in spec.structures()[part]:
			var centre: Vector3 = b[0]
			var size: Vector3 = b[1]
			var basis: Basis = b[3] if b.size() > 3 else Basis.IDENTITY
			for i in 9:
				for k in 9:
					var p := centre + basis * Vector3(size.x * (i / 8.0 - 0.5), 0, size.z * (k / 8.0 - 0.5))
					_dot(img, spec, p, step, Color(0.75, 0.72, 0.68), 0)
	for name: String in spec.markers:
		_dot(img, spec, spec.markers[name], step, Color(1, 0.85, 0.1), 1)
	for name: String in spec.fixed_markers:
		_dot(img, spec, spec.fixed_markers[name], step, Color(1, 0.3, 1), 1)
	_dot(img, spec, spec.start, step, Color(0.2, 0.6, 1), 2)
	img.save_png(out)
	print("saved ", ProjectSettings.globalize_path(out))
	quit()


func _dot(img: Image, spec: MapSpec, p: Vector3, step: float, c: Color, r: int) -> void:
	var px := int((p.x - spec.origin.x) / step)
	var py := int((p.z - spec.origin.y) / step)
	for i in range(-r, r + 1):
		for k in range(-r, r + 1):
			if px + i >= 0 and py + k >= 0 and px + i < img.get_width() and py + k < img.get_height():
				img.set_pixel(px + i, py + k, c)
