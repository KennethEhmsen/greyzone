class_name AudioBuses
extends RefCounted
## The mixer: Effects (guns, explosions, footsteps, ambience, menu clicks),
## Music and Radio all feed Master, each with its own volume in Settings.
## Sound players that come up on "Master" are moved to "Effects" as they enter
## the tree, so scenes and scripts don't each have to pick a bus.

const EFFECTS := "Effects"
const MUSIC := "Music"
const RADIO := "Radio"


## Creates the Effects and Music buses if they don't exist yet. (Radio makes
## its own bus with the walkie-talkie filter.)
static func ensure() -> void:
	for bus_name in [EFFECTS, MUSIC]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


## Starts moving new sound players from Master to Effects for this tree.
static func hook(tree: SceneTree) -> void:
	ensure()
	if not tree.node_added.is_connected(route):
		tree.node_added.connect(route)


static func route(node: Node) -> void:
	if node is AudioStreamPlayer:
		if (node as AudioStreamPlayer).bus == &"Master":
			(node as AudioStreamPlayer).bus = EFFECTS
	elif node is AudioStreamPlayer3D:
		if (node as AudioStreamPlayer3D).bus == &"Master":
			(node as AudioStreamPlayer3D).bus = EFFECTS
	elif node is AudioStreamPlayer2D:
		if (node as AudioStreamPlayer2D).bus == &"Master":
			(node as AudioStreamPlayer2D).bus = EFFECTS


## Sets a bus's volume from a 0 to 1 slider value.
static func set_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(idx, linear <= 0.001)


static func volume_db(bus_name: String) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	return AudioServer.get_bus_volume_db(idx) if idx != -1 else 0.0
