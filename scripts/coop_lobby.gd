class_name CoopLobby
extends Control
## The online co-op lobby. Host a game or join one by IP address, see who's
## in and whether they're ready, and (the host) pick the mission and
## difficulty and start. Up to four players. The host needs UDP port 24565
## open (or forwarded on the router) for players outside the local network.
## Lives at /root/CoopLobby on every machine so the RPCs find each other.

const SCENE := "res://scenes/coop_lobby.tscn"
const GAME_SCENE := "res://scenes/main.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const SETTINGS_PATH := "user://coop.cfg"

var _connect_box: VBoxContainer
var _room_box: VBoxContainer
var _name_edit: LineEdit
var _address_edit: LineEdit
var _port_edit: LineEdit
var _status: Label
var _player_list: VBoxContainer
var _ready_button: Button
var _mission: OptionButton
var _difficulty: OptionButton
var _start: Button
var _mission_indices: Array[int] = []   ## option index -> MissionCatalog index


func _ready() -> void:
	name = "CoopLobby"
	GameSettings.ensure_loaded()
	Music.play(get_tree(), Music.THEME)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_show_room(Coop.active)
	if Coop.active:
		# Back from a mission: still connected.
		for id: int in Coop.players:
			if id != 1:
				Coop.players[id]["ready"] = false
		_refresh()


func _exit_tree() -> void:
	for sig: Signal in [multiplayer.peer_connected, multiplayer.peer_disconnected, multiplayer.connected_to_server, multiplayer.connection_failed, multiplayer.server_disconnected]:
		for c: Dictionary in sig.get_connections():
			if c["callable"].get_object() == self:
				sig.disconnect(c["callable"])


# --- actions ------------------------------------------------------------------

func host_game() -> Error:
	Coop.my_name = Coop.clean_name(_name_edit.text)
	Avatar.callsign = Coop.my_name
	Avatar.save()
	_save_fields()
	var err := Coop.host(get_tree(), _port())
	if err != OK:
		_status.text = "Couldn't host on port %d (error %d). Is another game using it?" % [_port(), err]
		return err
	_status.text = "Hosting on port %d. Friends join with your IP address." % _port()
	_show_room(true)
	_refresh()
	return OK


func join_game() -> Error:
	Coop.my_name = Coop.clean_name(_name_edit.text)
	Avatar.callsign = Coop.my_name
	Avatar.save()
	_save_fields()
	var err := Coop.join(get_tree(), _address_edit.text.strip_edges(), _port())
	if err != OK:
		_status.text = "Couldn't connect (error %d)" % err
		return err
	_status.text = "Connecting to %s:%d..." % [_address_edit.text.strip_edges(), _port()]
	return OK


func leave() -> void:
	Coop.leave(get_tree())
	_show_room(false)
	_status.text = "Left the game"


func toggle_ready() -> void:
	if Coop.is_client():
		var me: Dictionary = Coop.players.get(multiplayer.get_unique_id(), {})
		_set_ready.rpc_id(1, not me.get("ready", false))


## Host: everyone into the mission.
func start_mission() -> bool:
	if not Coop.hosting or not Coop.all_ready() or _mission_indices.is_empty():
		return false
	_begin.rpc(_mission_indices[_mission.selected], _difficulty.selected, randi())
	return true


func back_to_menu() -> void:
	Coop.leave(get_tree())
	get_tree().change_scene_to_file(MENU_SCENE)


# --- network ------------------------------------------------------------------

func _on_connected() -> void:
	_register.rpc_id(1, Coop.my_name, Avatar.to_dict())


func _on_connection_failed() -> void:
	Coop.leave(get_tree())
	_status.text = "Couldn't reach the host. Check the address, and that port %d is open on their side." % _port()


func _on_server_disconnected() -> void:
	Coop.leave(get_tree())
	_show_room(false)
	_status.text = "The host closed the game"


func _on_peer_connected(_id: int) -> void:
	pass   # they register with their name next


func _on_peer_disconnected(id: int) -> void:
	if Coop.hosting and Coop.players.erase(id):
		_sync_players.rpc(Coop.players)
		_refresh()


## Client -> host: here's my name.
@rpc("any_peer", "call_remote", "reliable")
func _register(player_name: String, look: Dictionary = {}) -> void:
	if not Coop.hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	Coop.players[id] = {"name": Coop.clean_name(player_name), "ready": false, "slot": Coop.free_slot(), "look": Coop.clean_look(look)}
	_sync_players.rpc(Coop.players)
	_refresh()


## Host -> everyone: who's in.
@rpc("authority", "call_remote", "reliable")
func _sync_players(list: Dictionary) -> void:
	var was_active := Coop.active
	Coop.players = list
	Coop.accepted()
	if not was_active:
		_status.text = "Joined. Press Ready when you are."
		_show_room(true)
	_refresh()


@rpc("any_peer", "call_remote", "reliable")
func _set_ready(on: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if Coop.hosting and Coop.players.has(id):
		Coop.players[id]["ready"] = on
		_sync_players.rpc(Coop.players)
		_refresh()


@rpc("authority", "call_local", "reliable")
func _begin(mission_index: int, difficulty: int, game_seed: int) -> void:
	Coop.mission_index = mission_index
	Coop.difficulty = difficulty
	Coop.game_seed = game_seed
	Main.training = false
	get_tree().change_scene_to_file(GAME_SCENE)


# --- UI -------------------------------------------------------------------------

func _refresh() -> void:
	for c in _player_list.get_children():
		c.queue_free()
	var ids := Coop.players.keys()
	ids.sort()
	for id: int in ids:
		var p: Dictionary = Coop.players[id]
		var l := Label.new()
		var tag := "host" if id == 1 else ("READY" if p["ready"] else "not ready")
		l.text = "%s%s   %s" % [p["name"], "  (you)" if id == multiplayer.get_unique_id() else "", tag]
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if id == 1 or p["ready"] else Color(0.85, 0.85, 0.8))
		_player_list.add_child(l)
	var me: Dictionary = Coop.players.get(multiplayer.get_unique_id(), {})
	_ready_button.visible = Coop.is_client()
	_ready_button.text = "Not ready" if me.get("ready", false) else "Ready"
	_mission.disabled = not Coop.hosting
	_difficulty.disabled = not Coop.hosting
	_start.visible = Coop.hosting
	_start.disabled = not Coop.all_ready() or _mission_indices.is_empty()
	_start.text = "START MISSION" if Coop.all_ready() else "Waiting for players to be ready"


func _show_room(on: bool) -> void:
	_connect_box.visible = not on
	_room_box.visible = on
	if on:
		_refresh()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.11, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(640, 0)
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	var heading := Label.new()
	heading.text = "CO-OP"
	heading.add_theme_font_size_override("font_size", 44)
	col.add_child(heading)

	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	_connect_box = VBoxContainer.new()
	_connect_box.add_theme_constant_override("separation", 10)
	col.add_child(_connect_box)
	Avatar.ensure_loaded()
	_name_edit = _field(_connect_box, "Your name", Avatar.callsign if Avatar.callsign != "Soldier" else cfg.get_value("coop", "name", Coop.my_name))
	_address_edit = _field(_connect_box, "Host address", cfg.get_value("coop", "address", "127.0.0.1"))
	_port_edit = _field(_connect_box, "Port", str(cfg.get_value("coop", "port", Coop.DEFAULT_PORT)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_connect_box.add_child(row)
	_button(row, "Host game", func() -> void: host_game()).grab_focus.call_deferred()
	_button(row, "Join game", func() -> void: join_game())

	_room_box = VBoxContainer.new()
	_room_box.add_theme_constant_override("separation", 10)
	col.add_child(_room_box)
	var players_heading := Label.new()
	players_heading.text = "PLAYERS (up to %d)" % Coop.MAX_PLAYERS
	_room_box.add_child(players_heading)
	_player_list = VBoxContainer.new()
	_room_box.add_child(_player_list)
	_mission = _option(_room_box, "Mission")
	for i in MissionCatalog.count():
		var m := MissionCatalog.mission(i)
		if m["coop"] and ScoreBoard.is_unlocked(i) and MissionCatalog.is_available(i):
			_mission.add_item("%02d  %s" % [m["number"], m["name"]])
			_mission_indices.append(i)
	_difficulty = _option(_room_box, "Difficulty")
	for n in GameSettings.DIFFICULTY_NAMES:
		_difficulty.add_item(n)
	_difficulty.select(GameSettings.difficulty)
	var room_row := HBoxContainer.new()
	room_row.add_theme_constant_override("separation", 12)
	_room_box.add_child(room_row)
	_ready_button = _button(room_row, "Ready", toggle_ready)
	_start = _button(room_row, "START MISSION", func() -> void: start_mission())
	_start.custom_minimum_size.x = 320
	_button(room_row, "Leave", leave)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(0.75, 0.78, 0.7))
	_status.text = "Host a game, or join a friend's with their IP address. The host needs UDP port %d open." % Coop.DEFAULT_PORT
	col.add_child(_status)
	_button(col, "Back", back_to_menu)


func _port() -> int:
	var p := int(_port_edit.text)
	return p if p > 0 and p < 65536 else Coop.DEFAULT_PORT


func _save_fields() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("coop", "name", Coop.my_name)
	cfg.set_value("coop", "address", _address_edit.text.strip_edges())
	cfg.set_value("coop", "port", _port())
	cfg.save(SETTINGS_PATH)


func _field(parent: Container, label: String, value: String) -> LineEdit:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 160
	row.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(e)
	return e


func _option(parent: Container, label: String) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 160
	row.add_child(l)
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(o)
	return o


func _button(parent: Container, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(180, 48)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(action)
	parent.add_child(b)
	Sounds.hook_button(b)
	return b
