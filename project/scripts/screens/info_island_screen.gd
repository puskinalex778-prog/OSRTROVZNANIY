extends BaseScreen
## Байт-остров (Информатика): вводный экран нового острова с алгоритмами, логикой и шифрами.


func setup(_params: Dictionary) -> void:
	set_meta("learning", false)
	make_layout("island_info", 22, 0.0)
	Audio.music("lesson")

	var bar = UIKit.top_bar("💻 Байт-остров · Информатика", Router.back)
	root.add_child(bar)

	var h = UIKit.hbox(20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var left = UIKit.vbox(10)
	left.custom_minimum_size = Vector2(220, 0)
	left.alignment = BoxContainer.ALIGNMENT_END
	var robik = CharacterView.new("robot", Vector2(210, 260))
	robik.set_state("wave", 2.0)
	left.add_child(robik)
	h.add_child(left)

	var card = UIKit.panel(Color(1, 1, 1, 0.95), 26, 24)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cv = UIKit.vbox(14)
	cv.add_child(UIKit.label("Добро пожаловать на Байт-остров!", 30, UIKit.C_PRIMARY, "title"))
	cv.add_child(UIKit.label("Бип-буп! Здесь живут роботы, логические шифры, двоичный код и алгоритмы для 2, 3 и 4 классов.", 22, UIKit.C_TEXT))

	var info_box = UIKit.panel(Color("eef4ff"), 20, 16)
	var iv = UIKit.vbox(8)
	iv.add_child(UIKit.label("🚀 Что откроется на Байт-острове:", 22, UIKit.C_PRIMARY, "bold"))
	for line in [
		"• Задачки на алгоритмы: составляем команды для Робота;",
		"• Логические цепочки, таблицы и шифры;",
		"• Знакомство с компьютером, файлами и безопасностью в сети.",
	]:
		iv.add_child(UIKit.label(line, 20, UIKit.C_TEXT))
	info_box.add_child(iv)
	cv.add_child(info_box)

	var btn_row = UIKit.flow(12)
	btn_row.alignment = FlowContainer.ALIGNMENT_CENTER
	var play_math = UIKit.button("🧮 Потренировать логику чисел", UIKit.C_PRIMARY, 20, Vector2(0, 64))
	play_math.pressed.connect(func(): Router.go("subject", {"subject": "math"}))
	btn_row.add_child(play_math)
	var back_map = UIKit.button("🗺️ Назад на карту", Color("15aabf"), 20, Vector2(0, 64))
	back_map.pressed.connect(Router.back)
	btn_row.add_child(back_map)
	cv.add_child(UIKit.spacer(false))
	cv.add_child(btn_row)

	card.add_child(UIKit.scroll(cv))
	h.add_child(card)
	root.add_child(h)
