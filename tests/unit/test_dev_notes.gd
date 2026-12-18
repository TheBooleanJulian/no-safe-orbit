extends TestCase
## Measures: the F12 dev-notes tool (dev/, development only) never ships —
## every export preset excludes dev/ and .devnotes/ — and a saved note
## follows the JSON contract the /devnotes command reads.

const DEV_NOTES := "res://dev/dev_notes.gd"
const SCRATCH := "user://devnotes_test"


func test_every_export_preset_excludes_dev_files() -> void:
	var cfg := ConfigFile.new()
	assert_true(cfg.load("res://export_presets.cfg") == OK, "export_presets.cfg loads")
	var presets := 0
	for section in cfg.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"):
			continue
		presets += 1
		var filters := (cfg.get_value(section, "exclude_filter", "") as String).split(",")
		var trimmed := PackedStringArray()
		for f in filters:
			trimmed.append(f.strip_edges())
		for needed in ["dev/*", ".devnotes/*"]:
			assert_true(needed in trimmed, "%s (%s) exclude_filter has %s" % [section, cfg.get_value(section, "name"), needed])
	assert_true(presets > 0, "at least one export preset")


func test_saved_note_follows_the_contract() -> void:
	var script := load(DEV_NOTES) as GDScript
	assert_true(script != null and script.can_instantiate(), "dev/dev_notes.gd loads and parses")
	if script == null or not script.can_instantiate():
		return
	var image := Image.create(16, 9, false, Image.FORMAT_RGB8)
	image.fill(Color.MAGENTA)
	var errors: Array[Dictionary] = [{"type": "ERROR", "message": "boom", "msec": Time.get_ticks_msec()}]
	var path: String = script.save_note("hull clips the station", image, {"scene": "res://x.tscn"}, errors, SCRATCH)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_true(data != null, "note JSON parses")
	if data == null:
		return
	assert_true(data.get("status") == "new", "status is new, was %s" % data.get("status"))
	assert_true(data.get("note") == "hull clips the station", "note text kept")
	assert_true(data.get("id") == path.get_file().get_basename(), "id matches the file name")
	assert_true(data.get("screenshot") == data.get("id") + ".png", "screenshot shares the id")
	assert_true(FileAccess.file_exists(path.get_base_dir().path_join(data.get("screenshot"))), "PNG written")
	assert_true((data.get("context") as Dictionary).get("scene") == "res://x.tscn", "context kept")
	var recent: Array = data.get("recent_errors")
	assert_true(recent.size() == 1 and recent[0].get("message") == "boom" and not recent[0].has("msec"),
		"recent_errors carries the message, as seconds_ago")
	for key in ["created", "game", "git", "log_file"]:
		assert_true(data.has(key), "note has %s" % key)
	# A second note in the same second gets its own id.
	var second: String = script.save_note("again", null, {}, [] as Array[Dictionary], SCRATCH)
	assert_true(second != path, "same-second notes do not overwrite each other")
	_remove_scratch()


func _remove_scratch() -> void:
	var dir := ProjectSettings.globalize_path(SCRATCH)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
