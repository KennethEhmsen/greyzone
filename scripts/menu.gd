extends Control
## Main menu over the backdrop: Continue (next unfinished mission), the
## campaign lobby, the co-op lobby, the scoreboard, settings, credits and quit
## (with a confirm).

const GAME_SCENE := "res://scenes/main.tscn"
const LOBBY_SCENE := "res://scenes/lobby.tscn"

var _buttons: VBoxContainer
var _settings: SettingsPanel
var _credits: Credits
var _settings_button: Button
var _credits_button: Button
var _extras_button: Button
var _extras: VBoxContainer
var _scoreboard: ScoreBoardPanel
var _scoreboard_button: Button
var _header: Array[Control] = []   # logo, version and gap: hidden behind Settings and Credits


const TRAINING_OFFERED := "training_offered"


func _ready() -> void:
	GameSettings.ensure_loaded()
	Music.play(get_tree(), Music.THEME)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	add_child(MenuBackdrop.new())

	# The menu sits on the left, over the dark side of the backdrop.
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 110)
	margin.add_theme_constant_override("margin_top", 90)
	margin.add_theme_constant_override("margin_bottom", 60)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)

	var logo := UiTheme.logo(520.0)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(logo)
	var sub := Label.new()
	sub.name = "Version"
	sub.text = "%s  v%s" % ["Demo" if Campaign.is_demo() else "Early build", ProjectSettings.get_setting("application/config/version", "0")]
	sub.add_theme_color_override("font_color", UiTheme.DIM)
	column.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	column.add_child(gap)
	_header = [logo, sub, gap]

	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 8)
	_buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_buttons)
	var first: Button = null
	var resume := continue_index()
	if resume >= 0:
		first = _button("Continue: %s" % Campaign.title(resume), continue_campaign)
		first.name = "Continue"
	var play := _button("Campaign" if resume >= 0 else "Play", play_pressed)
	play.name = "Play"
	if first == null:
		first = play
	_button("Basic training", start_training).name = "Training"
	_button("Co-op", func() -> void: get_tree().change_scene_to_file(CoopLobby.SCENE))
	_scoreboard_button = _button("Scoreboard", open_scoreboard)
	_scoreboard_button.name = "ScoreboardButton"
	_settings_button = _button("Settings", _open_settings)
	_credits_button = _button("Credits", _open_credits)
	_extras_button = _button("Extras", open_extras)
	_extras_button.name = "Extras"
	_button("Quit", ask_quit).name = "Quit"

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_on_settings_closed)
	column.add_child(_settings)
	_credits = Credits.new()
	_credits.visible = false
	_credits.closed.connect(func() -> void:
		_show_page(false)
		_credits_button.grab_focus())
	column.add_child(_credits)
	_build_extras(column)
	first.grab_focus.call_deferred()   # so a controller can start right away
	CrashGuard.start(get_tree())
	if CrashGuard.take_notice():
		show_crash_notice.call_deferred()


## The scoreboard over the menu, on the next mission you haven't finished.
func open_scoreboard() -> void:
	if _scoreboard == null:
		_scoreboard = ScoreBoardPanel.new()
		add_child(_scoreboard)
		_scoreboard.closed.connect(func() -> void: _scoreboard_button.grab_focus())
	_scoreboard.open(maxi(continue_index(), 0))


## After a crash: where the log is, with a button that opens that folder.
func show_crash_notice() -> void:
	var box := ConfirmBox.ask(self, CrashGuard.message(), "Open log folder", func() -> void:
		OS.shell_open(CrashGuard.log_folder()), "Continue")
	box.name = "CrashNotice"


## The campaign mission Continue opens: the next one you haven't finished,
## or -1 on a fresh profile (nothing finished yet).
static func continue_index() -> int:
	var any := false
	for i in MissionCatalog.count():
		if ScoreBoard.is_completed(MissionCatalog.id_of(i)):
			any = true
			break
	return Lobby.first_open_mission() if any else -1


func continue_campaign() -> void:
	Lobby.preselect = continue_index()
	open_lobby()


func ask_quit() -> void:
	ConfirmBox.ask(self, "Quit Grey Zone?", "Quit", func() -> void: get_tree().quit())


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(380, 50)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(action)
	_buttons.add_child(b)
	Sounds.hook_button(b)
	return b


## Settings and Credits take the whole column (logo and buttons hide).
func _show_page(open: bool) -> void:
	_buttons.visible = not open
	for h in _header:
		h.visible = not open


## Extras: replay the story you've seen (the prologue is always there).
func _build_extras(parent: Container) -> void:
	_extras = VBoxContainer.new()
	_extras.name = "ExtrasPage"
	_extras.add_theme_constant_override("separation", 8)
	_extras.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_extras.visible = false
	parent.add_child(_extras)


func open_extras() -> void:
	for c in _extras.get_children():
		c.queue_free()
	var head := Label.new()
	head.text = "EXTRAS"
	head.add_theme_font_size_override("font_size", 28)
	_extras.add_child(head)
	var first: Button = null
	first = _extras_item("Watch the prologue", func() -> void:
		StoryCards.play(get_tree(), Story.prologue_cards(), StoryCards.After.MENU))
	for act: int in Story.ACTS:
		if Story.seen("act_%d" % act):
			var a := act
			_extras_item("Watch %s" % Story.ACTS[act]["title"], func() -> void:
				StoryCards.play(get_tree(), [Story.act_card(a)] as Array[Dictionary], StoryCards.After.MENU))
	if Story.seen("ending"):
		_extras_item("Watch the ending", func() -> void:
			StoryCards.play(get_tree(), Story.ending_cards(), StoryCards.After.COMPLETE))
	_extras_item("Back", close_extras)
	_buttons.visible = false
	_extras.visible = true
	first.grab_focus.call_deferred()


func close_extras() -> void:
	_extras.visible = false
	_buttons.visible = true
	_extras_button.grab_focus()


func _extras_item(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(380, 50)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(action)
	_extras.add_child(b)
	Sounds.hook_button(b)
	return b


func _open_settings() -> void:
	_show_page(true)
	_settings.visible = true
	_settings.focus_first()


func _open_credits() -> void:
	_show_page(true)
	_credits.open()


func _on_settings_closed() -> void:
	_show_page(false)
	_settings_button.grab_focus()


## The first Play on a fresh profile offers basic training once.
func play_pressed() -> void:
	if continue_index() < 0 and not Story.seen(Mission.TRAINING_KEY) and not Story.seen(TRAINING_OFFERED):
		Story.mark_seen(TRAINING_OFFERED)
		var box := ConfirmBox.ask(self, "New to Grey Zone?\nBasic training teaches the controls in about ten minutes, with nobody shooting back.",
				"Basic training", start_training, "Skip to the campaign")
		box.name = "TrainingOffer"
		box.answered.connect(func(yes: bool) -> void:
			if not yes:
				open_lobby())
		return
	open_lobby()


func start_training() -> void:
	LoadingScreen.go_training(get_tree())


func open_lobby() -> void:
	get_tree().change_scene_to_file(LOBBY_SCENE)


## Straight into a mission, skipping the lobby (tests).
func start_game(mission_id := 0) -> void:
	Mission.selected = mission_id
	get_tree().change_scene_to_file(GAME_SCENE)
