extends TaskView
## Интерактивные приборы для «живой» математики (как в DragonBox и Учи.ру):
## - clock: покрути стрелки часов пальцем, чтобы выставить время (ч:мм)
## - scale: положи гирьки на чашу весов, чтобы уравновесить груз
## - ruler: отмерь пальцем отрезок заданной длины на линейке (в см / мм)

var _mode := "clock"
var _canvas: Control
var _readout: Label
var _dragging := false

# clock
var _h := 12
var _m := 0

# scale
var _target_g := 500
var _weights_pool := [50, 100, 200, 500]
var _on_pan: Array = []

# ruler
var _ruler_max_cm := 10
var _cur_mm := 0


func build() -> void:
	_mode = str(task.get("tool", "clock"))
	if _mode == "clock":
		_h = int(task.get("start_h", 12))
		_m = int(task.get("start_m", 0))
		add_child(UIKit.label("Покрути минутную стрелку пальцем (или кнопками) и выставь нужное время:", 20, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))
	elif _mode == "scale":
		_target_g = int(task.get("target_g", 500))
		_weights_pool = task.get("weights", [50, 100, 200, 500])
		add_child(UIKit.label("Нажимай на гирьки, чтобы поставить их на правую чашу весов и уравновесить груз:", 20, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))
	else:
		_ruler_max_cm = int(task.get("max_cm", 10))
		_cur_mm = 0
		add_child(UIKit.label("Проведи пальцем по линейке, чтобы отмерить отрезок нужной длины:", 20, UIKit.C_MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))

	var frame = UIKit.panel(Color("f8f9ff"), 22, 12)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(540, 250 if _mode != "ruler" else 170)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_tool)
	_canvas.gui_input.connect(_on_canvas_input)
	frame.add_child(_canvas)
	add_child(frame)

	_readout = UIKit.label("", 26, UIKit.C_PRIMARY, "title", HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_readout)
	_build_controls()
	_update_readout()
	add_child(make_check_button(true))


func _build_controls() -> void:
	var row = UIKit.flow(10)
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	if _mode == "clock":
		for step in [[-60, "−1 ч"], [-5, "−5 мин"], [5, "+5 мин"], [15, "+15 мин"], [60, "+1 ч"]]:
			var d: int = int(step[0])
			var b = UIKit.chip_button(str(step[1]), Color.WHITE, UIKit.C_TEXT, 20)
			b.custom_minimum_size = Vector2(100, 54)
			b.pressed.connect(func():
				if not locked:
					_shift_clock(d))
			row.add_child(b)
	elif _mode == "scale":
		for w in _weights_pool:
			var wg: int = int(w)
			var b = UIKit.chip_button("+ %d г" % wg, Color("fff3bf"), UIKit.C_TEXT, 20, Color("fcc419"))
			b.custom_minimum_size = Vector2(104, 54)
			b.pressed.connect(func():
				if not locked and _on_pan.size() < 8:
					_on_pan.append(wg)
					Audio.sfx("drop")
					_update_readout()
					_canvas.queue_redraw())
			row.add_child(b)
		var clr = UIKit.chip_button("🧹 Снять всё", Color("ffe3e3"), UIKit.C_TEXT, 20)
		clr.custom_minimum_size = Vector2(136, 54)
		clr.pressed.connect(func():
			if not locked:
				_on_pan.clear()
				Audio.sfx("pop")
				_update_readout()
				_canvas.queue_redraw())
		row.add_child(clr)
	else:
		for d in [-10, -5, -1, 1, 5, 10]:
			var delta: int = d
			var txt = ("%+d мм" % delta) if abs(delta) < 10 else ("%+d см" % (delta / 10))
			var b = UIKit.chip_button(txt, Color.WHITE, UIKit.C_TEXT, 19)
			b.custom_minimum_size = Vector2(84, 52)
			b.pressed.connect(func():
				if not locked:
					_cur_mm = clampi(_cur_mm + delta, 0, _ruler_max_cm * 10)
					Audio.sfx("tick")
					_update_readout()
					_canvas.queue_redraw())
			row.add_child(b)
	add_child(row)


func _shift_clock(d_min: int) -> void:
	var total = ((_h % 12) * 60 + _m + d_min) % 720
	if total < 0:
		total += 720
	_h = total / 60
	if _h == 0:
		_h = 12
	_m = total % 60
	Audio.sfx("tick")
	_update_readout()
	_canvas.queue_redraw()


func _on_canvas_input(ev: InputEvent) -> void:
	if locked:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_dragging = true
			_apply_pointer(ev.position)
			get_viewport().set_input_as_handled()
		else:
			_dragging = false
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _dragging:
		_apply_pointer(ev.position)
		get_viewport().set_input_as_handled()


func _apply_pointer(pos: Vector2) -> void:
	if _mode == "clock":
		var c = _canvas.size * 0.5
		var v = pos - c
		if v.length() < 12.0:
			return
		var ang = fmod(rad_to_deg(atan2(v.y, v.x)) + 90.0 + 360.0, 360.0)
		var snapped_min = (int(round(ang / 30.0)) * 5) % 60
		var dist = v.length()
		var R = minf(_canvas.size.x, _canvas.size.y) * 0.42
		if dist < R * 0.52:
			var nh = int(round(ang / 30.0)) % 12
			_h = 12 if nh == 0 else nh
		else:
			_m = snapped_min
		_update_readout()
		_canvas.queue_redraw()
	elif _mode == "ruler":
		var x0 = 40.0
		var w = maxf(60.0, _canvas.size.x - 80.0)
		var ratio = clampf((pos.x - x0) / w, 0.0, 1.0)
		_cur_mm = int(round(ratio * float(_ruler_max_cm * 10)))
		_update_readout()
		_canvas.queue_redraw()


func _pan_sum() -> int:
	var s := 0
	for w in _on_pan:
		s += int(w)
	return s


func _update_readout() -> void:
	if _mode == "clock":
		_readout.text = "На часах: %d:%02d" % [_h, _m]
	elif _mode == "scale":
		var s = _pan_sum()
		_readout.text = "На чаше: %d г  (цель: %d г)" % [s, _target_g]
		if s == _target_g:
			_readout.text = "⚖️ Равновесие! %d г = %d г" % [s, _target_g]
	else:
		_readout.text = "Длина отрезка: %d см %d мм (%d мм)" % [_cur_mm / 10, _cur_mm % 10, _cur_mm]


func _draw_tool() -> void:
	var W = _canvas.size.x
	var H = _canvas.size.y
	var c = Vector2(W * 0.5, H * 0.5)
	if _mode == "clock":
		_draw_clock(c, minf(W, H) * 0.42)
	elif _mode == "scale":
		_draw_scale(c)
	else:
		_draw_ruler(W, H)


func _draw_clock(c: Vector2, R: float) -> void:
	var f = UIKit.font("bold")
	_canvas.draw_circle(c, R + 8, Color("4c6ef5"))
	_canvas.draw_circle(c, R, Color.WHITE)
	for i in 60:
		var ang = TAU * i / 60.0 - PI / 2
		var inner = R * (0.85 if i % 5 == 0 else 0.93)
		_canvas.draw_line(c + Vector2(cos(ang), sin(ang)) * inner, c + Vector2(cos(ang), sin(ang)) * R * 0.98, Color("495057"), 3 if i % 5 == 0 else 1)
	for i in range(1, 13):
		var ang = TAU * i / 12.0 - PI / 2
		var p = c + Vector2(cos(ang), sin(ang)) * R * 0.72
		var txt = str(i)
		var sz = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(R * 0.18))
		_canvas.draw_string(f, p - Vector2(sz.x * 0.5, -sz.y * 0.3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(R * 0.18), UIKit.C_TEXT)
	var ma = TAU * _m / 60.0 - PI / 2
	var ha = TAU * ((_h % 12) + _m / 60.0) / 12.0 - PI / 2
	_canvas.draw_line(c, c + Vector2(cos(ha), sin(ha)) * R * 0.48, Color("212529"), 9, true)
	_canvas.draw_line(c, c + Vector2(cos(ma), sin(ma)) * R * 0.80, Color("e8590c"), 6, true)
	_canvas.draw_circle(c + Vector2(cos(ma), sin(ma)) * R * 0.80, 7, Color("e8590c"))
	_canvas.draw_circle(c, 9, Color("212529"))


func _draw_scale(c: Vector2) -> void:
	var f = UIKit.font("bold")
	var diff = clampf(float(_pan_sum() - _target_g) / maxf(float(_target_g), 100.0), -1.0, 1.0)
	var tilt = diff * 0.24
	var beam_l = 165.0
	var pivot = c + Vector2(0, -34)
	_canvas.draw_line(c + Vector2(0, 86), pivot, Color("495057"), 8, true)
	_canvas.draw_rect(Rect2(c + Vector2(-70, 86), Vector2(140, 14)), Color("495057"))
	var lp = pivot + Vector2(-cos(tilt) * beam_l, -sin(tilt) * beam_l)
	var rp = pivot + Vector2(cos(tilt) * beam_l, sin(tilt) * beam_l)
	_canvas.draw_line(lp, rp, Color("495057"), 6, true)
	_canvas.draw_circle(pivot, 8, UIKit.C_PRIMARY)
	# Левая чаша: целевой груз
	_canvas.draw_line(lp, lp + Vector2(0, 48), Color("868e96"), 2)
	_canvas.draw_arc(lp + Vector2(0, 48), 52, 0, PI, 16, Color("4c6ef5"), 4)
	var box = Rect2(lp + Vector2(-34, 16), Vector2(68, 44))
	_canvas.draw_rect(box, Color("e8590c"))
	_canvas.draw_string(f, Vector2(box.position.x, box.get_center().y + 7), "%d г" % _target_g, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 18, Color.WHITE)
	# Правая чаша: добавленные гирьки
	_canvas.draw_line(rp, rp + Vector2(0, 48), Color("868e96"), 2)
	var pan_col = UIKit.C_OK if _pan_sum() == _target_g else Color("4c6ef5")
	_canvas.draw_arc(rp + Vector2(0, 48), 52, 0, PI, 16, pan_col, 4)
	for i in _on_pan.size():
		var col_i = i % 3
		var row_i = i / 3
		var gp = rp + Vector2(-36 + col_i * 26, 26 - row_i * 22)
		_canvas.draw_rect(Rect2(gp, Vector2(24, 20)), Color("343a40"))
		_canvas.draw_string(f, gp + Vector2(0, 14), str(_on_pan[i]), HORIZONTAL_ALIGNMENT_CENTER, 24, 11, Color.WHITE)


func _draw_ruler(W: float, H: float) -> void:
	var f = UIKit.font("bold")
	var x0 = 40.0
	var w = maxf(60.0, W - 80.0)
	var y = H * 0.56
	_canvas.draw_rect(Rect2(x0 - 8, y, w + 16, 48), Color("fff3bf"))
	var total_mm = _ruler_max_cm * 10
	var px_per_mm = w / float(total_mm)
	for i in range(total_mm + 1):
		var x = x0 + float(i) * px_per_mm
		var hh = 24.0 if i % 10 == 0 else (16.0 if i % 5 == 0 else 9.0)
		_canvas.draw_line(Vector2(x, y), Vector2(x, y + hh), Color("495057"), 2 if i % 10 == 0 else 1)
		if i % 10 == 0:
			_canvas.draw_string(f, Vector2(x - 10, y + 38), str(i / 10), HORIZONTAL_ALIGNMENT_CENTER, 20, 16, UIKit.C_TEXT)
	var end_x = x0 + float(_cur_mm) * px_per_mm
	_canvas.draw_line(Vector2(x0, y - 26), Vector2(end_x, y - 26), UIKit.C_BAD, 7, true)
	_canvas.draw_circle(Vector2(x0, y - 26), 7, UIKit.C_BAD)
	_canvas.draw_circle(Vector2(end_x, y - 26), 11, UIKit.C_PRIMARY)


func _current_answer() -> String:
	if _mode == "clock":
		return "%d:%02d" % [_h, _m]
	elif _mode == "scale":
		return str(_pan_sum())
	return str(_cur_mm)


func _on_check() -> void:
	if locked:
		return
	locked = true
	var given = _current_answer()
	var want = str(task.get("answer", ""))
	var ok = false
	if _mode == "clock":
		ok = AnswerChecker.norm(given) == AnswerChecker.norm(want)
	else:
		ok = int(given) == int(want)
	submitted.emit(ok, given)


func reveal_answer() -> void:
	super.reveal_answer()
	var want = str(task.get("answer", ""))
	if _mode == "clock":
		var parts = want.split(":")
		if parts.size() == 2:
			_h = int(parts[0])
			_m = int(parts[1])
	elif _mode == "scale":
		_on_pan = [int(want)]
	else:
		_cur_mm = int(want)
	_update_readout()
	_canvas.queue_redraw()
