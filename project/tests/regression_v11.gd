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
	await check_v12_features(pid)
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
	var got_ok = [false]
	view.submitted.connect(func(ok: bool, _g: String): got_ok[0] = ok)
	view._on_check()
	check(got_ok[0], "16 + 17 accepted as correct")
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
	check(not _find_button_text(welcome, "Пропустить"), "no skip button on tutorial step")
	Router.reset_to("story")
	await settle()
	var story = Router.current_screen()
	check(not _find_button_text(story, "Пропустить"), "no skip button in story intro")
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


func check_v12_features(pid: String) -> void:
	# 1. Разные сюжеты для 2, 3 и 4 классов
	check(Story.CHAPTERS[2]["title"] != Story.CHAPTERS[3]["title"] and Story.CHAPTERS[3]["title"] != Story.CHAPTERS[4]["title"], "unique story chapters per grade")
	var l2 = Story.lines_before(0, "g2.math.rep20", 2)
	var l3 = Story.lines_before(0, "g3.math.rep_addsub", 3)
	var l4 = Story.lines_before(0, "g4.math.fin_geo", 4)
	check(l2[0][1] != l3[0][1] and l3[0][1] != l4[0][1], "unique intro lines per grade")

	# 2. Интерактивные часы, весы и линейка
	var clock_v = TaskView.create({"id": "t_clk", "type": "interactive_tool", "tool": "clock", "answer": "4:15", "start_h": 12, "start_m": 0})
	add_child(clock_v)
	await settle()
	clock_v._h = 4
	clock_v._m = 15
	var clk_ok = [false]
	clock_v.submitted.connect(func(ok: bool, _g: String): clk_ok[0] = ok)
	clock_v._on_check()
	check(clk_ok[0], "interactive clock accepts 4:15")
	clock_v.queue_free()

	var scale_v = TaskView.create({"id": "t_scl", "type": "interactive_tool", "tool": "scale", "answer": "350", "target_g": 350})
	add_child(scale_v)
	await settle()
	scale_v._on_pan = [200, 100, 50]
	var scl_ok = [false]
	scale_v.submitted.connect(func(ok: bool, _g: String): scl_ok[0] = ok)
	scale_v._on_check()
	check(scl_ok[0], "interactive scale accepts 350g")
	scale_v.queue_free()

	var ruler_v = TaskView.create({"id": "t_rul", "type": "interactive_tool", "tool": "ruler", "answer": "45", "max_cm": 8})
	add_child(ruler_v)
	await settle()
	ruler_v._cur_mm = 45
	var rul_ok = [false]
	ruler_v.submitted.connect(func(ok: bool, _g: String): rul_ok[0] = ok)
	ruler_v._on_check()
	check(rul_ok[0], "interactive ruler accepts 45mm")
	ruler_v.queue_free()

	# 3. Задачка дня, серия, наклейки, вкусняшки и арты питомцев
	check(not Profiles.is_daily_quest_done(pid), "daily quest initially available")
	var reward_name = Profiles.complete_daily_quest(pid)
	check(reward_name != "" and Profiles.is_daily_quest_done(pid), "daily quest completes and locks for today")
	check(Profiles.treats_count(pid) >= 4, "treats granted on daily quest")
	check(int(Profiles.progress(pid)["streak_days"]) >= 1, "streak days updated")
	for p_art in ["islands/hero_island", "world/hero_house", "world/hero_tree", "pets/cat_pet", "pets/owl_pet", "pets/fox_pet", "pets/dragon_pet", "stickers/quill_scroll"]:
		check(ArtLib.tex(p_art) != null, "generated art loaded: " + p_art)

	# 4. Экраны Остров Героя, Альбом наклеек и Блиц-дуэль с Робиком
	var hi = load("res://scripts/screens/hero_island_screen.gd").new()
	add_child(hi)
	hi.setup({})
	await settle()
	check(hi.get_child_count() > 0, "hero island screen renders")
	hi.queue_free()

	var st = load("res://scripts/screens/stickers_screen.gd").new()
	add_child(st)
	st.setup({})
	await settle()
	check(st.get_child_count() > 0, "stickers screen renders")
	st.queue_free()

	var ms = load("res://scripts/screens/mult_screen.gd").new()
	add_child(ms)
	ms.setup({})
	await settle()
	ms._start_blitz(false)
	await settle()
	check(ms.view_name == "blitz" and ms.bl_facts.size() == 8, "blitz duel with Robik starts")
	ms.queue_free()
	await settle()

	# 5. Новые аватары, пролог, готовое солнце, доски, сундук, стена дома, Байт-остров, меловая доска и спрайтшиты
	check(Profiles.AVATARS.size() == 4 and not Profiles.AVATARS.has("kid_b") and not Profiles.AVATARS.has("kid_e"), "exactly 4 animated kid avatars")
	check(Story.PROLOGUE_SCENES.size() == 6, "6 prologue scenes featuring Ametta")
	var pid2 = Profiles.create_profile("Новичок", "girl", "kid_f", 2)
	check(not Profiles.has_sun_returned(pid2), "new profile waits for sun return")
	Profiles.use_default_sun(pid2)
	check(Profiles.has_sun_returned(pid2) and Profiles.sun_texture(pid2) != null, "default SUN.png works")
	Profiles.add_planks(4, pid2)
	check(Profiles.planks_count(pid2) == 4, "planks accumulated")
	check(Profiles.is_chest_ready(pid2), "daily chest ready on new profile")
	var cres = Profiles.claim_daily_chest(pid2)
	check(bool(cres.get("ok", false)) and not Profiles.is_chest_ready(pid2), "daily chest claims once per day")
	var wimg = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	wimg.fill(Color("ff922b"))
	check(Profiles.save_custom_art("house_wall", wimg, pid2) and Profiles.custom_texture("house_wall", pid2) != null, "house_wall art saves and loads")
	Profiles.delete_profile(pid2)

	for new_art in ["islands/mult", "islands/info", "bg/island_mult", "bg/island_info", "world/sun", "world/doska", "world/hero_island_wide", "world/chest_0", "world/chest_3", "cutscene/explosion_sheet", "characters/anim/lumik/walk", "pets/anim/fox/walk"]:
		check(ArtLib.tex(new_art) != null, "new asset loaded: " + new_art)

	var board = ChalkboardOverlay.new()
	add_child(board)
	board.open_board()
	check(board.visible, "chalkboard opens")
	board.close_board()
	check(not board.visible, "chalkboard closes")
	board.queue_free()

	var inf = load("res://scripts/screens/info_island_screen.gd").new()
	add_child(inf)
	inf.setup({})
	await settle()
	check(inf.get_child_count() > 0, "info island screen renders")
	inf.queue_free()
	await settle()
