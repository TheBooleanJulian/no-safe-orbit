extends CanvasLayer
## In-game developer notes (development only: dev/ is excluded from every
## export preset, and Main/Shipyard add this node only when the file exists
## in a debug build).
##
## F12: grab the current frame (before anything of this panel is drawn),
## pause the game, and ask for a short note. Enter / Send writes
## .devnotes/<id>.png + .devnotes/<id>.json in the project folder; Esc
## closes the panel and the game carries on where it was. The JSON contract
## is read by the /devnotes Claude Code command, which fixes the note and
## marks it "processed".

## Never ships: tools/check_pck_excludes.gd fails the export check if this
## file is in the pack. Notes go to the project folder (git-ignored).
const NOTES_DIR := "res://.devnotes"
const HOTKEY := KEY_F12
const MAX_ERRORS := 40
const THUMB_SIZE := Vector2(384, 216)

var _panel: PanelContainer
var _thumb: TextureRect
var _line: LineEdit
var _toast: Label
var _toast_timer: Timer
var _image: Image
var _context: Dictionary = {}
var _busy := false
var _was_paused := false
var _mouse_mode := Input.MOUSE_MODE_VISIBLE
var _errors := ErrorTap.new()


## Collects engine errors and warnings (push_error, script errors, failed
## loads, printerr) as they happen, for the note's "recent_errors".
class ErrorTap extends Logger:
	var _lines: Array[Dictionary] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind: String = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"][clampi(error_type, 0, 3)]
		_add({
			"type": kind,
			"message": rationale if rationale != "" else code,
			"where": "%s:%d (%s)" % [file, line, function],
		})

	func _log_message(message: String, error: bool) -> void:
		if error:
			_add({"type": "STDERR", "message": message.strip_edges()})

	func _add(entry: Dictionary) -> void:
		entry["msec"] = Time.get_ticks_msec()
		_mutex.lock()
		_lines.append(entry)
		if _lines.size() > MAX_ERRORS:
			_lines.pop_front()
		_mutex.unlock()

	func recent() -> Array[Dictionary]:
		_mutex.lock()
		var copy := _lines.duplicate(true)
		_mutex.unlock()
		return copy


func _init() -> void:
	name = "DevNotes"
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.add_logger(_errors)


func _exit_tree() -> void:
	OS.remove_logger(_errors)


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = CyberTheme.build_theme()
	add_child(root)

	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.visible = false
	root.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", CyberTheme.SPACE_S)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "DEV NOTE"
	title.add_theme_color_override("font_color", CyberTheme.MAGENTA)
	box.add_child(title)

	_thumb = TextureRect.new()
	_thumb.custom_minimum_size = THUMB_SIZE
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(_thumb)

	_line = LineEdit.new()
	_line.placeholder_text = "What's wrong here?"
	_line.custom_minimum_size = Vector2(THUMB_SIZE.x, 0)
	_line.text_submitted.connect(func(_t: String) -> void: _send())
	box.add_child(_line)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	var hint := Label.new()
	hint.text = "Enter send · Esc cancel"
	hint.add_theme_color_override("font_color", CyberTheme.TEXT_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(hint)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(_close)
	row.add_child(cancel)
	var send := Button.new()
	send.text = "Send"
	send.pressed.connect(_send)
	row.add_child(send)
	box.add_child(row)

	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, CyberTheme.SPACE_L)
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.add_theme_color_override("font_color", CyberTheme.CYAN)
	_toast.visible = false
	root.add_child(_toast)
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(func() -> void: _toast.visible = false)
	add_child(_toast_timer)


## _input runs before the GUI and before the game's _unhandled_input, so the
## hotkey and Esc never reach the game (Esc would open the settings menu).
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if _panel.visible:
		if key.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close()
		elif key.keycode == HOTKEY:
			get_viewport().set_input_as_handled()
	elif key.keycode == HOTKEY and not _busy:
		get_viewport().set_input_as_handled()
		_open()


func _open() -> void:
	_busy = true
	# The frame on screen now has none of this panel in it.
	await RenderingServer.frame_post_draw
	_image = get_viewport().get_texture().get_image()
	_context = _gather_context()
	if _image != null and not _image.is_empty():
		_thumb.texture = ImageTexture.create_from_image(_image)
	_was_paused = get_tree().paused
	get_tree().paused = true
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_line.text = ""
	_panel.visible = true
	_line.grab_focus()
	_busy = false


func _close() -> void:
	_panel.visible = false
	_line.release_focus()
	_thumb.texture = null
	_image = null
	get_tree().paused = _was_paused
	Input.mouse_mode = _mouse_mode


func _send() -> void:
	var note := _line.text.strip_edges()
	if note == "":
		return
	var path := save_note(note, _image, _context, _errors.recent())
	_close()
	_toast.text = "Dev note saved: %s" % path.get_file()
	_toast.visible = true
	_toast_timer.start(2.5)


## Writes <id>.png and <id>.json under NOTES_DIR; returns the JSON's path.
static func save_note(note: String, image: Image, context: Dictionary, errors: Array[Dictionary],
		notes_dir: String = NOTES_DIR) -> String:
	var dir := ProjectSettings.globalize_path(notes_dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var id := Time.get_datetime_string_from_system().replace("T", "_").replace(":", "")
	var n := 2
	var base := id
	while FileAccess.file_exists(dir.path_join(id + ".json")):
		id = "%s-%d" % [base, n]
		n += 1
	var shot := ""
	if image != null and not image.is_empty():
		shot = id + ".png"
		image.save_png(dir.path_join(shot))
	var now := Time.get_ticks_msec()
	var recent: Array = []
	for e in errors:
		var copy: Dictionary = e.duplicate()
		copy["seconds_ago"] = snappedf((now - int(copy.get("msec", now))) / 1000.0, 0.1)
		copy.erase("msec")
		recent.append(copy)
	var data := {
		"id": id,
		"status": "new",
		"created": Time.get_datetime_string_from_system(false, true),
		"note": note,
		"screenshot": shot,
		"game": {
			"name": ProjectSettings.get_setting("application/config/name", ""),
			"version": ProjectSettings.get_setting("application/config/version", ""),
			"engine": "Godot %s" % Engine.get_version_info()["string"],
		},
		"git": _git_head(),
		"context": context,
		"recent_errors": recent,
		"log_file": ProjectSettings.globalize_path("user://logs/godot.log"),
	}
	var path := dir.path_join(id + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  ") + "\n")
	f.close()
	print("[INFO][devnotes] saved %s" % path)
	return path


## Scene and gameplay state at the moment of the screenshot.
func _gather_context() -> Dictionary:
	var ctx := {}
	var scene := get_tree().current_scene
	if scene == null:
		return ctx
	ctx["scene"] = scene.scene_file_path
	ctx["scene_root"] = String(scene.name)
	ctx["viewport_size"] = str(get_viewport().get_visible_rect().size)
	ctx["paused_before"] = get_tree().paused
	if scene is Main:
		var main := scene as Main
		if main.location != null:
			ctx["location"] = "%s (%s)" % [main.location.display_name, main.location.id]
		if main.artifact != null:
			ctx["survey_artifact"] = str(main.artifact.id)
		var me: ShipState = main.world.get_ship(Main.PLAYER_ID) if main.world != null else null
		if me != null:
			ctx["player"] = {
				"active": me.is_active(),
				"position_m": str(me.position),
				"velocity_mps": str(me.velocity),
				"speed_mps": snappedf(me.velocity.length(), 0.01),
			}
		ctx["menu_open"] = main.menu_open()
	return ctx


## Branch and commit from .git directly (no git process: fast, no console).
## Handles a worktree, where .git is a file pointing at its git dir.
static func _git_head() -> Dictionary:
	var git := ProjectSettings.globalize_path("res://.git")
	if FileAccess.file_exists(git):
		var pointer := _read(git)
		if not pointer.begins_with("gitdir: "):
			return {}
		git = pointer.trim_prefix("gitdir: ")
		if git.is_relative_path():
			git = ProjectSettings.globalize_path("res://").path_join(git)
	var common := git
	var commondir := _read(git.path_join("commondir"))
	if commondir != "":
		common = commondir if commondir.is_absolute_path() else git.path_join(commondir).simplify_path()
	var head := _read(git.path_join("HEAD"))
	if head == "":
		return {}
	if not head.begins_with("ref: "):
		return {"branch": "(detached)", "commit": head}
	var ref := head.trim_prefix("ref: ")
	var commit := _read(common.path_join(ref))
	if commit == "":
		for line in _read(common.path_join("packed-refs")).split("\n"):
			if line.ends_with(" " + ref):
				commit = line.get_slice(" ", 0)
	return {"branch": ref.trim_prefix("refs/heads/"), "commit": commit}


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path).strip_edges() if FileAccess.file_exists(path) else ""
