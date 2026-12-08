extends TaskView
## Интерактивное задание: нарисуй геометрическую фигуру пальцем на холсте.
## Игра в реальном времени распознаёт фигуру (круг, треугольник, квадрат, прямоугольник,
## линию/отрезок, угол, крестик) и мягко подсказывает при необходимости.

const PALETTE := [Color("4c6ef5"), Color("e8590c"), Color("2f9e44"), Color("ae3ec9"), Color("e64980")]

var _canvas: Control
var _status: Label
var _strokes: Array = []
var _cur_stroke: PackedVector2Array = PackedVector2Array()
var _drawing = false
var _ink_color = Color("4c6ef5")
var _show_guide = false
var _last_detected = ""


func build() -> void:
	add_child(UIKit.label("Нарисуй фигуру пальцем на белом листе, затем нажми «Проверить».", 20, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))
	var frame = UIKit.panel(Color("fffdf7"), 22, 10)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(540, 290)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas_input)
	frame.add_child(_canvas)
	add_child(frame)

	_status = UIKit.label("Рисуй пальцем прямо здесь ✏️", 22, UIKit.C_PRIMARY, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_status)

	var tools = UIKit.hbox(10)
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	for col in PALETTE:
		var c: Color = col
		var cb = UIKit.button("●", c, 22, Vector2(54, 54))
		cb.pressed.connect(func():
			_ink_color = c
			Audio.sfx("tap")
			_canvas.queue_redraw())
		tools.add_child(cb)
	var guide_btn = UIKit.button("👁️ Контур", Color("fab005"), 20, Vector2(150, 54))
	guide_btn.pressed.connect(func():
		_show_guide = not _show_guide
		Audio.sfx("tap")
		_canvas.queue_redraw())
	tools.add_child(guide_btn)
	var clear_btn = UIKit.button("🧹 Стереть", Color("868e96"), 20, Vector2(150, 54))
	clear_btn.pressed.connect(_clear_canvas)
	tools.add_child(clear_btn)
	add_child(tools)
	add_child(make_check_button(false))


func _on_canvas_input(ev: InputEvent) -> void:
	if locked:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_drawing = true
			_cur_stroke = PackedVector2Array([ev.position])
			get_viewport().set_input_as_handled()
		elif _drawing:
			_finish_stroke()
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _drawing:
		if _cur_stroke.is_empty() or _cur_stroke[_cur_stroke.size() - 1].distance_to(ev.position) >= 4.0:
			_cur_stroke.append(ev.position)
			_canvas.queue_redraw()
		get_viewport().set_input_as_handled()


func _finish_stroke() -> void:
	_drawing = false
	if _cur_stroke.size() >= 3:
		_strokes.append(_cur_stroke)
		var res = ShapeRecognizer.recognize(_strokes)
		_last_detected = str(res["shape"])
		_status.text = "Я вижу: %s" % str(res["label"])
		check_btn.disabled = false
	_cur_stroke = PackedVector2Array()
	_canvas.queue_redraw()


func _clear_canvas() -> void:
	if locked:
		return
	_strokes.clear()
	_cur_stroke = PackedVector2Array()
	_last_detected = ""
	_status.text = "Чистый лист — рисуй заново ✏️"
	check_btn.disabled = true
	Audio.sfx("pop")
	_canvas.queue_redraw()


func _draw_canvas() -> void:
	var r = Rect2(Vector2.ZERO, _canvas.size)
	_canvas.draw_rect(r, Color("ffffff"))
	# Лёгкая тетрадная сетка
	var step = 32.0
	var x = step
	while x < r.size.x:
		_canvas.draw_line(Vector2(x, 0), Vector2(x, r.size.y), Color(0.75, 0.82, 0.96, 0.25), 1.0)
		x += step
	var y = step
	while y < r.size.y:
		_canvas.draw_line(Vector2(0, y), Vector2(r.size.x, y), Color(0.75, 0.82, 0.96, 0.25), 1.0)
		y += step
	if _show_guide:
		_draw_guide(str(task.get("shape", "circle")), r.get_center(), minf(r.size.x, r.size.y) * 0.34)
	for st in _strokes:
		if st.size() >= 2:
			_canvas.draw_polyline(st, _ink_color, 7.0, true)
	if _cur_stroke.size() >= 2:
		_canvas.draw_polyline(_cur_stroke, _ink_color, 7.0, true)


func _draw_guide(shape: String, c: Vector2, rad: float) -> void:
	var col = Color(0.30, 0.43, 0.96, 0.30)
	match shape:
		"circle":
			_canvas.draw_arc(c, rad, 0.0, TAU, 48, col, 5.0, true)
		"triangle":
			var pts = PackedVector2Array([
				c + Vector2(0, -rad),
				c + Vector2(rad * 1.05, rad * 0.82),
				c + Vector2(-rad * 1.05, rad * 0.82),
				c + Vector2(0, -rad),
			])
			_canvas.draw_polyline(pts, col, 5.0, true)
		"square":
			var s = rad * 1.65
			_canvas.draw_rect(Rect2(c - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), col, false, 5.0)
		"rectangle":
			var w = rad * 2.4
			var h = rad * 1.3
			_canvas.draw_rect(Rect2(c - Vector2(w * 0.5, h * 0.5), Vector2(w, h)), col, false, 5.0)
		"line":
			_canvas.draw_line(c + Vector2(-rad * 1.4, 0), c + Vector2(rad * 1.4, 0), col, 5.0, true)
		"angle":
			_canvas.draw_polyline(PackedVector2Array([c + Vector2(-rad, -rad * 0.6), c + Vector2(-rad, rad * 0.7), c + Vector2(rad, rad * 0.7)]), col, 5.0, true)
		"cross":
			_canvas.draw_line(c + Vector2(-rad, 0), c + Vector2(rad, 0), col, 5.0, true)
			_canvas.draw_line(c + Vector2(0, -rad), c + Vector2(0, rad), col, 5.0, true)


func _on_check() -> void:
	if locked:
		return
	locked = true
	var res = ShapeRecognizer.recognize(_strokes)
	var det = str(res["shape"])
	var target = str(task.get("shape", "circle"))
	var ok = ShapeRecognizer.matches_target(det, target, task.get("accept_shapes", []))
	if ok:
		_status.text = "Отлично! Получился %s!" % ShapeRecognizer.label_for(target)
	else:
		_status.text = "Похоже на %s, а нужен %s." % [str(res["label"]), ShapeRecognizer.label_for(target)]
	submitted.emit(ok, str(res["label"]))


func retry() -> void:
	locked = false
	_show_guide = true
	_strokes.clear()
	_cur_stroke = PackedVector2Array()
	_status.text = "Попробуй обвести по контуру ✏️"
	check_btn.disabled = true
	_canvas.queue_redraw()


func reveal_answer() -> void:
	super.reveal_answer()
	_show_guide = true
	_canvas.queue_redraw()
