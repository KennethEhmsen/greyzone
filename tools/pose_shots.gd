extends SceneTree
## Renders SoldierModel poses (idle, aim, kneeling aim, walk) to a PNG for checking the rifle IK.
## Run: xvfb-run godot --path . -s tools/pose_shots.gd -- out.png
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5,0.55,0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6,0.6,0.6)
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); w.add_child(sun)
	var floor := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20,20); floor.mesh = pm; w.add_child(floor)
	var poses := ["idle", "aim", "crouch_aim", "move"]
	var models := []
	for i in poses.size():
		var m := SoldierModel.new()
		m.armband = Color(0.2,0.45,1.0)
		m.position = Vector3(i * 1.6 - 2.4, 0, 0)
		m.rotation_degrees.y = 200   # mostly facing camera, a bit to the side
		w.add_child(m)
		models.append(m)
	await process_frame
	for i in poses.size():
		var m: SoldierModel = models[i]
		match poses[i]:
			"idle": m.play_idle()
			"aim": m.play_aim()
			"crouch_aim": m.crouched = true; m.play_aim()
			"move": m.play_move(1.5)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.3, 5.5); cam.fov = 50; w.add_child(cam); cam.look_at(Vector3(0, 0.9, 0)); cam.current = true
	for i in 30: await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	cam.position = Vector3(5.5, 1.3, 0.5); cam.look_at(Vector3(0, 0.9, 0))
	for i in 3: await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].replace(".png", "_side.png"))
	quit()
