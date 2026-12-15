class_name Music
extends Node
## Background music on the Music bus. One Music node lives under the tree's
## root, so a track keeps playing across scene changes (menu -> lobby ->
## loading screen) and only crossfades when the wanted track changes.
##
## Menus call Music.play(tree, Music.THEME). A mission calls
## Music.play(tree, Music.NONE) and then Music.pulse(tree) whenever there is
## fighting: the combat track fades in and fades out again after CALM_SECONDS
## without a pulse. Music.duck(tree, true) lowers it under radio messages.

const THEME := "theme"
const COMBAT := "combat"
const NONE := ""
const TRACKS := {
	THEME: "res://assets/audio/music/theme.ogg",
	COMBAT: "res://assets/audio/music/combat.ogg",
}
## Track gain in dB, so the combat bed sits under gunfire and radio.
const GAIN := {THEME: -3.0, COMBAT: -9.0}
const FADE_SECONDS := 2.0
const CALM_SECONDS := 12.0
const DUCK_DB := -7.0
const SILENT_DB := -60.0

static var _instance: Music

var current := NONE
var combat_mode := false
var _since_pulse := 999.0
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _duck := 0.0
var _duck_target := 0.0


## The Music node for this tree, made on first use.
static func get_node_in(tree: SceneTree) -> Music:
	if is_instance_valid(_instance) and not _instance.is_queued_for_deletion():
		return _instance
	var existing := tree.root.get_node_or_null("Music")
	if existing is Music:
		_instance = existing
		return existing
	var m := Music.new()
	_instance = m
	m.name = "Music"
	tree.root.add_child.call_deferred(m)
	# Make it usable right away, before the deferred add lands.
	m._make_players()
	return m


static func play(tree: SceneTree, track: String) -> void:
	var m := get_node_in(tree)
	m.combat_mode = false
	m._switch(track)


## Enter mission mode: silence until there is fighting.
static func mission(tree: SceneTree) -> void:
	var m := get_node_in(tree)
	m.combat_mode = true
	m._since_pulse = 999.0
	m._switch(NONE)


## Something is fighting: bring in (or keep) the combat track.
static func pulse(tree: SceneTree) -> void:
	var m := get_node_in(tree)
	if not m.combat_mode:
		return
	m._since_pulse = 0.0
	if m.current != COMBAT:
		m._switch(COMBAT)


static func duck(tree: SceneTree, on: bool) -> void:
	get_node_in(tree)._duck_target = DUCK_DB if on else 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_players()


func _make_players() -> void:
	if not _players.is_empty():
		return
	AudioBuses.ensure()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = AudioBuses.MUSIC
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)


func _switch(track: String) -> void:
	if track == current:
		return
	current = track
	if track == NONE:
		return  # the playing one fades out in _process
	var stream := load(TRACKS[track]) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_active = 1 - _active
	var p := _players[_active]
	p.stream = stream
	p.volume_db = SILENT_DB
	p.set_meta("track", track)
	if p.is_inside_tree():
		p.play()
	else:
		p.play.call_deferred()   # the Music node joins the root at the end of this frame


func _process(delta: float) -> void:
	if combat_mode and current == COMBAT:
		_since_pulse += delta
		if _since_pulse > CALM_SECONDS:
			current = NONE
	_duck = move_toward(_duck, _duck_target, 20.0 * delta)
	var step := (0.0 - SILENT_DB) / FADE_SECONDS * delta
	for i in _players.size():
		var p := _players[i]
		if not p.playing:
			continue
		var wanted := SILENT_DB
		if i == _active and current != NONE and p.get_meta("track", "") == current:
			wanted = GAIN.get(current, 0.0) + _duck
		var base := p.volume_db
		if base < wanted:
			p.volume_db = minf(base + step, wanted)
		else:
			p.volume_db = maxf(base - step, wanted)
		if p.volume_db <= SILENT_DB + 0.1 and wanted <= SILENT_DB:
			p.stop()


## Loudness of the track that is meant to be heard, for tests.
func audible_track() -> String:
	var p := _players[_active] if not _players.is_empty() else null
	if p and p.playing and current != NONE and p.get_meta("track", "") == current:
		return current
	return NONE
