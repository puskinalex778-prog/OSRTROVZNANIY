extends BaseScreen
## Мастерская таблицы умножения: сундучки по таблицам ×2..×9, игровой «Звёздный штурм»
## с комбо-сериями и Босс-примером, исследование (группы, массивы, перестановка, деление),
## программа запоминания, 8 режимов практики и трудные факты.

const EX_ICONS := ["🍓", "⭐", "🚀", "💎"]

var area: VBoxContainer
var view_name = "hub"
var mentor: CharacterView
# исследование
var ex_groups = 3
var ex_items = 4
var ex_as_array = false
var ex_built = 99
var ex_icon_idx = 0
var ex_canvas: Control
var ex_info: Label
# тренировка
var tr_tasks: Array = []
var tr_idx = 0
var tr_right = 0
var tr_combo = 0
var tr_max_combo = 0
var tr_t0 = 0.0
var tr_tries = 0
var tr_title = ""
var tr_is_quest = false
var tr_reward_stars = 0
# блиц-дуэль с Робиком
var bl_facts: Array = []
var bl_idx = 0
var bl_my_score = 0
var bl_bot_score = 0
var bl_hard = false
var bl_round_resolved = false
var bl_gen = 0
var bl_bot_status: Label
var bl_score_lbl: Label
var bl_my_bar: ProgressBar
var bl_bot_bar: ProgressBar


func setup(_params: Dictionary) -> void:
	set_meta("learning", true)
	make_layout("island_mult", 20, 0.0)
	Audio.music_subject("math")
	var bar = UIKit.top_bar("✖️ Мастерская умножения", Router.back)
	var board = ChalkboardOverlay.new()
	bar.add_child(ChalkboardOverlay.make_toggle_button(board))
	root.add_child(bar)
	var body = UIKit.hbox(12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mentor = CharacterView.new("robot", Vector2(170, 210))
	mentor.size_flags_vertical = Control.SIZE_SHRINK_END
	body.add_child(mentor)
	var card = UIKit.panel(Color(1, 1, 1, 0.97), 26, 20)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area = UIKit.vbox(14)
	card.add_child(UIKit.scroll(area))
	body.add_child(card)
	root.add_child(body)
	add_child(board)
	_hub()


func on_back() -> bool:
	if view_name != "hub":
		_hub()
		return true
	return false


func _clear(name: String) -> void:
	view_name = name
	for c in area.get_children():
		c.queue_free()


func _h(t: String, size: int = 30) -> void:
	area.add_child(UIKit.label(t, size, UIKit.C_TEXT, "title", HORIZONTAL_ALIGNMENT_CENTER))


func _p(t: String, size: int = 22, col: Color = UIKit.C_TEXT) -> Label:
	var l = UIKit.label(t, size, col, "body", HORIZONTAL_ALIGNMENT_CENTER)
	area.add_child(l)
	return l


# ---------------- главная ----------------
func _hub() -> void:
	_clear("hub")
	mentor.set_state("wave", 1.5)
	var grade = Profiles.current_grade()
	var rank = MultTrainer.mastery_rank(grade)

	# Карточка статуса и мотивации
	var banner = UIKit.panel(Color("eef2ff"), 22, 16)
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bv = UIKit.vbox(8)
	var btop = UIKit.hbox(12)
	btop.add_child(UIKit.nowrap(UIKit.label(str(rank["title"]), 26, rank["color"], "title")))
	btop.add_child(UIKit.spacer())
	btop.add_child(UIKit.nowrap(UIKit.label("🔥 Рекорд серии: %d" % int(rank["best_combo"]), 20, Color("e8590c"), "bold")))
	bv.add_child(btop)
	var pbar = ProgressBar.new()
	pbar.max_value = int(rank["total"])
	pbar.value = mini(int(rank["mastered"]), int(rank["total"]))
	pbar.custom_minimum_size = Vector2(0, 22)
	pbar.show_percentage = false
	bv.add_child(pbar)
	bv.add_child(UIKit.label("Освоено фактов: %d из %d · За победы в штурме и сундучках ты получаешь ⭐ для постройки мостиков!" % [int(rank["mastered"]), int(rank["total"])], 18, UIKit.C_MUTED))
	banner.add_child(bv)
	area.add_child(banner)

	# Главные игровые кнопки: Звёздный штурм + Блиц-дуэль с Робиком
	var play_row = UIKit.hbox(12)
	play_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var storm = UIKit.button("⚡ Звёздный штурм\n(Комбо + Босс + ⭐)", Color("f08c00"), 21, Vector2(0, 84))
	storm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	storm.pressed.connect(func(): _start_training(8, MultTrainer.daily_plan(grade, 10), "⚡ Звёздный штурм", true))
	play_row.add_child(storm)
	var blitz = UIKit.button("⚔️ Блиц-дуэль с Робиком\n(Кто быстрее зажжёт 8 лампочек!)", Color("ae3ec9"), 21, Vector2(0, 84))
	blitz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blitz.pressed.connect(_blitz_menu)
	play_row.add_child(blitz)
	area.add_child(play_row)

	# Карта сундучков по таблицам ×2..×9
	area.add_child(UIKit.label("🎁 Сундучки таблицы умножения — открой каждый!", 22, UIKit.C_TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	var chests = GridContainer.new()
	chests.columns = 4
	chests.add_theme_constant_override("h_separation", 10)
	chests.add_theme_constant_override("v_separation", 10)
	chests.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var allowed = MultTrainer.allowed_tables(grade)
	for n in range(2, 10):
		var avail = allowed.has(n)
		var pct = int(round(MultTrainer.table_progress(n) * 100.0))
		var icon = "🏆" if pct >= 85 else ("🎁" if avail else "🔒")
		var col = Color("2f9e44") if pct >= 85 else (Color("4c6ef5") if avail else Color("adb5bd"))
		var cb = UIKit.button("%s ×%d\n%d%%" % [icon, n, pct], col, 20, Vector2(0, 78))
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.disabled = not avail
		var num: int = n
		cb.pressed.connect(func(): _start_training(8, MultTrainer.table_facts(num), "🎁 Сундучок ×%d" % num, true))
		chests.add_child(cb)
	area.add_child(chests)

	# Основные разделы
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it in [["🔍 Фабрика умножения", Color("1098ad"), _explorer], ["📅 Программа запоминания", Color("7048e8"), _program],
			["🎯 Практика (8 режимов)", Color("3b5bdb"), _practice_menu], ["🧩 Трудные факты", Color("e8590c"), _hard]]:
		var b = UIKit.button(it[0], it[1], 22, Vector2(0, 74))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(it[2])
		grid.add_child(b)
	area.add_child(grid)

	area.add_child(UIKit.label("Карта твоих знаний (зелёный — знаешь твёрдо, жёлтый — учишь, красный — повторить)", 17, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))
	area.add_child(_heatmap(grade))
	if grade == 2:
		_p("Во 2 классе открыты таблицы: ×%s." % ", ×".join(PackedStringArray(allowed.map(func(x): return str(x)))), 17, UIKit.C_MUTED)


func _heatmap(grade: int) -> Control:
	var g = GridContainer.new()
	g.columns = 11
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 3)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for y in range(0, 11):
		for x in range(0, 11):
			var l = Label.new()
			l.custom_minimum_size = Vector2(46, 32)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 15)
			var bgc = Color("e9ecef")
			if y == 0 and x == 0:
				l.text = "×"
				bgc = Color("bac8ff")
			elif y == 0 or x == 0:
				l.text = str(maxi(x, y))
				bgc = Color("bac8ff")
			else:
				l.text = str(x * y)
				var k = MultTrainer.key(x, y)
				if not MultTrainer.fact_allowed(k, grade):
					bgc = Color("f8f9fa")
					l.add_theme_color_override("font_color", Color("ced4da"))
				else:
					var f: Dictionary = MultTrainer.fact(k)
					if int(f["seen"]) == 0:
						bgc = Color("dee2e6")
					elif int(f["box"]) <= 1:
						bgc = Color("ffc9c9")
					elif int(f["box"]) <= 3:
						bgc = Color("ffec99")
					else:
						bgc = Color("b2f2bb")
			var sbx = UIKit.sb(bgc, 6, 0, Color.TRANSPARENT, 0, 2)
			l.add_theme_stylebox_override("normal", sbx)
			g.add_child(l)
	return g


# ---------------- исследование ----------------
func _explorer() -> void:
	_clear("explorer")
	MultTrainer.data()["explored"] = true
	Profiles.save_progress()
	Profiles.award("mult_explorer")
	mentor.set_state("explain", 3.0)
	_h("Фабрика умножения")
	_p("Умножение — это сложение одинаковых групп. Собери свою фабрику и посмотри, как растёт число!", 20)
	ex_canvas = Control.new()
	ex_canvas.custom_minimum_size = Vector2(700, 280)
	ex_canvas.draw.connect(_draw_explorer)
	area.add_child(ex_canvas)
	ex_info = UIKit.label("", 26, UIKit.C_TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	area.add_child(ex_info)
	var row = UIKit.hbox(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_stepper("Групп", _chg_groups))
	row.add_child(_stepper("В группе", _chg_items))
	var theme_btn = UIKit.button("🎨 " + EX_ICONS[ex_icon_idx], Color("ae3ec9"), 24, Vector2(106, 62))
	theme_btn.pressed.connect(func():
		ex_icon_idx = (ex_icon_idx + 1) % EX_ICONS.size()
		theme_btn.text = "🎨 " + EX_ICONS[ex_icon_idx]
		Audio.sfx("pop")
		ex_canvas.queue_redraw())
	row.add_child(theme_btn)
	area.add_child(row)
	var row2 = UIKit.hbox(12)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	var step = UIKit.button("▶ По шагам", Color("1098ad"), 20, Vector2(0, 64))
	step.pressed.connect(_build_steps)
	var arr = UIKit.button("▦ Группы ↔ ряды", Color("7048e8"), 20, Vector2(0, 64))
	arr.pressed.connect(func():
		ex_as_array = not ex_as_array
		_upd_ex())
	var swap = UIKit.button("⇄ Поменять", Color("f08c00"), 20, Vector2(0, 64))
	swap.pressed.connect(func():
		var t = ex_groups
		ex_groups = ex_items
		ex_items = t
		ex_groups = clampi(ex_groups, 1, 9)
		ex_items = clampi(ex_items, 1, 9)
		_upd_ex()
		UIKit.toast(self, "Предметов столько же! От перестановки множителей произведение не меняется.", UIKit.C_OK, 3.0))
	var div = UIKit.button("➗ Деление", UIKit.C_OK, 20, Vector2(0, 64))
	div.pressed.connect(func():
		var total = ex_groups * ex_items
		UIKit.toast(self, "%d разложили в %d групп(ы) поровну — по %d. Значит %d : %d = %d, а %d : %d = %d." % [total, ex_groups, ex_items, total, ex_groups, ex_items, total, ex_items, ex_groups], UIKit.C_PRIMARY, 5.0))
	for b in [step, arr, swap, div]:
		row2.add_child(b)
	area.add_child(row2)
	ex_built = 99
	_upd_ex()


func _stepper(title: String, cb: Callable) -> Control:
	var h = UIKit.hbox(8)
	h.add_child(UIKit.nowrap(UIKit.label(title, 22, UIKit.C_TEXT, "bold")))
	var m = UIKit.button("−", Color("fa5252"), 30, Vector2(62, 60))
	m.pressed.connect(cb.bind(-1))
	var p = UIKit.button("+", UIKit.C_OK, 30, Vector2(62, 60))
	p.pressed.connect(cb.bind(1))
	h.add_child(m)
	h.add_child(p)
	return h


func _chg_groups(d: int) -> void:
	ex_groups = clampi(ex_groups + d, 1, 9)
	ex_built = 99
	_upd_ex()


func _chg_items(d: int) -> void:
	ex_items = clampi(ex_items + d, 1, 9)
	ex_built = 99
	_upd_ex()


func _upd_ex() -> void:
	var shown = mini(ex_built, ex_groups)
	var parts = PackedStringArray()
	for i in shown:
		parts.append(str(ex_items))
	var sum_txt = " + ".join(parts) if shown > 0 else "0"
	ex_info.text = "%s = %d\n%d · %d = %d   (%d взять %d раз)" % [sum_txt, shown * ex_items, ex_items, shown, shown * ex_items, ex_items, shown]
	ex_canvas.queue_redraw()
	Audio.sfx("pop")


func _build_steps() -> void:
	ex_built = 0
	_upd_ex()
	for i in ex_groups:
		await get_tree().create_timer(0.65 if not Settings.reduce_motion else 0.2).timeout
		if not is_instance_valid(ex_canvas) or view_name != "explorer":
			return
		ex_built = i + 1
		_upd_ex()
	mentor.set_state("happy", 1.5)


func _draw_explorer() -> void:
	var c = ex_canvas
	var emoji = UIKit.font("emoji")
	var ic = EX_ICONS[ex_icon_idx]
	var shown = mini(ex_built, ex_groups)
	if ex_as_array:
		var cell = minf(c.size.x / 10.0, c.size.y / 9.5)
		var o = Vector2((c.size.x - cell * ex_items) * 0.5, (c.size.y - cell * ex_groups) * 0.5)
		for y in shown:
			c.draw_rect(Rect2(o + Vector2(-6, y * cell + 2), Vector2(cell * ex_items + 12, cell - 4)), Color("fff3bf"))
			for x in ex_items:
				c.draw_string(emoji, o + Vector2(x * cell + cell * 0.1, y * cell + cell * 0.8), ic, HORIZONTAL_ALIGNMENT_LEFT, -1, int(cell * 0.7))
		return
	var cols = mini(ex_groups, 5)
	var bw = c.size.x / cols
	var rows = int(ceil(ex_groups / float(cols)))
	var bh = c.size.y / rows
	for i in shown:
		var r = Rect2((i % cols) * bw + 6, (i / cols) * bh + 6, bw - 12, bh - 12)
		c.draw_style_box(UIKit.sb(Color("e7f5ff"), 16, 3, Color("74c0fc")), r)
		var per = 3
		for j in ex_items:
			var p = r.position + Vector2((j % per + 0.5) * r.size.x / per, (j / per + 0.55) * r.size.y / 3.2)
			c.draw_string(emoji, p - Vector2(14, -12), ic, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)


# ---------------- программа ----------------
func _program() -> void:
	_clear("program")
	var grade = Profiles.current_grade()
	var cur = MultTrainer.current_stage(grade)
	_h("Программа запоминания")
	_p("Учим таблицу по шагам: сначала лёгкие приёмы, потом трудные факты. Каждый день — короткая тренировка!", 20, UIKit.C_MUTED)
	var today = UIKit.button("▶ Тренировка дня (12 заданий)", UIKit.C_OK, 24, Vector2(0, 80))
	today.pressed.connect(func(): _start_training(8 if MultTrainer.mastered_facts(grade).size() > 20 else 1, MultTrainer.daily_plan(grade, 12), "Тренировка дня", true))
	area.add_child(today)
	for i in MultTrainer.STAGES.size():
		var st: Dictionary = MultTrainer.STAGES[i]
		var avail = MultTrainer.stage_available(i, grade)
		var pct = int(MultTrainer.stage_progress(i) * 100)
		var p = UIKit.panel(Color("ebfbee") if pct >= 80 else (Color("fff9db") if i == cur else Color("f8f9fa")), 18, 14)
		var v = UIKit.vbox(4)
		var head = "%s Шаг %d. %s — %d%%" % ["✅" if pct >= 80 else ("▶" if i == cur else ("🔒" if not avail else "•")), i + 1, st["title"], pct]
		v.add_child(UIKit.label(head, 22, UIKit.C_TEXT, "bold"))
		v.add_child(UIKit.label("Приём: " + st["tip"], 19))
		if avail and i > 0:
			var b = UIKit.button("Тренировать этот шаг", Color("5c7cfa"), 18, Vector2(260, 54))
			var idx = i
			b.pressed.connect(func(): _start_training(1, MultTrainer.stage_facts(idx), st["title"], true))
			v.add_child(b)
		elif i == 0:
			var b0 = UIKit.button("Открыть фабрику", Color("1098ad"), 18, Vector2(260, 54))
			b0.pressed.connect(_explorer)
			v.add_child(b0)
		elif not avail:
			v.add_child(UIKit.label("Откроется, когда в учебном маршруте ты дойдёшь до этой таблицы.", 17, UIKit.C_MUTED))
		p.add_child(v)
		area.add_child(p)


# ---------------- практика ----------------
func _practice_menu() -> void:
	_clear("practice")
	_h("Практика (8 режимов)")
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m in MultTrainer.MODES:
		var b = UIKit.button("%d. %s" % [m["id"], m["title"]], Color("4c6ef5"), 22, Vector2(0, 78))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mid: int = m["id"]
		b.pressed.connect(func(): _start_training(mid, [], m["title"], false))
		grid.add_child(b)
	area.add_child(grid)
	_p("В каждой тренировке 10–12 заданий. Смешанное повторение берёт уже освоенные факты.", 18, UIKit.C_MUTED)


func _hard() -> void:
	_clear("hard")
	var grade = Profiles.current_grade()
	var hard = MultTrainer.hard_facts(grade, 10)
	_h("Трудные факты")
	if hard.is_empty():
		_p("Пока трудных фактов нет. Потренируйся — и они появятся здесь, если что-то будет получаться не сразу.", 22)
		return
	var flow = UIKit.flow(10)
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	for k in hard:
		var f: Dictionary = MultTrainer.fact(k)
		var ab = MultTrainer.parse_key(k)
		var p = UIKit.panel(Color("fff5f5"), 16, 12)
		p.add_child(UIKit.label("%d × %d = %d\nверно %d · ошибок %d" % [ab[0], ab[1], ab[0] * ab[1], int(f["right"]), int(f["wrong"])], 20, UIKit.C_TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
		flow.add_child(p)
	area.add_child(flow)
	var b = UIKit.button("▶ Победить трудные факты (+⭐)", Color("e8590c"), 24, Vector2(0, 80))
	b.pressed.connect(func(): _start_training(8, hard, "🧩 Трудные факты", true))
	area.add_child(b)


# ---------------- тренировка ----------------
func _start_training(mode: int, facts: Array, title: String, is_quest: bool = false) -> void:
	var grade = Profiles.current_grade()
	var count = 10 if is_quest else 12
	var list = MultTrainer.facts_for_training(grade, mode, count, facts)
	tr_tasks = []
	for i in list.size():
		var tk = MultTrainer.make_task(list[i], mode, i)
		if is_quest and i == list.size() - 1:
			tk["_boss"] = true
		tr_tasks.append(tk)
	tr_idx = 0
	tr_right = 0
	tr_combo = 0
	tr_max_combo = 0
	tr_title = title
	tr_is_quest = is_quest
	tr_reward_stars = 0
	_show_tr()


func _show_tr() -> void:
	_clear("training")
	if tr_idx >= tr_tasks.size():
		_tr_finish()
		return
	var t: Dictionary = tr_tasks[tr_idx]
	var is_boss = bool(t.get("_boss", false))
	tr_tries = 0
	tr_t0 = Time.get_ticks_msec()
	var hdr = UIKit.hbox(12)
	hdr.add_child(UIKit.label("%s · %d / %d" % [tr_title, tr_idx + 1, tr_tasks.size()], 20, UIKit.C_MUTED, "bold"))
	hdr.add_child(UIKit.spacer())
	if tr_combo >= 2:
		hdr.add_child(UIKit.nowrap(UIKit.label("🔥 Серия ×%d!" % tr_combo, 22, Color("e8590c"), "title")))
	area.add_child(hdr)
	if is_boss:
		var bp = UIKit.panel(Color("fff3bf"), 16, 10)
		bp.add_child(UIKit.label("👑 БОСС-ПРИМЕР! Реши с первой попытки и получи бонусную ⭐!", 20, Color("d9480f"), "bold", HORIZONTAL_ALIGNMENT_CENTER))
		area.add_child(bp)
	area.add_child(UIKit.label(str(t["prompt"]), 40, UIKit.C_TEXT, "title", HORIZONTAL_ALIGNMENT_CENTER))
	if t.has("pic"):
		var pv = PicView.new(t["pic"])
		pv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		area.add_child(pv)
	var v = TaskView.create(t)
	v.submitted.connect(func(ok: bool, given: String): _tr_answer(v, ok, given))
	area.add_child(v)
	var hint = UIKit.button("💡 Приём", Color("fab005"), 20, Vector2(180, 58))
	hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hint.pressed.connect(func():
		tr_tries = maxi(tr_tries, 1)
		t["_hint"] = true
		mentor.set_state("explain", 2.0)
		UIKit.toast(self, "💡 " + str(t.get("hint", "")), UIKit.C_TEXT, 4.0))
	area.add_child(hint)


func _tr_answer(v: TaskView, ok: bool, given: String) -> void:
	var t: Dictionary = tr_tasks[tr_idx]
	var ms = Time.get_ticks_msec() - int(tr_t0)
	var first = tr_tries == 0 and not t.get("_hint", false)
	tr_tries += 1
	if ok:
		if first:
			tr_right += 1
			tr_combo += 1
			tr_max_combo = maxi(tr_max_combo, tr_combo)
			MultTrainer.record_combo(tr_max_combo)
			Audio.play_combo_correct(tr_combo)
			if tr_combo >= 5:
				Profiles.unlock_sticker("lightning")
			if tr_combo in [3, 5, 8, 10]:
				Audio.sfx("star")
				ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.55, 0.4), 40, 0.85)
				UIKit.toast(self, "🔥 ОГОНЬ! Серия %d подряд!" % tr_combo, Color("e8590c"), 1.6)
			if bool(t.get("_boss", false)):
				tr_reward_stars += 1
				ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.55, 0.35), 70, 1.0)
		else:
			Audio.sfx("correct")
			tr_combo = 0
		mentor.set_state("happy", 1.2)
		MultTrainer.record(str(t["fact"]), first, ms)
		Profiles.record_answer(t, "first" if first else ("hint" if t.get("_hint", false) else "corrected"), given, tr_tries, t.get("_hint", false), "mult")
		await get_tree().create_timer(0.7).timeout
		tr_idx += 1
		_show_tr()
	elif tr_tries < 2:
		tr_combo = 0
		Audio.sfx("wrong")
		mentor.set_state("support", 1.5)
		UIKit.toast(self, "Попробуй ещё раз. 💡 " + str(t.get("hint", "")), UIKit.C_BAD, 3.0)
		v.retry()
	else:
		tr_combo = 0
		Audio.sfx("wrong")
		v.reveal_answer()
		MultTrainer.record(str(t["fact"]), false, ms)
		Profiles.record_answer(t, "failed", given, tr_tries, t.get("_hint", false), "mult")
		var nb = UIKit.button("Понятно → %s" % str(t.get("explanation", "")), UIKit.C_PRIMARY, 20, Vector2(0, 70))
		nb.pressed.connect(func():
			tr_idx += 1
			_show_tr())
		area.add_child(nb)


func _tr_finish() -> void:
	if tr_is_quest and tr_right * 10 >= tr_tasks.size() * 6:
		tr_reward_stars += 2 if tr_right * 10 >= tr_tasks.size() * 8 else 1
	if tr_reward_stars > 0:
		Profiles.progress()["stars"] = int(Profiles.progress().get("stars", 0)) + tr_reward_stars
	Profiles.save_progress()
	Achievements.check_all()
	mentor.set_state("finish")
	Audio.sfx("levelup")
	ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.55, 0.35), 85, 1.1)
	_h("Тренировка завершена!", 36)
	_p("С первой попытки: %d из %d  ·  Лучшая серия: 🔥 %d" % [tr_right, tr_tasks.size(), tr_max_combo], 24)
	if tr_reward_stars > 0:
		_p("Награда: +%d ⭐ в копилку Архипелага!" % tr_reward_stars, 26, Color("e8590c"))
	area.add_child(_heatmap(Profiles.current_grade()))
	var b = UIKit.button("В мастерскую", UIKit.C_OK, 24, Vector2(260, 76))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_hub)
	area.add_child(b)


# ---------------- Блиц-дуэль с Робиком ----------------
func _blitz_menu() -> void:
	_clear("blitz_menu")
	mentor.set_state("wave", 1.5)
	_h("⚔️ Блиц-дуэль с Робиком", 34)
	_p("Впереди 8 быстрых примеров! Кто первым нажмёт верный ответ, тот зажигает лампочку! Робик тоже умеет ошибаться и задумываться — попробуй его обогнать!", 21, UIKit.C_TEXT)
	var row = UIKit.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var easy = UIKit.button("🙂 Дружеский темп\n(Робик думает 5–8 сек)", Color("2fc26b"), 22, Vector2(310, 108))
	easy.pressed.connect(func(): _start_blitz(false))
	var hard = UIKit.button("⚡ Темп чемпиона\n(Робик думает 3–5.5 сек)", Color("f08c00"), 22, Vector2(310, 108))
	hard.pressed.connect(func(): _start_blitz(true))
	row.add_child(easy)
	row.add_child(hard)
	area.add_child(row)


func _start_blitz(hard: bool) -> void:
	bl_hard = hard
	bl_facts = MultTrainer.facts_for_training(Profiles.current_grade(), 8, 8)
	bl_idx = 0
	bl_my_score = 0
	bl_bot_score = 0
	bl_gen += 1
	_show_blitz_round()


func _show_blitz_round() -> void:
	_clear("blitz")
	if bl_idx >= bl_facts.size():
		_finish_blitz()
		return
	bl_gen += 1
	var my_gen = bl_gen
	bl_round_resolved = false

	# Табло гонки
	var board = UIKit.panel(Color("f3f0ff"), 20, 14)
	var bv = UIKit.vbox(8)
	bl_score_lbl = UIKit.label("Раунд %d / %d  ·  Ты %d : %d 🤖 Робик" % [bl_idx + 1, bl_facts.size(), bl_my_score, bl_bot_score], 22, UIKit.C_TEXT, "title", HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(bl_score_lbl)

	var r_you = UIKit.hbox(10)
	r_you.add_child(UIKit.nowrap(UIKit.label("🧑 Ты:", 18, UIKit.C_PRIMARY, "bold")))
	bl_my_bar = ProgressBar.new()
	bl_my_bar.max_value = bl_facts.size()
	bl_my_bar.value = bl_my_score
	bl_my_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bl_my_bar.custom_minimum_size = Vector2(0, 18)
	bl_my_bar.show_percentage = false
	r_you.add_child(bl_my_bar)
	bv.add_child(r_you)

	var r_bot = UIKit.hbox(10)
	r_bot.add_child(UIKit.nowrap(UIKit.label("🤖 Робик:", 18, Color("ae3ec9"), "bold")))
	bl_bot_bar = ProgressBar.new()
	bl_bot_bar.max_value = bl_facts.size()
	bl_bot_bar.value = bl_bot_score
	bl_bot_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bl_bot_bar.custom_minimum_size = Vector2(0, 18)
	bl_bot_bar.show_percentage = false
	r_bot.add_child(bl_bot_bar)
	bv.add_child(r_bot)

	bl_bot_status = UIKit.label("🤖 Робик крутит шестерёнки и считает…", 19, Color("5f3dc4"), "bold", HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(bl_bot_status)
	board.add_child(bv)
	area.add_child(board)

	# Генерация быстрого примера с 4 кнопками
	var k = str(bl_facts[bl_idx])
	var ab = MultTrainer.parse_key(k)
	var a = int(ab[0])
	var b = int(ab[1])
	if randi() % 2 == 0:
		var tmp = a
		a = b
		b = tmp
	var prod = a * b
	var ask_factor = randi() % 3 == 0
	var prompt = "%d · ? = %d" % [a, prod] if ask_factor else "%d · %d = ?" % [a, b]
	var ans = b if ask_factor else prod
	var opts = [str(ans)]
	var deltas = [-2, -1, 1, 2, a, -a, b, 3, -3, 10]
	deltas.shuffle()
	for d in deltas:
		var cand = ans + int(d)
		if cand >= 0 and not opts.has(str(cand)):
			opts.append(str(cand))
		if opts.size() >= 4:
			break
	opts.shuffle()

	area.add_child(UIKit.label(prompt, 44, UIKit.C_TEXT, "title", HORIZONTAL_ALIGNMENT_CENTER))
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btns: Array = []
	for o in opts:
		var val: String = str(o)
		var ob = UIKit.chip_button(val, Color.WHITE, UIKit.C_TEXT, 32)
		ob.custom_minimum_size = Vector2(0, 86)
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.pressed.connect(func(): _blitz_pick(ob, val, str(ans), k, btns))
		grid.add_child(ob)
		btns.append(ob)
	area.add_child(grid)

	# Случайное поведение Робика: иногда ошибается, иногда медлит
	mentor.set_state("think", 2.0)
	var think_sec = randf_range(3.0, 5.5) if bl_hard else randf_range(4.8, 7.8)
	var will_blunder = randf() < (0.24 if bl_hard else 0.34)
	get_tree().create_timer(think_sec).timeout.connect(func():
		if not is_instance_valid(self) or view_name != "blitz" or bl_gen != my_gen or bl_round_resolved:
			return
		if will_blunder:
			bl_bot_status.text = "🤖 Ой! Робик нажал не ту кнопку и задумался! Твой шанс!"
			mentor.set_state("support", 1.2)
			Audio.sfx("tick")
			# Робик передумывает ещё через 3 секунды, если игрок ещё не ответил
			get_tree().create_timer(3.2).timeout.connect(func():
				if not is_instance_valid(self) or view_name != "blitz" or bl_gen != my_gen or bl_round_resolved:
					return
				_bot_scores_round())
		else:
			_bot_scores_round())


func _bot_scores_round() -> void:
	bl_round_resolved = true
	bl_bot_score += 1
	bl_bot_bar.value = bl_bot_score
	bl_score_lbl.text = "Раунд %d / %d  ·  Ты %d : %d 🤖 Робик" % [bl_idx + 1, bl_facts.size(), bl_my_score, bl_bot_score]
	bl_bot_status.text = "🤖 Робик успел первым! Но ты тоже ответь, чтобы пойти дальше →"
	mentor.set_state("wave", 1.0)
	Audio.sfx("pop")


func _blitz_pick(btn: Button, val: String, ans: String, k: String, btns: Array) -> void:
	if val == ans:
		for x in btns:
			x.disabled = true
		UIKit.set_chip_style(btn, UIKit.C_OK_L, UIKit.C_TEXT, UIKit.C_OK)
		var won_round = not bl_round_resolved
		bl_round_resolved = true
		MultTrainer.record(k, true, 3000 if won_round else 6500)
		if won_round:
			bl_my_score += 1
			bl_my_bar.value = bl_my_score
			Audio.play_combo_correct(bl_my_score)
			mentor.set_state("support", 0.9)
			bl_bot_status.text = "⚡ МОЛНИЯ! Ты обогнал Робика!"
		else:
			Audio.sfx("correct")
			bl_bot_status.text = "✔ Верно! Двигаемся дальше!"
		bl_score_lbl.text = "Раунд %d / %d  ·  Ты %d : %d 🤖 Робик" % [bl_idx + 1, bl_facts.size(), bl_my_score, bl_bot_score]
		var cur_gen = bl_gen
		await get_tree().create_timer(0.8).timeout
		if not is_instance_valid(self) or view_name != "blitz" or bl_gen != cur_gen:
			return
		bl_idx += 1
		_show_blitz_round()
	else:
		btn.disabled = true
		UIKit.set_chip_style(btn, UIKit.C_BAD_L, UIKit.C_TEXT, UIKit.C_BAD)
		UIKit.shake(btn)
		Audio.sfx("wrong")
		MultTrainer.record(k, false, 7000)


func _finish_blitz() -> void:
	_clear("blitz_done")
	var won = bl_my_score > bl_bot_score
	var draw = bl_my_score == bl_bot_score
	var stars = 3 if won else (2 if draw else 1)
	Profiles.progress()["stars"] = int(Profiles.progress().get("stars", 0)) + stars
	if won:
		Profiles.add_treats(1)
		Profiles.unlock_sticker("blitz_cup")
		mentor.set_state("finish")
		Audio.sfx("levelup")
		ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.55, 0.35), 100, 1.2)
		_h("🏆 ПОБЕДА В БЛИЦ-ДУЭЛИ!", 36)
		_p("Ты обыграл Робика со счётом %d : %d! Получай +%d ⭐, +1 🍪 для питомца и наклейку «Кубок блиц-дуэли»!" % [bl_my_score, bl_bot_score, stars], 22, UIKit.C_OK)
	elif draw:
		mentor.set_state("happy", 2.0)
		Audio.sfx("star")
		_h("🤝 Боевая ничья!", 36)
		_p("Счёт %d : %d! Робик жмёт тебе руку! Награда: +%d ⭐." % [bl_my_score, bl_bot_score, stars], 22, UIKit.C_PRIMARY)
	else:
		mentor.set_state("wave", 2.0)
		Audio.sfx("chime")
		_h("🤖 Робик в этот раз чуть быстрее!", 34)
		_p("Счёт %d : %d. Ты всё равно молодец и получил +%d ⭐ за тренировку! Попробуй ещё раз!" % [bl_my_score, bl_bot_score, stars], 22, UIKit.C_TEXT)
	Profiles.update_streak()
	Profiles.save_progress()
	Achievements.check_all()
	var row = UIKit.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var again = UIKit.button("⚔️ Реванш!", Color("ae3ec9"), 24, Vector2(220, 74))
	again.pressed.connect(func(): _start_blitz(bl_hard))
	var back = UIKit.button("В мастерскую", UIKit.C_OK, 24, Vector2(240, 74))
	back.pressed.connect(_hub)
	row.add_child(again)
	row.add_child(back)
	area.add_child(row)
