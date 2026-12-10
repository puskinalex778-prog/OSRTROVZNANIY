extends BaseScreen

const PUZZLES := [
	{
		"type": "order", "answer": ["🪵 ▰▰", "🪵 ▰▰▰▰", "🪵 ▰▰▰▰▰▰"],
		"prompt": "Уложи 3 дощечки от самой короткой к самой длинной.",
		"clue": "Посчитай отметки на каждой дощечке. Чем их больше, тем длиннее дощечка. Лесник даст нам две прочные доски за собранный лоток.",
	},
	{
		"type": "order", "answer": ["Ракушка", "Лист", "Перо", "Камешек"],
		"prompt": "Восстанови порядок меток на верёвке.",
		"clue": "Ракушка первая. Лист сразу перед пером. Камешек последним привязан к концу. Если разложить метки правильно, сеть освободится и верёвку можно будет снять.",
	},
]
const DESTINATIONS := ["Остров Сказок", "Порт Hello", "Остров пикселей", "Остров Слов", "Зелёный остров", "Школа умножения"]

var _card: VBoxContainer
var _message: Label


func setup(_params: Dictionary) -> void:
	make_layout("sky", 20, 0.0)
	root.add_child(UIKit.top_bar("Спасение Архипелага", Router.back))
	var panel = UIKit.panel(Color("fffdf7"), 24, 14)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card = UIKit.vbox(12)
	panel.add_child(UIKit.scroll(_card))
	root.add_child(panel)
	Audio.music("map")
	var stage := Profiles.expedition_stage()
	var trip: Dictionary = Profiles.progress().get("expedition", {})
	var bridge := int(trip.get("bridges", 0))
	if stage < 2:
		if stage == 0:
			var intro = UIKit.panel(Color("fff3bf"), 20, 14)
			var iv = UIKit.vbox(4)
			iv.add_child(UIKit.label("☀️ Лумик", 21, Color("e67700"), "bold"))
			iv.add_child(UIKit.label("Солнышко снова светит на небе! Теперь соберём доски у лесника и верёвку у рыбака для длинной лестницы на Остров Чисел.", 21))
			intro.add_child(iv)
			_card.add_child(intro)
		_puzzle(stage)
	elif stage == 2:
		_action("Лумик", "Доски и верёвка у нас. Свяжем длинную лестницу, зацепим её за корни и поднимемся на Остров Чисел.", "🪜 Собрать лестницу", func():
			if Profiles.advance_expedition(2):
				Audio.sfx("build")
				_show_flag_story())
	elif stage == 3 and Profiles.can_draw("flag", true):
		_show_flag_story()
	elif bridge < Profiles.BRIDGE_COUNT and bridge < int(trip["anchors"]):
		_action("Мост к острову «%s»" % DESTINATIONS[bridge],
			"Мы нашли узел-якорь. Привяжи верёвку к опорам и положи доску. Соседний остров снова станет доступен.", "🌉 Собрать мост · 1 доска и 1 верёвка", func():
				if Profiles.build_story_bridge():
					Audio.sfx("build")
					Router.reset_to("map"))


func _puzzle(stage: int) -> void:
	var puzzle: Dictionary = PUZZLES[stage]
	_card.add_child(UIKit.label("🪵 Доски лесника" if stage == 0 else "🪢 Верёвка рыбака", 30, UIKit.C_PRIMARY, "title"))
	_card.add_child(UIKit.label(str(puzzle["clue"]), 21))
	_card.add_child(UIKit.label(str(puzzle["prompt"]), 24, UIKit.C_TEXT, "bold"))
	var view := TaskView.create(puzzle)
	_card.add_child(view)
	_message = UIKit.label("", 20, UIKit.C_TEXT)
	_card.add_child(_message)
	view.submitted.connect(func(ok: bool, _answer: String):
		if ok and Profiles.advance_expedition(stage):
			Audio.sfx("unlock")
			_action("Получено", "Две доски в рюкзаке!" if stage == 0 else "Верёвка в рюкзаке!", "Дальше →", func(): Router.go("voyage", {}, true))
			view.hide()
		elif not ok:
			_message.text = "Попробуй ещё раз. Проверь порядок по подсказке."
			Audio.sfx("wrong")
			view.retry())


func _show_flag_story() -> void:
	for c in _card.get_children():
		c.queue_free()
	_action("Лумик", "Длинная лестница готова и путь на Остров Чисел открыт! Но постой — мы же герои! Нам нужен собственный флаг! Нарисуй герб на нашем белом флаге.", "🚩 Нарисовать свой флаг", func():
		Router.go("studio", {"tab": "flag", "story_flag": true}, true))


func _action(speaker: String, speech: String, title: String, run: Callable) -> void:
	var panel = UIKit.panel(Color("f3edff"), 22, 20)
	var v = UIKit.vbox(10)
	v.add_child(UIKit.label(speaker, 23, UIKit.C_PRIMARY, "bold"))
	v.add_child(UIKit.label(speech, 25))
	panel.add_child(v)
	_card.add_child(panel)
	var build = UIKit.button(title, UIKit.C_OK, 22, Vector2(0, 64))
	build.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	build.pressed.connect(run)
	_card.add_child(build)
