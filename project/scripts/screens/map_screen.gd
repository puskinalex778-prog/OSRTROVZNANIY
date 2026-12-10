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
var _walking = false
var _layer: Control
var _chest_btn: TextureButton
var _chest_opening := false
var _stars_lbl: Label
var _planks_lbl: Label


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
		else:
			bg.islands.append({"pos": ISLAND_POS[s], "color": Color("15aabf").lightened(0.35), "lit": 0.5, "scale": 0.72, "subj": "info"})
	Audio.music("map")
	_layer = Control.new()
	UIKit.full_rect(_layer)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	await get_tree().process_frame
	_build_islands()
	_build_hud()
	if params.get("intro", false):
		params["intro"] = false
		if not bool(Profiles.progress().get("intro_cutscene_done", false)):
			get_tree().create_timer(0.35).timeout.connect(_open_prologue)
		elif Profiles.grade_data()["story_step"] == 0:
			get_tree().create_timer(0.6).timeout.connect(_open_story)


func _open_prologue() -> void:
	if is_instance_valid(self) and is_inside_tree() and Router.current_screen() == self:
		Router.go("story", {"prologue": true})


func _open_story() -> void:
	if is_instance_valid(self) and is_inside_tree() and Router.current_screen() == self:
		Router.go("story")


func _vp() -> Vector2:
	return get_viewport_rect().size


func _build_islands() -> void:
	var sz = _vp()
	var grade = Profiles.current_grade()
	for s in Content.SUBJECTS:
		var p: Vector2 = (ISLAND_POS[s] + Vector2(0, 0.085)) * sz
		var b = UIKit.button("%s\n%s" % [UIKit.SUBJECT_ICONS[s], UIKit.SUBJECT_ISLANDS[s]], UIKit.SUBJECT_COLORS[s], 18, Vector2(174, 68))
		b.position = p - Vector2(87, 34)
		var lst = Content.topics(grade, s)
		var done = 0
		for t in lst:
			if Profiles.is_done(t["id"]):
				done += 1
		b.tooltip_text = "%s: %d из %d тем" % [Content.SUBJECT_TITLES[s], done, lst.size()]
		var subj: String = s
		b.pressed.connect(func(): _walk_to(p + Vector2(0, 50), func(): Router.go("subject", {"subject": subj})))
		_layer.add_child(b)
		_add_island_badge(p, "⭐ %d/%d" % [done, lst.size()])

	# Остров Школа Умножения
	var mp: Vector2 = (ISLAND_POS["mult"] + Vector2(0, 0.085)) * sz
	var mb = UIKit.button("✖️\nШкола умножения", UIKit.C_PURPLE, 18, Vector2(186, 68))
	mb.position = mp - Vector2(93, 34)
	mb.pressed.connect(func(): _walk_to(mp + Vector2(0, 50), func(): Router.go("mult")))
	_layer.add_child(mb)
	var rank = MultTrainer.mastery_rank(grade)
	_add_island_badge(mp, "⚡ %d/36" % int(rank["mastered"]))

	# Байт-остров (Информатика)
	var ip: Vector2 = (ISLAND_POS["info"] + Vector2(0, 0.085)) * sz
	var ib = UIKit.button("💻\nБайт-остров", Color("15aabf"), 18, Vector2(174, 68))
	ib.position = ip - Vector2(87, 34)
	ib.pressed.connect(func(): _walk_to(ip + Vector2(0, 50), func(): Router.go("info_island")))
	_layer.add_child(ib)
	_add_island_badge(ip, "🤖 Скоро")

	# Интерактивный Сундук наград слева на полянке
	_build_chest(sz)

	var pr = Profiles.current()
	avatar = CharacterView.new(str(pr.get("avatar", "kid_a")), Vector2(116, 146))
	avatar.show_flag = true
	avatar.position = Vector2(sz.x * 0.87 - 58, sz.y * 0.80 - 146)
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(avatar)
	var cur_pet = str(Profiles.progress().get("hero_island", {}).get("pet", ""))
	if cur_pet != "":
		var pet_tex = ArtLib.tex("pets/" + cur_pet + "_pet")
		if pet_tex:
			var pet_tr = TextureRect.new()
			pet_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pet_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pet_tr.texture = pet_tex
			pet_tr.custom_minimum_size = Vector2(68, 68)
			pet_tr.size = Vector2(68, 68)
			pet_tr.position = avatar.position + Vector2(-132, 74)
			pet_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(pet_tr)
	lumik = CharacterView.new("lumik", Vector2(78, 98))
	lumik.position = avatar.position + Vector2(-70, 20)
	lumik.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lumik)
	avatar.set_state("wave", 1.5)


func _add_island_badge(p: Vector2, txt: String) -> void:
	var badge_p = PanelContainer.new()
	badge_p.add_theme_stylebox_override("panel", UIKit.sb(Color(0.12, 0.14, 0.40, 0.56), 12, 1, Color(1, 1, 1, 0.24), 0, 6))
	badge_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_p.add_child(UIKit.nowrap(UIKit.label(txt, 15, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)))
	badge_p.position = p + Vector2(-46, 36)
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


func _walk_to(target: Vector2, then: Callable) -> void:
	if _walking:
		return
	_walking = true
	var dest = target - Vector2(60, 150)
	dest.y = clampf(dest.y, 80, _vp().y - 160)
	avatar.facing = 1.0 if dest.x >= avatar.position.x else -1.0
	avatar.set_state("walk")
	lumik.set_state("walk")
	Audio.sfx("step")
	var dur = 0.2 if Settings.reduce_motion else clampf(avatar.position.distance_to(dest) / 500.0, 0.35, 1.1)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(avatar, "position", dest, dur)
	tw.tween_property(lumik, "position", dest + Vector2(-70 * avatar.facing, 20), dur * 1.1)
	tw.chain().tween_callback(func():
		_walking = false
		avatar.set_state("idle")
		lumik.set_state("idle")
		then.call())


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
	planks_p.tooltip_text = "Доски с верёвками для лестницы и мостиков"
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
	var m = UIKit.margin(hud, 20, 14, 20, 16)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(m)
	add_child(m)
	var bottom = UIKit.flow(10)
	bottom.alignment = FlowContainer.ALIGNMENT_CENTER
	bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grade = Profiles.current_grade()
	var route = Content.story_route(grade)
	var step = int(Profiles.grade_data()["story_step"])
	var story = UIKit.button("📖 Сюжет: %s (%d/%d)" % [Story.CHAPTERS[grade]["title"], mini(step, route.size()), route.size()], UIKit.C_ORANGE, 18, Vector2(0, 56))
	story.pressed.connect(func(): Router.go("story"))
	bottom.add_child(story)
	var hero_isl = UIKit.button("🏝️ Мой остров", Color("1098ad"), 18, Vector2(0, 56))
	hero_isl.pressed.connect(func(): Router.go("hero_island"))
	bottom.add_child(hero_isl)
	if not Profiles.is_daily_quest_done():
		var dq = UIKit.button("🎁 Задачка дня (+3⭐)", Color("e64980"), 18, Vector2(0, 56))
		dq.pressed.connect(func(): Router.go("lesson", {"mode": "daily"}))
		bottom.add_child(dq)
	var ws = Profiles.world_state()
	var studio_txt = "🎨 Мой мир"
	if not ws["has_sun_returned"]:
		studio_txt = "☀️ Солнышко!"
	elif not ws["has_flag"]:
		studio_txt = "🚩 Флаг!"
	var studio = UIKit.button(studio_txt, Color("20c997"), 18, Vector2(0, 56))
	studio.pressed.connect(func(): Router.go("studio", {"tab": "sun" if not ws["has_sun_returned"] else ("flag" if not ws["has_flag"] else "world")}))
	bottom.add_child(studio)
	var n_err = Profiles.open_errors().size()
	var assigned: Array = Profiles.progress().get("assigned", [])
	if n_err > 0 or assigned.size() > 0:
		var rv = UIKit.button("🛠️ Работа над ошибками (%d)" % (n_err if assigned.is_empty() else assigned.size()), UIKit.C_PRIMARY, 18, Vector2(0, 56))
		rv.pressed.connect(func(): Router.go("lesson", {"mode": "assigned" if assigned.size() > 0 else "review"}))
		bottom.add_child(rv)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not ws["next_goal"].is_empty():
		var ng: Dictionary = ws["next_goal"]
		var goal_p = PanelContainer.new()
		goal_p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		goal_p.add_theme_stylebox_override("panel", UIKit.sb(Color(0.12, 0.14, 0.40, 0.62), 16, 1, Color(1, 1, 1, 0.25), 4, 10))
		goal_p.add_child(UIKit.nowrap(UIKit.label("🌉 Следующая цель: %s (ещё %d ⭐)" % [str(ng["title"]), int(ng["need"])], 18, Color.WHITE, "bold")))
		hud.add_child(goal_p)
	hud.add_child(bottom)


func on_root_back() -> void:
	confirm("Выйти из игры?", "Выйти", func(): get_tree().quit())
