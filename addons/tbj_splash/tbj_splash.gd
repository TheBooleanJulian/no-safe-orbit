extends Control
## TBJ startup splash for Godot 4. Plays the video, then opens the main menu, which fades in from black.
## Any key, click, tap or gamepad button skips it. Sound goes through `bus`, so a muted bus mutes the splash.

@export_file("*.tscn") var next_scene := ""
@export var bus: StringName = &"Master"
@export var folder := "res://addons/tbj_splash/"
## Shows the finished logo with the short chime instead of the animation. Set it from your settings before _ready.
@export var reduced_motion := false

const STILL_SECONDS := 3.0
const MENU_FADE := 0.4

var _leaving := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = Color.BLACK
	_fill(black)
	add_child(black)

	var size_now := get_viewport_rect().size
	var tall := size_now.x < size_now.y
	var frame := AspectRatioContainer.new()
	frame.ratio = 9.0 / 16.0 if tall else 16.0 / 9.0
	_fill(frame)
	add_child(frame)
	var suffix := "-vertical" if tall else ""

	if next_scene != "":
		ResourceLoader.load_threaded_request(next_scene)

	if reduced_motion:
		var picture := TextureRect.new()
		picture.texture = load(folder + "tbj-still" + suffix + ".png")
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(picture)
		var sound := AudioStreamPlayer.new()
		sound.stream = load(folder + "tbj-chime.ogg")
		sound.bus = bus
		add_child(sound)
		sound.play()
		get_tree().create_timer(STILL_SECONDS).timeout.connect(_leave)
	else:
		var video := VideoStreamPlayer.new()
		video.stream = load(folder + "tbj-splash" + suffix + ".ogv")
		video.expand = true
		video.bus = bus
		video.finished.connect(_leave)
		frame.add_child(video)
		video.play()
		if not video.is_playing():
			_leave.call_deferred()


func _fill(node: Control) -> void:
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	var button := event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton
	if button and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	if next_scene == "":
		push_error("TBJ splash: next_scene is not set")
		return
	var layer := CanvasLayer.new()
	layer.layer = 128
	var cover := ColorRect.new()
	cover.color = Color.BLACK
	_fill(cover)
	layer.add_child(cover)
	var tree := get_tree()
	tree.root.add_child(layer) # outlives this scene
	var tween := layer.create_tween()
	tween.tween_interval(0.05)
	tween.tween_property(cover, "modulate:a", 0.0, MENU_FADE)
	tween.tween_callback(layer.queue_free)
	var scene := ResourceLoader.load_threaded_get(next_scene) as PackedScene
	if scene:
		tree.change_scene_to_packed(scene)
	else:
		tree.change_scene_to_file(next_scene)
