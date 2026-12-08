extends TaskView
## Интерактивное задание: обведи пальцем правильный вариант прямо на холсте.

var _canvas: Control
var _status: Label
var _items: Array = []
var _item_rects: Array = []
var _stroke: PackedVector2Array = PackedVector2Array()
var _drawing = false
var _picked_idx = -1


func build() -> void:
	add_child(UIKit.label("Обведи пальцем правильный ответ (нарисуй кружок вокруг него).", 20, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))
	_items = TaskView.shuffled(task.get("items", []))
	var frame = UIKit.panel(Color("fffdf7"), 22, 10)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(560, 260)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas_input)
	frame.add_child(_canvas)
	add_child(frame)
	_status = UIKit.label("Обведи нужную карточку пальцем ⭕", 22, UIKit.C_PRIMARY, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_status)
	add_child(make_check_button(false))


func _compute_rects() -> void:
	_item_rects.clear()
	var n = _items.size()
	if n == 0:
		return
	var cols = mini(n, 3)
	var rows = int(ceil(float(n) / float(cols)))
	var cw = _canvas.size.x / float(cols)
	var ch = _canvas.size.y / float(rows)
	for i in n:
		var cx = (i % cols) * cw + cw * 0.5
		var cy = (i / cols) * ch + ch * 0.5
		var rw = minf(cw * 0.68, 170.0)
		var rh = minf(ch * 0.56, 76.0)
		_item_rects.append(Rect2(cx - rw * 0.5, cy - rh * 0.5, rw, rh))


func _on_canvas_input(ev: InputEvent) -> void:
	if locked:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_drawing = true
			_stroke = PackedVector2Array([ev.position])
			get_viewport().set_input_as_handled()
		elif _drawing:
			_drawing = false
			_compute_rects()
			var hit = ShapeRecognizer.pick_circled_item(_stroke, _item_rects)
			if hit < 0:
				# Если ребёнок просто нажал на карточку, тоже поддержим
				for i in _item_rects.size():
					if _item_rects[i].has_point(ev.position):
						hit = i
						break
			if hit >= 0:
				_picked_idx = hit
				_status.text = "Обведено: %s" % str(_items[hit])
				check_btn.disabled = false
				Audio.sfx("pop")
			else:
				_status.text = "Обведи одну из карточек целиком ⭕"
			_canvas.queue_redraw()
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _drawing:
		if _stroke.is_empty() or _stroke[_stroke.size() - 1].distance_to(ev.position) >= 4.0:
			_stroke.append(ev.position)
			_canvas.queue_redraw()
		get_viewport().set_input_as_handled()


func _draw_canvas() -> void:
	_compute_rects()
	var r = Rect2(Vector2.ZERO, _canvas.size)
	_canvas.draw_rect(r, Color("ffffff"))
	var f = UIKit.font("bold")
	for i in _items.size():
		var rect: Rect2 = _item_rects[i]
		var bg = Color("dbe4ff") if i == _picked_idx else Color("f8f9fa")
		var bd = UIKit.C_PRIMARY if i == _picked_idx else Color("bac8ff")
		_canvas.draw_style_box(UIKit.sb(bg, 18, 3, bd), rect)
		var txt = str(_items[i])
		var fsz = 26 if txt.length() <= 10 else 20
		_canvas.draw_string(f, Vector2(rect.position.x, rect.get_center().y + fsz * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fsz, UIKit.C_TEXT)
	if _stroke.size() >= 2:
		_canvas.draw_polyline(_stroke, Color("e8590c"), 6.0, true)


func _on_check() -> void:
	if locked or _picked_idx < 0:
		return
	locked = true
	var given = str(_items[_picked_idx])
	var ok = AnswerChecker.norm(given) == AnswerChecker.norm(str(task.get("answer", "")))
	submitted.emit(ok, given)


func retry() -> void:
	locked = false
	_stroke = PackedVector2Array()
	_picked_idx = -1
	_status.text = "Попробуй обвести другой вариант ⭕"
	check_btn.disabled = true
	_canvas.queue_redraw()


func reveal_answer() -> void:
	super.reveal_answer()
	for i in _items.size():
		if AnswerChecker.norm(str(_items[i])) == AnswerChecker.norm(str(task.get("answer", ""))):
			_picked_idx = i
			break
	_canvas.queue_redraw()
