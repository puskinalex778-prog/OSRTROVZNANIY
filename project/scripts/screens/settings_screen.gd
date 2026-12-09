extends BaseScreen
## Настройки звука, речи, движения и устройства. Сохраняются сразу.


func setup(_params: Dictionary) -> void:
	Audio.music("menu")
	make_layout("sky", 28, 0.3)
	root.add_child(UIKit.top_bar("⚙️ Настройки", Router.back))
	var card = UIKit.panel(Color(1, 1, 1, 0.97), 26, 24)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UIKit.vbox(16)
	card.add_child(UIKit.scroll(v))
	root.add_child(card)

	var sound_sec = _section("🔊 Звук и громкость")
	var sv: VBoxContainer = sound_sec.get_meta("body")
	sv.add_child(_toggle("🎵 Музыка", Settings.music_on, func(b): Settings.music_on = b))
	sv.add_child(_slider("Громкость музыки", Settings.music_volume, func(x): Settings.music_volume = x))
	sv.add_child(_toggle("🔔 Звуковые эффекты", Settings.sfx_on, func(b): Settings.sfx_on = b))
	sv.add_child(_slider("Громкость эффектов", Settings.sfx_volume, func(x): Settings.sfx_volume = x))
	sv.add_child(_toggle("🗣️ Речь (английские слова, чтение заданий)", Settings.speech_on, func(b): Settings.speech_on = b))
	sv.add_child(_slider("Громкость речи", Settings.speech_volume, func(x): Settings.speech_volume = x))
	sv.add_child(_slider("🔊 Общая громкость", Settings.master_volume, func(x): Settings.master_volume = x))
	var test = UIKit.button("▶ Проверить звук", Color("1098ad"), 22, Vector2(260, 62))
	test.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	test.pressed.connect(func():
		Audio.sfx("correct")
		Audio.speak_en("Hello! Let's learn English!"))
	sv.add_child(test)
	v.add_child(sound_sec)

	var ui_sec = _section("✨ Интерфейс и озвучка")
	var uv: VBoxContainer = ui_sec.get_meta("body")
	uv.add_child(_toggle("🐢 Меньше движения (без лишней анимации)", Settings.reduce_motion, func(b): Settings.reduce_motion = b))
	uv.add_child(_toggle("🤖 Английский голос системы (если установлен) вместо встроенного", Settings.english_voice == "system", func(b): Settings.english_voice = "system" if b else "builtin"))
	uv.add_child(UIKit.label("Озвучка заданий на русском использует системный синтезатор речи телефона (если он установлен).", 18, UIKit.C_MUTED))
	v.add_child(ui_sec)

	var dev_sec = _section("📱 Устройство")
	var dv_box: VBoxContainer = dev_sec.get_meta("body")
	var dev = UIKit.hbox(14)
	for d in [["tablet", "📲 Планшет"], ["phone", "📱 Телефон"]]:
		var b = UIKit.button(d[1], UIKit.C_PRIMARY if Settings.device == d[0] else Color("adb5bd"), 22, Vector2(220, 64))
		var val: String = d[0]
		b.pressed.connect(func():
			Settings.device = val
			Settings.save()
			Settings.apply_device_scale(get_tree().root)
			Router.go("settings", {}, true))
		dev.add_child(b)
	dv_box.add_child(dev)
	v.add_child(dev_sec)


func _section(title_txt: String) -> PanelContainer:
	var p = PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UIKit.sb(Color("f5f7ff"), 22, 2, Color("dde3fa"), 0, 18))
	var box = UIKit.vbox(12)
	box.add_child(UIKit.label(title_txt, 24, UIKit.C_PRIMARY, "title"))
	p.add_child(box)
	p.set_meta("body", box)
	return p


func _toggle(text: String, val: bool, cb: Callable) -> Control:
	var c = CheckButton.new()
	c.text = text
	c.button_pressed = val
	c.custom_minimum_size = Vector2(0, 48)
	c.add_theme_font_size_override("font_size", 22)
	c.toggled.connect(func(b):
		cb.call(b)
		Settings.save()
		Audio.sfx("click"))
	return c


func _slider(text: String, val: float, cb: Callable) -> Control:
	var h = UIKit.hbox(14)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var l = UIKit.label(text, 20, UIKit.C_TEXT, "bold")
	l.custom_minimum_size = Vector2(260, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	var s = HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = val
	s.custom_minimum_size = Vector2(300, 52)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pct_p = PanelContainer.new()
	pct_p.add_theme_stylebox_override("panel", UIKit.sb(Color("e8ecff"), 14, 1, Color("c5cefa"), 0, 8))
	pct_p.custom_minimum_size = Vector2(82, 42)
	var pct_lbl = UIKit.nowrap(UIKit.label("%d%%" % int(round(val * 100.0)), 20, UIKit.C_PRIMARY, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	pct_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pct_p.add_child(pct_lbl)
	s.value_changed.connect(func(x):
		pct_lbl.text = "%d%%" % int(round(x * 100.0))
		cb.call(x)
		Audio.apply_settings())
	s.drag_ended.connect(func(_c): Settings.save())
	h.add_child(s)
	h.add_child(pct_p)
	return h
