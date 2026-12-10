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
	{"key": "flag", "name": "Собственный флаг", "cost": 4, "icon": "🚩"},
	{"key": "house", "name": "Уютный домик", "cost": 5, "icon": "🏠"},
	{"key": "lantern", "name": "Волшебный фонарик", "cost": 8, "icon": "🏮"},
]

var _scene_box: Control
var _shop_box: VBoxContainer
var _status_lbl: Label
var _pet_hop := 0.0
var _t := 0.0
var _pet_act := "sit"
var _pet_act_t := 0.0
var _pet_switch_in := 3.2
var _pet_x := 0.42
var _pet_dir := 1.0
var _pet_rect := Rect2()
var _pet_sheet_cache: Dictionary = {}


func setup(_params: Dictionary) -> void:
	set_meta("learning", false)
	make_layout("sky", 18, 0.0)
	var ws = Profiles.world_state()
	bg.custom_sun = Profiles.sun_texture()
	bg.world_unlocks = ws["unlocks"]
	Audio.music("map")

	var bar = UIKit.top_bar("🏝️ Мой Остров Героя", Router.back)
	_status_lbl = UIKit.nowrap(UIKit.label("", 22, Color.WHITE, "bold"))
	bar.add_child(_status_lbl)
	root.add_child(bar)

	var body = UIKit.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Левая часть: приближенная живая сцена Острова Героя
	var left = UIKit.panel(Color(0.95, 0.98, 1.0, 0.28), 24, 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scene_box = Control.new()
	_scene_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scene_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scene_box.custom_minimum_size = Vector2(520, 380)
	_scene_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_scene_box.draw.connect(_draw_island_scene)
	_scene_box.gui_input.connect(_on_scene_input)
	left.add_child(_scene_box)
	body.add_child(left)

	# Правая часть: постройки, питомцы и уход
	var right = UIKit.panel(Color(1, 1, 1, 0.96), 24, 16)
	right.custom_minimum_size = Vector2(410, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_box = UIKit.vbox(12)
	right.add_child(UIKit.scroll(_shop_box))
	body.add_child(right)
	root.add_child(body)
	_refresh()


func _process(delta: float) -> void:
	if not Settings.reduce_motion:
		_t += delta
		_pet_act_t += delta
		_pet_switch_in -= delta
		if _pet_act == "walk":
			_pet_x += _pet_dir * delta * 0.07
			if _pet_x > 0.56:
				_pet_x = 0.56
				_pet_dir = -1.0
			elif _pet_x < 0.24:
				_pet_x = 0.24
				_pet_dir = 1.0
		if _pet_switch_in <= 0.0:
			if _pet_act == "eat":
				_pet_act = "happy"
				_pet_act_t = 0.0
				_pet_switch_in = 2.0
			else:
				var choices = ["walk", "sit", "walk", "sleep"]
				_pet_act = choices[randi() % choices.size()]
				_pet_act_t = 0.0
				_pet_switch_in = randf_range(3.0, 5.2)
	if _pet_hop > 0.0:
		_pet_hop = maxf(0.0, _pet_hop - delta * 2.0)
	if is_instance_valid(_scene_box):
		_scene_box.queue_redraw()


func _on_scene_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var hi: Dictionary = Profiles.progress().get("hero_island", {})
		if str(hi.get("pet", "")) != "" and (_pet_rect.grow(24.0).has_point(ev.position) or ev.position.y > _scene_box.size.y * 0.45):
			_pet_act = "happy"
			_pet_act_t = 0.0
			_pet_switch_in = 2.2
			_pet_hop = 0.85
			Audio.sfx("pop")
			UIKit.toast(self, "💖 Питомец рад тебя видеть!", UIKit.C_OK, 1.5)


func _pet_anim_tex(pet_id: String, act: String) -> Texture2D:
	var key = pet_id + ":" + act
	if _pet_sheet_cache.has(key):
		return _pet_sheet_cache[key]
	var p = "res://assets/art/pets/anim/%s/%s.png" % [pet_id, act]
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_pet_sheet_cache[key] = t
	return t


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
			_pet_act = "eat"
			_pet_act_t = 0.0
			_pet_switch_in = 1.8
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

	if bool(hi.get("house", false)):
		var paint_wall = UIKit.button("🎨 Раскрасить стену дома", Color("20c997"), 19, Vector2(0, 58))
		paint_wall.pressed.connect(func(): Router.go("studio", {"tab": "house_wall"}))
		_shop_box.add_child(paint_wall)
	if bool(hi.get("flag", false)) or Profiles.custom_texture("flag") != null:
		var paint_flag = UIKit.button("🚩 Нарисовать свой флаг", Color("4c6ef5"), 19, Vector2(0, 58))
		paint_flag.pressed.connect(func(): Router.go("studio", {"tab": "flag"}))
		_shop_box.add_child(paint_flag)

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
	var hi: Dictionary = Profiles.progress().get("hero_island", {})

	# Приближенный вид полянки Острова Героя (hero_island_wide)
	var wide_tex = ArtLib.tex("world/hero_island_wide")
	var ground_y = sz.y * 0.72
	if wide_tex:
		var w_ratio = sz.x / maxf(1.0, wide_tex.get_size().x)
		var wh = wide_tex.get_size().y * w_ratio
		var wy = sz.y - wh
		c.draw_texture_rect(wide_tex, Rect2(Vector2(0, wy), Vector2(sz.x, wh)), false)
		ground_y = wy + wh * 0.72
	else:
		var isl_tex = ArtLib.tex("islands/hero_island")
		var isl_w = minf(sz.x * 0.92, 460.0)
		if isl_tex:
			var ih = isl_w * isl_tex.get_size().y / maxf(1.0, isl_tex.get_size().x)
			c.draw_texture_rect(isl_tex, Rect2(Vector2(sz.x * 0.5, sz.y * 0.62) - Vector2(isl_w * 0.5, ih * 0.45), Vector2(isl_w, ih)), false)

	# Дерево чудес слева на поляне
	if bool(hi.get("tree", false)):
		var tree_tex = ArtLib.tex("world/hero_tree")
		if tree_tex:
			var ts = minf(sz.x * 0.30, 230.0)
			c.draw_texture_rect(tree_tex, Rect2(Vector2(sz.x * 0.04, ground_y - ts * 0.88), Vector2(ts, ts)), false)

	# Уютный домик справа на поляне + перспективный рисунок ребёнка на белой стене
	if bool(hi.get("house", false)):
		var house_tex = ArtLib.tex("world/hero_house")
		if house_tex:
			var hw = minf(sz.x * 0.46, 360.0)
			var hh = hw * house_tex.get_size().y / maxf(1.0, house_tex.get_size().x)
			var hrect = Rect2(Vector2(sz.x * 0.50, ground_y - hh * 0.86), Vector2(hw, hh))
			c.draw_texture_rect(house_tex, hrect, false)
			var wall_tex = Profiles.custom_texture("house_wall")
			if wall_tex:
				var hp = hrect.position
				var hs = hrect.size
				var pts = PackedVector2Array([
					hp + Vector2(hs.x * 0.092, hs.y * 0.262),
					hp + Vector2(hs.x * 0.470, hs.y * 0.180),
					hp + Vector2(hs.x * 0.470, hs.y * 0.848),
					hp + Vector2(hs.x * 0.092, hs.y * 0.732),
				])
				var uvs = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
				c.draw_polygon(pts, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, wall_tex)

	# Волшебный фонарик у дорожки
	if bool(hi.get("lantern", false)):
		var lp = Vector2(sz.x * 0.90, ground_y + 4.0)
		c.draw_line(lp, lp + Vector2(0, -82), Color("5a5f7a"), 5.5, true)
		var glow = 0.7 + 0.3 * sin(_t * 3.0)
		for i in 3:
			c.draw_circle(lp + Vector2(0, -88), 38 - i * 10, Color(1.0, 0.92, 0.42, (0.14 + i * 0.09) * glow))
		c.draw_circle(lp + Vector2(0, -88), 10, Color("ffe066"))

	# Флаг героя на флагштоке Flag.png с рисунком полотнища
	var flag_tex = Profiles.custom_texture("flag")
	if bool(hi.get("flag", false)) or flag_tex != null:
		var pole_tex = ArtLib.tex("world/flag_pole")
		if pole_tex:
			var fh = minf(sz.y * 0.44, 240.0)
			var fw = fh * pole_tex.get_size().x / maxf(1.0, pole_tex.get_size().y)
			var frect = Rect2(Vector2(sz.x * 0.24, ground_y - fh * 0.94), Vector2(fw, fh))
			c.draw_texture_rect(pole_tex, frect, false)
			if flag_tex:
				var art_rect = Rect2(
					frect.position + Vector2(frect.size.x * 0.175, frect.size.y * 0.056),
					Vector2(frect.size.x * 0.78, frect.size.y * 0.275))
				c.draw_texture_rect(flag_tex, art_rect, false)

	# Живой анимированный питомец на передней полянке
	var cur_pet = str(hi.get("pet", ""))
	if cur_pet != "":
		var ps = minf(sz.x * 0.21, 154.0)
		var jump_y = -sin(_pet_hop * PI) * 28.0 if _pet_hop > 0.0 else 0.0
		var pos = Vector2(sz.x * _pet_x, ground_y + 12.0 + jump_y)
		_pet_rect = Rect2(pos - Vector2(ps * 0.5, ps * 0.92), Vector2(ps, ps))
		var sheet = _pet_anim_tex(cur_pet, _pet_act)
		if sheet:
			var frame_idx = (int(floor(_pet_act_t * 8.0)) % 6) if not Settings.reduce_motion else 0
			var cw = sheet.get_size().x / 6.0
			var ch = sheet.get_size().y
			var src = Rect2(frame_idx * cw, 0, cw, ch)
			c.draw_set_transform(pos, 0.0, Vector2(_pet_dir if _pet_act == "walk" else 1.0, 1.0))
			c.draw_texture_rect_region(sheet, Rect2(Vector2(-ps * 0.5, -ps * 0.92), Vector2(ps, ps)), src)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var pet_tex = ArtLib.tex("pets/" + cur_pet + "_pet")
			if pet_tex:
				c.draw_texture_rect(pet_tex, _pet_rect, false)
