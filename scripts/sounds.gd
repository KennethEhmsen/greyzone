class_name Sounds
extends RefCounted
## Sound effects and helpers that play a one-shot sound and clean up after it.
## Several sounds come in variants so repeated shots don't sound like a machine.
## Gunfire, radio and wind are synthesized by tools/gen_sounds.py. Explosions,
## footsteps, falls, breaking and menu clicks come from the Soundza starter pack
## in addons/soundza_game_sfx_starter (free for commercial use, see its LICENSE);
## single footsteps are cut out of its walking clips by tools/cut_steps.py.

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
const AMBIENCE_RAIN := preload("res://assets/audio/ambience_rain.wav")
const MORTAR_WHISTLE := preload("res://assets/audio/mortar_whistle.wav")
## Far-off shelling for the ambience: [stream, volume_db] pairs.
const ARTILLERY: Array = [
	[preload("res://assets/audio/artillery_1.wav"), 14.0],
	[preload("res://assets/audio/artillery_2.wav"), 14.0],
	[preload("res://addons/soundza_game_sfx_starter/explosions/very_distant_explosion.wav"), 4.0],
	[preload("res://addons/soundza_game_sfx_starter/explosions/muffled_distant_explosion.wav"), 12.0],
	[preload("res://addons/soundza_game_sfx_starter/explosions/dark_boom_impact.wav"), 12.0],
]
const RADIO_ON := preload("res://assets/audio/radio_on.wav")
const RADIO_OFF := preload("res://assets/audio/radio_off.wav")
const RADIO_STATIC := preload("res://assets/audio/radio_static.wav")
const RELOAD := preload("res://assets/audio/reload.wav")
## Grenades, enemy drones.
const EXPLOSIONS_SMALL: Array[AudioStream] = [
	preload("res://addons/soundza_game_sfx_starter/explosions/grenade_explosion_impact.wav"),
	preload("res://addons/soundza_game_sfx_starter/explosions/raw_explosion_hit.wav"),
]
## Rockets, your FPV drone, the truck.
const EXPLOSIONS_BIG: Array[AudioStream] = [
	preload("res://addons/soundza_game_sfx_starter/explosions/big_explosion_burst.wav"),
	preload("res://addons/soundza_game_sfx_starter/explosions/deep_boom_hit.wav"),
	preload("res://addons/soundza_game_sfx_starter/explosions/large_explosion.wav"),
]
enum Ground { DIRT, GRASS, WOOD }
const STEPS_DIRT: Array[AudioStream] = [
	preload("res://addons/soundza_game_sfx_starter/footsteps/footstep_1.wav"),
	preload("res://addons/soundza_game_sfx_starter/footsteps/leather_boots_step_2.wav"),
	preload("res://addons/soundza_game_sfx_starter/footsteps/footstep_on_dirt_and_gravel.wav"),
	preload("res://assets/audio/steps/mud_steps_5_1.wav"),
	preload("res://assets/audio/steps/mud_steps_5_2.wav"),
	preload("res://assets/audio/steps/soil_steps_1.wav"),
]
const STEPS_GRASS: Array[AudioStream] = [
	preload("res://assets/audio/steps/grass_footsteps_1.wav"),
	preload("res://assets/audio/steps/grass_footsteps_2.wav"),
	preload("res://assets/audio/steps/grass_footsteps_3.wav"),
	preload("res://assets/audio/steps/running_footsteps_on_grass_2.wav"),
	preload("res://assets/audio/steps/running_footsteps_on_grass_3.wav"),
	preload("res://assets/audio/steps/running_footsteps_on_grass_4.wav"),
	preload("res://assets/audio/steps/running_footsteps_on_grass_5.wav"),
]
const STEPS_WOOD: Array[AudioStream] = [
	preload("res://addons/soundza_game_sfx_starter/footsteps/wood_footstep_2.wav"),
	preload("res://addons/soundza_game_sfx_starter/footsteps/wood_footstep_4.wav"),
]
const LAND := preload("res://addons/soundza_game_sfx_starter/hits_impacts/thud_fall.wav")
const BODY_FALL := preload("res://addons/soundza_game_sfx_starter/hits_impacts/body_fall_impact.wav")
const THROW := preload("res://addons/soundza_game_sfx_starter/whooshes_swings/fast_cloth_swish.wav")
const BREAK_WOOD := preload("res://addons/soundza_game_sfx_starter/doors_switches/break_crack_door.wav")
const BREAK_HARD := preload("res://addons/soundza_game_sfx_starter/hits_impacts/deep_industrial_impact.wav")
const BREAK_METAL := preload("res://addons/soundza_game_sfx_starter/hits_impacts/metal_dropping.wav")
const BREAK_SOFT := preload("res://addons/soundza_game_sfx_starter/hits_impacts/sandbag_hit.wav")
const UI_CLICK := preload("res://addons/soundza_game_sfx_starter/ui_menu/menu_selection_click.wav")
const UI_FOCUS := preload("res://addons/soundza_game_sfx_starter/ui_menu/button_tick.wav")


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
static func play_2d(parent: Node, stream: AudioStream, volume_db := 0.0, pitch_jitter := 0.05, pitch := 1.0) -> void:
	if parent == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	parent.add_child(p)
	p.play()
	_free_later(p, stream.get_length() / p.pitch_scale)


## Menu sounds: a tick when a button is pointed at or selected with the pad,
## a click when it is pressed. Plays from the root so it survives the menu
## closing and still plays while the game is paused.
static func hook_button(button: BaseButton) -> void:
	button.pressed.connect(_ui.bind(button, UI_CLICK, -6.0))
	button.focus_entered.connect(_ui.bind(button, UI_FOCUS, -14.0))
	button.mouse_entered.connect(_ui.bind(button, UI_FOCUS, -14.0))


static func _ui(button: Node, stream: AudioStream, volume_db: float) -> void:
	if not button.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	button.get_tree().root.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## Footstep set for what you are standing on. `collider` is what a ray down
## from your feet hit; on open ground the Terrain3D paint decides between
## mud and grass.
static func ground_at(collider: Object, pos: Vector3, terrain: Node) -> Ground:
	var node := collider as Node
	while node:
		if node.has_meta("ground"):
			return node.get_meta("ground")
		if node is House:
			return Ground.WOOD
		if node is TrenchSegment:
			return Ground.DIRT
		node = node.get_parent()
	if terrain and terrain.get("data"):
		var tex: Vector3 = terrain.get("data").call("get_texture_id", pos)
		# Texture 1 is mud (see tools/build_terrain.gd).
		if tex.is_finite() and ((tex.y == 1.0 and tex.z >= 0.5) or (tex.x == 1.0 and tex.z < 0.5)):
			return Ground.DIRT
		return Ground.GRASS
	return Ground.DIRT


static func steps_for(ground: Ground) -> Array[AudioStream]:
	match ground:
		Ground.GRASS:
			return STEPS_GRASS
		Ground.WOOD:
			return STEPS_WOOD
	return STEPS_DIRT


## The sound of scenery giving way: wood cracks, walls thump, metal clatters,
## sandbags and hay thud.
static func break_for(body: Node) -> AudioStream:
	if body.has_meta("break_sound"):
		return body.get_meta("break_sound")
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var mat := (mi as MeshInstance3D).material_override
		if mat == null:
			continue
		var path := mat.resource_path
		if path.contains("rust") or path.contains("rubber"):
			return BREAK_METAL
		if path.contains("planks") or path.contains("bark"):
			return BREAK_WOOD
		if path.contains("brick") or path.contains("plaster") or path.contains("roof"):
			return BREAK_HARD
	return BREAK_SOFT


static func _free_later(node: Node, seconds: float) -> void:
	node.get_tree().create_timer(seconds + 0.5).timeout.connect(node.queue_free)


## Picks an impact sound from what the bullet hit: metal for the truck and
## wrecks, hard for walls, roofs and wood, dirt for everything else.
static func impact_for(collider: Object) -> AudioStream:
	if collider is SupplyTruck or (collider is Node and (collider as Node).has_meta("metal")):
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
