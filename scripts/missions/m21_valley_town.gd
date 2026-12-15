extends MissionScript
## Mission 21, "Valley Town": into the mountains. The market town on the
## valley floor is held, and two observation posts on the lower slopes look
## straight down into its streets: while either is manned, their mortars up
## the valley find you wherever you are. Climb the goat paths and knock out
## both posts, then clear the town hall and the hotel on the square, and
## hold the square when they come back down the valley with an IFV.

const SQUARE := Vector3(0, 0, -225)
const MORTAR_EVERY := Vector2(28.0, 40.0)

var square := SQUARE
var _mortar_in := 35.0
var _counter_sent := false


func setup(_m: Main) -> void:
	objectives = ["Knock out the observation posts on the slopes (0/2)", "Clear the town hall and the hotel (0/2)", "Hold the square against the counter-attack"]
	farmland_civilians = false
	intro_line = "m21_start"
	radio_lines = {
		"m21_start": "Wolf Two, Anvil. Welcome to the Greyspine. Two observation posts on the slopes are calling mortars down on that valley. Kill them first, or you'll never get across the square.",
		"m21_post": "Observation post is down.",
		"m21_posts": "Both posts are out. Their mortars are blind. Take the square.",
		"m21_counter": "Movement up the valley! Infantry and an IFV coming down the road. Hold the square!",
		"m21_home": "Valley Town is ours. The road into the mountains is open. Anvil out.",
	}
	outro_line = "m21_home"
	armour_total = 1


func start() -> void:
	square = spot("Square", SQUARE)
	city_civilians()
	# The posts: riflemen behind sandbags, a sniper in the west, an MG in the east.
	for p in [spot("OPWest1", Vector3(-190, 20, -202)), spot("OPWest2", Vector3(-185, 20, -198))]:
		enemy(p, Enemy.Role.RIFLEMAN, "opw", -PI / 2.0)
	enemy(spot("OPWestSniper", Vector3(-188, 20, -197)), Enemy.Role.SNIPER, "opw", -PI / 2.0)
	for p in [spot("OPEast1", Vector3(188, 20, -264)), spot("OPEast2", Vector3(183, 20, -260))]:
		enemy(p, Enemy.Role.RIFLEMAN, "ope", PI / 2.0)
	enemy(spot("OPEastMG", Vector3(185, 20, -259)), Enemy.Role.MACHINE_GUNNER, "ope", PI / 2.0)
	garrison(building("TownHall"), "hall", 1, 1)
	garrison(building("Hotel"), "hotel", 1, 2)
	for p in numbered("Street", [Vector3(-14, 0.1, -168), Vector3(16, 0.1, -284)]):
		enemy(p, Enemy.Role.RIFLEMAN, "street", PI)
	var a := spot("Patrol1", Vector3(0, 0.1, -130))
	var b := spot("Patrol2", Vector3(0, 0.1, -300))
	enemy(a, Enemy.Role.RIFLEMAN, "street", PI, [a, b] as Array[Vector3])
	enemy(a + Vector3(2, 0, 1), Enemy.Role.RIFLEMAN, "street", PI, [a, b] as Array[Vector3])
	# The mortar crew up the valley (out of reach until the end).
	var m := spot("Mortars", Vector3(30, 0.1, -470))
	for k in 2:
		place(MortarPit.new(), m + Vector3(k * 8 - 4, 0, 0))
		enemy(m + Vector3(k * 8 - 4, 0.1, 4), Enemy.Role.RIFLEMAN, "mortars", PI)


func posts_down() -> int:
	return int(alive("opw").is_empty()) + int(alive("ope").is_empty())


func buildings_clear() -> int:
	return int(alive("hall").is_empty()) + int(alive("hotel").is_empty())


func tick(delta: float) -> void:
	match step():
		0:
			update_objective("Knock out the observation posts on the slopes (%d/2)" % posts_down())
			# While a post can see you, their mortars can hit you.
			_mortar_in -= delta
			if _mortar_in <= 0.0:
				_mortar_in = randf_range(MORTAR_EVERY.x, MORTAR_EVERY.y)
				var target := nearest_player(square) + Vector3(randf_range(-22, 22), 0, randf_range(-22, 22))
				MortarBarrage.fire_on(main, ground(target), 4, 14.0)
				message("Incoming mortars!", 2.0)
		1:
			update_objective("Clear the town hall and the hotel (%d/2)" % buildings_clear())


func objective_met(s: int) -> bool:
	match s:
		0:
			return posts_down() == 2
		1:
			return buildings_clear() == 2
		_:
			return _counter_sent and alive("counter").is_empty() and main.armour_destroyed >= armour_total


func on_objective(s: int) -> void:
	if s == 1:
		say("m21_posts")
	elif s == 2 and not _counter_sent:
		_counter_sent = true
		say("m21_counter")
		message("Counter-attack down the valley!", 3.0)
		var from := spot("CounterFrom", Vector3(0, 0.1, -430))
		for i in 8:
			var role := Enemy.Role.MACHINE_GUNNER if i == 0 else Enemy.Role.RIFLEMAN
			var e := enemy(from + Vector3(randf_range(-25, 25), 0, randf_range(-8, 8)), role, "counter", 0.0)
			e.assault_point = square + Vector3(randf_range(-12, 12), 0, randf_range(-10, 10))
		var ifv := armour(ArmouredVehicle.Kind.IFV, ground(from + Vector3(0, 0, 10)), 0.0)
		ifv.advance_to = square + Vector3(0, 0, -40)


func objective_position(s: int) -> Variant:
	match s:
		0:
			var e: Variant = nearest_enemy("opw") if not alive("opw").is_empty() else null
			var f: Variant = nearest_enemy("ope") if not alive("ope").is_empty() else null
			if e != null and f != null:
				var p := player().global_position
				return e if p.distance_to(e) < p.distance_to(f) else f
			return e if e != null else f
		1:
			var h: Variant = nearest_enemy("hall")
			return h if h != null else nearest_enemy("hotel")
		_:
			var c: Variant = nearest_enemy("counter")
			return c if c != null else square
