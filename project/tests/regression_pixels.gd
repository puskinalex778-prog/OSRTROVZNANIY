extends Node
## Run with a disposable user directory.

var failures: Array[String] = []
var shots := ""


func _ready() -> void:
	await get_tree().process_frame
	get_tree().root.theme = UIKit.build_theme()
	var host := Control.new()
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(host)
	add_child(overlay)
	UIKit.full_rect(host)
	UIKit.full_rect(overlay)
	Router.setup(host, overlay)
	Settings.reduce_motion = true
	Settings.speech_on = false
	shots = OS.get_environment("ISLANDS_TEST_SHOTS")

	Profiles.create_profile("Проверка Пикселей", "boy", "kid_a", 2)
	Router.reset_to("welcome")
	await _frame()
	var menu_track: AudioStream = Audio._active.stream
	_expect(Audio.current_music() == "start" and menu_track is AudioStreamMP3, "welcome starts the attached MP3")
	if menu_track is AudioStreamMP3:
		_expect(menu_track.loop and menu_track.get_length() > 0.0, "MP3 has an active playback loop")
	Settings.music_on = false
	Audio.apply_settings()
	_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "start track follows music mute")
	Settings.music_on = true
	Audio.apply_settings()
	var welcome := Router.current_screen()
	welcome.step = welcome._steps.find("avatar")
	welcome._show()
	await _frame()
	var kids: Array[CharacterView] = []
	_find_kids(welcome, kids)
	_expect(kids.size() == 4 and kids.all(func(k): return k.still_preview and k.state == "idle"), "all four avatars start still")
	if kids.size() == 4:
		Settings.reduce_motion = false
		kids[2].tapped.emit()
		_expect(kids[2].state == "wave" and kids[0].state == "idle", "only selected avatar waves")
		await get_tree().create_timer(1.4).timeout
		_expect(kids[2].state == "idle", "selected avatar stops after one animation")
		Settings.reduce_motion = true

	Router.reset_to("map")
	_expect(Audio.current_music() == "map", "map replaces start music")
	await get_tree().create_timer(0.55).timeout
	var scene := Router.current_screen()
	_expect(Router.current_name() == "story" and scene._is_prologue, "fresh map starts the cutscene")
	scene._advance()
	await _frame("prologue")
	for i in range(Story.PROLOGUE_SCENES.size() - 1):
		scene._advance()
	await _frame("sun")
	var studio := Router.current_screen()
	_expect(Profiles.can_draw("sun", false), "sun allowed after prologue")
	var canvas: Control = studio._canvas
	var start := canvas.size * Vector2(0.70, 0.38)
	var end := canvas.size * Vector2(0.79, 0.49)
	_pointer(canvas, start, true)
	var drag := InputEventMouseMotion.new()
	drag.position = canvas.get_global_transform_with_canvas() * end
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(drag, true)
	_pointer(canvas, end, false)
	_expect(studio._surface.get_pixelv(studio._pixel(start)).a > 0.9, "pencil begins under pointer")
	_expect(studio._surface.get_pixelv(studio._pixel(end)).a > 0.9, "pencil follows pointer")
	_expect(studio._surface.get_pixel(0, 0).a == 0.0, "pencil does not mark the upper left")
	studio._select_tool("⭐")
	_pointer(canvas, canvas.size * Vector2(0.25, 0.55), true)
	_pointer(canvas, canvas.size * Vector2(0.25, 0.55), false)
	_expect(studio._surface.get_pixelv(studio._pixel(canvas.size * Vector2(0.25, 0.55))).a > 0.5, "sticker rendered into exported image")
	studio._select_tool("eraser")
	_pointer(canvas, start, true)
	_pointer(canvas, start, false)
	_expect(studio._surface.get_pixelv(studio._pixel(start)).a == 0.0, "eraser makes painted pixels transparent")
	studio._save()
	await _frame()
	_expect(Profiles.has_sun_returned() and not Profiles.can_draw("sun", false), "saving locks prologue drawing")
	_expect(Profiles.sun_texture().get_image().get_pixel(0, 0).a == 0.0, "saved sun is transparent")

	_expect(Router.current_name() == "voyage", "sun drawing continues directly into voyage")
	_expect(Audio.current_music() == "map", "voyage keeps map music")
	_expect(not Profiles.world_state()["unlocks"]["ladder"], "new route requires construction")
	Router.reset_to("map")
	await _frame()
	var map := Router.current_screen()
	map._open_island("math", false)
	_expect(Router.current_name() == "map", "locked island cannot be opened")
	Router.go("story")
	await _frame("voyage")
	_expect(Router.current_name() == "voyage", "story opens the material puzzle")
	_expect(Profiles.advance_expedition(0) and not Profiles.advance_expedition(0), "planks earned once")
	_expect(Profiles.advance_expedition(1) and Profiles.advance_expedition(2), "rope and planks build a ladder")
	_expect(Profiles.world_state()["unlocks"]["ladder"], "ladder is available")
	_expect(Profiles.can_draw("flag", true), "first flag is free in story")
	var flag := Image.create_empty(32, 24, false, Image.FORMAT_RGBA8)
	flag.fill(Color.WHITE)
	_expect(Profiles.commit_drawing("flag", flag, true) and int(Profiles.progress()["stars"]) == 0, "first flag saves for free")
	_expect(not Profiles.can_draw("flag", true) and not Profiles.can_draw("flag", false), "first flag cannot be repeated for free")
	Profiles.progress()["stars"] = 6
	_expect(Profiles.commit_drawing("flag", flag, false) and int(Profiles.progress()["stars"]) == 0, "second flag spends exactly six stars")
	_expect(not Profiles.commit_drawing("flag", flag, false), "insufficient stars prevent another redraw")

	for i in Profiles.BRIDGE_COUNT:
		var topic: String = Profiles.story_route()[i]
		_expect(not Profiles.build_story_bridge(), "needs story materials for bridge %d" % i)
		Profiles.finish_lesson(topic, 10, 10, 10, 0.0, "lesson")
		_expect(not Profiles.build_story_bridge(), "normal lesson does not unlock story bridge %d" % i)
		Profiles.complete_story_step(topic)
		_expect(Profiles.build_story_bridge(), "builds bridge %d after story lesson" % i)
		_expect(Profiles.world_state()["bridges"][i] == 1.0, "map displays bridge %d" % i)
	Router.reset_to("map")
	await _frame("map")
	Router.go("hero_island")
	await _frame("home")
	var home := Router.current_screen()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = home._house_rect.get_center()
	home._on_scene_input(mouse)
	await _frame("wall")
	_expect(Router.current_name() == "studio" and Router.current_screen()._kind == "house_wall", "wall opens from the house on the island")
	Router.back()
	await _frame()

	Router.go("parent_tasks", {"topic": "g2.info.sequence"})
	await _frame()
	_expect(Router.current_name() == "parent_tasks", "parent can list exercises")
	var before := Profiles.progress().duplicate(true)
	Router.go("lesson", {"topic": "g2.info.sequence", "mode": "preview", "task": "g2.info.sequence-004"})
	await _frame("robot")
	var lesson := Router.current_screen()
	for direction in lesson.queue[0]["answer"]:
		lesson.view._add_command(direction)
	lesson.view._on_check()
	_expect(lesson.solved == 1, "robot moves to star")
	lesson._next()
	_expect(before == Profiles.progress(), "parent preview never changes progress")
	Router.go("lesson", {"topic": "g3.info.codes", "mode": "preview", "task": "g3.info.codes-004"})
	await _frame("pixels")
	lesson = Router.current_screen()
	for coord in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		lesson.view._toggle(coord)
	lesson.view._on_check()
	_expect(lesson.solved == 1, "pixel grid accepts only coded cells")
	Router.go("lesson", {"topic": "g4.info.binary", "mode": "preview", "task": "g4.info.binary-001"})
	await _frame("bits")
	lesson = Router.current_screen()
	lesson.view._toggle(4)
	lesson.view._toggle(1)
	lesson.view._on_check()
	_expect(lesson.solved == 1, "binary lamps encode 5")
	Router.go("lesson", {"topic": "g3.info.algorithms", "mode": "preview", "task": "g3.info.algorithms-001"})
	await _frame()
	lesson = Router.current_screen()
	for direction in lesson.queue[0]["answer"]:
		lesson.view._add_command(direction)
	_expect(lesson.view._cursor == lesson.view._start, "program stays queued until Run")
	await lesson.view._on_check()
	_expect(lesson.solved == 1, "queued program runs in order")
	_expect(Content.load_errors.is_empty(), "all tested banks load")
	print("PIXELS REGRESSION: %d failures" % failures.size())
	get_tree().quit(1 if not failures.is_empty() else 0)


func _expect(value: bool, label: String) -> void:
	if not value:
		failures.append(label)
		push_error(label)


func _frame(shot: String = "") -> void:
	for i in 5:
		await get_tree().process_frame
	if not shot.is_empty() and not shots.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join(shot + ".png"))


func _pointer(canvas: Control, point: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = canvas.get_global_transform_with_canvas() * point
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	get_viewport().push_input(ev, true)


func _find_kids(node: Node, out: Array[CharacterView]) -> void:
	if node is CharacterView and node.kind in Profiles.AVATARS:
		out.append(node)
	for child in node.get_children():
		_find_kids(child, out)
