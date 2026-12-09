extends BaseScreen
## Личный «Остров Героя»: уютный собственный остров ребёнка, который можно обустраивать
## за заработанные ⭐ (домик, дерево чудес, фонарь), заводить и кормить питомцев
## (котёнок, совёнок, лисёнок, дракончик) и любоваться своими рисунками (солнышко и флаг).

const PETS := [
	{"id": "cat", "name": "Котёнок Мурзик", "cost": 2, "art": "pets/cat_pet", "icon": "🐱"},
	{"id": "owl", "name": "Совёнок Бум", "cost": 4, "art": "pets/owl_pet", "icon": "🦉"},
	{"id": "fox", "name": "Лисёнок Рыжик", "cost": 6, "art": "pets/fox_pet", "icon": "🦊"},
	{"id": "dragon", "name": "Дракончик Искрик", "cost": 10, "art": "pets/dragon_pet", "icon": "🐉"},
]

const ITEMS := [
	{"key": "tree", "name": "Дерево чудес", "cost": 3, "icon": "🌳"},
	{"key": "house", "name": "Уютный домик", "cost": 5, "icon": "🏠"},
	{"key": "lantern", "name": "Волшебный фонарик", "cost": 8, "icon": "🏮"},
]

var _scene_box: Control
var _shop_box: VBoxContainer
var _status_lbl: Label
var _pet_hop := 0.0
var _t := 0.0


func setup(_params: Dictionary) -> void:
	set_meta("learning", false)
	make_layout("sky", 18, 0.0)
	var ws = Profiles.world_state()
	bg.custom_sun = Profiles.custom_texture("sun")
	bg.world_unlocks = ws["unlocks"]
	Audio.music("map")

	var bar = UIKit.top_bar("🏝️ Мой Остров Героя", Router.back)
	_status_lbl = UIKit.nowrap(UIKit.label("", 22, Color.WHITE, "bold"))
	bar.add_child(_status_lbl)
	root.add_child(bar)

	var body = UIKit.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Левая часть: живая сцена Острова Героя
	var left = UIKit.panel(Color(0.95, 0.98, 1.0, 0.40), 24, 12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scene_box = Control.new()
	_scene_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scene_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scene_box.custom_minimum_size = Vector2(480, 360)
	_scene_box.draw.connect(_draw_island_scene)
	left.add_child(_scene_box)
	body.add_child(left)

	# Правая часть: постройки, питомцы и уход
	var right = UIKit.panel(Color(1, 1, 1, 0.96), 24, 16)
	right.custom_minimum_size = Vector2(440, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_box = UIKit.vbox(12)
	right.add_child(UIKit.scroll(_shop_box))
	body.add_child(right)
	root.add_child(body)
	_refresh()


func _process(delta: float) -> void:
	if not Settings.reduce_motion:
		_t += delta
	if _pet_hop > 0.0:
		_pet_hop = maxf(0.0, _pet_hop - delta * 2.0)
	if is_instance_valid(_scene_box):
		_scene_box.queue_redraw()


func _refresh() -> void:
	var pr = Profiles.progress()
	var stars = int(pr.get("stars", 0))
	var treats = Profiles.treats_count()
	_status_lbl.text = "⭐ %d   🍪 %d" % [stars, treats]
	for c in _shop_box.get_children():
		c.queue_free()

	var hi: Dictionary = pr.get("hero_island", {})
	var cur_pet = str(hi.get("pet", ""))
	var pet_xp: Dictionary = hi.get("pet_xp", {})

	# Кнопка покормить питомца
	if cur_pet != "":
		var xp = int(pet_xp.get(cur_pet, 0))
		var lvl = 1 + xp / 3
		var feed_panel = UIKit.panel(Color("fff9db"), 18, 12)
		var fv = UIKit.vbox(6)
		fv.add_child(UIKit.label("💛 Твой питомец · Уровень дружбы: %d (❤ %d)" % [lvl, xp], 20, UIKit.C_TEXT, "bold"))
		var feed_btn = UIKit.button("🍪 Покормить вкусняшкой (осталось %d)" % treats, UIKit.C_ORANGE, 20, Vector2(0, 60))
		feed_btn.disabled = treats <= 0
		feed_btn.pressed.connect(func():
			if Profiles.treats_count() <= 0:
				return
			Profiles.add_treats(-1)
			pet_xp[cur_pet] = int(pet_xp.get(cur_pet, 0)) + 1
			hi["pet_xp"] = pet_xp
			_pet_hop = 1.0
			Profiles.unlock_sticker("pet_friend")
			Profiles.save_progress()
			Audio.sfx("star")
			ConfettiBurst.burst_on(self, _scene_box.get_global_rect().get_center(), 38, 0.85)
			UIKit.toast(self, "🐾 Ням-ням! Дружба с питомцем стала крепче!", UIKit.C_OK, 2.2)
			_refresh())
		fv.add_child(feed_btn)
		feed_panel.add_child(fv)
		_shop_box.add_child(feed_panel)

	_shop_box.add_child(UIKit.label("🏗️ Обустройство острова", 22, UIKit.C_TEXT, "title"))
	for it in ITEMS:
		var k: String = it["key"]
		var owned = bool(hi.get(k, false))
		var cost = int(it["cost"])
		var btn_txt = "%s %s — %s" % [it["icon"], it["name"], "построено ✅" if owned else "открыть за %d ⭐" % cost]
		var col = UIKit.C_OK if owned else (UIKit.C_PRIMARY if stars >= cost else Color("adb5bd"))
		var b = UIKit.button(btn_txt, col, 19, Vector2(0, 62))
		b.disabled = owned or stars < cost
		b.pressed.connect(func():
			if int(pr.get("stars", 0)) < cost:
				return
			hi[k] = true
			pr["hero_island"] = hi
			Profiles.save_progress()
			Audio.sfx("levelup")
			ConfettiBurst.burst_on(self, _scene_box.get_global_rect().get_center(), 55, 1.0)
			_refresh())
		_shop_box.add_child(b)

	_shop_box.add_child(UIKit.label("🐾 Питомцы острова", 22, UIKit.C_TEXT, "title"))
	for p in PETS:
		var pid: String = p["id"]
		var has_pet = pet_xp.has(pid)
		var is_cur = cur_pet == pid
		var cost = int(p["cost"])
		var txt = "%s %s — %s" % [p["icon"], p["name"], "гуляет сейчас ✅" if is_cur else ("выбрать" if has_pet else "пригласить за %d ⭐" % cost)]
		var col = UIKit.C_OK if is_cur else (Color("7048e8") if has_pet else (Color("4c6ef5") if stars >= cost else Color("adb5bd")))
		var pb = UIKit.button(txt, col, 19, Vector2(0, 60))
		pb.disabled = is_cur or (not has_pet and stars < cost)
		pb.pressed.connect(func():
			if not has_pet:
				pet_xp[pid] = 1
				hi["pet_xp"] = pet_xp
				Profiles.unlock_sticker("pet_friend")
			hi["pet"] = pid
			pr["hero_island"] = hi
			Profiles.save_progress()
			_pet_hop = 1.0
			Audio.sfx("star")
			_refresh())
		_shop_box.add_child(pb)


func _draw_island_scene() -> void:
	var c = _scene_box
	var sz = c.size
	var bob = sin(_t * 1.4) * 7.0
	var center = Vector2(sz.x * 0.5, sz.y * 0.62 + bob)
	var hi: Dictionary = Profiles.progress().get("hero_island", {})

	# Остров Героя
	var isl_tex = ArtLib.tex("islands/hero_island")
	var isl_w = minf(sz.x * 0.92, 460.0)
	if isl_tex:
		var ih = isl_w * isl_tex.get_size().y / maxf(1.0, isl_tex.get_size().x)
		c.draw_texture_rect(isl_tex, Rect2(center - Vector2(isl_w * 0.5, ih * 0.45), Vector2(isl_w, ih)), false)

	# Дерево чудес слева на поляне
	if bool(hi.get("tree", false)):
		var tree_tex = ArtLib.tex("world/hero_tree")
		if tree_tex:
			var ts = isl_w * 0.36
			c.draw_texture_rect(tree_tex, Rect2(center + Vector2(-isl_w * 0.38, -ts * 0.92), Vector2(ts, ts)), false)

	# Уютный домик в центре/справа на поляне
	if bool(hi.get("house", false)):
		var house_tex = ArtLib.tex("world/hero_house")
		if house_tex:
			var hs = isl_w * 0.34
			c.draw_texture_rect(house_tex, Rect2(center + Vector2(isl_w * 0.02, -hs * 0.88), Vector2(hs, hs)), false)

	# Волшебный фонарик
	if bool(hi.get("lantern", false)):
		var lp = center + Vector2(isl_w * 0.34, -18.0)
		c.draw_line(lp, lp + Vector2(0, -56), Color("5a5f7a"), 5.0, true)
		var glow = 0.7 + 0.3 * sin(_t * 3.0)
		for i in 3:
			c.draw_circle(lp + Vector2(0, -62), 34 - i * 9, Color(1.0, 0.92, 0.42, (0.14 + i * 0.09) * glow))
		c.draw_circle(lp + Vector2(0, -62), 9, Color("ffe066"))

	# Флаг ребёнка (если нарисован)
	var flag_tex = Profiles.custom_texture("flag")
	if flag_tex:
		var fp = center + Vector2(-isl_w * 0.14, -14.0)
		c.draw_line(fp, fp + Vector2(0, -78), Color("8b5a2b"), 5.0, true)
		var fr = Rect2(fp + Vector2(2, -76 + sin(_t * 2.4) * 2.0), Vector2(62, 40))
		c.draw_texture_rect(flag_tex, fr, false)
		c.draw_rect(fr, Color("4c6ef5"), false, 2.0)

	# Выбранный питомец на передней полянке
	var cur_pet = str(hi.get("pet", ""))
	if cur_pet != "":
		var pet_tex = ArtLib.tex("pets/" + cur_pet + "_pet")
		if pet_tex:
			var ps = isl_w * 0.25
			var jump_y = -sin(_pet_hop * PI) * 32.0 if _pet_hop > 0.0 else sin(_t * 2.4) * 3.0
			c.draw_texture_rect(pet_tex, Rect2(center + Vector2(-ps * 0.55, -ps * 0.72 + jump_y), Vector2(ps, ps)), false)
