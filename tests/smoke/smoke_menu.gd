extends SceneTree
## End-to-end smoke test of the way into the game and back out.
##   godot --headless --path . -s res://tests/smoke/smoke_menu.gd
## Measures: the logo gives way to the main menu on a key; a new game flies;
## Esc → Main menu warns, then docks the ship and comes back; Continue opens
## the station; every page opens and closes; a new game over a saved one asks
## first and copies the old save.

const PROFILE := "user://smoke_menu/profile.json"
const WATCHDOG_S := 100.0

var _failures := PackedStringArray()


func _initialize() -> void:
	create_timer(WATCHDOG_S).timeout.connect(func() -> void:
		print("smoke_menu: TIMEOUT after %d s (script error or stuck await)" % WATCHDOG_S)
		quit(2))
	_run.call_deferred()


func _check(condition: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if condition else "FAIL", what])
	if not condition:
		_failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Wait for a scene whose script is `type`.
func _scene(type: Script) -> Node:
	for i in 2000:
		if current_scene != null and is_instance_of(current_scene, type) and current_scene.is_node_ready():
			await _frames(2)
			return current_scene
		await process_frame
	return null


func _clear() -> void:
	var dir := PROFILE.get_base_dir()
	for d in [dir.path_join("backups"), dir]:
		if DirAccess.dir_exists_absolute(d):
			for f in DirAccess.get_files_at(d):
				DirAccess.remove_absolute(d.path_join(f))


func _press(menu: MainMenu, button: String) -> void:
	(menu.buttons.get_node(button) as Button).pressed.emit()


func _run() -> void:
	print("== smoke_menu")
	# A throwaway profile and settings: never touch the player's own.
	PlayerProfile.path = PROFILE
	GameSettings.path = "user://smoke_menu/settings.cfg"
	_clear()
	Main.profile = null
	_check(str(ProjectSettings.get_setting("application/run/main_scene")) == "res://scenes/menu/splash.tscn", "the game opens with the logo")
	change_scene_to_file("res://scenes/menu/splash.tscn")
	await _frames(5)
	_check(current_scene.get_node_or_null(^"TBJSplash") != null, "the logo is on screen")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	var menu: MainMenu = await _scene(MainMenu)
	_check(menu != null, "a key skips it to the main menu")
	if menu == null:
		_finish()
		return
	_check(not MainMenu.has_save() and menu.buttons.get_node_or_null(^"Continue") == null, "no save: no Continue")
	_check((menu.buttons.get_child(0) as Button).has_focus(), "the first button has the focus (keyboard, gamepad)")
	for page in {"Settings": "DISPLAY", "News": "CHANGELOG", "Credits": "ABOUT"}:
		_press(menu, page)
		await _frames(2)
		var tab: String = SettingsMenu.TABS[menu.settings.tabs.current_tab]
		var shown := menu.settings.visible
		menu.settings.close()
		_check(shown and tab == {"Settings": "DISPLAY", "News": "CHANGELOG", "Credits": "ABOUT"}[page] and not menu.settings.visible, "%s opens its page (%s) and closes" % [page, tab])

	_press(menu, "Newgame")
	var main: Main = await _scene(Main)
	_check(main != null, "New game flies")
	await _frames(20)
	main.settings.open()
	main.settings.leave_to_menu()
	_check(current_scene == main and main.settings.visible and main.settings.status.text.contains("docks"), "leaving a sortie warns first: %s" % main.settings.status.text)
	main.settings.leave_to_menu()
	menu = await _scene(MainMenu)
	_check(menu != null and not paused, "a second press goes back to the main menu, unpaused")
	_check(MainMenu.has_save() and Main.get_profile().vessel.sorties == 1, "the sortie was closed and saved")
	_check((menu.buttons.get_child(0) as Button).text == "Continue" and menu.note.text.contains("Saved on this computer"), "Continue leads: %s" % menu.note.text.replace("\n", " / "))

	_press(menu, "Continue")
	var yard: Shipyard = await _scene(Shipyard)
	_check(yard != null and yard.profile == Main.profile, "Continue opens the station with the saved game")
	yard.settings.open()
	yard.settings.leave_to_menu()
	menu = await _scene(MainMenu)
	_check(menu != null, "with nothing to lose the station leaves at once")

	Main.profile.credits = 98765
	Main.profile.save()
	_press(menu, "Newgame")
	_check(menu.confirm.visible and current_scene == menu, "a new game over a saved one asks first")
	menu._close_confirm()
	_check(PlayerProfile.load_file(PROFILE, PackedStringArray()).credits == 98765, "Keep my game keeps it")
	_press(menu, "Newgame")
	_check(menu.start_over(), "Start a new game")
	main = await _scene(Main)
	var dir := PlayerProfile.backup_dir()
	var copies := DirAccess.get_files_at(dir)
	_check(main != null and Main.profile.credits == PlayerProfile.STARTING_CREDITS, "the new game starts fresh")
	_check(copies.size() == 1 and PlayerProfile.load_file(dir.path_join(copies[0]), PackedStringArray()).credits == 98765, "the old game is in the backups folder")
	_finish()


func _finish() -> void:
	_clear()
	print("smoke_menu: %s" % ("OK" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)
