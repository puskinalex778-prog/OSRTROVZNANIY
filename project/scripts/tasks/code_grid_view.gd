extends TaskView

var _kind: String
var _cells: Dictionary = {}
var _filled: Dictionary = {}
var _program: Array = []
var _program_label: Label
var _command_buttons: Array[Button] = []
var _cursor: Vector2i
var _start: Vector2i
var _goal: Vector2i
var _rows: Array
var _running := false
var _crashed := false
var _max_commands := 0


func build() -> void:
	_kind = str(task["type"])
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	add_child(grid)
	if _kind == "bits":
		grid.columns = 4
		for weight in [8, 4, 2, 1]:
			var b := _cell(grid, "%d\n0" % weight, 58)
			_cells[weight] = b
			b.pressed.connect(_toggle.bind(weight))
	else:
		_rows = task["rows"]
		grid.columns = str(_rows[0]).length() + (1 if _kind == "pixel" else 0)
		if _kind == "pixel":
			grid.add_child(UIKit.label("", 18))
			for x in range(grid.columns - 1):
				grid.add_child(UIKit.label(str(x + 1), 18, UIKit.C_MUTED, "bold", HORIZONTAL_ALIGNMENT_CENTER))
		for y in _rows.size():
			if _kind == "pixel":
				grid.add_child(UIKit.label("АБВГДЕ"[y], 18, UIKit.C_MUTED, "bold"))
			var row := str(_rows[y])
			for x in row.length():
				var point := Vector2i(x, y)
				var b := _cell(grid, "", 42)
				_cells[point] = b
				if _kind == "robot":
					b.mouse_filter = Control.MOUSE_FILTER_IGNORE
					b.focus_mode = Control.FOCUS_NONE
					if row[x] == "S":
						_start = point
					if row[x] == "G":
						_goal = point
				else:
					b.pressed.connect(_toggle.bind(point))
		_cursor = _start

	if _kind == "robot":
		_max_commands = int(task.get("limit", 12))
		_program_label = UIKit.label("", 22, UIKit.C_PRIMARY, "bold", HORIZONTAL_ALIGNMENT_CENTER)
		add_child(_program_label)
		var buttons = UIKit.flow(8)
		buttons.alignment = FlowContainer.ALIGNMENT_CENTER
		add_child(buttons)
		for direction in AnswerChecker.ROBOT_STEPS:
			var b = UIKit.button(direction, UIKit.C_PRIMARY, 25, Vector2(58, 48))
			b.pressed.connect(_add_command.bind(direction))
			buttons.add_child(b)
			_command_buttons.append(b)
		var clear = UIKit.chip_button("Сбросить", Color("eef0ff"), UIKit.C_TEXT, 18)
		clear.pressed.connect(_reset_route)
		buttons.add_child(clear)
		_command_buttons.append(clear)
	var check := make_check_button(_kind != "robot")
	if _kind == "robot":
		check.text = "Проверить путь" if task.get("live", false) else "Запустить ▶"
	add_child(check)
	_refresh()


func _cell(grid: GridContainer, text: String, side: int) -> Button:
	var button = UIKit.chip_button(text, Color("edf2fa"), UIKit.C_TEXT, 19)
	button.custom_minimum_size = Vector2(side, side)
	grid.add_child(button)
	return button


func _toggle(key: Variant) -> void:
	if locked:
		return
	if _filled.has(key):
		_filled.erase(key)
	else:
		_filled[key] = true
	Audio.sfx("tap")
	_refresh()


func _refresh() -> void:
	for point in _cells:
		var b: Button = _cells[point]
		var active: bool = _filled.has(point)
		var caption := ""
		var color := Color("6236c8") if active else Color("edf2fa")
		if _kind == "bits":
			caption = "%d\n%d" % [point, int(active)]
		elif _kind == "robot":
			var pos: Vector2i = point
			if _rows[pos.y][pos.x] == "#":
				caption = "🪨"
				color = Color("d5d9e5")
			elif point == _goal:
				caption = "⭐"
			elif point == _start:
				caption = "•"
			if point == _cursor:
				caption = "🤖"
				color = Color("d7f5e6")
		b.text = caption
		UIKit.set_chip_style(b, color, Color.WHITE if active else UIKit.C_TEXT)
	if _kind == "robot":
		_program_label.text = "Команды %d/%d   %s" % [_program.size(), _max_commands, " ".join(PackedStringArray(_program))]
		check_btn.disabled = locked or _running or _program.is_empty()
		for button in _command_buttons:
			button.disabled = locked or _running


func _add_command(direction: String) -> void:
	if locked or _running or _program.size() >= _max_commands or _crashed:
		return
	_program.append(direction)
	if task.get("live", false):
		_move(direction)
	Audio.sfx("tap")
	_refresh()


func _move(direction: String) -> void:
	var next := AnswerChecker.robot_step(_rows, _cursor, direction)
	_crashed = next.x < 0
	if not _crashed:
		_cursor = next
	else:
		Audio.sfx("wrong")


func _reset_route() -> void:
	_program.clear()
	_cursor = _start
	_crashed = false
	_refresh()


func _on_check() -> void:
	if locked or _running:
		return
	match _kind:
		"robot":
			_running = true
			if not task.get("live", false):
				_cursor = _start
				_crashed = false
				for direction in _program:
					_move(direction)
					_refresh()
					await get_tree().create_timer(0.10 if Settings.reduce_motion else 0.22).timeout
					if _crashed:
						break
			_running = false
			_submit(not _crashed and _cursor == _goal, " ".join(PackedStringArray(_program)))
		"bits":
			var value := 0
			for weight in _filled:
				value += int(weight)
			_submit(value == int(task["answer"]), str(value))
		"pixel":
			var want := AnswerChecker.pixel_cells(_rows)
			var correct := want.size() == _filled.size()
			for point in want:
				correct = correct and _filled.has(point)
			_submit(correct, ", ".join(AnswerChecker.pixel_labels(_filled.keys())))


func _submit(ok: bool, answer: String) -> void:
	locked = true
	check_btn.disabled = true
	_refresh()
	submitted.emit(ok, answer)


func retry() -> void:
	super.retry()
	if _kind == "robot":
		_reset_route()


func reveal_answer() -> void:
	super.reveal_answer()
	if _kind == "pixel":
		_filled.clear()
		for point in AnswerChecker.pixel_cells(_rows):
			_filled[point] = true
	elif _kind == "bits":
		_filled.clear()
		for weight in [8, 4, 2, 1]:
			if int(task["answer"]) & weight:
				_filled[weight] = true
	else:
		_program = task["answer"].duplicate()
		_cursor = _goal
	_refresh()
