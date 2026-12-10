extends BaseScreen
## Карта островов: персонаж ребёнка ходит к островам предметов; сюжет, мастерская
## умножения, повторение ошибок, достижения, настройки, родительский раздел.

const ISLAND_POS := {
	"math": Vector2(0.12, 0.27),
	"read": Vector2(0.36, 0.23),
	"eng": Vector2(0.60, 0.23),
	"info": Vector2(0.83, 0.28),
	"rus": Vector2(0.24, 0.50),
	"world": Vector2(0.50, 0.50),
	"mult": Vector2(0.75, 0.50),
}
const ISLAND_ORDER := ["math", "read", "eng", "info", "rus", "world", "mult"]

var avatar: CharacterView
var lumik: CharacterView
var _layer: Control
var _chest_btn: TextureButton
var _chest_opening := false
var _stars_lbl: Label
var _planks_lbl: Label
var _hud: MarginContainer


func setup(params: Dictionary) -> void:
	set_meta("learning", false)
	var grade = Profiles.current_grade()
	bg = Scenery.new("map")
	UIKit.full_rect(bg)
	add_child(bg)
	var ws = Profiles.world_state()
	bg.bridges = ws["bridges"]
	bg.world_unlocks = ws["unlocks"]
	bg.custom_sun = Profiles.sun_texture()
	for s in ISLAND_ORDER:
		if s in Content.SUBJECTS:
			var lst = Content.topics(grade, s)
			var done = 0
			for t in lst:
				if Profiles.is_done(t["id"]):
					done += 1
			bg.islands.append({"pos": ISLAND_POS[s], "color": UIKit.SUBJECT_COLORS[s].lightened(0.35), "lit": float(done) / maxf(1, lst.size()), "scale": 0.72, "subj": s})
		elif s == "mult":
			var ms = MultTrainer.mastery_rank(grade)
			bg.islands.append({"pos": ISLAND_POS[s], "color": UIKit.C_PURPLE.lightened(0.35), "lit": clampf(float(ms["mastered"]) / 36.0, 0.2, 1.0), "scale": 0.72, "subj": "mult"})
	Audio.music("map")
	_layer = Control.new()
	UIKit.full_rect(_layer)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	await get_tree().process_frame
	_build_islands()
	_build_hud()
	if params.get("hold_intro", false):
		return
	if not bool(Profiles.progress().get("intro_cutscene_done", false)):
		get_tree().create_timer(0.35).timeout.connect(_open_prologue)
	elif not Profiles.has_sun_returned():
		get_tree().create_timer(0.25).timeout.connect(_sun_pending)


func _open_prologue() -> void:
	if is_instance_valid(self) and is_inside_tree() and Router.current_screen() == self:
		Router.go("story", {"prologue": true})


func _sun_pending() -> void:
	if Router.current_screen() == self:
		Router.go("studio", {"tab": "sun"})


func _vp() -> Vector2:
	return get_viewport_rect().size


func _build_islands() -> void:
	var sz := _vp()
	var grade := Profiles.current_grade()
	var trip: Dictionary = Profiles.progress().get("expedition", {})
	for i in ISLAND_ORDER.size():
		var subject: String = ISLAND_ORDER[i]
		var p: Vector2 = (ISLAND_POS[subject] + Vector2(0, 0.085)) * sz
		var title: String = UIKit.SUBJECT_ISLANDS.get(subject, "Школа умножения")
		var icon: String = UIKit.SUBJECT_ICONS.get(subject, "✖")
		var color: Color = UIKit.SUBJECT_COLORS.get(subject, UIKit.C_PURPLE)
		var accessible := (trip.is_empty() and bool(Profiles.progress().get("intro_cutscene_done", false))) or (int(trip.get("stage", 0)) >= 3 and i <= int(trip.get("bridges", 0)))
		var b = UIKit.button("%s %s" % [icon if accessible else "🔒", title], color, 18, Vector2(186, 54))
		b.position = p - Vector2(93, 27)
		b.pressed.connect(_open_island.bind(subject, accessible))
		_layer.add_child(b)
		if not accessible:
			_add_island_badge(p, "По сюжету")
		elif subject == "mult":
			_add_island_badge(p, "⚡ %d/36" % int(MultTrainer.mastery_rank(grade)["mastered"]))
		else:
			var topics := Content.topics(grade, subject)
			var done := 0
			for topic in topics:
				if Profiles.is_done(topic["id"]):
					done += 1
			_add_island_badge(p, "⭐ %d/%d" % [done, topics.size()])

	_build_chest(sz)
	var pr = Profiles.current()
	var shore := Vector2(sz.x * 0.86, sz.y * 0.817)
	avatar = CharacterView.new(str(pr.get("avatar", "kid_a")), Vector2(92, 116))
	avatar.size = avatar.custom_minimum_size
	avatar.position = shore - Vector2(46, avatar.size.y * 0.96)
	avatar.show_flag = true
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(avatar)
	lumik = CharacterView.new("lumik", Vector2(65, 82))
	lumik.size = lumik.custom_minimum_size
	lumik.position = shore - Vector2(104, lumik.size.y * 0.96)
	lumik.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lumik)
	var current_pet := str(Profiles.progress().get("hero_island", {}).get("pet", ""))
	if not current_pet.is_empty():
		var art := ArtLib.tex("pets/" + current_pet + "_pet")
		if art:
			var pet := TextureRect.new()
			pet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pet.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pet.texture = art
			pet.size = Vector2(60, 60)
			pet.position = shore - Vector2(150, 55)
			pet.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(pet)


func _open_island(subject: String, accessible: bool) -> void:
	if not accessible:
		UIKit.toast(self, "Продолжи сюжет, чтобы добраться до острова.", UIKit.C_PRIMARY)
	elif subject == "mult":
		Router.go("mult")
	else:
		Router.go("subject", {"subject": subject})


func _add_island_badge(p: Vector2, txt: String) -> void:
	var badge_p = PanelContainer.new()
	badge_p.add_theme_stylebox_override("panel", UIKit.sb(Color(0.12, 0.14, 0.40, 0.56), 12, 1, Color(1, 1, 1, 0.24), 0, 6))
	badge_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_p.add_child(UIKit.nowrap(UIKit.label(txt, 15, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)))
	badge_p.position = p + Vector2(-46, 29)
	badge_p.custom_minimum_size = Vector2(92, 0)
	_layer.add_child(badge_p)


func _build_chest(sz: Vector2) -> void:
	var ready = Profiles.is_chest_ready()
	_chest_btn = TextureButton.new()
	_chest_btn.ignore_texture_size = true
	_chest_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_chest_btn.texture_normal = ArtLib.tex("world/chest_0" if ready else "world/chest_3")
	_chest_btn.custom_minimum_size = Vector2(96, 96)
	_chest_btn.size = Vector2(96, 96)
	_chest_btn.position = Vector2(36, sz.y * 0.78 - 96)
	_chest_btn.tooltip_text = "Ежедневный сундук наград!" if ready else "Сундук открыт сегодня — нажми для достижений"
	_chest_btn.pressed.connect(_on_chest_tap)
	_layer.add_child(_chest_btn)
	var cap = PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_stylebox_override("panel", UIKit.sb(Color("e8590c") if ready else Color(0.12, 0.14, 0.40, 0.55), 12, 1, Color(1, 1, 1, 0.35), 0, 6))
	cap.add_child(UIKit.nowrap(UIKit.label("🎁 Сундук!" if ready else "✅ Открыт", 14, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)))
	cap.position = _chest_btn.position + Vector2(2, 94)
	_layer.add_child(cap)
	if ready and not Settings.reduce_motion:
		var tw = create_tween().set_loops()
		tw.tween_property(_chest_btn, "position:y", _chest_btn.position.y - 6.0, 0.55).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_chest_btn, "position:y", _chest_btn.position.y, 0.55).set_trans(Tween.TRANS_SINE)


func _on_chest_tap() -> void:
	if _chest_opening:
		return
	if not Profiles.is_chest_ready():
		Router.go("achievements")
		return
	_chest_opening = true
	Audio.sfx("unlock")
	for f in range(1, 4):
		await get_tree().create_timer(0.12).timeout
		if is_instance_valid(_chest_btn):
			_chest_btn.texture_normal = ArtLib.tex("world/chest_" + str(f))
	var res = Profiles.claim_daily_chest()
	Audio.sfx("star")
	ConfettiBurst.burst_on(self, _chest_btn.get_global_rect().get_center(), 70, 1.1)
	if is_instance_valid(_stars_lbl):
		_stars_lbl.text = "⭐ %d" % int(Profiles.progress().get("stars", 0))
	if is_instance_valid(_planks_lbl):
		_planks_lbl.text = "%d" % Profiles.planks_count()
	if bool(res.get("ok", false)):
		UIKit.toast(self, "🎁 Сундук открыт: +%d ⭐, +%d доски, +%d 🍪!" % [int(res["stars"]), int(res["planks"]), int(res["treats"])], UIKit.C_OK, 3.0)
	_chest_opening = false


func _build_hud() -> void:
	var pr = Profiles.current()
	var top = UIKit.hbox(8)
	var fav_ic = Profiles.favorite_sticker_icon()
	var who_prefix = (fav_ic + " ") if fav_ic != "" else "👤 "
	var who = UIKit.button("%s%s · %d кл." % [who_prefix, pr.get("name", ""), int(pr.get("grade", 2))], Color(0.12, 0.14, 0.40, 0.58), 20, Vector2(0, 56))
	who.pressed.connect(func(): Router.go("profiles"))
	top.add_child(who)
	var streak = int(Profiles.progress().get("streak_days", 0))
	var streak_p = PanelContainer.new()
	streak_p.add_theme_stylebox_override("panel", UIKit.sb(Color(0.85, 0.35, 0.08, 0.82) if streak > 0 else Color(0.12, 0.14, 0.40, 0.58), 16, 1, Color(1, 1, 1, 0.25), 6, 10))
	streak_p.add_child(UIKit.nowrap(UIKit.label("🔥 %d дн." % streak, 18, Color.WHITE, "bold")))
	top.add_child(streak_p)
	top.add_child(UIKit.spacer())
	var planks_p = PanelContainer.new()
	planks_p.add_theme_stylebox_override("panel", UIKit.sb(Color(0.12, 0.14, 0.40, 0.58), 16, 1, Color(1, 1, 1, 0.25), 6, 8))
	var ph = UIKit.hbox(6)
	var p_ic = TextureRect.new()
	p_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_ic.texture = ArtLib.tex("world/planks")
	p_ic.custom_minimum_size = Vector2(28, 24)
	p_ic.size = Vector2(28, 24)
	ph.add_child(p_ic)
	_planks_lbl = UIKit.nowrap(UIKit.label("%d" % Profiles.planks_count(), 20, Color.WHITE, "bold"))
	ph.add_child(_planks_lbl)
	planks_p.add_child(ph)
	var rope := int(Profiles.progress().get("expedition", {}).get("rope", 0))
	planks_p.tooltip_text = "Доски для лестницы и мостов"
	if rope > 0:
		ph.add_child(UIKit.nowrap(UIKit.label("🪢 %d" % rope, 18, Color.WHITE, "bold")))
	top.add_child(planks_p)
	var stars = PanelContainer.new()
	stars.add_theme_stylebox_override("panel", UIKit.sb(Color(0.12, 0.14, 0.40, 0.58), 16, 1, Color(1, 1, 1, 0.25), 6, 10))
	_stars_lbl = UIKit.nowrap(UIKit.label("⭐ %d" % int(Profiles.progress().get("stars", 0)), 22, Color.WHITE, "bold"))
	stars.add_child(_stars_lbl)
	top.add_child(stars)
	for item in [["📒", "stickers"], ["🏆", "achievements"], ["⚙️", "settings"], ["👪", "parent"], ["ℹ️", "info"]]:
		var b = UIKit.button(item[0], Color(0.12, 0.14, 0.40, 0.58), 22, Vector2(54, 56))
		var target: String = item[1]
		b.pressed.connect(func(): Router.go(target))
		top.add_child(b)
	var hud = UIKit.vbox(6)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top)
	var sp = UIKit.spacer(false)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(sp)
	_hud = UIKit.margin(hud, 20, 14, 20, 16)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_hud)
	add_child(_hud)
	var bottom = UIKit.flow(10)
	bottom.alignment = FlowContainer.ALIGNMENT_CENTER
	bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var route := Profiles.story_route()
	var step = int(Profiles.grade_data()["story_step"])
	var story_title := "📖 Сюжет · %d/%d" % [mini(step, route.size()), route.size()]
	var trip: Dictionary = Profiles.progress().get("expedition", {})
	if not bool(Profiles.progress().get("intro_cutscene_done", false)):
		story_title = "▶ Начать историю"
	elif not Profiles.has_sun_returned():
		story_title = "☀ Вернуть солнышко"
	elif not trip.is_empty() and int(trip["stage"]) < 3:
		story_title = ["🪵 Найти доски", "🪢 Найти верёвку", "🪜 Собрать лестницу"][int(trip["stage"])]
	elif not trip.is_empty() and int(trip["bridges"]) < int(trip["anchors"]):
		story_title = "🌉 Собрать следующий мост"
	elif Profiles.can_draw("flag", true):
		story_title = "🚩 Нарисовать флаг"
	var story = UIKit.button(story_title, UIKit.C_ORANGE, 19, Vector2(0, 56))
	story.pressed.connect(func():
		if not Profiles.progress().has("expedition"):
			_open_prologue()
		elif not Profiles.has_sun_returned():
			_sun_pending()
		else:
			Router.go("story"))
	bottom.add_child(story)
	var hero_isl = UIKit.button("🏝️ Мой остров", Color("1098ad"), 18, Vector2(0, 56))
	hero_isl.pressed.connect(func(): Router.go("hero_island"))
	bottom.add_child(hero_isl)
	if not Profiles.is_daily_quest_done():
		var dq = UIKit.button("🎁 Задачка дня (+3⭐)", Color("e64980"), 18, Vector2(0, 56))
		dq.pressed.connect(func(): Router.go("lesson", {"mode": "daily"}))
		bottom.add_child(dq)
	var n_err = Profiles.open_errors().size()
	var assigned: Array = Profiles.progress().get("assigned", [])
	if n_err > 0 or assigned.size() > 0:
		var rv = UIKit.button("🛠️ Работа над ошибками (%d)" % (n_err if assigned.is_empty() else assigned.size()), UIKit.C_PRIMARY, 18, Vector2(0, 56))
		rv.pressed.connect(func(): Router.go("lesson", {"mode": "assigned" if assigned.size() > 0 else "review"}))
		bottom.add_child(rv)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)


func on_root_back() -> void:
	confirm("Выйти из игры?", "Выйти", func(): get_tree().quit())
