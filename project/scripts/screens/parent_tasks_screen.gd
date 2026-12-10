extends BaseScreen


func setup(params: Dictionary) -> void:
	make_layout("sky", 20, 0.0)
	var topic := str(params.get("topic", ""))
	var entry := Content.topic_info(topic)
	root.add_child(UIKit.top_bar(str(entry.get("title", "Задания")), Router.back))
	var list = UIKit.vbox(10)
	for task in Content.tasks(topic):
		var id := str(task["id"])
		var button = UIKit.chip_button(str(task["prompt"]), Color.WHITE, UIKit.C_TEXT, 20)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 56
		button.pressed.connect(func(): Router.go("lesson", {"mode": "preview", "topic": topic, "task": id}))
		list.add_child(button)
	var sc = UIKit.scroll(list)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
