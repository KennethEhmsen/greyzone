class_name Weather
extends Node3D
## Time of day and weather for a mission: dusk, overcast skies and rain.
## Works on copies of the map's Environment, Sky and sky material, so a
## later mission in the same session starts from the map's own daylight.
## Rain is a sheet of streaks that follows the camera, with its own sound;
## it also cuts how far enemies can see you (sight_scale).

enum Kind { RANDOM, CLEAR, OVERCAST, RAIN }
const NAMES: Array[String] = ["Random", "Clear", "Overcast", "Rain"]

## How far everyone can see, relative to a clear day (enemies read it).
static var sight_scale := 1.0

var kind := Kind.CLEAR
var dusk := false
var night := false
var foggy := false
var _rain: GPUParticles3D
var _rain_sound: AudioStreamPlayer
var _env: Environment
var _sky: ShaderMaterial


## A random pick (Random), or the setting itself.
static func resolve(setting: int) -> Kind:
	if setting == Kind.RANDOM and DisplayServer.get_name() == "headless":
		return Kind.CLEAR   # headless test runs need the same weather every time
	if setting == Kind.RANDOM:
		return [Kind.CLEAR, Kind.CLEAR, Kind.OVERCAST, Kind.RAIN].pick_random()
	return setting as Kind


## Sets the level up: `level` is the node holding the map.
func setup(level: Node, weather: Kind, at_dusk: bool) -> void:
	kind = weather
	dusk = at_dusk
	sight_scale = 1.0
	_own_environment(level)
	if dusk:
		_dusk(level)
	if kind == Kind.OVERCAST or kind == Kind.RAIN:
		_overcast(level)
	if kind == Kind.RAIN:
		_start_rain()
		sight_scale = 0.75
		get_tree().call_group("grass", "set_wind", 0.4)


## Sets a campaign mission up from its entry in Campaign.MISSIONS: "time"
## (day, dusk, night, dawn) and "weather" ("" = the Settings choice,
## overcast, rain, fog).
func setup_for_mission(level: Node, info: Dictionary) -> void:
	var w: String = info.get("weather", "")
	var k := Weather.resolve(GameSettings.weather)
	match w:
		"overcast", "fog":
			k = Kind.OVERCAST
		"rain":
			k = Kind.RAIN
	var time: String = info.get("time", "day")
	setup(level, k, time == "dusk")
	match time:
		"night":
			_night(level)
		"dawn":
			_dawn(level)
	if w == "fog":
		_fog()


## Moonlight: a cold light from high in the south, a dark blue sky with a
## glow on the horizon. Dark enough that night vision helps, light enough to
## move without it. Everyone sees about half as far.
func _night(level: Node) -> void:
	_sky.set_shader_parameter("zenith_color", Color(0.025, 0.035, 0.07))
	_sky.set_shader_parameter("horizon_color", Color(0.11, 0.13, 0.19))
	_sky.set_shader_parameter("ground_color", Color(0.035, 0.035, 0.045))
	_sky.set_shader_parameter("cloud_lit", Color(0.2, 0.22, 0.28))
	_sky.set_shader_parameter("cloud_shade", Color(0.07, 0.08, 0.1))
	_sky.set_shader_parameter("sun_glow", 0.0)
	_env.ambient_light_energy = 0.42
	_env.fog_light_color = Color(0.1, 0.115, 0.16)
	_env.fog_density = maxf(_env.fog_density, 0.006)
	_env.fog_sun_scatter = 0.0
	for sun in _suns(level):
		var light := sun as DirectionalLight3D
		light.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(160.0), 0.0)
		light.light_color = Color(0.6, 0.7, 0.95)
		light.light_energy = 0.32
	sight_scale *= 0.5
	night = true


## First light: a pale pink-gold glow low in the east, long shadows, mist.
func _dawn(level: Node) -> void:
	_sky.set_shader_parameter("zenith_color", Color(0.2, 0.27, 0.42))
	_sky.set_shader_parameter("horizon_color", Color(0.95, 0.7, 0.55))
	_sky.set_shader_parameter("cloud_lit", Color(1.0, 0.78, 0.66))
	_sky.set_shader_parameter("cloud_shade", Color(0.42, 0.4, 0.48))
	_sky.set_shader_parameter("sun_glow", 0.45)
	_env.ambient_light_energy = 0.6
	_env.fog_light_color = Color(0.78, 0.7, 0.66)
	_env.fog_density = maxf(_env.fog_density, 0.005)
	_env.fog_sun_scatter = 0.5
	for sun in _suns(level):
		var light := sun as DirectionalLight3D
		light.rotation = Vector3(deg_to_rad(-9.0), deg_to_rad(95.0), 0.0)   # low in the east
		light.light_color = Color(1.0, 0.78, 0.6)
		light.light_energy = 0.9
	sight_scale *= 0.85


## Thick ground fog: you see 40 to 60 m, and so do they.
func _fog() -> void:
	_env.fog_density = 0.03
	_env.fog_light_color = _env.fog_light_color.lerp(Color(0.7, 0.72, 0.74), 0.6)
	_env.fog_sky_affect = 1.0
	sight_scale *= 0.45
	foggy = true


func is_raining() -> bool:
	return _rain != null


func _process(_delta: float) -> void:
	if _rain:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_rain.global_position = cam.global_position + Vector3.UP * 10.0


func _own_environment(level: Node) -> void:
	for env_node in level.find_children("*", "WorldEnvironment", true, false):
		var we := env_node as WorldEnvironment
		if we.environment == null or we.environment.sky == null or not (we.environment.sky.sky_material is ShaderMaterial):
			continue
		_env = we.environment.duplicate() as Environment
		_env.sky = _env.sky.duplicate() as Sky
		_sky = _env.sky.sky_material.duplicate() as ShaderMaterial
		_env.sky.sky_material = _sky
		we.environment = _env


func _suns(level: Node) -> Array[Node]:
	return level.find_children("*", "DirectionalLight3D", true, false)


## A low orange sun, a darker sky and thicker haze.
func _dusk(level: Node) -> void:
	_sky.set_shader_parameter("zenith_color", Color(0.13, 0.16, 0.3))
	_sky.set_shader_parameter("horizon_color", Color(0.86, 0.52, 0.32))
	_sky.set_shader_parameter("ground_color", Color(0.2, 0.16, 0.14))
	_sky.set_shader_parameter("cloud_lit", Color(1.0, 0.62, 0.42))
	_sky.set_shader_parameter("cloud_shade", Color(0.3, 0.26, 0.34))
	_sky.set_shader_parameter("cloud_coverage", 0.55)
	_sky.set_shader_parameter("sun_glow", 0.6)
	_env.ambient_light_energy = 0.45
	_env.fog_light_color = Color(0.55, 0.42, 0.38)
	_env.fog_density = 0.0045
	_env.fog_sun_scatter = 0.6
	for sun in _suns(level):
		var light := sun as DirectionalLight3D
		light.rotation = Vector3(deg_to_rad(-7.0), deg_to_rad(-60.0), 0.0)   # low in the west-north-west
		light.light_color = Color(1.0, 0.62, 0.38)
		light.light_energy = 0.85


## Grey cloud cover: a dimmer, colder, flatter light and more haze.
func _overcast(level: Node) -> void:
	_sky.set_shader_parameter("cloud_coverage", 0.85)
	_sky.set_shader_parameter("cloud_softness", 0.35)
	_sky.set_shader_parameter("cloud_lit", Color(0.62, 0.64, 0.66) if not dusk else Color(0.55, 0.42, 0.4))
	_sky.set_shader_parameter("cloud_shade", Color(0.36, 0.38, 0.42) if not dusk else Color(0.22, 0.2, 0.24))
	_sky.set_shader_parameter("sun_glow", 0.08)
	if not dusk:
		_sky.set_shader_parameter("zenith_color", Color(0.4, 0.45, 0.5))
		_sky.set_shader_parameter("horizon_color", Color(0.62, 0.65, 0.67))
		_env.fog_light_color = Color(0.58, 0.6, 0.62)
	_env.fog_density *= 1.6
	_env.fog_sun_scatter = 0.05
	_env.ambient_light_energy *= 0.85
	for sun in _suns(level):
		var light := sun as DirectionalLight3D
		light.light_energy *= 0.45
		light.shadow_blur = 3.0


func _start_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 7000
	_rain.lifetime = 1.0
	_rain.preprocess = 1.0
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-25, -30, -25), Vector3(50, 40, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.12, -1, 0.08)
	pm.spread = 2.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -6, 0)
	pm.particle_flag_align_y = true
	_rain.process_material = pm
	var streak := QuadMesh.new()
	streak.size = Vector2(0.012, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.8, 0.88, 0.28)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material = mat
	_rain.draw_pass_1 = streak
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)
	_rain_sound = AudioStreamPlayer.new()
	_rain_sound.stream = Sounds.looped(Sounds.AMBIENCE_RAIN)
	_rain_sound.volume_db = -10.0
	add_child(_rain_sound)
	_rain_sound.play()
