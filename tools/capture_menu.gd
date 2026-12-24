extends SceneTree
## Draws the main menu's backdrop (data/menu/backdrop.jpg) from the game, then
## its README picture, on a scratch profile. Needs a display:
##   godot --path . -s res://tools/capture_menu.gd            the backdrop
##   godot --path . -s res://tools/capture_menu.gd -- --shot  the README picture (import first)


func _initialize() -> void:
	_run.call_deferred()


func _save(path: String, quality: float) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_jpg(ProjectSettings.globalize_path(path), quality)
	print("saved ", path)


func _run() -> void:
	PlayerProfile.path = "user://menu_capture_profile.json"
	for s in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProfile.path + s))
	Main.profile = null
	root.size = Vector2i(1920, 1080)
	if "--shot" in OS.get_cmdline_user_args():
		root.size = Vector2i(1600, 900)
		var p := Main.get_profile()
		p.ensure_vessel(BlueprintIO.load_file(BlueprintIO.DEFAULT_TEMPLATE, PackedStringArray()))
		p.save()
		change_scene_to_file(MainMenu.SCENE)
		for i in 20:
			await process_frame
		await _save("res://docs/screenshots/menu.jpg", 0.86)
		(current_scene as MainMenu).new_game()
		await process_frame
		await _save("res://build/menu_confirm.jpg", 0.86)
		(current_scene as MainMenu)._close_confirm()
		(current_scene as MainMenu).open_page("CHANGELOG")
		await process_frame
		await _save("res://build/menu_news.jpg", 0.86)
		quit()
		return
	var main: Main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.action_press("thrust_forward")
	for i in 40:
		await process_frame
	for node in main.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	main.hud.visible = false
	# From ahead and to port, the ship right of centre: the menu is on the left.
	(root.get_camera_3d()).h_offset = -22.0
	for i in 12:
		main.player_input.camera_orbit = Vector2(-2.3, -0.2)
		await process_frame
	await _save("res://data/menu/backdrop.jpg", 0.9)
	quit()
