class_name Radio
extends Node
## Radio traffic from command ("Anvil") to you ("Wolf Two"). Each message
## opens with a squelch, plays its voice line over static through a radio
## filter, shows a subtitle, then closes with a squelch.
##
## Voice lines live in assets/audio/radio/<id>.wav (or .ogg/.mp3). A message
## without a voice file still shows its subtitle and plays the squelches, so
## you can add lines in text first and record them later.

signal message_started(id: String, text: String)
signal message_finished(id: String)

const BUS := "Radio"
const VOICE_DIR := "res://assets/audio/radio/"
const LINES := {
	"start": "Wolf Two, this is Anvil. Move up to the tree line. Over.",
	"truck": "Wolf Two, enemy supply truck in the village. Hit it with a drone. Over.",
	"truck_hit": "Good hit, good hit. The truck is burning. Clear the village. Over.",
	"village_clear": "Village is clear. Fall back to the trench, Wolf Two.",
	"home": "Wolf Two, you are home. Good work. Anvil out.",
	"drone_warning": "Drone in the air, north! Get under cover!",
	"contact": "Contact front! Enemy in the village!",
	"hit": "Wolf Two, you are hit. Get your head down!",
}
## Seconds a message stays up when it has no voice file.
const TEXT_ONLY_SECONDS := 3.5
const MAX_QUEUE := 3

## Extra lines for the current mission (id -> subtitle), set by its MissionScript.
var custom := {}
var _queue: Array[String] = []
var _busy := false
var _voice: AudioStreamPlayer
var _static: AudioStreamPlayer
var _current := ""


func _ready() -> void:
	_ensure_bus()
	_voice = AudioStreamPlayer.new()
	_voice.bus = BUS
	_voice.volume_db = 2.0
	add_child(_voice)
	_static = AudioStreamPlayer.new()
	_static.stream = Sounds.looped(Sounds.RADIO_STATIC)
	_static.volume_db = -24.0
	_static.bus = BUS
	add_child(_static)


## Queues a message by its id in LINES. Repeats of the message already
## playing or waiting are dropped, and so is anything past a short queue.
func say(id: String) -> void:
	if not (LINES.has(id) or custom.has(id)) or id == _current or id in _queue or _queue.size() >= MAX_QUEUE:
		return
	_queue.append(id)
	if not _busy:
		_play_next()


func is_busy() -> bool:
	return _busy


func current() -> String:
	return _current


## Whether the line's text goes on screen: always when subtitles are on, and
## for lines with no recorded voice (so text-only lines are never lost).
static func shows_subtitle(id: String) -> bool:
	return GameSettings.subtitles or voice_for(id) == null


static func voice_for(id: String) -> AudioStream:
	for ext in ["wav", "ogg", "mp3"]:
		var path := "%s%s.%s" % [VOICE_DIR, id, ext]
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _play_next() -> void:
	if _queue.is_empty():
		_busy = false
		_current = ""
		return
	_busy = true
	_current = _queue.pop_front()
	var text: String = LINES[_current] if LINES.has(_current) else custom[_current]
	message_started.emit(_current, text)
	Sounds.play_2d(self, Sounds.RADIO_ON, -8.0, 0.0)
	_static.play()
	await get_tree().create_timer(0.15, false).timeout
	var voice := voice_for(_current)
	var length := TEXT_ONLY_SECONDS
	if voice:
		_voice.stream = voice
		_voice.play()
		length = voice.get_length()
	await get_tree().create_timer(length + 0.1, false).timeout
	_static.stop()
	Sounds.play_2d(self, Sounds.RADIO_OFF, -10.0, 0.0)
	message_finished.emit(_current)
	await get_tree().create_timer(0.6, false).timeout
	_play_next()


## A bus that makes any voice sound like it's coming over a handheld radio:
## thin, band-limited and a little overdriven.
static func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, BUS)
	AudioServer.set_bus_send(idx, "Master")
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 450.0
	AudioServer.add_bus_effect(idx, hp)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 3200.0
	AudioServer.add_bus_effect(idx, lp)
	var dist := AudioEffectDistortion.new()
	dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
	dist.drive = 0.35
	dist.post_gain = -4.0
	AudioServer.add_bus_effect(idx, dist)
