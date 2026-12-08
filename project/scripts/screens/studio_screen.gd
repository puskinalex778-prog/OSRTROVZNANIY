extends BaseScreen
## Творческая мастерская «Мой мир»: ребёнок сам рисует солнышко (светит на небе карты),
## свой флаг (несёт герой), и следит за постройкой мостиков и чудес Архипелага.

const COLORS := [
	Color("ffd43b"), Color("ff922b"), Color("fa5252"), Color("e64980"), Color("be4bdb"),
	Color("4c6ef5"), Color("22b8cf"), Color("40c057"), Color("8b5a2b"), Color("23264a"),
]

var _tab = "sun"  # sun | flag | world
var _area: VBoxContainer
var _canvas: Control
var _strokes: Array = []       # [{pts: PackedVector2Array, col: Color, w: float, erase: bool}]
var _cur_pts: PackedVector2Array = PackedVector2Array()
var _drawing = false
var _ink: Color = Color("ffd43b")
var _brush_w: float = 12.0
var _eraser = false
var _flag_bg: Color = Color("fffdf7")


func setup(params: Dictionary) -> void:
	set_meta("learning", false)
	_tab = str(params.get("tab", "sun"))
	make_layout("sky", 18, 0.0)
	Audio.music("map")
	root.add_child(UIKit.top_bar("🎨 Мой мир — Солнышко, Флаг и Чудеса", Router.back))

	var tabs = UIKit.hbox(10)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["sun", "☀️ Нарисовать солнышко", Color("f08c00")], ["flag", "🚩 Нарисовать флаг", Color("4c6ef5")], ["world", "🌉 Мостики и чудеса", Color("2f9e44")]]:
		var key: String = it[0]
		var b = UIKit.button(it[1], it[2], 20, Vector2(0, 58))
		b.pressed.connect(func():
			_tab = key
			_strokes.clear()
			_eraser = false
			_ink = Color("ffd43b") if key == "sun" else Color("4c6ef5")
			Audio.sfx("pop")
			_rebuild())
		tabs.add_child(b)
	root.add_child(tabs)

	var card = UIKit.panel(Color(1, 1, 1, 0.96), 26, 18)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_area = UIKit.vbox(12)
	card.add_child(UIKit.scroll(_area))
	root.add_child(card)
	_rebuild()


func _rebuild() -> void:
	for c in _area.get_children():
		c.queue_free()
	if _tab == "world":
		_build_world_tab()
	else:
		_build_draw_tab()


func _build_draw_tab() -> void:
	var is_sun = _tab == "sun"
	var head = "Нарисуй своё солнышко — оно будет светить на небе карты!" if is_sun else "Нарисуй свой флаг — твой герой будет носить его с собой!"
	_area.add_child(UIKit.label(head, 24, UIKit.C_TEXT, "title", HORIZONTAL_ALIGNMENT_CENTER))

	var frame = UIKit.panel(Color("eef4ff") if is_sun else Color("f8f9fa"), 22, 12)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(320, 320) if is_sun else Vector2(420, 260)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas_input)
	frame.add_child(_canvas)
	_area.add_child(frame)

	# Палитра
	var pal = UIKit.hbox(8)
	pal.alignment = BoxContainer.ALIGNMENT_CENTER
	for col in COLORS:
		var c: Color = col
		var cb = UIKit.button("●", c, 20, Vector2(48, 48))
		cb.pressed.connect(func():
			_ink = c
			_eraser = false
			Audio.sfx("tap"))
		pal.add_child(cb)
	_area.add_child(pal)

	# Инструменты
	var tools = UIKit.hbox(10)
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	for sz in [[7.0, "Тонко"], [13.0, "Средне"], [22.0, "Толсто"]]:
		var w: float = sz[0]
		var sb = UIKit.chip_button(str(sz[1]), Color("eef0ff"), UIKit.C_TEXT, 18)
		sb.custom_minimum_size = Vector2(100, 50)
		sb.pressed.connect(func():
			_brush_w = w
			_eraser = false
			Audio.sfx("tap"))
		tools.add_child(sb)
	var er = UIKit.chip_button("🧽 Ластик", Color("fff0f6"), UIKit.C_TEXT, 18)
	er.custom_minimum_size = Vector2(120, 50)
	er.pressed.connect(func():
		_eraser = true
		Audio.sfx("tap"))
	tools.add_child(er)
	var clr = UIKit.chip_button("🧹 Очистить", Color("f1f3f5"), UIKit.C_TEXT, 18)
	clr.custom_minimum_size = Vector2(130, 50)
	clr.pressed.connect(func():
		_strokes.clear()
		_cur_pts = PackedVector2Array()
		Audio.sfx("pop")
		_canvas.queue_redraw())
	tools.add_child(clr)
	_area.add_child(tools)

	var save_txt = "☀️ Повесить солнышко на небо!" if is_sun else "🚩 Вручить флаг герою!"
	var save_btn = UIKit.button(save_txt, UIKit.C_OK, 24, Vector2(400, 72))
	save_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	save_btn.pressed.connect(_save_art)
	_area.add_child(save_btn)


func _on_canvas_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_drawing = true
			_cur_pts = PackedVector2Array([ev.position])
			get_viewport().set_input_as_handled()
		elif _drawing:
			_drawing = false
			if _cur_pts.size() >= 1:
				_strokes.append({"pts": _cur_pts, "col": _ink, "w": _brush_w, "erase": _eraser})
			_cur_pts = PackedVector2Array()
			_canvas.queue_redraw()
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _drawing:
		if _cur_pts.is_empty() or _cur_pts[_cur_pts.size() - 1].distance_to(ev.position) >= 3.0:
			_cur_pts.append(ev.position)
			_canvas.queue_redraw()
		get_viewport().set_input_as_handled()


func _draw_canvas() -> void:
	var r = Rect2(Vector2.ZERO, _canvas.size)
	if _tab == "sun":
		_canvas.draw_rect(r, Color("d8ecff"))
		var c = r.get_center()
		_canvas.draw_circle(c, minf(r.size.x, r.size.y) * 0.30, Color(1.0, 0.94, 0.55, 0.32))
		_canvas.draw_arc(c, minf(r.size.x, r.size.y) * 0.30, 0.0, TAU, 40, Color(0.95, 0.65, 0.10, 0.35), 2.5, true)
		var existing = Profiles.custom_texture("sun")
		if existing != null and _strokes.is_empty() and _cur_pts.is_empty():
			_canvas.draw_texture_rect(existing, r, false, Color(1, 1, 1, 0.55))
	else:
		_canvas.draw_rect(r, _flag_bg)
		_canvas.draw_rect(r, Color("4c6ef5"), false, 4.0)
		var existing2 = Profiles.custom_texture("flag")
		if existing2 != null and _strokes.is_empty() and _cur_pts.is_empty():
			_canvas.draw_texture_rect(existing2, r, false, Color(1, 1, 1, 0.55))
	for st in _strokes:
		_draw_stroke_on_canvas(st["pts"], st["col"], float(st["w"]), bool(st["erase"]))
	if not _cur_pts.is_empty():
		_draw_stroke_on_canvas(_cur_pts, _ink, _brush_w, _eraser)


func _draw_stroke_on_canvas(pts: PackedVector2Array, col: Color, w: float, erase: bool) -> void:
	var draw_col = (Color("d8ecff") if _tab == "sun" else _flag_bg) if erase else col
	if pts.size() == 1:
		_canvas.draw_circle(pts[0], w * 0.5, draw_col)
	elif pts.size() >= 2:
		_canvas.draw_polyline(pts, draw_col, w, true)


func _save_art() -> void:
	if _strokes.is_empty():
		UIKit.toast(self, "Сначала нарисуй что-нибудь пальцем ✏️", UIKit.C_BAD, 2.2)
		return
	var is_sun = _tab == "sun"
	var w = 256 if is_sun else 288
	var h = 256 if is_sun else 180
	var img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0) if is_sun else _flag_bg)
	var sx = float(w) / maxf(1.0, _canvas.size.x)
	var sy = float(h) / maxf(1.0, _canvas.size.y)
	for st in _strokes:
		var pts: PackedVector2Array = st["pts"]
		var col: Color = (Color(0, 0, 0, 0) if is_sun else _flag_bg) if bool(st["erase"]) else st["col"]
		var rad = maxi(2, int(round(float(st["w"]) * 0.5 * sx)))
		if pts.size() == 1:
			_stamp_circle(img, int(pts[0].x * sx), int(pts[0].y * sy), rad, col)
		else:
			for i in range(1, pts.size()):
				var p0 = Vector2(pts[i - 1].x * sx, pts[i - 1].y * sy)
				var p1 = Vector2(pts[i].x * sx, pts[i].y * sy)
				var steps = maxi(1, int(ceil(p0.distance_to(p1) / maxf(1.0, float(rad) * 0.45))))
				for s in range(0, steps + 1):
					var p = p0.lerp(p1, float(s) / float(steps))
					_stamp_circle(img, int(round(p.x)), int(round(p.y)), rad, col)
	if Profiles.save_custom_art(_tab, img):
		Audio.sfx("star")
		ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.5, 0.35), 80, 1.1)
		var msg = "☀️ Ура! Твоё солнышко теперь светит на небе!" if is_sun else "🚩 Ура! Твой флаг теперь у героя!"
		UIKit.toast(self, msg, UIKit.C_OK, 3.0)
	else:
		UIKit.toast(self, "Не удалось сохранить рисунок.", UIKit.C_BAD, 2.5)


static func _stamp_circle(img: Image, cx: int, cy: int, rad: int, col: Color) -> void:
	var w = img.get_width()
	var h = img.get_height()
	var r2 = rad * rad
	var y0 = maxi(0, cy - rad)
	var y1 = mini(h - 1, cy + rad)
	var x0 = maxi(0, cx - rad)
	var x1 = mini(w - 1, cx + rad)
	for y in range(y0, y1 + 1):
		var dy = y - cy
		for x in range(x0, x1 + 1):
			var dx = x - cx
			if dx * dx + dy * dy <= r2:
				img.set_pixel(x, y, col)


func _build_world_tab() -> void:
	var ws = Profiles.world_state()
	var stars = int(ws["stars"])
	_area.add_child(UIKit.label("🌈 Развитие твоего Архипелага (у тебя ⭐ %d)" % stars, 26, UIKit.C_TEXT, "title", HORIZONTAL_ALIGNMENT_CENTER))
	_area.add_child(UIKit.label("Зарабатывай звёзды на островах и в Мастерской умножения, чтобы строить мостики и открывать чудеса!", 19, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))

	var b_names = [
		"Мостик 1: Математика ↔ Русский (нужно 3 ⭐)",
		"Мостик 2: Русский ↔ Чтение (нужно 8 ⭐)",
		"Мостик 3: Чтение ↔ Окружающий мир (нужно 15 ⭐)",
		"Мостик 4: Окружающий мир ↔ Английский (нужно 25 ⭐)",
	]
	var bridges: Array = ws["bridges"]
	for i in bridges.size():
		var pct = int(round(float(bridges[i]) * 100.0))
		var p = UIKit.panel(Color("ebfbee") if pct >= 100 else Color("f8f9fa"), 16, 12)
		var v = UIKit.vbox(4)
		v.add_child(UIKit.label("%s %s — %d%%" % ["✅" if pct >= 100 else "🌉", b_names[i], pct], 20, UIKit.C_TEXT, "bold"))
		var bar = ProgressBar.new()
		bar.max_value = 100
		bar.value = pct
		bar.custom_minimum_size = Vector2(0, 16)
		bar.show_percentage = false
		v.add_child(bar)
		p.add_child(v)
		_area.add_child(p)

	var wonders = [
		["boat", 3, "⛵ Бумажный кораблик", "Плывёт по волнам моря под островами"],
		["rainbow", 8, "🌈 Радуга на небе", "Сияет над Архипелагом Знаний"],
		["balloon", 15, "🎈 Воздушный шар", "Парит среди облаков"],
		["lighthouse", 25, "🗼 Волшебный маяк", "Освещает путь между островами"],
		["crown", 40, "👑 Золотое сияние", "Острова озаряются праздничными искрами"],
	]
	var unlocks: Dictionary = ws["unlocks"]
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w_it in wonders:
		var unlocked = bool(unlocks.get(w_it[0], false))
		var wp = UIKit.panel(Color("fff9db") if unlocked else Color("f1f3f5"), 16, 12)
		wp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var wv = UIKit.vbox(4)
		wv.add_child(UIKit.label("%s %s" % ["✨" if unlocked else "🔒", w_it[2]], 20, UIKit.C_TEXT if unlocked else UIKit.C_MUTED, "bold"))
		wv.add_child(UIKit.label(str(w_it[3]) + (" — ОТКРЫТО!" if unlocked else " (нужно %d ⭐)" % int(w_it[1])), 17, UIKit.C_OK if unlocked else UIKit.C_MUTED))
		wp.add_child(wv)
		grid.add_child(wp)
	_area.add_child(grid)
