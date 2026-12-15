class_name Coop
extends RefCounted
## Online co-op state, shared by the co-op lobby and the mission. Uses Godot's
## high-level multiplayer over ENet (free, no accounts): one player hosts,
## the others join by IP address. The host runs the enemies, objectives and
## waves; everyone runs their own soldier and score. GodotSteam can replace
## the ENet peer later without changing the rest.
##
## Static (not an autoload) so the headless tests compile; the multiplayer
## peer itself lives on the SceneTree and survives scene changes.

const DEFAULT_PORT := 24565
const MAX_PLAYERS := 4
## Spawn spots for players 2-4 beside the host, in the host's local space.
const SPAWN_OFFSETS: Array[Vector3] = [Vector3.ZERO, Vector3(-3, 0, 1), Vector3(3, 0, 1), Vector3(-6, 0, 1.5)]

## Set while connected (hosting, or joined and accepted).
static var active := false
static var hosting := false
static var my_name := "Soldier"
## peer id -> {"name": String, "ready": bool, "slot": int, "look": Avatar dict}
static var players := {}
## Chosen by the host when the mission starts.
static var mission_index := 0
static var difficulty := 1
static var game_seed := 0


static func host(tree: SceneTree, port := DEFAULT_PORT) -> Error:
	leave(tree)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	tree.get_multiplayer().multiplayer_peer = peer
	active = true
	hosting = true
	Avatar.ensure_loaded()
	players = {1: {"name": my_name, "ready": true, "slot": 0, "look": Avatar.to_dict()}}
	return OK


## Connects to a host. `active` turns on once the host accepts (the lobby
## calls accepted()).
static func join(tree: SceneTree, address: String, port := DEFAULT_PORT) -> Error:
	leave(tree)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	tree.get_multiplayer().multiplayer_peer = peer
	hosting = false
	return OK


static func accepted() -> void:
	active = true


static func leave(tree: SceneTree) -> void:
	var mp := tree.get_multiplayer()
	if mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		mp.multiplayer_peer.close()
	mp.multiplayer_peer = null
	active = false
	hosting = false
	players = {}


## True on a player who joined someone else's game: they follow the host's
## enemies and objectives instead of running their own.
static func is_client() -> bool:
	return active and not hosting


static func player_name(peer_id: int) -> String:
	return players.get(peer_id, {}).get("name", "Player %d" % peer_id)


## A team mate's avatar as they sent it, kept to known bodies and colours.
static func clean_look(look: Dictionary) -> Dictionary:
	var keep := Avatar.to_dict()
	Avatar.apply_dict({"body": "cole", "uniform": "standard", "armband": "green", "callsign": "Soldier"})
	Avatar.apply_dict(look)
	var out := Avatar.to_dict()
	Avatar.apply_dict(keep)
	return out


static func player_look(peer_id: int) -> Dictionary:
	return players.get(peer_id, {}).get("look", {})


static func clean_name(text: String) -> String:
	var n := text.strip_edges().substr(0, 16)
	return n if n != "" else "Soldier"


## Everyone except the host has said they're ready.
static func all_ready() -> bool:
	for id: int in players:
		if id != 1 and not players[id]["ready"]:
			return false
	return true


## The next free spawn slot for a new player.
static func free_slot() -> int:
	var used := players.values().map(func(p: Dictionary) -> int: return p["slot"])
	for i in MAX_PLAYERS:
		if not i in used:
			return i
	return MAX_PLAYERS - 1


## Host in co-op: show a blast the host just set off on every team mate's
## screen (they see and hear it; the host has already dealt the damage).
static func blast(tree: SceneTree, pos: Vector3, radius: float, damage: float, destruction := 0.0) -> void:
	var sync := _host_sync(tree)
	if sync:
		sync.send_blast(pos, radius, damage, destruction)


## Host in co-op: play a sound ("mortar_whistle", "mg", "main_gun") at `pos`
## for every team mate.
static func sfx(tree: SceneTree, kind: String, pos: Vector3) -> void:
	var sync := _host_sync(tree)
	if sync:
		sync.send_sfx(kind, pos)


static func _host_sync(tree: SceneTree) -> CoopSync:
	if not hosting or tree == null:
		return null
	return CoopSync.find(tree)


## On a joined player, damage to something the host owns (an enemy, a
## vehicle, the truck) goes to the host instead. Returns true when it was
## sent on, so the caller does nothing locally.
static func forward_damage(target: Node, amount: float, source: Node) -> bool:
	if not is_client() or CoopSync.applying or not target.is_inside_tree():
		return false
	var sync := CoopSync.find(target.get_tree())
	if sync == null:
		return false
	return sync.forward_damage(target, amount, source)
