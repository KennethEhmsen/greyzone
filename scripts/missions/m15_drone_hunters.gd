extends MissionScript
## Mission 15, "Drone Hunters": three enemy drone teams hide in the woods
## north of the river, each with a radio mast, an operator and a guard. They
## keep sending drones at you while they're up. Your direction finder picks
## up their control signal: the compass and map show the bearing to the
## nearest one, vague far away and sharper as you close in. A team is out
## when its mast is wrecked or its operator is dead.

const TEAMS := [Vector3(-120, 1.0, -110), Vector3(110, 1.0, -95), Vector3(-105, 1.0, -230)]
const NAMES := ["west woods", "east woods", "far north-west"]

var masts: Array[SignalMast] = []
var _drone_timer := 20.0
var _last_left := 3
var _jitter := Vector3.ZERO
var _jitter_timer := 0.0


func setup(_m: Main) -> void:
	objectives = ["Find and destroy the drone teams (0/3): follow the signal on your compass", "Fall back to the bridge"]
	farmland_civilians = false
	enemy_drones = false   # they come from the teams instead
	player_start = Vector3(30, 1.0, -10)
	intro_line = "m15_start"
	radio_lines = {
		"m15_start": "Wolf Two, Anvil. Three drone teams are working from the woods across the river. Your finder has their signal. Track them down.",
		"m15_team": "Signal gone. One less drone team.",
		"m15_done": "All three are off the air. Come back to the bridge.",
		"m15_home": "Skies are quiet. Nice work, Wolf Two. Anvil out.",
	}
	outro_line = "m15_home"


func start() -> void:
	var teams := numbered("Team", [])
	if teams.is_empty():
		teams.assign(TEAMS)
	for i in teams.size():
		var at: Vector3 = teams[i]
		var mast := place(SignalMast.new(), ground(at)) as SignalMast
		masts.append(mast)
		enemy(at + Vector3(1.5, 0, 1.0), Enemy.Role.RIFLEMAN, "operator_%d" % i, 0.0)
		enemy(at + Vector3(-5, 0, 4), Enemy.Role.RIFLEMAN, "team_%d" % i, PI)
		enemy(at + Vector3(6, 0, -3), Enemy.Role.MACHINE_GUNNER if i == 2 else Enemy.Role.RIFLEMAN, "team_%d" % i, PI)
	# Patrols in between.
	for p in numbered("Patrol", [Vector3(-40, 1, -130), Vector3(-30, 1, -124), Vector3(60, 2, -170), Vector3(70, 2, -160), Vector3(0, 1, -95)]):
		enemy(p, Enemy.Role.RIFLEMAN, "patrol", 0.0)
	# North-bank guard on the bridge.
	var nz := river_z(bridge_x()) - 25.0
	enemy(Vector3(bridge_x() - 6, 0.5, nz), Enemy.Role.RIFLEMAN, "guard", 0.0)


func team_out(i: int) -> bool:
	return masts[i].is_destroyed or alive("operator_%d" % i).is_empty()


func teams_left() -> int:
	var n := 0
	for i in masts.size():
		if not team_out(i):
			n += 1
	return n


func tick(delta: float) -> void:
	var left := teams_left()
	if left < _last_left:
		_last_left = left
		say("m15_team")
		message("Drone team destroyed (%d/3)" % (3 - left), 2.5)
		if step() == 0:
			update_objective("Find and destroy the drone teams (%d/3): follow the signal on your compass" % (3 - left))
	if left == 0:
		return
	_drone_timer -= delta
	if _drone_timer <= 0.0:
		# Fewer teams, fewer drones.
		_drone_timer = randf_range(22.0, 34.0) * (1.0 + (3 - left) * 0.5)
		var from := _team_positions().pick_random() as Vector3
		main.spawn_enemy_drone(from + Vector3(0, 25, 0))
		say("drone_warning")
	_jitter_timer -= delta
	if _jitter_timer <= 0.0:
		_jitter_timer = 2.0
		_jitter = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))


func _team_positions() -> Array:
	var out := []
	for i in masts.size():
		if not team_out(i):
			out.append(masts[i].global_position)
	return out


## The direction finder: points at the nearest live team, off by up to a
## third of the distance far out, spot on within 25 m.
func signal_fix() -> Variant:
	var best: Variant = null
	var best_d := INF
	for p: Vector3 in _team_positions():
		var d := p.distance_to(player().global_position)
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return null
	var err := clampf((best_d - 25.0) / 3.0, 0.0, 60.0)
	return (best as Vector3) + _jitter * err


func objective_met(s: int) -> bool:
	if s == 0:
		return teams_left() == 0
	return any_player(func(p: Vector3) -> bool: return Vector2(p.x - bridge_x(), p.z - river_z(bridge_x())).length() < 30.0)


func on_objective(s: int) -> void:
	if s == 1:
		say("m15_done")


func objective_position(s: int) -> Variant:
	if s == 0:
		return signal_fix()
	return Vector3(bridge_x(), 0, river_z(bridge_x()))
