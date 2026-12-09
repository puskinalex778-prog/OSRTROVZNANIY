extends BaseScreen
## Альбом наклеек и открытий: коллекционные наклейки за предметы, серию дней,
## Задачку дня, питомцев и Блиц-дуэль с Робиком. Любимую наклейку можно прикрепить к профилю!


func setup(_params: Dictionary) -> void:
	set_meta("learning", false)
	make_layout("calm", 24, 0.1)
	Audio.music("menu")
	var st_data: Dictionary = Profiles.progress().get("stickers", {})
	var owned: Array = st_data.get("owned", [])
	var fav = str(st_data.get("favorite", ""))

	root.add_child(UIKit.top_bar("📒 Альбом наклеек (%d / %d)" % [owned.size(), Profiles.STICKERS.size()], Router.back))
	root.add_child(UIKit.label("Открывай наклейки за пройденные темы, Задачку дня и победы над Робиком! Нажми на открытую наклейку, чтобы сделать её значком профиля.", 20, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER))

	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	for st in Profiles.STICKERS:
		var sid: String = st["id"]
		var is_owned = owned.has(sid)
		var is_fav = fav == sid
		var bg_col = Color("fff9db") if is_fav else (Color.WHITE if is_owned else Color("eef0ff"))
		var card = UIKit.panel(bg_col, 22, 14)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h = UIKit.hbox(14)
		var art_tex = ArtLib.tex(str(st["art"]))
		if art_tex:
			var tr = TextureRect.new()
			tr.texture = art_tex
			tr.custom_minimum_size = Vector2(78, 78)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if not is_owned:
				tr.modulate = Color(0.55, 0.58, 0.72, 0.45)
			h.add_child(tr)
		else:
			h.add_child(UIKit.nowrap(UIKit.label(str(st["icon"]), 48)))

		var v = UIKit.vbox(4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var badge = " ⭐ Значок профиля" if is_fav else (" ✅ Открыта" if is_owned else " 🔒 Закрыта")
		v.add_child(UIKit.label("%s %s" % [st["icon"], st["title"]], 21, UIKit.C_TEXT if is_owned else UIKit.C_MUTED, "title"))
		v.add_child(UIKit.label(str(st["desc"]), 17, UIKit.C_MUTED))
		v.add_child(UIKit.label(badge, 16, UIKit.C_ORANGE if is_fav else (UIKit.C_OK if is_owned else UIKit.C_MUTED), "bold"))
		if is_owned and not is_fav:
			var pick = UIKit.button("Сделать значком профиля", UIKit.C_PRIMARY, 16, Vector2(0, 42))
			pick.pressed.connect(func():
				Profiles.progress()["stickers"]["favorite"] = sid
				Profiles.save_progress()
				Audio.sfx("star")
				Router.go("stickers", {}, true))
			v.add_child(pick)
		h.add_child(v)
		card.add_child(h)
		grid.add_child(card)

	var sc = UIKit.scroll(grid)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
