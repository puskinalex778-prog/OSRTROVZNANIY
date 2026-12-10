extends BaseScreen
## Творческая мастерская «Мой мир»: ребёнок сам рисует солнышко (светит на небе карты),
## свой флаг (несёт герой), и следит за постройкой мостиков и чудес Архипелага.

const COLORS := [
	Color("ffd43b"), Color("ff922b"), Color("fa5252"), Color("e64980"), Color("be4bdb"),
	Color("4c6ef5"), Color("22b8cf"), Color("40c057"), Color("8b5a2b"), Color("23264a"),
]

const STAMPS := [
	{"id": "star", "icon": "⭐", "col": Color("fcc419")},
	{"id": "heart", "icon": "❤️", "col": Color("fa5252")},
	{"id": "crown", "icon": "👑", "col": Color("fab005")},
	{"id": "bolt", "icon": "⚡", "col": Color("ffe066")},
	{"id": "rocket", "icon": "🚀", "col": Color("4c6ef5")},
	{"id": "flower", "icon": "🌸", "col": Color("f06595")},
	{"id": "rainbow", "icon": "🌈", "col": Color("22b8cf")},
	{"id": "paw", "icon": "🐾", "col": Color("d97706")},
	{"id": "smile", "icon": "😊", "col": Color("ffd43b")},
	{"id": "book", "icon": "📖", "col": Color("3b5bdb")},
	{"id": "gem", "icon": "💎", "col": Color("15aabf")},
	{"id": "butterfly", "icon": "🦋", "col": Color("ae3ec9")},
]

var _tab = "sun"  # sun | flag | house_wall | world
var _from_prologue = false
var _area: VBoxContainer
var _canvas: Control
var _strokes: Array = []       # [{pts: PackedVector2Array, col: Color, w: float, erase: bool}]
var _stamps: Array = []        # [{id: String, pos: Vector2, col: Color, sz: float}]
var _history: Array = []       # ["stroke" | "stamp", ...]
var _cur_pts: PackedVector2Array = PackedVector2Array()
var _drawing = false
var _ink: Color = Color("ffd43b")
var _brush_w: float = 12.0
var _eraser = false
var _active_stamp := ""
var _active_stamp_col := Color("fcc419")
var _flag_bg: Color = Color("fffdf7")


func setup(params: Dictionary) -> void:
	set_meta("learning", false)
	_tab = str(params.get("tab", "sun"))
	_from_prologue = bool(params.get("from_prologue", false))
	make_layout("sky", 16, 0.0)
	Audio.music("map")
	root.add_child(UIKit.top_bar("🎨 Мастерская — Солнышко, Флаг, Дом и Чудеса", Router.back))

	var tabs = UIKit.flow(8)
	tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tab_list = [
		["sun", "☀️ Солнышко", Color("f08c00")],
		["flag", "🚩 Флаг", Color("4c6ef5")],
		["house_wall", "🏠 Стена дома", Color("20c997")],
		["world", "🌉 Мостики и чудеса", Color("2f9e44")],
	]
	for it in tab_list:
		var key: String = it[0]
		var b = UIKit.button(it[1], it[2], 18, Vector2(0, 52))
		b.pressed.connect(func():
			_tab = key
			_strokes.clear()
			_stamps.clear()
			_history.clear()
			_eraser = false
			_active_stamp = ""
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
	var is_wall = _tab == "house_wall"
	var head = "Нарисуй своё солнышко — оно согреет Архипелаг!" if is_sun else ("Укрась белую стену своего домика — рисунок появится на острове!" if is_wall else "Нарисуй свой флаг красками и стикерами!")
	_area.add_child(UIKit.label(head, 22, UIKit.C_TEXT, "title", HORIZONTAL_ALIGNMENT_CENTER))

	var frame = UIKit.panel(Color("eef4ff") if is_sun else Color("f8f9fa"), 20, 10)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(230, 230) if is_sun else Vector2(360, 195)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas_input)
	frame.add_child(_canvas)
	_area.add_child(frame)

	# Палитра
	var pal = UIKit.flow(8)
	pal.alignment = FlowContainer.ALIGNMENT_CENTER
	for col in COLORS:
		var c: Color = col
		var cb = UIKit.button("●", c, 20, Vector2(46, 46))
		cb.pressed.connect(func():
			_ink = c
			_eraser = false
			_active_stamp = ""
			Audio.sfx("tap"))
		pal.add_child(cb)
	_area.add_child(pal)

	# Инструменты кисти, отмены и очистки
	var tools = UIKit.flow(8)
	tools.alignment = FlowContainer.ALIGNMENT_CENTER
	for sz in [[7.0, "Тонко"], [13.0, "Средне"], [22.0, "Толсто"]]:
		var w: float = sz[0]
		var sb = UIKit.chip_button(str(sz[1]), Color("eef0ff"), UIKit.C_TEXT, 18)
		UIKit.ensure_min_size(sb, Vector2(96, 48))
		sb.pressed.connect(func():
			_brush_w = w
			_eraser = false
			_active_stamp = ""
			Audio.sfx("tap"))
		tools.add_child(sb)
	var er = UIKit.chip_button("🧽 Ластик", Color("fff0f6"), UIKit.C_TEXT, 18)
	UIKit.ensure_min_size(er, Vector2(115, 48))
	er.pressed.connect(func():
		_eraser = true
		_active_stamp = ""
		Audio.sfx("tap"))
	tools.add_child(er)
	var undo_btn = UIKit.chip_button("↩ Отменить", Color("fff9db"), UIKit.C_TEXT, 18)
	UIKit.ensure_min_size(undo_btn, Vector2(130, 48))
	undo_btn.pressed.connect(func():
		if _history.is_empty():
			return
		var last = str(_history.pop_back())
		if last == "stamp" and not _stamps.is_empty():
			_stamps.pop_back()
		elif not _strokes.is_empty():
			_strokes.pop_back()
		Audio.sfx("tap")
		_canvas.queue_redraw())
	tools.add_child(undo_btn)
	var clr = UIKit.chip_button("🧹 Очистить", Color("f1f3f5"), UIKit.C_TEXT, 18)
	UIKit.ensure_min_size(clr, Vector2(125, 48))
	clr.pressed.connect(func():
		_strokes.clear()
		_stamps.clear()
		_history.clear()
		_cur_pts = PackedVector2Array()
		Audio.sfx("pop")
		_canvas.queue_redraw())
	tools.add_child(clr)
	_area.add_child(tools)

	# Панель стикеров-штампов
	var st_lbl = UIKit.label("✨ Стикеры — выбери и коснись холста:", 17, UIKit.C_MUTED, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	_area.add_child(st_lbl)
	var st_row = UIKit.flow(6)
	st_row.alignment = FlowContainer.ALIGNMENT_CENTER
	for st in STAMPS:
		var sid: String = st["id"]
		var scol: Color = st["col"]
		var sb2 = UIKit.chip_button(str(st["icon"]), Color("fffdf7"), UIKit.C_TEXT, 22)
		sb2.custom_minimum_size = Vector2(52, 48)
		sb2.pressed.connect(func():
			_active_stamp = sid
			_active_stamp_col = scol
			_eraser = false
			Audio.sfx("pop")
			UIKit.toast(self, "Стикер %s выбран — коснись холста!" % str(st["icon"]), UIKit.C_PRIMARY, 1.4))
		st_row.add_child(sb2)
	_area.add_child(st_row)

	var action_row = UIKit.flow(12)
	action_row.alignment = FlowContainer.ALIGNMENT_CENTER
	var save_txt = "☀️ Повесить солнышко на небо!" if is_sun else ("🏠 Украсить стену дома!" if is_wall else "🚩 Вручить флаг герою!")
	var save_btn = UIKit.button(save_txt, UIKit.C_OK, 22, Vector2(0, 68))
	save_btn.pressed.connect(_save_art)
	action_row.add_child(save_btn)
	if is_sun:
		var def_btn = UIKit.button("✨ Взять готовое солнышко", Color("f08c00"), 20, Vector2(0, 68))
		def_btn.pressed.connect(_use_default_sun)
		action_row.add_child(def_btn)
	_area.add_child(action_row)


func _use_default_sun() -> void:
	Profiles.use_default_sun()
	Audio.sfx("star")
	ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.5, 0.35), 80, 1.1)
	UIKit.toast(self, "☀️ Тёплое солнышко вернулось на небо Архипелага!", UIKit.C_OK, 2.5)
	if _from_prologue:
		_from_prologue = false
		get_tree().create_timer(0.9).timeout.connect(func():
			if is_instance_valid(self) and is_inside_tree():
				Router.reset_to("map"))


func _on_canvas_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if _active_stamp != "":
			if ev.pressed:
				_stamps.append({"id": _active_stamp, "pos": ev.position, "col": _active_stamp_col, "sz": 26.0})
				_history.append("stamp")
				Audio.sfx("pop")
				_canvas.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if ev.pressed:
			_drawing = true
			_cur_pts = PackedVector2Array([ev.position])
			get_viewport().set_input_as_handled()
		elif _drawing:
			_drawing = false
			if _cur_pts.size() >= 1:
				_strokes.append({"pts": _cur_pts, "col": _ink, "w": _brush_w, "erase": _eraser})
				_history.append("stroke")
			_cur_pts = PackedVector2Array()
			_canvas.queue_redraw()
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _drawing and _active_stamp == "":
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
		if existing != null and _strokes.is_empty() and _stamps.is_empty() and _cur_pts.is_empty():
			_canvas.draw_texture_rect(existing, r, false, Color(1, 1, 1, 0.55))
	elif _tab == "house_wall":
		_canvas.draw_rect(r, Color("fffdf7"))
		_canvas.draw_rect(r, Color("b0754a"), false, 6.0)
		var existing_w = Profiles.custom_texture("house_wall")
		if existing_w != null and _strokes.is_empty() and _stamps.is_empty() and _cur_pts.is_empty():
			_canvas.draw_texture_rect(existing_w, r, false, Color(1, 1, 1, 0.55))
	else:
		_canvas.draw_rect(r, _flag_bg)
		_canvas.draw_rect(r, Color("4c6ef5"), false, 4.0)
		var existing2 = Profiles.custom_texture("flag")
		if existing2 != null and _strokes.is_empty() and _stamps.is_empty() and _cur_pts.is_empty():
			_canvas.draw_texture_rect(existing2, r, false, Color(1, 1, 1, 0.55))
	for st in _strokes:
		_draw_stroke_on_canvas(st["pts"], st["col"], float(st["w"]), bool(st["erase"]))
	if not _cur_pts.is_empty():
		_draw_stroke_on_canvas(_cur_pts, _ink, _brush_w, _eraser)
	for smp in _stamps:
		_draw_stamp_canvas(_canvas, str(smp["id"]), smp["pos"], smp["col"], float(smp["sz"]))


func _draw_stroke_on_canvas(pts: PackedVector2Array, col: Color, w: float, erase: bool) -> void:
	var draw_col = (Color("d8ecff") if _tab == "sun" else _flag_bg) if erase else col
	if pts.size() == 1:
		_canvas.draw_circle(pts[0], w * 0.5, draw_col)
	elif pts.size() >= 2:
		_canvas.draw_polyline(pts, draw_col, w, true)


func _draw_stamp_canvas(c: Control, sid: String, pos: Vector2, col: Color, sz: float) -> void:
	var emoji := "⭐"
	for item in STAMPS:
		if item["id"] == sid:
			emoji = str(item["icon"])
			break
	var f = UIKit.font("emoji")
	c.draw_circle(pos, sz * 0.85, Color(col.r, col.g, col.b, 0.22))
	c.draw_string(f, pos + Vector2(-sz * 0.55, sz * 0.38), emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz * 1.15))


func _save_art() -> void:
	if _strokes.is_empty() and _stamps.is_empty():
		UIKit.toast(self, "Сначала нарисуй что-нибудь пальцем или поставь стикер ✏️", UIKit.C_BAD, 2.2)
		return
	var is_sun = _tab == "sun"
	var w = 256 if is_sun else 300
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
	for smp in _stamps:
		_stamp_sticker_img(img, str(smp["id"]), int(round(smp["pos"].x * sx)), int(round(smp["pos"].y * sy)), maxi(10, int(round(float(smp["sz"]) * 0.65 * sx))), smp["col"])
	if Profiles.save_custom_art(_tab, img):
		Audio.sfx("star")
		ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.5, 0.35), 80, 1.1)
		var msg = "☀️ Ура! Твоё солнышко теперь светит на небе!" if is_sun else ("🏠 Стена дома украшена!" if _tab == "house_wall" else "🚩 Ура! Твой флаг теперь у героя!")
		UIKit.toast(self, msg, UIKit.C_OK, 3.0)
		if is_sun and _from_prologue:
			_from_prologue = false
			get_tree().create_timer(1.0).timeout.connect(func():
				if is_instance_valid(self) and is_inside_tree():
					Router.reset_to("map"))
	else:
		UIKit.toast(self, "Не удалось сохранить рисунок.", UIKit.C_BAD, 2.5)


static func _stamp_sticker_img(img: Image, sid: String, cx: int, cy: int, rad: int, col: Color) -> void:
	match sid:
		"star", "bolt":
			for k in 5:
				var a = -PI * 0.5 + TAU * float(k) / 5.0
				for t in range(0, rad + 1, 2):
					_stamp_circle(img, cx + int(round(cos(a) * t)), cy + int(round(sin(a) * t)), maxi(2, rad / 5), col)
			_stamp_circle(img, cx, cy, maxi(3, rad / 3), col)
		"heart":
			var r2 = maxi(4, int(rad * 0.52))
			_stamp_circle(img, cx - r2 / 2, cy - r2 / 3, r2, col)
			_stamp_circle(img, cx + r2 / 2, cy - r2 / 3, r2, col)
			for dy in range(0, rad):
				var span = maxi(1, int(rad * (1.0 - float(dy) / float(rad))))
				for dx in range(-span, span + 1):
					var px = cx + dx
					var py = cy + dy
					if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
						img.set_pixel(px, py, col)
		"flower", "paw":
			for k in 5:
				var a = TAU * float(k) / 5.0
				_stamp_circle(img, cx + int(round(cos(a) * rad * 0.6)), cy + int(round(sin(a) * rad * 0.6)), maxi(3, rad / 3), col)
			_stamp_circle(img, cx, cy, maxi(3, rad / 3), Color("ffd43b") if sid == "flower" else col)
		"rainbow":
			var rcols = [Color("fa5252"), Color("fd7e14"), Color("ffd43b"), Color("40c057"), Color("4dabf7")]
			for bi in rcols.size():
				var rr = rad - bi * maxi(2, rad / 6)
				for a_i in range(0, 19):
					var a = PI + PI * float(a_i) / 18.0
					_stamp_circle(img, cx + int(round(cos(a) * rr)), cy + int(round(sin(a) * rr)) + rad / 3, maxi(2, rad / 7), rcols[bi])
		"crown":
			for bx in range(-rad, rad + 1, 3):
				_stamp_circle(img, cx + bx, cy + rad / 2, 3, col)
			for p in [-rad + 2, 0, rad - 2]:
				for dy in range(-rad / 2, rad / 2 + 1, 2):
					_stamp_circle(img, cx + p, cy + dy, 3, col)
			_stamp_circle(img, cx, cy - rad / 2, 4, Color("fa5252"))
		_:
			_stamp_circle(img, cx, cy, rad, col)
			_stamp_circle(img, cx - rad / 4, cy - rad / 4, maxi(2, rad / 4), Color.WHITE)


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
	var planks = int(ws.get("planks", 0))
	_area.add_child(UIKit.label("🌈 Развитие Архипелага (⭐ %d · 🪵 досок %d)" % [stars, planks], 25, UIKit.C_TEXT, "title", HORIZONTAL_ALIGNMENT_CENTER))
	_area.add_child(UIKit.label("Зарабатывай звёзды и доски на уроках и в сундуке, чтобы построить лестницу, все 6 мостиков и открыть чудеса!", 19, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))

	var b_names = [
		"Мостик 1: Остров Чисел ↔ Остров Сказок (3 ⭐)",
		"Мостик 2: Остров Сказок ↔ Порт Hello (8 ⭐)",
		"Мостик 3: Порт Hello ↔ Байт-остров (15 ⭐)",
		"Мостик 4: Байт-остров ↔ Остров Слов (25 ⭐)",
		"Мостик 5: Остров Слов ↔ Зелёный остров (35 ⭐)",
		"Мостик 6: Зелёный остров ↔ Школа умножения (45 ⭐)",
	]
	var bridges: Array = ws["bridges"]
	for i in mini(bridges.size(), b_names.size()):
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
		["ladder", 1, "🪜 Крепкая лестница", "Ведёт прямо на первый Остров Чисел"],
		["boat", 3, "⛵ Кораблик путешественника", "Плывёт по волнам моря под островами"],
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
