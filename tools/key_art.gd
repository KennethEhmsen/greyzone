extends SceneTree
## Renders a screenshot for store art with the HUD hidden.
##   godot --path . -s tools/key_art.gd -- <mission index> <dx> <dy> <dz> <yaw deg> <pitch deg> <out.png> [fires]
## The camera starts at the player's eyes, moved by dx/dy/dz and turned by
## yaw/pitch; [fires] adds that many burning wrecks up the street.
## The capsules in docs/store/ came from:  -- 11 0 2 0 0 -2 square.png 2
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	var a := OS.get_cmdline_user_args()
	GameSettings.ensure_loaded()
	GameSettings.quality = 3
	Mission.selected = int(a[0])
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20:
		await process_frame
	main.player.controls_enabled = false
	main.hud.visible = false
	for n in main.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	if a.size() > 7:
		for k in int(a[7]):
			Effects.burn(main, main.player.global_position + Vector3(randf_range(-25, 25), -1.6, -40 - k * 25), 3.0)
	for c in main.hud.get_children():
		if c is CanvasItem: (c as CanvasItem).visible = false
	var cam := Camera3D.new()
	cam.fov = 60
	cam.far = 2000
	main.add_child(cam)
	var pc: Camera3D = main.player.camera
	cam.global_position = pc.global_position + Vector3(float(a[1]), float(a[2]), float(a[3]))
	cam.rotation_degrees = Vector3(float(a[5]), main.player.rotation_degrees.y + float(a[4]), 0)
	print("PLAYER at ", pc.global_position, " yaw ", main.player.rotation_degrees.y)
	cam.current = true
	GameSettings.apply_graphics(self)
	for i in 6:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(a[6])
	print("SAVED ", a[6], " ", img.get_size())
	quit(0)
