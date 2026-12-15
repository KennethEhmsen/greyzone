class_name CrashGuard
extends Node
## Notices when the last run of the game ended without closing properly (a
## crash, or the process was killed) and lets the menu say so once, with the
## folder of Godot's log files (user://logs, file logging is on in
## project.godot; Godot keeps the last few runs' logs there).
##
## How: start() writes user://running.lock and puts this node under the root.
## When the game closes normally, the node leaves the tree and deletes the
## lock. If the lock is still there at the next start, the last run crashed.
## Only exported builds check, because stopping a game from the editor kills
## it and would look like a crash every time.

const LOCK := "user://running.lock"
const LOG_DIR := "user://logs"

## -1: decide by build (exported builds only); 0: off; 1: on (tests).
static var force := -1
static var _crashed := false
static var _told := false


static func is_enabled() -> bool:
	if force >= 0:
		return force == 1
	return OS.has_feature("template")


## Call once at start-up. Returns true if the last run didn't close properly.
static func start(tree: SceneTree) -> bool:
	if not is_enabled() or tree.root.has_node("CrashGuard"):
		return _crashed
	_crashed = FileAccess.file_exists(LOCK)
	_told = false
	var f := FileAccess.open(LOCK, FileAccess.WRITE)
	if f:
		f.store_string(Time.get_datetime_string_from_system())
		f.close()
	var guard := CrashGuard.new()
	guard.name = "CrashGuard"
	tree.root.add_child.call_deferred(guard)
	return _crashed


## True once after a crashed run, so the menu shows the message only once.
static func take_notice() -> bool:
	if _crashed and not _told:
		_told = true
		return true
	return false


static func log_folder() -> String:
	return ProjectSettings.globalize_path(LOG_DIR)


static func message() -> String:
	return "Grey Zone closed unexpectedly last time.\n\nIts log files are in:\n%s\n\nIf it keeps happening, please send us the newest log." % log_folder()


## Normal shutdown: forget the lock.
static func clear() -> void:
	if FileAccess.file_exists(LOCK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK))


func _exit_tree() -> void:
	clear()
