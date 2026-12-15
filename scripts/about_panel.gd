class_name AboutPanel
extends VBoxContainer
## Settings > About: the version, the end-user licence terms and the privacy
## note. Kenneth approved this text on 15 Dec 2026, with Danish law (plan task L3).

const TERMS := """END-USER LICENCE

1. Grey Zone is licensed, not sold. You may install and play it on computers you own or control, for your own use.

2. You may not sell, rent, sublicense or redistribute the game or any of its files, and you may not extract its models, textures, sounds or music for use elsewhere. Several of them belong to third parties (see Credits > Licences).

3. You may record and stream the game, and earn money from your videos.

4. The game is provided "as is", without warranty of any kind. To the extent the law allows, the developer is not liable for any loss or damage from using it. Nothing here limits your rights as a consumer under the law where you live.

5. These terms end if you break them. You then have to delete the game.

6. Grey Zone is a work of fiction. All places, units, factions and people in it are made up; any likeness to real ones is unintended.

7. These terms are governed by Danish law, and disputes go to the Danish courts. If you are a consumer, you keep the protection of the mandatory laws of the country where you live, and you may also bring a claim there."""

const PRIVACY := """PRIVACY

Grey Zone does not collect, send or sell any personal data. It has no accounts, no analytics and no advertising.

The game keeps your settings, key bindings, loadout and scores on your own computer, in its user folder:
%s

If the game ever closes unexpectedly, the next start shows where its log file is. The log stays on your computer; nothing is sent anywhere. You can choose to send it to us when you report a problem.

Online co-op connects your computer directly to the other player's. Each of you can see the other's IP address, as with any direct connection. Only play co-op with people you trust with that."""

var _text: TextEdit


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var version := Label.new()
	version.name = "Version"
	version.text = "Grey Zone  v%s" % ProjectSettings.get_setting("application/config/version", "0")
	version.add_theme_font_size_override("font_size", 20)
	add_child(version)
	_text = TextEdit.new()
	_text.name = "Terms"
	_text.editable = false
	_text.add_theme_color_override("font_readonly_color", UiTheme.TEXT)
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.custom_minimum_size = Vector2(0, 460)
	_text.text = full_text()
	add_child(_text)


## The terms and the privacy note as shown, with this player's user folder.
static func full_text() -> String:
	return TERMS + "\n\n\n" + PRIVACY % ProjectSettings.globalize_path("user://")


func focus_first() -> void:
	_text.grab_focus()
	_text.scroll_vertical = 0
