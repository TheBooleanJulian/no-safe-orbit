class_name MainMenu
extends Control
## The main menu, after the startup logo. Continue goes to the station, where
## the next sortie is planned; Quick sortie launches the docked ship as it is.
## Settings, News and Credits are pages of the settings menu.

const SCENE := "res://scenes/menu/main_menu.tscn"
const FLIGHT_SCENE := "res://scenes/main/main.tscn"
const BACKDROP := "res://data/menu/backdrop.jpg"
const COLUMN_W := 380.0

var settings: SettingsMenu
var profile: PlayerProfile
var buttons: VBoxContainer
var note: Label
var confirm: PanelContainer
var _keep: Button
var _confirm_note: Label


func _ready() -> void:
	InputBindings.apply_saved()
	DisplaySettings.apply_saved()
	GameSettings.apply(get_tree())
	Main.attach_dev_notes(get_tree())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = CyberTheme.build_theme()
	profile = Main.get_profile()
	_build_backdrop()
	_build_column()
	_build_confirm()
	settings = SettingsMenu.attach(self, false)
	settings.at_main_menu()
	settings.profile = profile
	settings.closed.connect(_focus_first)
	_focus_first()
	GameLog.info("menu", "Main menu ready")


## True when there is a game to go on with.
static func has_save() -> bool:
	return FileAccess.file_exists(PlayerProfile.path)


## One line about the save: where the ship is and how it is doing.
static func save_summary(p: PlayerProfile) -> String:
	if p.vessel == null:
		return "Saved on this computer"
	return "%s · %s\n%d credits · %d mission%s\nSaved on this computer" % [p.vessel.name, Location.by_id(p.location).station_name,
		p.credits, p.missions_completed, "" if p.missions_completed == 1 else "s"]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		DisplaySettings.toggle_fullscreen()
	elif confirm.visible and (event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel")):
		_close_confirm()
		get_viewport().set_input_as_handled()


func fly() -> void:
	get_tree().change_scene_to_file(FLIGHT_SCENE)


func to_station() -> void:
	get_tree().change_scene_to_file(Main.SHIPYARD_SCENE)


## A new game over a saved one asks first.
func new_game() -> void:
	if not has_save():
		fly()
		return
	confirm.visible = true
	buttons.visible = false
	_confirm_note.text = ""
	_keep.grab_focus()


## The old save is copied to the backups folder first; without that copy
## nothing is replaced.
func start_over() -> bool:
	if PlayerProfile.backup_copy() == "":
		_confirm_note.text = "Your save could not be copied, so nothing was changed."
		return false
	Main.profile = PlayerProfile.new()
	Main.launch_blueprint = null
	Main.debrief_pending = false
	PlayerProfile.load_notice = ""
	var err := Main.profile.save()
	if err != OK:
		_confirm_note.text = "The new game could not be saved (%s)." % error_string(err)
		Main.profile = profile
		return false
	fly()
	return true


func open_page(tab_name: String) -> void:
	settings.open()
	settings.show_tab(tab_name)


func _close_confirm() -> void:
	confirm.visible = false
	buttons.visible = true
	_focus_first()


func _focus_first() -> void:
	(buttons.get_child(0) as Button).grab_focus()


# --- Layout --------------------------------------------------------------------

func _build_backdrop() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var picture := TextureRect.new()
	picture.texture = load(BACKDROP)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(picture)
	# Dark behind the menu, clear over the ship.
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0.01, 0.015, 0.03, 0.92))
	fade.gradient.set_color(1, Color(0.01, 0.015, 0.03, 0.0))
	fade.gradient.set_offset(0, 0.18)
	fade.gradient.set_offset(1, 0.6)
	var shade := TextureRect.new()
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)


func _build_column() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 72)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	page.custom_minimum_size = Vector2(COLUMN_W, 0)
	margin.add_child(page)
	page.add_child(_spacer())
	var title := _label("NO SAFE ORBIT", 52, CyberTheme.TEXT)
	title.add_theme_font_override("font", CyberTheme.sans())
	page.add_child(title)
	page.add_child(_label("Keep the Delta-V Positive, or Else.", 17, CyberTheme.CYAN))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 28)
	page.add_child(gap)
	buttons = VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.add_theme_constant_override("separation", 10)
	page.add_child(buttons)
	if has_save():
		_add("Continue", to_station, true)
		_add("Quick sortie", fly)
		_add("New game", new_game)
	else:
		_add("New game", new_game, true)
		_add("Visit the shipyard", to_station)
	_add("Settings", open_page.bind("DISPLAY"))
	_add("News", open_page.bind("CHANGELOG"))
	_add("Credits", open_page.bind("ABOUT"))
	_add("Quit", func() -> void: settings.quit_game())
	var below := Control.new()
	below.custom_minimum_size = Vector2(0, 8)
	page.add_child(below)
	note = _label(save_summary(profile) if has_save() else "", 14, CyberTheme.TEXT_DIM)
	if PlayerProfile.load_notice != "":
		note.text = PlayerProfile.load_notice
		note.add_theme_color_override("font_color", CyberTheme.AMBER)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(note)
	page.add_child(_spacer())
	page.add_child(_label("Built by TheBooleanJulian · v%s" % Credits.build(), 13, CyberTheme.TEXT_DIM))


func _build_confirm() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	confirm = PanelContainer.new()
	confirm.name = "Confirm"
	confirm.visible = false
	confirm.custom_minimum_size = Vector2(520, 0)
	confirm.add_theme_stylebox_override("panel", CyberTheme.panel(CyberTheme.AMBER, 24, 0.97))
	center.add_child(confirm)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", CyberTheme.SPACE_M)
	confirm.add_child(box)
	box.add_child(_label("Start a new game?", 22, CyberTheme.TEXT))
	var text := _label("This replaces your current game. A copy of it goes to the backups folder first (Settings, Save data).", 15, CyberTheme.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	_confirm_note = _label("", 14, CyberTheme.RED)
	_confirm_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_confirm_note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", CyberTheme.SPACE_M)
	box.add_child(row)
	_keep = _button("Keep my game", _close_confirm, CyberTheme.CYAN, true)
	row.add_child(_keep)
	row.add_child(_button("Start a new game", start_over, CyberTheme.AMBER))


func _add(text: String, on_press: Callable, primary: bool = false) -> void:
	var b := _button(text, on_press, CyberTheme.CYAN, primary)
	b.name = text.replace(" ", "")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	buttons.add_child(b)


func _button(text: String, on_press: Callable, accent: Color, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	CyberTheme.style_button(b, accent, primary)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(on_press)
	return b


func _label(text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	return l


func _spacer() -> Control:
	var s := Control.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s
