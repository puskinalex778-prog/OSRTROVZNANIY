class_name ChalkboardOverlay
extends Control
## Всплывающая школьная меловая доска-черновик (doska.png):
## открывается поверх задания, хранит записи в рамках текущего задания,
## очищается только при нажатии «Стереть всё» или при переходе на следующее задание.

const CHALK_COLORS := [
	["Белый", Color("f8f9fa")],
	["Жёлтый", Color("ffe066")],
	["Голубой", Color("74c0fc")],
	["Розовый", Color("ff8fab")],
	["Зелёный", Color("8ce99a")],
]

var _canvas: Control
var _strokes: Array = []       # [{pts: PackedVector2Array, col: Color, w: float, erase: bool}]
var _cur_pts: PackedVector2Array = PackedVector2Array()
var _drawing = false
var _col: Color = Color("f8f9fa")
var _w := 6.0
var _eraser = false


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	UIKit.full_rect(self)
	_build()


func _build() -> void:
	var dim = ColorRect.new()
	dim.color = Color(0.06, 0.08, 0.20, 0.72)
	UIKit.full_rect(dim)
	add_child(dim)

	var wrap = UIKit.vbox(10)
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	var m = UIKit.margin(wrap, 36, 18, 36, 18)
	UIKit.full_rect(m)
	add_child(m)

	# Верхняя панель инструментов доски
	var bar = UIKit.flow(8)
	bar.alignment = FlowContainer.ALIGNMENT_CENTER
	var ttl = UIKit.nowrap(UIKit.label("🖍️ Черновик на доске", 22, Color.WHITE, "title"))
	bar.add_child(ttl)
	for c_it in CHALK_COLORS:
		var c: Color = c_it[1]
		var cb = UIKit.button("●", c, 18, Vector2(46, 46))
		cb.tooltip_text = str(c_it[0]) + " мел"
		cb.pressed.connect(func():
			_col = c
			_eraser = false
			Audio.sfx("tap"))
		bar.add_child(cb)

	var er = UIKit.button("🧽 Губка", Color("adb5bd"), 18, Vector2(0, 46))
	er.pressed.connect(func():
		_eraser = true
		Audio.sfx("tap"))
	bar.add_child(er)

	var undo = UIKit.button("↩ Отменить", Color("7048e8"), 18, Vector2(0, 46))
	undo.pressed.connect(func():
		if not _strokes.is_empty():
			_strokes.pop_back()
			_canvas.queue_redraw()
			Audio.sfx("tap"))
	bar.add_child(undo)

	var clr = UIKit.button("🧹 Стереть всё", Color("e8590c"), 18, Vector2(0, 46))
	clr.pressed.connect(func():
		clear_board()
		Audio.sfx("pop"))
	bar.add_child(clr)

	var cls = UIKit.button("✕ Вернуться к задаче", UIKit.C_OK, 18, Vector2(0, 46))
	cls.pressed.connect(close_board)
	bar.add_child(cls)
	wrap.add_child(bar)

	# Центр: сама зелёная меловая доска doska.png с областью рисования
	var board_holder = Control.new()
	board_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_holder.custom_minimum_size = Vector2(680, 420)
	_canvas = Control.new()
	_canvas.clip_contents = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_chalk)
	_canvas.gui_input.connect(_on_canvas_input)
	board_holder.draw.connect(func():
		var tex = ArtLib.tex("world/doska")
		var bsz = board_holder.size
		var ds = Vector2(minf(bsz.x, bsz.y), minf(bsz.x, bsz.y))
		var pos = (bsz - ds) * 0.5
		if tex:
			var ts = tex.get_size()
			var k = minf(bsz.x / maxf(1.0, ts.x), bsz.y / maxf(1.0, ts.y))
			ds = ts * k
			pos = (bsz - ds) * 0.5
			board_holder.draw_texture_rect(tex, Rect2(pos, ds), false)
		else:
			board_holder.draw_rect(Rect2(pos, ds), Color("1e5b34"))
		# Точное совмещение холста _canvas с зелёным полем доски doska.png
		var cpos = pos + Vector2(ds.x * 0.095, ds.y * 0.125)
		var csz = Vector2(ds.x * 0.81, ds.y * 0.625)
		if _canvas.position != cpos or _canvas.size != csz:
			_canvas.position = cpos
			_canvas.size = csz)
	board_holder.resized.connect(board_holder.queue_redraw)
	board_holder.add_child(_canvas)
	wrap.add_child(board_holder)


func open_board() -> void:
	visible = true
	Audio.sfx("pop")
	_canvas.queue_redraw()


func close_board() -> void:
	visible = false
	Audio.sfx("click")


func clear_board() -> void:
	_strokes.clear()
	_cur_pts = PackedVector2Array()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _on_canvas_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_drawing = true
			_cur_pts = PackedVector2Array([ev.position])
			get_viewport().set_input_as_handled()
		elif _drawing:
			_drawing = false
			if _cur_pts.size() >= 1:
				_strokes.append({"pts": _cur_pts, "col": _col, "w": 22.0 if _eraser else _w, "erase": _eraser})
			_cur_pts = PackedVector2Array()
			_canvas.queue_redraw()
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _drawing:
		if _cur_pts.is_empty() or _cur_pts[_cur_pts.size() - 1].distance_to(ev.position) >= 3.0:
			_cur_pts.append(ev.position)
			_canvas.queue_redraw()
		get_viewport().set_input_as_handled()


func _draw_chalk() -> void:
	for st in _strokes:
		_draw_stroke(st["pts"], st["col"], float(st["w"]), bool(st["erase"]))
	if not _cur_pts.is_empty():
		_draw_stroke(_cur_pts, _col, 22.0 if _eraser else _w, _eraser)


func _draw_stroke(pts: PackedVector2Array, col: Color, w: float, erase: bool) -> void:
	var c = Color(0.08, 0.35, 0.17, 0.88) if erase else col
	if pts.size() == 1:
		_canvas.draw_circle(pts[0], w * 0.5, c)
	elif pts.size() >= 2:
		_canvas.draw_polyline(pts, c, w, true)


static func make_toggle_button(board: ChalkboardOverlay) -> Button:
	var btn = UIKit.button("Черновик", Color("2b8a3e"), 18, Vector2(0, 64))
	var icon_tex = ArtLib.tex("world/board_icon")
	if icon_tex:
		btn.icon = icon_tex
		btn.expand_icon = true
	btn.tooltip_text = "Открыть меловую доску для черновика"
	btn.pressed.connect(func():
		if is_instance_valid(board):
			if board.visible:
				board.close_board()
			else:
				board.open_board())
	return btn
