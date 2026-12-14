class_name CoopSync
extends Node
## Keeps a co-op mission in step. Lives at /root/Main/CoopSync on every
## machine, so the RPCs find each other.
##
## Host: runs the enemies, vehicles, objectives and waves, sends their
## positions ten times a second, applies team mates' hits on enemies, and
## tells each player when they killed something.
## Everyone: sends their own soldier's position, shows team mates as
## RemoteSoldiers, and shares their score at the end.
##
## Things the host owns are numbered in the order they're created (the same
## on every machine: the start of the mission runs the same code, and waves
## are started from the same random seed), so a number names the same enemy
## everywhere.

const STATE_RATE := 0.1     ## seconds between enemy updates from the host
const PLAYER_RATE := 1.0 / 15.0
const DOWN_TIME := 8.0      ## seconds before a downed player is back at the checkpoint

## True while applying something the host said, so it isn't sent back.
static var applying := false

var main: Main
var net_nodes: Array[Node] = []
var remotes := {}            ## peer id -> RemoteSoldier
var team_scores := {}        ## peer id -> {"name", "score": Dictionary}
var _state_timer := 0.0
var _player_timer := 0.0
var _ready_peers := {}       ## peers whose mission has loaded (only they get updates)
var _proxy: Node3D           ## stands in for "a player's explosive" when applying a kill


static func find(tree: SceneTree) -> CoopSync:
	var scene := tree.current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("CoopSync") as CoopSync


func _ready() -> void:
	name = "CoopSync"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_proxy = Node3D.new()
	_proxy.add_to_group("player_drone")
	_proxy.add_to_group("player_rocket")
	add_child(_proxy)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.server_disconnected.connect(_on_host_left)
	_hello.rpc(false)


## Numbers something the host owns. Call in the same order on every machine.
func register(node: Node) -> int:
	net_nodes.append(node)
	var id := net_nodes.size() - 1
	node.set_meta("net_id", id)
	if Coop.is_client():
		if node is Enemy:
			(node as Enemy).puppet = true
		elif node is ArmouredVehicle:
			node.set_physics_process(false)
	elif node is Enemy:
		(node as Enemy).shot.connect(_on_enemy_shot.bind(id))
	return id


func _node(id: int) -> Node:
	if id < 0 or id >= net_nodes.size() or not is_instance_valid(net_nodes[id]):
		return null
	return net_nodes[id]


func _process(delta: float) -> void:
	if main == null or main.player == null or not Coop.active:
		return
	_player_timer -= delta
	if _player_timer <= 0.0:
		_player_timer = PLAYER_RATE
		var p := main.player
		for peer: int in _ready_peers:
			_player_state.rpc_id(peer, p.global_position, p.rotation.y, p.crouching or p.prone, p.is_dead)
	if multiplayer.is_server():
		_state_timer -= delta
		if _state_timer <= 0.0:
			_state_timer = STATE_RATE
			_send_states()


# --- host -> clients: the world --------------------------------------------------

func _send_states() -> void:
	var data := PackedFloat32Array()
	for i in net_nodes.size():
		var n := _node(i)
		if not (n is Node3D):
			continue
		if (n is Enemy and (n as Enemy).state == Enemy.State.DEAD) or (n is ArmouredVehicle and (n as ArmouredVehicle).dead):
			continue
		var n3 := n as Node3D
		var crouch := 1.0 if (n is Enemy and (n as Enemy).crouching) else 0.0
		data.append_array([i, n3.global_position.x, n3.global_position.y, n3.global_position.z, n3.global_rotation.y, crouch])
	for peer: int in _ready_peers:
		_states.rpc_id(peer, data)


@rpc("authority", "call_remote", "unreliable_ordered")
func _states(data: PackedFloat32Array) -> void:
	for k in range(0, data.size(), 6):
		var n := _node(int(data[k]))
		var pos := Vector3(data[k + 1], data[k + 2], data[k + 3])
		if n is Enemy:
			(n as Enemy).net_update(pos, data[k + 4], data[k + 5] > 0.5)
		elif n is Node3D:
			(n as Node3D).global_position = pos
			(n as Node3D).global_rotation.y = data[k + 4]


func _on_enemy_shot(id: int) -> void:
	for peer: int in _ready_peers:
		_enemy_fired.rpc_id(peer, id)


@rpc("authority", "call_remote", "unreliable")
func _enemy_fired(id: int) -> void:
	var n := _node(id)
	if n is Enemy:
		(n as Enemy).puppet_fire()


## Host: an enemy, vehicle or the truck is done for; the same happens everywhere.
func node_destroyed(node: Node) -> void:
	if not multiplayer.is_server() or not node.has_meta("net_id"):
		return
	for peer: int in _ready_peers:
		_destroyed.rpc_id(peer, int(node.get_meta("net_id")))


@rpc("authority", "call_remote", "reliable")
func _destroyed(id: int) -> void:
	var n := _node(id)
	if n == null:
		return
	applying = true
	n.call("damage", 1.0e9, _proxy)
	applying = false


## Host: start the next wave from a seed, so every machine spawns the same.
func start_wave() -> void:
	var wave_seed := randi()
	for peer: int in _ready_peers:
		_wave.rpc_id(peer, wave_seed)
	_wave(wave_seed)


@rpc("authority", "call_remote", "reliable")
func _wave(wave_seed: int) -> void:
	seed(wave_seed)
	main.send_wave()


## Host: the mission moved on.
func objective_reached(index: int) -> void:
	if multiplayer.is_server():
		for peer: int in _ready_peers:
			_objective.rpc_id(peer, index)


@rpc("authority", "call_remote", "reliable")
func _objective(index: int) -> void:
	while not main.mission.done and main.mission.index < index:
		main.mission.advance()


## Host: the mission is over for everyone.
func end_round(title: String) -> void:
	if multiplayer.is_server():
		for peer: int in _ready_peers:
			_end_round.rpc_id(peer, title)


@rpc("authority", "call_remote", "reliable")
func _end_round(title: String) -> void:
	main.end_round(title)


# --- clients -> host: hits and failures ---------------------------------------

## Client: send a hit on a host-owned thing to the host.
func forward_damage(target: Node, amount: float, source: Node) -> bool:
	if not target.has_meta("net_id"):
		return false
	var kind := ""
	if source:
		if source.is_in_group("player_drone"):
			kind = "drone"
		elif source.is_in_group("player_rocket") or source is Rocket:
			kind = "rocket"
	var head := target is Enemy and (target as Enemy).last_hit_head
	if target is Enemy:
		(target as Enemy).last_hit_head = false
	_hit.rpc_id(1, int(target.get_meta("net_id")), amount, head, kind)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _hit(id: int, amount: float, head: bool, kind: String) -> void:
	var n := _node(id)
	var from := multiplayer.get_remote_sender_id()
	var shooter: Node = remotes.get(from)
	if n == null or shooter == null:
		return
	if kind != "":
		shooter.add_to_group("player_drone" if kind == "drone" else "player_rocket")
	if n is Enemy:
		(n as Enemy).last_hit_head = head
	n.call("damage", amount, shooter)
	shooter.remove_from_group("player_drone")
	shooter.remove_from_group("player_rocket")


## Host: tell a team mate they got a kill.
func award_kill(peer: int, headshot: bool, specialist: bool) -> void:
	_award_kill.rpc_id(peer, headshot, specialist)


@rpc("authority", "call_remote", "reliable")
func _award_kill(headshot: bool, specialist: bool) -> void:
	main.score.add_kill(headshot, specialist)


## Client: something here should end the mission for everyone (a civilian hit).
func report_failure(title: String) -> void:
	_failure.rpc_id(1, title)


@rpc("any_peer", "call_remote", "reliable")
func _failure(title: String) -> void:
	main.end_round(title)


# --- everyone: team mates ------------------------------------------------------

## "My mission has loaded": sent to everyone on arrival; those already in
## the mission answer, so both sides know to send each other updates.
@rpc("any_peer", "call_remote", "reliable")
func _hello(is_answer: bool) -> void:
	var from := multiplayer.get_remote_sender_id()
	_ready_peers[from] = true
	if not is_answer:
		_hello.rpc_id(from, true)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _player_state(pos: Vector3, yaw: float, crouched: bool, dead: bool) -> void:
	var from := multiplayer.get_remote_sender_id()
	var r: RemoteSoldier = remotes.get(from)
	if r == null:
		r = RemoteSoldier.new()
		r.peer_id = from
		r.callsign = Coop.player_name(from)
		r.name = "Remote%d" % from
		main.add_child(r)
		remotes[from] = r
	r.apply_state(pos, yaw, crouched, dead)


## The local soldier fired: team mates hear and see it.
func local_fired() -> void:
	for peer: int in _ready_peers:
		_remote_fired.rpc_id(peer)


@rpc("any_peer", "call_remote", "unreliable")
func _remote_fired() -> void:
	var r: RemoteSoldier = remotes.get(multiplayer.get_remote_sender_id())
	if r:
		r.play_shot()


## Host: an enemy hit a team mate; pass it to their game.
func hurt_remote(r: RemoteSoldier, amount: float, source: Node) -> void:
	var src := int(source.get_meta("net_id")) if source and source.has_meta("net_id") else -1
	_hurt.rpc_id(r.peer_id, amount, src)


@rpc("authority", "call_remote", "reliable")
func _hurt(amount: float, source_id: int) -> void:
	main.player.damage(amount, _node(source_id))


## Everyone: my score for the results screen.
func share_score(score: Score) -> void:
	_store_score(multiplayer.get_unique_id(), Coop.my_name, score.to_dict())
	for peer: int in _ready_peers:
		_score.rpc_id(peer, Coop.my_name, score.to_dict())


@rpc("any_peer", "call_remote", "reliable")
func _score(player_name: String, data: Dictionary) -> void:
	_store_score(multiplayer.get_remote_sender_id(), player_name, data)


func _store_score(peer: int, player_name: String, data: Dictionary) -> void:
	team_scores[peer] = {"name": player_name, "score": data}
	main.refresh_end_screen()


## The team's scores, best first, for the results screen.
func team_text() -> String:
	if team_scores.is_empty():
		return ""
	var rows := team_scores.values()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Score.from_dict(a["score"]).total() > Score.from_dict(b["score"]).total())
	var parts := PackedStringArray()
	var team_total := 0
	for r: Dictionary in rows:
		var s := Score.from_dict(r["score"])
		team_total += s.total()
		parts.append("%s %d (%s)" % [r["name"], s.total(), s.rank()])
	return "TEAM %d:   %s" % [team_total, "   ".join(parts)]


func _on_peer_left(id: int) -> void:
	_ready_peers.erase(id)
	Coop.players.erase(id)
	var r: RemoteSoldier = remotes.get(id)
	if r:
		r.queue_free()
		remotes.erase(id)
		main.hud.show_message("%s left the game" % r.callsign, 3.0)


func _on_host_left() -> void:
	Coop.leave(get_tree())
	main.hud.show_message("Lost connection to the host", 3.0)
	get_tree().create_timer(2.0, true).timeout.connect(main.quit_to_menu)
