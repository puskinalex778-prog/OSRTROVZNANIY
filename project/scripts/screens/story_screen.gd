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
var _speech_box: PanelContainer
var _tail: Control


func setup(params: Dictionary) -> void:
	if bool(params.get("prologue", false)):
		_setup_prologue()
		return
	var grade = Profiles.current_grade()
	var route := Profiles.story_route()
	var gd := Profiles.grade_data()
	var step := int(gd["story_step"])
	var expedition: Dictionary = Profiles.progress().get("expedition", {})
	if not expedition.is_empty() and (Profiles.expedition_stage() < 3 or int(expedition["bridges"]) < int(expedition["anchors"])):
		Router.go.call_deferred("voyage", {}, true)
		return
	if Profiles.can_draw("flag", true):
		Router.go.call_deferred("studio", {"tab": "flag", "story_flag": true}, true)
		return
	make_layout("night" if step >= route.size() else "calm", 24, 0.0)
	root.add_child(UIKit.top_bar("📖 %s · шаг %d из %d" % [Story.CHAPTERS[grade]["title"], mini(step + 1, route.size()), route.size()], Router.back))
	if step >= route.size():
		finale = true
		lines = Story.FINALE.get(grade, Story.FINALE[2]).duplicate()
		if not expedition.is_empty():
			lines.push_front(["snake", "Вы собрали все якоря! Я хотела увидеть мир сверху. Теперь я помогу опустить острова и оставлю мосты целыми."])
			lines.insert(1, ["lumik", "Договорились! В следующий раз спроси нас. Мы можем построить смотровую башню вместе."])
		Profiles.award("story_end")
	else:
		topic_id = route[step]
		lines = Story.lines_before(step, topic_id, grade)
		if not expedition.is_empty() and not bool(expedition.get("legacy_route", false)) and step > 0 and step < Profiles.BRIDGE_COUNT:
			var subj := str(Content.topic_info(topic_id).get("subject", "math"))
			lines = [["lumik", "Мост выдержал! Мы на острове «%s». Найдём следующий узел-якорь." % UIKit.SUBJECT_ISLANDS[subj]], lines.back()]
		elif not expedition.is_empty() and step == Profiles.BRIDGE_COUNT:
			lines.push_front(["snake", "Я вернулась проверить свой фокус. Вы связали все острова? Дайте взглянуть на Архипелаг с вашего моста!"])
			lines.insert(1, ["lumik", "Пойдём вместе. Твои якоря теперь держат дорогу. Осталось выяснить, как вернуть острова домой."])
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
	var box = _comic_panel()
	var v = UIKit.vbox(6)
	name_lbl = UIKit.label("", 24, UIKit.C_PRIMARY, "title")
	text_lbl = UIKit.label("", 28, UIKit.C_TEXT, "body")
	text_lbl.custom_minimum_size = Vector2(0, 80)
	v.add_child(name_lbl)
	v.add_child(text_lbl)
	var h = UIKit.hbox(12)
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
	_update_tail(who)
	text_lbl.text = Story.fill(str(ln[1]))
	lumik.talking = who == "lumik"
	if who == "lumik":
		lumik.set_state("explain", 2.5)
	for c in speaker_slot.get_children():
		c.queue_free()
	if who != "lumik":
		if who == "snake":
			var portrait := TextureRect.new()
			var tex := AtlasTexture.new()
			tex.atlas = ArtLib.tex("cutscene/snake_laugh")
			tex.region = Rect2(0, 0, 224, 224)
			portrait.texture = tex
			portrait.custom_minimum_size = Vector2(224, 224)
			speaker_slot.add_child(portrait)
		else:
			_add_speaker(info["kind"])

	hero.set_state("happy" if finale else "idle", 1.5)
	if li == lines.size() - 1:
		next_btn.text = "🗺️ На карту" if finale else "Начать тему ▶"
		UIKit.apply_button_color(next_btn, UIKit.C_OK, Color.WHITE, 20, 6)
		if finale:
			Audio.sfx("star")
			ConfettiBurst.burst_on(self, get_viewport_rect().size * Vector2(0.5, 0.35), 110, 1.2)
	Audio.sfx("pop" if who != "math" else "tick")
	UIKit.pop_in(text_lbl)


func _add_speaker(kind: String) -> void:
	var figure := CharacterView.new(kind, Vector2(230, 280))
	figure.facing = -1.0
	figure.talking = true
	speaker_slot.add_child(figure)
	figure.set_state("explain", 2.5)
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(figure):
			figure.talking = false)


func _comic_panel() -> PanelContainer:
	_speech_box = PanelContainer.new()
	_speech_box.add_theme_stylebox_override("panel", UIKit.sb(Color("fffdf7"), 24, 4, Color("34305c"), 4, 16))
	_tail = Control.new()
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.draw.connect(func():
		var x := _speech_box.size.x * (0.82 if _tail.get_meta("right", false) else 0.18)
		var pts := PackedVector2Array([Vector2(x - 21, 4), Vector2(x - 27, -23), Vector2(x + 18, 4)])
		_tail.draw_colored_polygon(pts, Color("fffdf7"))
		_tail.draw_polyline(pts, Color("34305c"), 4, true))
	_speech_box.add_child(_tail, false, Node.INTERNAL_MODE_FRONT)
	_speech_box.resized.connect(_tail.queue_redraw)
	return _speech_box


func _update_tail(who: String) -> void:
	_tail.set_meta("right", who != "lumik")
	_tail.queue_redraw()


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

	var box = _comic_panel()
	var v = UIKit.vbox(8)
	name_lbl = UIKit.label("", 22, UIKit.C_PRIMARY, "title")
	text_lbl = UIKit.label("", 24, UIKit.C_TEXT, "body")
	text_lbl.custom_minimum_size = Vector2(0, 74)
	v.add_child(name_lbl)
	v.add_child(text_lbl)
	var h = UIKit.hbox(12)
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
		var sc: Dictionary = Story.PROLOGUE_SCENES[_cut_idx]
		if str(sc.get("action", "")) == "lift" and is_instance_valid(_speech_box):
			var ready := Settings.reduce_motion or _cut_t >= 2.1
			if ready and not _speech_box.visible:
				_speech_box.visible = true
				UIKit.pop_in(_speech_box)
		_cut_canvas.queue_redraw()


func _show_prologue_step() -> void:
	_cut_t = 0.0
	var sc: Dictionary = Story.PROLOGUE_SCENES[_cut_idx]
	var who: String = str(sc["who"])
	var info: Dictionary = Story.CHARACTERS.get(who, {"name": "Лумик", "kind": "lumik"})
	name_lbl.text = info["name"]
	_update_tail(who)
	var text := str(sc["text"])
	if _cut_idx == Story.PROLOGUE_SCENES.size() - 1 and Profiles.has_sun_returned():
		text = "Солнышко уже светит. На поляне нас ждут лесник и рыбак. Доски и верёвка помогут собрать лестницу к Острову Чисел!"
	text_lbl.text = Story.fill(text)
	lumik.visible = who == "lumik"
	lumik.talking = who == "lumik"
	var act := str(sc.get("action", ""))
	if is_instance_valid(_speech_box):
		_speech_box.visible = (act != "lift") or Settings.reduce_motion
	match act:
		"crawl", "leave":
			Audio.sfx("snake_crawl")
		"magic":
			Audio.sfx("purple_blast")
		"lift":
			Audio.sfx("purple_blast")
		"laugh":
			Audio.sfx("snake_laugh")
		_:
			Audio.sfx("pop")
	if _cut_idx == Story.PROLOGUE_SCENES.size() - 1:
		next_btn.text = "На карту →" if Profiles.has_sun_returned() else "☀️ Вернуть Солнышко!"
		UIKit.apply_button_color(next_btn, Color("f08c00"), Color.WHITE, 20, 6)
	else:
		next_btn.text = "Дальше →"
		UIKit.apply_button_color(next_btn, UIKit.C_PRIMARY, Color.WHITE, 20, 6)
	UIKit.pop_in(text_lbl)


func _advance_prologue() -> void:
	if _cut_idx < Story.PROLOGUE_SCENES.size() - 1:
		_cut_idx += 1
		_show_prologue_step()
		return
	Profiles.start_expedition()
	if Profiles.has_sun_returned():
		Router.reset_to("map")
	else:
		Router.go("studio", {"tab": "sun"}, true)


func _draw_prologue_scene() -> void:
	var sz := _cut_canvas.size
	var sc: Dictionary = Story.PROLOGUE_SCENES[_cut_idx]
	var action := str(sc.get("action", ""))
	var phase := _cut_t if not Settings.reduce_motion else 2.2
	var shake := Vector2.ZERO
	if action == "lift" and not Settings.reduce_motion and phase < 1.8:
		var amp := (1.0 - phase / 1.8) * 6.0
		shake = Vector2(sin(phase * 42.0) * amp, cos(phase * 35.0) * amp * 0.6)
	var art = ArtLib.tex(str(sc["img"]))
	if art:
		ArtLib.draw_cover(_cut_canvas, art, Rect2(shake, sz))
	var mid_name := str(sc.get("mid_img", ""))
	if not mid_name.is_empty():
		var mid_art = ArtLib.tex(mid_name)
		if mid_art:
			var ts_m: Vector2 = mid_art.get_size()
			var sc_m := sz / maxf(sz.x / ts_m.x, sz.y / ts_m.y)
			var mix_m := smoothstep(0.15, 0.95, phase) if not Settings.reduce_motion else 0.0
			_cut_canvas.draw_texture_rect_region(mid_art, Rect2(shake, sz), Rect2((ts_m - sc_m) / 2.0, sc_m), Color(1, 1, 1, mix_m))
	var next_name := str(sc.get("next_img", ""))
	if not next_name.is_empty():
		var next_art = ArtLib.tex(next_name)
		if next_art:
			var ts: Vector2 = next_art.get_size()
			var scaled := sz / maxf(sz.x / ts.x, sz.y / ts.y)
			var start_t := 1.05 if not mid_name.is_empty() else 0.26
			var end_t := 2.05 if not mid_name.is_empty() else 1.65
			var mix := smoothstep(start_t, end_t, phase) if not Settings.reduce_motion else 1.0
			_cut_canvas.draw_texture_rect_region(next_art, Rect2(shake * 0.4, sz), Rect2((ts - scaled) / 2.0, scaled), Color(1, 1, 1, mix))

	var ground := sz.y * 0.66
	var position_x := sz.x * 0.57
	var snake_size := minf(sz.y * 0.40, 310.0)
	match action:
		"crawl":
			position_x = lerpf(-snake_size * 0.4, position_x, smoothstep(0.0, 2.15, phase))
			_draw_frame("snake_crawl", int(phase * 9.0) % 4, Vector2(position_x, ground), snake_size)
		"magic":
			_draw_frame("snake_laugh", 0, Vector2(position_x, ground), snake_size)
			if phase < 1.7:
				var burst := mini(5, int(phase * 4.0))
				_draw_frame("snake_magic", burst, Vector2(position_x - snake_size * 0.28, ground - snake_size * 0.25), snake_size * 1.15)
		"lift":
			_draw_frame("snake_laugh", int(phase * 5.0) % 6, Vector2(position_x, ground) + shake * 0.5, snake_size)
		"laugh":
			_draw_frame("snake_laugh", int(phase * 6.0) % 6, Vector2(position_x, ground), snake_size)
		"leave":
			position_x = lerpf(position_x, sz.x + snake_size, smoothstep(0.0, 2.45, phase))
			_draw_frame("snake_crawl", int(phase * 10.0) % 4, Vector2(position_x, ground), snake_size)


func _draw_frame(key: String, frame: int, feet: Vector2, side: float) -> void:
	var texture := ArtLib.tex("cutscene/" + key)
	if texture:
		var source := Rect2(frame * 224, 0, 224, 224)
		var dest := Rect2(feet - Vector2(side / 2.0, side * 0.95), Vector2(side, side))
		_cut_canvas.draw_texture_rect_region(texture, dest, source)


func on_back() -> bool:
	if _is_prologue:
		Router.reset_to("map", {"hold_intro": true})
		return true
	return false
