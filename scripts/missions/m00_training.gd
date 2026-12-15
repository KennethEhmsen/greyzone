extends MissionScript
## Basic training (not part of the campaign, no score): a walk down the
## training ground that teaches one thing at a time. Move, sprint, vault,
## crouch and go prone, shoot the near plates, aim at the 100 m plate,
## reload, the sniper rifle at 250 m, binoculars, a grenade, the launcher, a
## bandage, an FPV drone, a roofless shoot house, then back to the start.
## Every step names your own key for it (KeyBindings.hint), so rebinding
## carries through. Map: scripts/maps/specs/m00_training_ground.gd.

enum Step { MOVE, SPRINT, VAULT, CROUCH, PRONE, NEAR_PLATES, AIMED, RELOAD, SNIPER, BINOCULARS,
		GRENADE, LAUNCHER, BANDAGE, DRONE, HOUSE, HOME }

const FLAG_TOP := 7.8

var plates: Array[PracticeTarget] = []
var plate_100: PracticeTarget
var plate_250: PracticeTarget
var grenade_target: PracticeTarget
var launcher_hulk: PracticeTarget
var drone_hulk: PracticeTarget
var house_plates: Array[PracticeTarget] = []

var sprinted := false
var vaulted := false
var crouched := false
var went_prone := false
var reloaded := false
var aimed_hit := false
var sniper_hit := false
var spotted := 0.0
var bandage_started := false
var bandaged := false
var _grenades_at := 0
var _drones_at := 0
var _home := Vector3.ZERO


static func key(action: String) -> String:
	return "[%s]" % KeyBindings.hint(action)


func setup(_m: Main) -> void:
	farmland_civilians = false
	enemy_drones = false
	objectives = []
	for s in Step.size():
		objectives.append(text_for(s))
	intro_line = "t_start"
	outro_line = "t_done"
	radio_lines = {
		"t_start": "Morning. This is the training ground. Follow the orders at the top of the screen, one at a time.",
		"t_done": "That's the course. You're ready for the line. Good luck out there.",
	}


## The objective text for step `s`, with the player's own keys in it.
static func text_for(s: int) -> String:
	match s:
		Step.MOVE:
			return "Walk to the marker: %s %s %s %s, look with the mouse" % [key("move_forward"), key("move_left"), key("move_back"), key("move_right")]
		Step.SPRINT:
			return "Sprint down the lane: hold %s while moving forward" % key("sprint")
		Step.VAULT:
			return "Vault the low wall: run at it and press %s" % key("jump")
		Step.CROUCH:
			return "Crouch: hold %s" % key("crouch")
		Step.PRONE:
			return "Go prone: press %s (press it again to get up)" % key("prone")
		Step.NEAR_PLATES:
			return "From the firing line, knock down the three plates at 25 m: %s" % key("fire")
		Step.AIMED:
			return "Hold %s to aim through the scope and hit the plate at 100 m" % key("aim")
		Step.RELOAD:
			return "Reload: %s" % key("reload")
		Step.SNIPER:
			return "Sniper rifle %s: hit the plate at 250 m. %s zooms, %s holds your breath" % [key("weapon_sniper"), key("scope_zoom"), key("sprint")]
		Step.BINOCULARS:
			return "Hold %s for the binoculars and find the red flag to the left" % key("binoculars")
		Step.GRENADE:
			return "Grenade bay: throw a grenade %s over the sandbags onto the plate" % key("grenade")
		Step.LAUNCHER:
			return "Launcher %s: knock out the old car at 80 m (%s back to the rifle)" % [key("weapon_launcher"), key("weapon_rifle")]
		Step.BANDAGE:
			return "You've cut yourself on the wire. Bandage %s" % key("bandage")
		Step.DRONE:
			return "FPV drone %s: fly it into the car with the white cross. %s again to drop out" % [key("toggle_drone"), key("toggle_drone")]
		Step.HOUSE:
			return "Clear the shoot house: three plates inside. Lean %s %s at the doors" % [key("lean_left"), key("lean_right")]
		Step.HOME:
			return "Open the map %s, then walk back to the start" % key("map")
	return ""


func start() -> void:
	_home = player().global_position
	var p := player()
	p.has_sniper = true
	p.grenades = maxi(p.grenades, 3)
	p.bandages = maxi(p.bandages, 2)
	p.launcher.rockets = maxi(p.launcher.rockets, 3)
	p.launcher.loaded = true
	main.drones_left = maxi(main.drones_left, 2)
	for n in ["Plate1", "Plate2", "Plate3"]:
		plates.append(_target(spot(n, Vector3(0, 0, -97)), PracticeTarget.Kind.PLATE, 0.0))
	plate_100 = _target(spot("Plate100", Vector3(0, 0, -172)), PracticeTarget.Kind.PLATE, 2.5)
	plate_100.hit.connect(func(info: Dictionary) -> void:
		if info["aimed"] and step() == Step.AIMED:
			aimed_hit = true)
	plate_250 = _target(spot("Plate250", Vector3(10, 0, -322)), PracticeTarget.Kind.PLATE, 2.5)
	plate_250.hit.connect(func(info: Dictionary) -> void:
		if info["slot"] == Player.Slot.SNIPER and step() == Step.SNIPER:
			sniper_hit = true)
	grenade_target = _target(spot("GrenadeTarget", Vector3(24, 0, -84)), PracticeTarget.Kind.PLATE, 0.0)
	launcher_hulk = _target(spot("LauncherHulk", Vector3(-22, 0, -150)), PracticeTarget.Kind.HULK, 0.0, 150.0)
	drone_hulk = _target(spot("DroneHulk", Vector3(34, 0, -240)), PracticeTarget.Kind.HULK, 0.0, 150.0)
	for n in ["House1", "House2", "House3"]:
		house_plates.append(_target(spot(n, Vector3(-38, 0, -32)), PracticeTarget.Kind.PLATE, 0.0))


func _target(at: Vector3, kind: PracticeTarget.Kind, reset := 0.0, hp := 60.0) -> PracticeTarget:
	var t := PracticeTarget.new()
	t.kind = kind
	t.reset_time = reset
	t.health = hp
	place(t, at)
	# Face the start, where you shoot from.
	t.rotation.y = atan2(_home.x - at.x, _home.z - at.z) + PI
	return t


func tick(delta: float) -> void:
	var p := player()
	match step():
		Step.SPRINT:
			sprinted = sprinted or p.stamina < Player.STAMINA_MAX - 1.0
		Step.VAULT:
			vaulted = vaulted or p.vaulting > 0.0
		Step.CROUCH:
			crouched = crouched or (p.crouching and not p.prone)
		Step.PRONE:
			went_prone = went_prone or p.prone
		Step.NEAR_PLATES:
			update_objective(text_for(Step.NEAR_PLATES) + " (%d left)" % plates.filter(func(t: PracticeTarget) -> bool: return not t.is_down).size())
		Step.RELOAD:
			reloaded = reloaded or p.weapon.reloading
		Step.BINOCULARS:
			var flag := spot("Flag", Vector3(-46, 0, -290)) + Vector3.UP * FLAG_TOP
			if p.optic == Player.Optic.BINOCULARS and looking_at(flag, 400.0, 0.12):
				spotted += delta
			else:
				spotted = maxf(spotted - delta, 0.0)
		Step.BANDAGE:
			bandage_started = bandage_started or p.bandaging > 0.0
			bandaged = bandaged or (bandage_started and p.bandaging <= 0.0)
			if not bandage_started and p.bandages <= 0:
				p.bandages = 1
		Step.HOUSE:
			update_objective(text_for(Step.HOUSE).split(".")[0] + ": %d plates left. " % house_plates.filter(func(t: PracticeTarget) -> bool: return not t.is_down).size() \
					+ "Lean %s %s at the doors" % [key("lean_left"), key("lean_right")])
	# Never run dry in training.
	if p.weapon.reserve_ammo < p.weapon.mag_size * 2:
		p.weapon.reserve_ammo = p.weapon.mag_size * 4


func on_objective(s: int) -> void:
	var p := player()
	match s:
		Step.NEAR_PLATES:
			message("Good. Get up and go to the firing line, then shoot.", 3.0)
		Step.GRENADE:
			p.grenades = maxi(p.grenades, 2)
			_grenades_at = p.grenades
		Step.LAUNCHER:
			p.launcher.rockets = maxi(p.launcher.rockets, 2)
		Step.BANDAGE:
			p.health = minf(p.health, 55.0)
			p.bandages = maxi(p.bandages, 1)
			message("Ouch. Bandage it before it gets worse.", 3.0)
		Step.DRONE:
			main.drones_left = maxi(main.drones_left, 2)
			_drones_at = main.drones_left
		Step.HOME:
			message("Well done. Nearly there.", 3.0)


func objective_met(s: int) -> bool:
	var p := player().global_position
	match s:
		Step.MOVE:
			return p.distance_to(spot("Move", Vector3(0, 0, -14))) < 3.0
		Step.SPRINT:
			return sprinted and p.distance_to(spot("Sprint", Vector3(0, 0, -48))) < 4.0
		Step.VAULT:
			return vaulted and p.z < spot("Vault", Vector3(0, 0, -62)).z + 3.0
		Step.CROUCH:
			return crouched
		Step.PRONE:
			return went_prone
		Step.NEAR_PLATES:
			return plates.all(func(t: PracticeTarget) -> bool: return t.is_down)
		Step.AIMED:
			return aimed_hit
		Step.RELOAD:
			return reloaded
		Step.SNIPER:
			return sniper_hit
		Step.BINOCULARS:
			return spotted >= 0.8
		Step.GRENADE:
			return grenade_target.is_down and player().grenades < _grenades_at
		Step.LAUNCHER:
			return launcher_hulk.is_down
		Step.BANDAGE:
			return bandaged
		Step.DRONE:
			return drone_hulk.is_down and main.drones_left < _drones_at
		Step.HOUSE:
			return house_plates.all(func(t: PracticeTarget) -> bool: return t.is_down)
		Step.HOME:
			return p.distance_to(_home) < 6.0
	return false


func objective_position(s: int) -> Variant:
	match s:
		Step.MOVE:
			return spot("Move", Vector3(0, 0, -14))
		Step.SPRINT:
			return spot("Sprint", Vector3(0, 0, -48))
		Step.VAULT:
			return spot("Vault", Vector3(0, 0, -62))
		Step.NEAR_PLATES:
			return spot("FiringLine", Vector3(0, 0, -72))
		Step.AIMED:
			return plate_100.global_position
		Step.SNIPER:
			return plate_250.global_position
		Step.BINOCULARS:
			return spot("Flag", Vector3(-46, 0, -290))
		Step.GRENADE:
			return spot("GrenadeBay", Vector3(24, 0, -72))
		Step.LAUNCHER:
			return launcher_hulk.global_position
		Step.DRONE:
			return drone_hulk.global_position
		Step.HOUSE:
			return spot("HouseDoor", Vector3(-30, 0, -34))
		Step.HOME:
			return _home
	return null
