extends Node
## Regression tests for v11 / 1.6.0. Run only with a disposable user directory.
var passed = 0
var failed = 0


func check(value: bool, title: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		push_error("V11 FAIL: " + title)


func settle() -> void:
	for i in 5:
		await get_tree().process_frame


func _ready() -> void:
	await settle()
	get_tree().root.theme = UIKit.build_theme()
	Settings.reduce_motion = true
	var pid = Profiles.create_profile("Проверка v11", "boy", "kid_a", 2)
	Profiles.select(pid)
	await check_fix_16_17()
	await check_welcome_no_skip_intro()
	check_english_audio_ducking()
	check_shape_recognizer()
	check_mult_v11()
	check_world_and_custom_art(pid)
	Profiles.delete_profile(pid)
	print("V11 REGRESSIONS: passed %d, failed %d" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func check_fix_16_17() -> void:
	var task = {"id": "fix-v11", "type": "fix", "tokens": ["14", "15", "16", "18"], "wrong": 3, "accept_wrong": [2, 3], "answer": "17", "options": ["17", "19", "20"], "highlight_context": [2, 3]}
	var view = TaskView.create(task)
	add_child(view)
	await settle()
	# Выбор 16 (индекс 2) и 17 должен засчитываться верно
	view._pick_token(2)
	view._pick_repl("17")
	check(view._context_label.visible and view._context_label.text == "16 → 17", "preview 16 -> 17 before check")
	var got_ok = false
	view.submitted.connect(func(ok: bool, _g: String): got_ok = ok)
	view._on_check()
	check(got_ok, "16 + 17 accepted as correct")
	check(view._tokens[2].text == "16" and view._tokens[3].text == "17", "tokens show 16 and 17")
	view.queue_free()
	await settle()


func check_welcome_no_skip_intro() -> void:
	var host = Control.new()
	var overlay = Control.new()
	add_child(host)
	add_child(overlay)
	UIKit.full_rect(host)
	UIKit.full_rect(overlay)
	Router.setup(host, overlay)
	Router.reset_to("welcome")
	await settle()
	var welcome = Router.current_screen()
	var has_skip_intro_btn = _find_button_text(welcome, "Пропустить знакомство")
	check(not has_skip_intro_btn, "no skip-onboarding button on first run")
	welcome.step = welcome._steps.find("tutorial")
	welcome._show()
	await settle()
	check(_find_button_text(welcome, "Пропустить первые задания"), "skip first tasks present on tutorial step")
	host.queue_free()
	overlay.queue_free()
	await settle()


func _find_button_text(node: Node, needle: String) -> bool:
	if node is Button and str(node.text).contains(needle):
		return true
	for c in node.get_children():
		if _find_button_text(c, needle):
			return true
	return false


func check_english_audio_ducking() -> void:
	check(Audio.is_english_text("Hello!"), "english detected")
	check(not Audio.is_english_text("Привет"), "russian not english")
	var ph = Audio.extract_english_phrases("Как перевести «apple» и «red»?")
	check(ph.has("apple") and ph.has("red"), "english phrases extracted")
	Audio.music_subject("eng")
	var spoke = Audio.speak_en("Hello!")
	check(spoke, "builtin english voice plays")
	check(Audio.is_music_ducked(), "music ducks when speaking english")
	Audio.stop_speech()
	Audio.stop_music()


func check_shape_recognizer() -> void:
	# Круг
	var circle = PackedVector2Array()
	for i in 36:
		var a = TAU * float(i) / 35.0
		circle.append(Vector2(200.0 + cos(a) * 80.0, 150.0 + sin(a) * 80.0))
	check(ShapeRecognizer.recognize([circle])["shape"] == "circle", "recognizes circle")
	# Треугольник
	var tri = PackedVector2Array([Vector2(200, 40), Vector2(300, 220), Vector2(100, 220), Vector2(200, 40)])
	check(ShapeRecognizer.recognize([tri])["shape"] == "triangle", "recognizes triangle")
	# Квадрат
	var sq = PackedVector2Array([Vector2(100, 60), Vector2(240, 60), Vector2(240, 200), Vector2(100, 200), Vector2(100, 60)])
	check(ShapeRecognizer.recognize([sq])["shape"] == "square", "recognizes square")
	# Прямоугольник
	var rect = PackedVector2Array([Vector2(60, 80), Vector2(320, 80), Vector2(320, 180), Vector2(60, 180), Vector2(60, 80)])
	check(ShapeRecognizer.recognize([rect])["shape"] == "rectangle", "recognizes rectangle")
	# Линия
	var line = PackedVector2Array([Vector2(50, 100), Vector2(150, 100), Vector2(260, 100)])
	check(ShapeRecognizer.recognize([line])["shape"] == "line", "recognizes line")
	# Обведение элемента
	var rects = [Rect2(20, 20, 80, 60), Rect2(160, 120, 80, 60)]
	check(ShapeRecognizer.pick_circled_item(circle, rects) == 1, "circle_pick selects enclosed item")


func check_mult_v11() -> void:
	check(MultTrainer.table_facts(2).size() == 8, "table x2 has 8 facts")
	MultTrainer.record_combo(5)
	var rank = MultTrainer.mastery_rank(2)
	check(int(rank["best_combo"]) >= 5, "best combo persisted")


func check_world_and_custom_art(pid: String) -> void:
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color("ffd43b"))
	check(Profiles.save_custom_art("sun", img, pid), "save custom sun")
	check(Profiles.save_custom_art("flag", img, pid), "save custom flag")
	check(Profiles.custom_texture("sun", pid) != null, "load custom sun")
	check(Profiles.custom_texture("flag", pid) != null, "load custom flag")
	Profiles.progress(pid)["stars"] = 10
	var ws = Profiles.world_state(pid)
	check(ws["bridges"][0] >= 1.0 and ws["bridges"][1] >= 1.0, "bridges progress with stars")
	check(bool(ws["unlocks"]["boat"]) and bool(ws["unlocks"]["rainbow"]), "world wonders unlock with stars")
