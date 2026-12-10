extends BaseScreen
## Сюжетный режим: диалоги персонажей между темами. Темы, уже пройденные отдельно,
## засчитываются и в сюжете (возврат к сюжету в любой момент).

var lines: Array = []
var li = 0
var topic_id = ""
var finale = false
var _is_prologue = false
var _cut_idx = 0
var _cut_t := 0.0
var _cut_canvas: Control
var speaker_view: CharacterView
var hero: CharacterView
var lumik: CharacterView
var name_lbl: Label
var text_lbl: Label
var next_btn: Button
var speaker_slot: Control


func setup(params: Dictionary) -> void:
	if bool(params.get("prologue", false)):
		_setup_prologue()
		return
	var grade = Profiles.current_grade()
	var route = Content.story_route(grade)
	var gd = Profiles.grade_data()
	var step = int(gd["story_step"])
	while step < route.size() and Profiles.is_done(route[step]):
		step += 1
	gd["story_step"] = step
	Profiles.save_progress()
	make_layout("night" if step >= route.size() else "calm", 24, 0.0)
	root.add_child(UIKit.top_bar("📖 %s · шаг %d из %d" % [Story.CHAPTERS[grade]["title"], mini(step + 1, route.size()), route.size()], Router.back))
	if step >= route.size():
		finale = true
		lines = Story.FINALE.get(grade, Story.FINALE[2])
		Profiles.award("story_end")
	else:
		topic_id = route[step]
		lines = Story.lines_before(step, topic_id, grade)
	if finale:
		Audio.music("menu")
	else:
		Audio.music_subject(str(Content.topic_info(topic_id).get("subject", "math")))
	var stage = UIKit.hbox(10)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero = CharacterView.new(str(Profiles.current().get("avatar", "kid_a")), Vector2(220, 280))
	hero.show_flag = true
	hero.size_flags_vertical = Control.SIZE_SHRINK_END
	lumik = CharacterView.new("lumik", Vector2(150, 190))
	lumik.size_flags_vertical = Control.SIZE_SHRINK_END
	stage.add_child(hero)
	stage.add_child(lumik)
	stage.add_child(UIKit.spacer())
	speaker_slot = UIKit.hbox(0)
	speaker_slot.size_flags_vertical = Control.SIZE_SHRINK_END
	stage.add_child(speaker_slot)
	root.add_child(stage)
	var box = UIKit.panel(Color(1, 1, 1, 0.96), 26, 22)
	var v = UIKit.vbox(6)
	name_lbl = UIKit.label("", 24, UIKit.C_PRIMARY, "title")
	text_lbl = UIKit.label("", 28, UIKit.C_TEXT, "body")
	text_lbl.custom_minimum_size = Vector2(0, 80)
	v.add_child(name_lbl)
	v.add_child(text_lbl)
	var h = UIKit.hbox(12)
	var speak_btn = UIKit.button("🔊", Color("1098ad"), 24, Vector2(64, 64))
	speak_btn.tooltip_text = "Озвучить реплику"
	speak_btn.pressed.connect(func():
		if not Audio.speak_ru(text_lbl.text):
			UIKit.toast(self, "Русский голос TTS не найден или речь выключена.", UIKit.C_TEXT, 2.2))
	h.add_child(speak_btn)
	h.add_child(UIKit.spacer())
	next_btn = UIKit.button("Дальше →", UIKit.C_PRIMARY, 26, Vector2(240, 70))
	next_btn.pressed.connect(_advance)
	h.add_child(next_btn)
	v.add_child(h)
	box.add_child(v)
	root.add_child(box)
	_show_line()


func _show_line() -> void:
	var ln: Array = lines[li]
	var who: String = ln[0]
	var info: Dictionary = Story.CHARACTERS.get(who, {"name": "?", "kind": "lumik"})
	name_lbl.text = info["name"]
	text_lbl.text = Story.fill(str(ln[1]))
	lumik.talking = who == "lumik"
	if who == "lumik":
		lumik.set_state("explain", 2.5)
	for c in speaker_slot.get_children():
		c.queue_free()
	if who != "lumik":
		speaker_view = CharacterView.new(info["kind"], Vector2(230, 280))
		speaker_view.facing = -1.0
		speaker_view.talking = true
		speaker_view.set_state("explain", 2.5)
		speaker_slot.add_child(speaker_view)
		get_tree().create_timer(2.5).timeout.connect(func():
			if is_instance_valid(speaker_view):
				speaker_view.talking = false)
	hero.set_state("happy" if finale else "idle", 1.5)
	if li == lines.size() - 1:
		next_btn.text = "🗺️ На карту" if finale else "Начать тему ▶"
		UIKit.apply_button_color(next_btn, UIKit.C_OK, Color.WHITE, 20, 6)
		if finale:
			Audio.sfx("star")
			ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.5, 0.35), 110, 1.2)
	Audio.sfx("pop" if who != "math" else "tick")
	if Settings.speech_on and Audio.tts_available("ru"):
		Audio.speak_ru(text_lbl.text)
	UIKit.pop_in(text_lbl)


func _skip() -> void:
	li = lines.size() - 1
	_advance()


func _advance() -> void:
	if _is_prologue:
		_advance_prologue()
		return
	if li < lines.size() - 1:
		li += 1
		_show_line()
		return
	lumik.talking = false
	if finale:
		Router.reset_to("map")
	else:
		Router.go("lesson", {"topic": topic_id, "mode": "story"}, true)


# ---------------- Пролог: Небесный Взрыв и Возвращение Солнца ----------------
func _setup_prologue() -> void:
	_is_prologue = true
	_cut_idx = 0
	_cut_t = 0.0
	Audio.music("calm")
	_cut_canvas = Control.new()
	UIKit.full_rect(_cut_canvas)
	_cut_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cut_canvas.draw.connect(_draw_prologue_scene)
	add_child(_cut_canvas)

	root = UIKit.vbox(12)
	var m = UIKit.margin(root, 24, 18, 24, 18)
	UIKit.full_rect(m)
	add_child(m)

	var top = UIKit.top_bar("✨ Тайна Небесного Взрыва · Пролог", Router.back)
	root.add_child(top)
	var mid = UIKit.spacer(false)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)

	var stage = UIKit.hbox(10)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lumik = CharacterView.new("lumik", Vector2(120, 150))
	lumik.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(lumik)
	stage.add_child(UIKit.spacer())
	speaker_slot = UIKit.hbox(0)
	speaker_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(speaker_slot)
	root.add_child(stage)

	var box = UIKit.panel(Color(1, 1, 1, 0.95), 24, 20)
	var v = UIKit.vbox(8)
	name_lbl = UIKit.label("", 22, UIKit.C_PRIMARY, "title")
	text_lbl = UIKit.label("", 24, UIKit.C_TEXT, "body")
	text_lbl.custom_minimum_size = Vector2(0, 74)
	v.add_child(name_lbl)
	v.add_child(text_lbl)
	var h = UIKit.hbox(12)
	var speak_btn = UIKit.button("🔊", Color("1098ad"), 22, Vector2(60, 60))
	speak_btn.pressed.connect(func():
		if not Audio.speak_ru(text_lbl.text):
			UIKit.toast(self, "Русский голос TTS не найден или речь выключена.", UIKit.C_TEXT, 2.2))
	h.add_child(speak_btn)
	h.add_child(UIKit.spacer())
	next_btn = UIKit.button("Дальше →", UIKit.C_PRIMARY, 24, Vector2(260, 66))
	next_btn.pressed.connect(_advance)
	h.add_child(next_btn)
	v.add_child(h)
	box.add_child(v)
	root.add_child(box)
	_show_prologue_step()


func _process(delta: float) -> void:
	if _is_prologue and is_instance_valid(_cut_canvas):
		if not Settings.reduce_motion:
			_cut_t += delta
		_cut_canvas.queue_redraw()


func _show_prologue_step() -> void:
	_cut_t = 0.0
	var sc: Dictionary = Story.PROLOGUE_SCENES[_cut_idx]
	var who: String = str(sc["who"])
	var info: Dictionary = Story.CHARACTERS.get(who, {"name": "Лумик", "kind": "lumik"})
	name_lbl.text = info["name"]
	text_lbl.text = Story.fill(str(sc["text"]))
	lumik.talking = who == "lumik"
	lumik.set_state("support" if bool(sc.get("explosion", false)) else "explain", 2.0)
	for c in speaker_slot.get_children():
		c.queue_free()
	if who != "lumik":
		var sp = CharacterView.new(str(info["kind"]), Vector2(130, 160))
		sp.facing = -1.0
		sp.talking = true
		sp.set_state("support" if bool(sc.get("explosion", false)) else "explain", 2.5)
		speaker_slot.add_child(sp)
	if bool(sc.get("explosion", false)):
		Audio.sfx("whoosh")
		Audio.sfx("unlock")
	else:
		Audio.sfx("pop")
	if _cut_idx == Story.PROLOGUE_SCENES.size() - 1:
		next_btn.text = "☀️ Вернуть Солнышко!"
		UIKit.apply_button_color(next_btn, Color("f08c00"), Color.WHITE, 20, 6)
	else:
		next_btn.text = "Дальше →"
		UIKit.apply_button_color(next_btn, UIKit.C_PRIMARY, Color.WHITE, 20, 6)
	if Settings.speech_on and Audio.tts_available("ru"):
		Audio.speak_ru(text_lbl.text)
	UIKit.pop_in(text_lbl)


func _advance_prologue() -> void:
	if _cut_idx < Story.PROLOGUE_SCENES.size() - 1:
		_cut_idx += 1
		_show_prologue_step()
		return
	var pr = Profiles.progress()
	pr["intro_cutscene_done"] = true
	Profiles.save_progress()
	Router.go("studio", {"tab": "sun", "from_prologue": true}, true)


func _draw_prologue_scene() -> void:
	var sz = _cut_canvas.size
	var sc: Dictionary = Story.PROLOGUE_SCENES[_cut_idx]
	var tex1 = ArtLib.tex(str(sc["img"]))
	var shake = Vector2.ZERO
	if bool(sc.get("explosion", false)) and _cut_t < 1.3 and not Settings.reduce_motion:
		var amp = (1.0 - _cut_t / 1.3) * 14.0
		shake = Vector2(sin(_cut_t * 48.0), cos(_cut_t * 39.0)) * amp
	if tex1:
		ArtLib.draw_cover(_cut_canvas, tex1, Rect2(shake, sz))
	var next_name = str(sc.get("next_img", ""))
	if next_name != "":
		var tex2 = ArtLib.tex(next_name)
		if tex2:
			var mix = smoothstep(0.4, 2.2, _cut_t) if not Settings.reduce_motion else 1.0
			if mix > 0.01:
				var ts = tex2.get_size()
				var k = maxf(sz.x / ts.x, sz.y / ts.y)
				var src_sz = sz / k
				var src = Rect2((ts - src_sz) * 0.5, src_sz)
				_cut_canvas.draw_texture_rect_region(tex2, Rect2(Vector2.ZERO, sz), src, Color(1, 1, 1, mix))
	if bool(sc.get("explosion", false)):
		var exp_tex = ArtLib.tex("cutscene/explosion_sheet")
		if exp_tex:
			var f_idx = mini(15, int(floor(_cut_t * 14.0))) if not Settings.reduce_motion else 7
			if _cut_t < 1.35 or Settings.reduce_motion:
				var cw = exp_tex.get_size().x / 4.0
				var ch = exp_tex.get_size().y / 4.0
				var col = f_idx % 4
				var row = f_idx / 4
				var esz = minf(sz.x, sz.y) * 0.72
				var pos = Vector2(sz.x * 0.5, sz.y * 0.36) - Vector2(esz, esz) * 0.5 + shake
				_cut_canvas.draw_texture_rect_region(exp_tex, Rect2(pos, Vector2(esz, esz)), Rect2(col * cw, row * ch, cw, ch))
		if _cut_t < 0.45 and not Settings.reduce_motion:
			var flash = (1.0 - _cut_t / 0.45) * 0.55
			_cut_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.95, 1.0, flash))
