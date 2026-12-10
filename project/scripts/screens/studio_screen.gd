extends BaseScreen

const COLORS := ["ffd43b", "ff922b", "fa5252", "e64980", "be4bdb", "4c6ef5", "22b8cf", "40c057", "8b5a2b", "23264a"]
const STICKERS := ["⭐", "❤️", "👑", "⚡", "🚀", "🌸", "🌈", "🐾", "😊", "📖", "💎", "🦋"]
const TITLES := {"sun": "Нарисуй солнышко", "flag": "Нарисуй флаг", "house_wall": "Раскрась стену дома"}

var _kind: String
var _story_flag := false
var _canvas: TextureRect
var _surface: Image
var _texture: ImageTexture
var _sticker_sheet: Image
var _history: Array[Image] = []
var _tools := {}
var _width_buttons := {}
var _color_buttons := {}
var _tool := "pencil"
var _ink := Color("ffd43b")
var _radius := 5
var _down := false
var _last := Vector2i(-1, -1)
var _finished := false


func setup(params: Dictionary) -> void:
	_kind = str(params.get("tab", ""))
	_story_flag = bool(params.get("story_flag", false))
	make_layout("sky", 16, 0.0)
	if not TITLES.has(_kind) or not Profiles.can_draw(_kind, _story_flag):
		root.add_child(UIKit.top_bar("Рисование", Router.back))
		root.add_child(UIKit.label("Сейчас этот рисунок недоступен.", 24))
		return
	Audio.music("map")
	var bar = UIKit.top_bar(TITLES[_kind], Router.back)
	if _kind == "sun":
		var ready = UIKit.chip_button("☀ Готовое солнышко", Color("fff3bf"), UIKit.C_TEXT, 20)
		UIKit.ensure_min_size(ready, Vector2(0, 56))
		ready.pressed.connect(func():
			if Profiles.can_draw("sun", false):
				Profiles.use_default_sun()
				_finish())
		bar.add_child(ready)
	root.add_child(bar)

	var card = UIKit.panel(Color("fffdf7"), 24, 12)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var area = UIKit.vbox(10)
	card.add_child(UIKit.scroll(area))
	root.add_child(card)

	var pixels := Vector2i(220, 220) if _kind == "sun" else Vector2i(336, 184)
	_surface = Image.create_empty(pixels.x, pixels.y, false, Image.FORMAT_RGBA8)
	if _kind != "sun":
		_ink = Color("4c6ef5")
		var old = Profiles.custom_texture("house_wall") if _kind == "house_wall" else null
		if old:
			var image: Image = old.get_image()
			image.convert(Image.FORMAT_RGBA8)
			image.resize(pixels.x, pixels.y)
			_surface.copy_from(image)
	_texture = ImageTexture.create_from_image(_surface)

	var background = UIKit.panel(Color("e6f4ff") if _kind == "sun" else Color.WHITE, 12, 0)
	background.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_canvas = TextureRect.new()
	_canvas.texture = _texture
	_canvas.custom_minimum_size = Vector2(pixels)
	_canvas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_canvas.stretch_mode = TextureRect.STRETCH_SCALE
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.add_to_group("drawing_canvas")
	_canvas.gui_input.connect(_canvas_input)
	background.add_child(_canvas)
	area.add_child(background)

	if _story_flag:
		area.add_child(UIKit.label("Этот флаг покажет друзьям, где проходит безопасная дорога.", 18, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))

	var colors = _row(area)
	for hex in COLORS:
		var color := Color(hex)
		var b = UIKit.button("●", color, 18, Vector2(48, 48))
		b.pressed.connect(func():
			_ink = color
			_select_tool("pencil"))
		colors.add_child(b)
		_color_buttons[color] = b

	var tools = _row(area)
	_add_tool(tools, "pencil", "✏ Карандаш")
	_add_tool(tools, "eraser", "Ластик")
	for width in [3, 5, 10]:
		var b = UIKit.chip_button({3: "Тонко", 5: "Средне", 10: "Толсто"}[width], Color("eef0ff"), UIKit.C_TEXT, 18)
		b.pressed.connect(func():
			_radius = width
			_select_tool("pencil"))
		tools.add_child(b)
		_width_buttons[width] = b
	var undo = UIKit.chip_button("↶ Отменить", Color("fff3bf"), UIKit.C_TEXT, 18)
	undo.pressed.connect(func():
		_end_stroke()
		if not _history.is_empty():
			_surface.copy_from(_history.pop_back())
			_texture.update(_surface))
	tools.add_child(undo)
	var clear = UIKit.chip_button("Очистить", Color("f1f3f5"), UIKit.C_TEXT, 18)
	clear.pressed.connect(func():
		_end_stroke()
		_remember()
		_surface.fill(Color.TRANSPARENT)
		_texture.update(_surface))
	tools.add_child(clear)

	var st_lbl = UIKit.nowrap(UIKit.label("✨ Стикеры — выбери и нажми на рисунок:", 18, UIKit.C_TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.add_child(st_lbl)
	var stickers = _row(area)
	for sticker in STICKERS:
		_add_tool(stickers, sticker, sticker)
	_sticker_sheet = ArtLib.tex("world/drawing_stickers").get_image()
	_highlight_tool()
	var title := "Сохранить рисунок"
	if _kind == "flag" and not _story_flag:
		title = "Сохранить флаг · 6 ⭐"
	var save = UIKit.button(title, UIKit.C_OK, 22, Vector2(0, 56))
	save.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	save.pressed.connect(_save)
	area.add_child(save)


func _row(area: VBoxContainer) -> HFlowContainer:
	var row = UIKit.flow(8)
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	area.add_child(row)
	return row


func _add_tool(row: HFlowContainer, key: String, label: String) -> void:
	var b = UIKit.chip_button(label, Color("f7f8ff"), UIKit.C_TEXT, 20)
	UIKit.ensure_min_size(b, Vector2(48, 48))
	b.pressed.connect(_select_tool.bind(key))
	row.add_child(b)
	_tools[key] = b


func _select_tool(tool: String) -> void:
	_end_stroke()
	_tool = tool
	_highlight_tool()
	Audio.sfx("tap")


func _highlight_tool() -> void:
	for key in _tools:
		var active: bool = key == _tool
		UIKit.set_chip_style(_tools[key], Color("dbe4ff") if active else Color("f7f8ff"), UIKit.C_TEXT, UIKit.C_PRIMARY if active else Color("c9cff0"))
	for width in _width_buttons:
		var active: bool = _tool == "pencil" and width == _radius
		UIKit.set_chip_style(_width_buttons[width], Color("dbe4ff") if active else Color("eef0ff"), UIKit.C_TEXT, UIKit.C_PRIMARY if active else Color("c9cff0"))
	for color in _color_buttons:
		var active: bool = _tool == "pencil" and color == _ink
		_color_buttons[color].text = "✓" if active else "●"


func _canvas_input(ev: InputEvent) -> void:
	if _finished:
		return
	# GUI input positions are local to the TextureRect. Scale once into raster pixels.
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_canvas.accept_event()
		if ev.pressed:
			_start_stroke(ev.position)
		else:
			_end_stroke()
	elif ev is InputEventMouseMotion and _down:
		_canvas.accept_event()
		if ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_paint_to(ev.position)
		else:
			_end_stroke()


func _start_stroke(pos: Vector2) -> void:
	if not Rect2(Vector2.ZERO, _canvas.size).has_point(pos):
		return
	_remember()
	if STICKERS.has(_tool):
		_stamp(_pixel(pos))
		_texture.update(_surface)
		Audio.sfx("pop")
		return
	_down = true
	_paint_to(pos)


func _end_stroke() -> void:
	_down = false
	_last = Vector2i(-1, -1)


func _pixel(pos: Vector2) -> Vector2i:
	return Vector2i(pos / _canvas.size * Vector2(_surface.get_size()))


func _paint_to(pos: Vector2) -> void:
	if not Rect2(Vector2.ZERO, _canvas.size).has_point(pos):
		_last = Vector2i(-1, -1)
		return
	var point := _pixel(pos)
	var from := point if _last.x < 0 else _last
	var steps := maxi(1, ceili(Vector2(from).distance_to(Vector2(point)) / maxf(1.0, _radius * 0.45)))
	var ink := Color.TRANSPARENT if _tool == "eraser" else _ink
	var radius := 12 if _tool == "eraser" else _radius
	for i in range(steps + 1):
		_dot(Vector2i(Vector2(from).lerp(Vector2(point), float(i) / steps).round()), radius, ink)
	_last = point
	_texture.update(_surface)


func _dot(point: Vector2i, radius: int, color: Color) -> void:
	var bounds := Rect2i(point - Vector2i.ONE * radius, Vector2i.ONE * (radius * 2 + 1))
	bounds = bounds.intersection(Rect2i(Vector2i.ZERO, _surface.get_size()))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var offset := Vector2i(x, y) - point
			if offset.length_squared() <= radius * radius:
				_surface.set_pixel(x, y, color)


func _stamp(point: Vector2i) -> void:
	var region := Rect2i(STICKERS.find(_tool) * 40, 0, 40, 40)
	_surface.blend_rect(_sticker_sheet, region, point - Vector2i(20, 20))


func _remember() -> void:
	if _history.size() >= 24:
		_history.pop_front()
	_history.append(_surface.duplicate())


func _save() -> void:
	if _finished:
		return
	if _kind != "house_wall" and _surface.is_invisible():
		UIKit.toast(self, "Добавь рисунок или стикер.", UIKit.C_BAD)
		return
	var output := _surface
	if _kind != "sun":
		output = Image.create_empty(_surface.get_width(), _surface.get_height(), false, Image.FORMAT_RGBA8)
		output.fill(Color.WHITE)
		output.blend_rect(_surface, Rect2i(Vector2i.ZERO, _surface.get_size()), Vector2i.ZERO)
	if Profiles.commit_drawing(_kind, output, _story_flag):
		_finish()
	else:
		UIKit.toast(self, "Не удалось сохранить рисунок.", UIKit.C_BAD)


func _finish() -> void:
	_finished = true
	Audio.sfx("star")
	if _kind == "sun":
		if Profiles.expedition_stage() < 3:
			Router.reset_to("voyage")
		else:
			Router.reset_to("map")
	elif _story_flag:
		Router.reset_to("map")
	else:
		Router.back()


func on_back() -> bool:
	if _kind == "sun" and not _finished:
		Router.reset_to("map", {"hold_intro": true})
		return true
	return false
