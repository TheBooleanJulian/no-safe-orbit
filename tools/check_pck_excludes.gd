extends SceneTree
## Fails (exit 1) if development-only files made it into an exported pack.
##   cd build/export && godot --headless --main-pack NoSafeOrbit.pck -s res://tools/check_pck_excludes.gd
## Run by tools/run_checks.sh after the export step. Run it outside the
## project folder: there res:// falls back to the files on disk.

const MUST_NOT_SHIP := ["res://dev/dev_notes.gd"]
## Excluded by every preset too: if this is visible, res:// is the disk, not the pack.
const CANARY := "res://tests/run_tests.gd"


func _initialize() -> void:
	if FileAccess.file_exists(CANARY):
		printerr("pck excludes: %s is visible, so this is not reading the pack (run it outside the project folder)" % CANARY)
		quit(1)
		return
	var leaked := PackedStringArray()
	for path: String in MUST_NOT_SHIP:
		for variant in [path, path + ".remap", path.get_basename() + ".gdc"]:
			if FileAccess.file_exists(variant) or ResourceLoader.exists(variant):
				leaked.append(variant)
	if leaked.is_empty():
		print("pck excludes: ok (%d dev-only files absent)" % MUST_NOT_SHIP.size())
		quit(0)
	else:
		printerr("pck excludes: dev-only files in the pack: %s" % ", ".join(leaked))
		quit(1)
