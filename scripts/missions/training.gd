class_name TrainingScript
extends MissionScript
## Training (main menu > Training): a quiet run through the controls on the
## farmland, step by step, with your own key names in every prompt. Move,
## sprint, crouch and go prone, shoot the practice targets, reload, throw a
## grenade, fire the launcher, spot the supply truck through binoculars, fly
## the FPV drone into it, bandage a graze and fall back to the trench. No
## enemies and no civilians; nothing here is scored or saved.

const TARGETS: Array[Vector3] = [Vector3(-8, 0, -22), Vector3(0, 0, -26), Vector3(8, 0, -22)]
const MOVE_DISTANCE := 8.0
const GRAZE := 35.0

## Each step: [objective text, hint shown when it starts]. The {action}
## names are replaced by your key bindings.
const STEPS: Array = [
	["Walk forward 8 m: {move_forward}{move_left}{move_back}{move_right}, look with the mouse", "Welcome to training. Nothing here shoots back."],
	["Sprint: hold {sprint} while moving forward", "Sprinting uses stamina. It comes back when you slow down."],
	["Crouch [{crouch}], then go prone [{prone}]", "Crouched or prone, you're harder to hit and your aim is steadier."],
	["Shoot the three practice targets (0/3): aim with {aim}, fire with {fire}", "Get up with {jump} or {prone}. Aim down the scope for a steady shot."],
	["Reload your rifle: {reload}", "Reload behind cover: it takes a moment."],
	["Throw a grenade at the targets: {grenade}", "Grenades bounce. Throw high to reach further."],
	["Switch to the launcher [{weapon_launcher}] and fire a rocket", "The launcher knocks out armour and holes walls. Mind the backblast."],
	["Find the supply truck in the village with your binoculars: hold {binoculars}", "Binoculars see further than any scope. Spot first, then move."],
	["Destroy the truck with an FPV drone: {toggle_drone} to launch, fly into it", "Fly low. Press {toggle_drone} again to give up the drone."],
	["You've been grazed. Bandage yourself: {bandage}", "A bandage takes a few seconds. Hold still."],
	["Fall back to the trench", "That's the basics. Back to the trench to finish."],
]

var targets: Array[PracticeTarget] = []
var _start := Vector3.ZERO
var _crouched := false
var _went_prone := false
var _reloaded := false
var _grenades_at := 0
var _rockets_at := 0
var _bandaged := false


static func text_for(template: String) -> String:
	var out := template
	for action in KeyBindings.ACTIONS:
		var key := "{%s}" % action[0]
		if key in out:
			out = out.replace(key, KeyBindings.hint(action[0]))
	return out


func setup(_m: Main) -> void:
	for s: Array in STEPS:
		objectives.append(text_for(s[0]))
	farmland_civilians = false
	enemy_drones = false
	intro_line = "training_start"
	outro_line = "training_done"
	radio_lines = {
		"training_start": "Wolf Two, Anvil. Training range is yours. Take it step by step.",
		"training_done": "Good work, Wolf Two. You're ready for the line. Anvil out.",
	}


func start() -> void:
	_start = player().global_position
	# Enough kit for every step, whatever the lobby's loadout says.
	var p := player()
	p.grenades = maxi(p.grenades, 2)
	p.bandages = maxi(p.bandages, 1)
	p.launcher.rockets = maxi(p.launcher.rockets, 2)
	p.launcher.loaded = true
	main.drones_left = maxi(main.drones_left, 1)
	for at in TARGETS:
		var t := PracticeTarget.new()
		targets.append(place(t, ground(at)) as PracticeTarget)
	on_objective(0)


func targets_down() -> int:
	return targets.filter(func(t: PracticeTarget) -> bool: return t.is_down).size()


func truck() -> SupplyTruck:
	return main.truck


func tick(_delta: float) -> void:
	var p := player()
	match step():
		2:
			_crouched = _crouched or (p.crouching and not p.prone)
			_went_prone = _went_prone or p.prone
		3:
			update_objective(text_for("Shoot the three practice targets (%d/3): aim with {aim}, fire with {fire}" % targets_down()))
		4:
			_reloaded = _reloaded or p.rifle.reloading
		9:
			_bandaged = _bandaged or p.bandaging > 0.0


func objective_met(s: int) -> bool:
	var p := player()
	match s:
		0:
			return Vector2(p.global_position.x - _start.x, p.global_position.z - _start.z).length() >= MOVE_DISTANCE
		1:
			return p.stamina < Player.STAMINA_MAX - 1.0
		2:
			return _crouched and _went_prone
		3:
			return targets_down() == targets.size()
		4:
			return _reloaded and not p.rifle.reloading
		5:
			return p.grenades < _grenades_at
		6:
			return p.launcher.rockets < _rockets_at
		7:
			return truck() != null and p.optic == Player.Optic.BINOCULARS and looking_at(truck().global_position + Vector3.UP, 400.0, 0.25)
		8:
			return truck() == null or truck().is_destroyed
		9:
			return _bandaged and p.bandaging <= 0.0
		_:
			return in_trench(p.global_position)


func on_objective(s: int) -> void:
	if s < STEPS.size():
		message(text_for(STEPS[s][1]), 5.0)
	var p := player()
	match s:
		5:
			_grenades_at = p.grenades
		6:
			_rockets_at = p.launcher.rockets
		8:
			main.drones_left = maxi(main.drones_left, 1)
		9:
			p.bandages = maxi(p.bandages, 1)
			p.damage(GRAZE)


func objective_position(s: int) -> Variant:
	match s:
		3, 5:
			for t in targets:
				if not t.is_down:
					return t.global_position
			return TARGETS[1]
		6, 7, 8:
			return truck().global_position if truck() else null
		10:
			return home_point()
		_:
			return null
