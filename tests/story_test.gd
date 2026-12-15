extends SceneTree
## Headless test for the story frame (plan phase 3): the texts, the
## prologue and act intros before the right missions (once), the card player,
## the front map, the ending with credits and campaign totals, the debrief
## lines, and Extras in the menu.
## Run: godot --headless --path . -s tests/story_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _scene_path() -> String:
	return current_scene.scene_file_path if current_scene else ""


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	Story.path = "user://test_story.cfg"
	Story.clear()
	ScoreBoard.path = "user://test_scores_story.cfg"
	ScoreBoard.clear()

	# Texts.
	_check(Story.PROLOGUE.size() == 5 and Story.ACTS.size() == 5 and Story.ENDING.size() == 4, "5 prologue cards, 5 act intros, 4 ending cards")
	var no_debrief: Array = []
	for m: Dictionary in Campaign.MISSIONS:
		if Story.debrief(m["id"]) == "":
			no_debrief.append(m["id"])
	_check(no_debrief.is_empty(), "every campaign mission has a debrief %s" % [no_debrief])
	var no_image: Array = []
	for c in Story.prologue_cards() + Story.ending_cards():
		if int(c["act"]) == 0 and c["image"] == "":
			no_image.append(c["key"])
	_check(no_image.is_empty(), "every prologue and ending card has a picture %s" % [no_image])

	# What plays before which mission.
	var before0 := Story.cards_before(0)
	_check(before0.size() == 6 and before0[0]["key"] == "prologue_1" and before0[5]["key"] == "act_1", "before Mission 1: the prologue, then Act 1's intro")
	_check(Story.cards_before(1).is_empty(), "nothing before Mission 2")
	var act2 := Story.cards_before(6)
	_check(act2.size() == 1 and act2[0]["key"] == "act_2" and int(act2[0]["act"]) == 2, "Mission 7 opens Act 2 with its intro and map")
	_check(Story.cards_before(12).size() == 1 and Story.cards_before(16).size() == 1, "Missions 13 and 17 open Acts 3 and 4")
	_check(Story.is_final(Campaign.count() - 1) and not Story.is_final(0), "Mission 25 is the last")

	# The card player: prologue into Mission 1.
	StoryCards.play(self, before0, StoryCards.After.MISSION, 0, Story.keys_before(0))
	await _frames(3)
	_check(_scene_path() == StoryCards.SCENE, "Deploy on Mission 1 shows the story first")
	_check(Story.seen("prologue") and Story.seen("act_1"), "and remembers that you've seen it")
	_check(Story.cards_before(0).is_empty(), "so it plays only once")
	var player := current_scene as StoryCards
	var first_text := ""
	for l in player.find_children("*", "Label", true, false):
		if (l as Label).text == Story.PROLOGUE[0]:
			first_text = (l as Label).text
	_check(first_text != "", "the first card shows its line")
	player.next()
	_check(player.index == 1, "Space goes to the next card")
	_check(StoryCards.card_seconds({"text": "one two three"}) >= 5.0 and StoryCards.card_seconds({"text": "x"}, 7.0) > 7.0,
		"cards wait long enough to read, or for the voice")
	player.skip()
	await _frames(3)
	_check(_scene_path() == LoadingScreen.SCENE, "Esc skips to the loading screen")
	change_scene_to_file("res://scenes/menu.tscn")
	await _frames(3)

	# Act intro card shows the front map.
	StoryCards.play(self, [Story.act_card(3)] as Array[Dictionary], StoryCards.After.MENU)
	await _frames(3)
	var map := current_scene.find_children("*", "FrontMap", true, false)
	_check(map.size() == 1 and (map[0] as FrontMap).visible and (map[0] as FrontMap).act == 3, "an act intro shows the front map for that act")
	_check(FrontMap.front_x(1) < FrontMap.front_x(2) and FrontMap.front_x(3) < FrontMap.front_x(4) and FrontMap.front_x(4) < FrontMap.front_x(5),
		"the front moves east act by act")
	(current_scene as StoryCards).next()
	await _frames(3)
	_check(_scene_path() == StoryCards.MENU_SCENE, "after the last card it goes on (here: to the menu)")

	# Ending: cards, credits roll, campaign complete.
	StoryCards.play(self, Story.ending_cards(), StoryCards.After.COMPLETE)
	await _frames(3)
	var ending := current_scene as StoryCards
	_check(Story.ending_cards().size() == 5, "the ending: four cards and the new front")
	ending.skip()
	await _frames(2)
	_check(ending.find_child("CreditsRoll", true, false) != null, "then the credits roll")
	_check(Story.seen("ending"), "and the ending counts as seen")
	ending.skip()
	await _frames(2)
	var done := ending.find_child("CampaignComplete", true, false)
	var totals := ending.find_child("Totals", true, false) as Label
	_check(done != null and totals != null and "Missions completed: 0 of %d" % Campaign.count() in totals.text and "Kills" in totals.text,
		"then Campaign complete with your totals")
	(ending.find_child("MainMenu", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(_scene_path() == StoryCards.MENU_SCENE, "Main menu goes back to the menu")

	# Extras.
	var menu := current_scene
	menu.open_extras()
	await _frames(2)
	var labels: Array = menu.find_child("ExtrasPage", true, false).find_children("*", "Button", true, false).map(func(b: Node) -> String: return (b as Button).text)
	_check("Watch the prologue" in labels and "Watch the ending" in labels and "Watch Act 1: The Line" in labels and "Watch Act 3: The River" not in labels,
		"Extras replays what you've seen %s" % [labels])
	menu.close_extras()
	_check(not menu.find_child("ExtrasPage", true, false).visible, "and Back closes it")

	# Totals and debriefs.
	_check(ScoreBoard.total_kills() == 0 and Story.totals()["completed"] == 0, "a fresh profile has no totals")
	var s := Score.new()
	s.completed = true
	s.kills = 7
	ScoreBoard.record("m01_tree_line", s)
	_check(ScoreBoard.total_kills() == 7 and Story.totals()["completed"] == 1, "finishing a mission adds to the totals")
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	_check("Story.debrief(" in main_src and "StoryCards.play(get_tree(), Story.ending_cards()" in main_src, "the results screen shows the debrief, and Mission 20 leads to the ending")

	Story.clear()
	ScoreBoard.clear()
	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
