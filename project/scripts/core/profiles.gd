extends Node
## Детские профили и их прогресс. Каждый профиль имеет устойчивый случайный id
## (имя можно менять, имена могут совпадать). Прогресс хранится отдельно по классам.

signal profile_changed
signal achievement(id: String)

const INDEX_FORMAT := "ostrova-profiles"
const PROGRESS_FORMAT := "ostrova-progress"
const INDEX_VERSION := 1
const PROGRESS_VERSION := 2
const MAX_ANSWERS := 6000
const FLAG_PRICE := 6
const BRIDGE_COUNT := 6
const AVATARS := ["kid_a", "kid_c", "kid_d", "kid_f"]

var _index = {"profiles": [], "current": ""}
var _progress = {}   # id -> dict
var _custom_tex_cache = {}


func _ready() -> void:
	load_index()


# ---------------- индекс профилей ----------------
func load_index() -> void:
	var r = SaveStore.read("profiles.json", INDEX_FORMAT)
	if not r.is_empty() and typeof(r["data"]) == TYPE_DICTIONARY:
		_index = r["data"]
	if not _index.has("profiles"):
		_index["profiles"] = []
	if not _index.has("current"):
		_index["current"] = ""


func save_index() -> void:
	SaveStore.write("profiles.json", INDEX_FORMAT, INDEX_VERSION, _index)


static func new_id() -> String:
	var bytes = Crypto.new().generate_random_bytes(8)
	return "p" + bytes.hex_encode()


func list() -> Array:
	return _index["profiles"]


func has_profiles() -> bool:
	return _index["profiles"].size() > 0


func get_profile(id: String) -> Dictionary:
	for p in _index["profiles"]:
		if p["id"] == id:
			return p
	return {}


func current_id() -> String:
	return _index.get("current", "")


func current() -> Dictionary:
	return get_profile(current_id())


func current_grade() -> int:
	return int(current().get("grade", 2))


func select(id: String) -> void:
	if get_profile(id).is_empty():
		return
	_index["current"] = id
	save_index()
	Content.preload_grade(current_grade())
	profile_changed.emit()


func sanitize_name(n: String) -> String:
	n = n.strip_edges().replace("\n", " ")
	if n.length() > 24:
		n = n.substr(0, 24)
	return n if n != "" else "Ученик"


func create_profile(name: String, gender: String, avatar: String, grade: int) -> String:
	var id = new_id()
	while not get_profile(id).is_empty():
		id = new_id()
	var p = {
		"id": id, "name": sanitize_name(name), "gender": gender if gender in ["boy", "girl"] else "boy",
		"avatar": avatar if avatar in AVATARS else AVATARS[0], "grade": clampi(grade, 2, 4),
		"created": Time.get_unix_time_from_system(), "updated": Time.get_unix_time_from_system(),
	}
	_index["profiles"].append(p)
	_index["current"] = id
	save_index()
	_progress[id] = _new_progress(id)
	save_progress(id)
	profile_changed.emit()
	return id


func update_profile(id: String, fields: Dictionary) -> void:
	var p = get_profile(id)
	if p.is_empty():
		return
	if fields.has("name"):
		p["name"] = sanitize_name(str(fields["name"]))
	if fields.has("gender") and fields["gender"] in ["boy", "girl"]:
		p["gender"] = fields["gender"]
	if fields.has("avatar") and fields["avatar"] in AVATARS:
		p["avatar"] = fields["avatar"]
	if fields.has("grade"):
		p["grade"] = clampi(int(fields["grade"]), 2, 4)
	p["updated"] = Time.get_unix_time_from_system()
	save_index()
	profile_changed.emit()


func delete_profile(id: String) -> void:
	var arr: Array = _index["profiles"]
	for i in arr.size():
		if arr[i]["id"] == id:
			arr.remove_at(i)
			break
	_progress.erase(id)
	SaveStore.remove("progress_%s.json" % id)
	for kind in ["sun", "flag", "house_wall"]:
		_custom_tex_cache.erase(id + ":" + kind)
		var p_art = custom_art_path(kind, id)
		if FileAccess.file_exists(p_art):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p_art))
	if _index["current"] == id:
		_index["current"] = arr[0]["id"] if arr.size() > 0 else ""
	save_index()
	profile_changed.emit()


# ---------------- прогресс ----------------
func _new_progress(id: String) -> Dictionary:
	return {"profile_id": id, "grades": {}, "answers": [], "errors": {}, "sessions": [], "mult": {}, "achievements": {},
		"assigned": [], "daily": {}, "stars": 0, "planks": 0, "treats": 2, "streak_days": 0, "streak_last": "", "streak_freeze": 1,
		"daily_quest_day": "", "chest_claimed_day": "", "intro_cutscene_done": false, "sun_choice": "",
		"hero_island": {"house": false, "tree": false, "lantern": false, "flag": false, "pet": "", "pet_xp": {}},
		"stickers": {"owned": [], "favorite": ""}}


func migrate(p: Dictionary, from_version: int) -> Dictionary:
	# v1 -> v2: добавлены поля assigned (задания от родителя) и daily (минуты по дням)
	if from_version < 2:
		if not p.has("assigned"):
			p["assigned"] = []
		if not p.has("daily"):
			p["daily"] = {}
	for k in ["grades", "errors", "mult", "achievements", "daily", "hero_island", "stickers"]:
		if typeof(p.get(k)) != TYPE_DICTIONARY:
			p[k] = {}
	for k in ["answers", "sessions", "assigned"]:
		if typeof(p.get(k)) != TYPE_ARRAY:
			p[k] = []
	if not p.has("planks"):
		p["planks"] = 0
	if not p.has("treats"):
		p["treats"] = 2
	if not p.has("streak_days"):
		p["streak_days"] = 0
	if not p.has("streak_last"):
		p["streak_last"] = ""
	if not p.has("streak_freeze"):
		p["streak_freeze"] = 1
	if not p.has("daily_quest_day"):
		p["daily_quest_day"] = ""
	if not p.has("chest_claimed_day"):
		p["chest_claimed_day"] = ""
	if not p.has("intro_cutscene_done"):
		p["intro_cutscene_done"] = false
	if not p.has("sun_choice"):
		p["sun_choice"] = ""
	var hi: Dictionary = p["hero_island"]
	if not hi.has("house"): hi["house"] = false
	if not hi.has("tree"): hi["tree"] = false
	if not hi.has("lantern"): hi["lantern"] = false
	if not hi.has("flag"): hi["flag"] = false
	if not hi.has("pet"): hi["pet"] = ""
	if typeof(hi.get("pet_xp")) != TYPE_DICTIONARY: hi["pet_xp"] = {}
	var st: Dictionary = p["stickers"]
	if typeof(st.get("owned")) != TYPE_ARRAY: st["owned"] = []
	if not st.has("favorite"): st["favorite"] = ""
	return p


func progress(id: String = "") -> Dictionary:
	if id == "":
		id = current_id()
	if id == "":
		return _new_progress("")
	if not _progress.has(id):
		var r = SaveStore.read("progress_%s.json" % id, PROGRESS_FORMAT)
		if r.is_empty():
			_progress[id] = _new_progress(id)
		else:
			_progress[id] = migrate(r["data"], int(r["version"]))
	return _progress[id]


func save_progress(id: String = "") -> void:
	if id == "":
		id = current_id()
	if id == "" or not _progress.has(id):
		return
	SaveStore.write("progress_%s.json" % id, PROGRESS_FORMAT, PROGRESS_VERSION, _progress[id])


func replace_progress(id: String, data: Dictionary) -> void:
	_seen.erase(id)
	_progress[id] = migrate(data, PROGRESS_VERSION)
	save_progress(id)


func grade_data(grade: int = 0, id: String = "") -> Dictionary:
	if grade == 0:
		grade = current_grade()
	var pr = progress(id)
	var key = str(grade)
	if not pr["grades"].has(key):
		pr["grades"][key] = {"topics": {}, "story_step": 0, "story_seen": []}
	return pr["grades"][key]


func topic_state(topic_id: String, id: String = "") -> Dictionary:
	var info = Content.topic_info(topic_id)
	var gd = grade_data(int(info.get("grade", current_grade())), id)
	if not gd["topics"].has(topic_id):
		gd["topics"][topic_id] = {"status": "new", "stars": 0, "best": 0, "sessions": 0, "parent_unlocked": false, "last": 0}
	return gd["topics"][topic_id]


## Тема открыта, если она первая в предмете, предыдущая пройдена или её открыл родитель.
func is_topic_open(topic_id: String, id: String = "") -> bool:
	var info = Content.topic_info(topic_id)
	if info.is_empty():
		return false
	var st = topic_state(topic_id, id)
	if st["parent_unlocked"] or st["status"] in ["started", "done"]:
		return true
	var list = Content.topics(info["grade"], info["subject"])
	for i in list.size():
		if list[i]["id"] == topic_id:
			if i == 0:
				return true
			return topic_state(list[i - 1]["id"], id)["status"] == "done"
	return false


func unlock_by_parent(topic_id: String, id: String = "") -> void:
	topic_state(topic_id, id)["parent_unlocked"] = true
	save_progress(id)


func is_done(topic_id: String, id: String = "") -> bool:
	return topic_state(topic_id, id)["status"] == "done"


var _seen = {}   # кэш (не сохраняется): id профиля -> {task_id: true}


func seen_tasks() -> Dictionary:
	var id = current_id()
	if not _seen.has(id):
		var s = {}
		for a in progress()["answers"]:
			s[a["t"]] = true
		_seen[id] = s
	return _seen[id]


## outcome: first | corrected | hint | failed ; mode: lesson | story | review | assigned | mult
func record_answer(task: Dictionary, outcome: String, given: String, tries: int, hint_used: bool, mode: String) -> void:
	var pr = progress()
	var seen = seen_tasks()
	var first_seen = not seen.has(task["id"])
	seen[task["id"]] = true
	var rec = {"t": task["id"], "topic": task.get("topic", ""), "subj": task.get("subject", ""), "g": task.get("grade", 0),
		"ts": int(Time.get_unix_time_from_system()), "o": outcome, "tries": tries, "hint": hint_used, "mode": mode,
		"fs": first_seen, "given": given.substr(0, 120)}
	pr["answers"].append(rec)
	if pr["answers"].size() > MAX_ANSWERS:
		pr["answers"] = pr["answers"].slice(pr["answers"].size() - MAX_ANSWERS)
	var errs: Dictionary = pr["errors"]
	var correct_text = AnswerChecker.answer_text(task)
	if outcome != "first":
		# ошибка (или решение не с первой попытки) попадает в журнал
		if not errs.has(task["id"]):
			errs[task["id"]] = {"topic": task.get("topic", ""), "subj": task.get("subject", ""), "g": task.get("grade", 0),
				"prompt": str(task.get("prompt", "")).substr(0, 200), "given": given.substr(0, 120), "correct": correct_text.substr(0, 160),
				"explanation": str(task.get("explanation", "")).substr(0, 300), "first_ts": rec["ts"], "last_ts": rec["ts"],
				"count": 1, "repeats": 0, "repeat_ok": 0, "status": "open", "kind": outcome}
		else:
			var e: Dictionary = errs[task["id"]]
			e["count"] = int(e["count"]) + (0 if mode in ["review", "assigned"] else 1)
			e["last_ts"] = rec["ts"]
			e["given"] = given.substr(0, 120)
			if mode in ["review", "assigned"]:
				e["repeats"] = int(e["repeats"]) + 1
				e["status"] = "open"
				e["repeat_ok"] = 0
	elif errs.has(task["id"]):
		var e2: Dictionary = errs[task["id"]]
		e2["last_ts"] = rec["ts"]
		if mode in ["review", "assigned"]:
			e2["repeats"] = int(e2["repeats"]) + 1
			e2["repeat_ok"] = int(e2.get("repeat_ok", 0)) + 1
			e2["status"] = "fixed" if int(e2["repeat_ok"]) >= 2 else "improving"
		else:
			e2["repeat_ok"] = int(e2.get("repeat_ok", 0)) + 1
			e2["status"] = "fixed" if int(e2["repeat_ok"]) >= 2 else "improving"
	# сохраняем после каждого ответа: при внезапном закрытии теряется не больше одного ответа
	if outcome == "first":
		add_planks(1)
	update_streak()
	save_progress()


func finish_lesson(topic_id: String, solved: int, first_ok: int, total: int, minutes: float, mode: String) -> Dictionary:
	var st = topic_state(topic_id)
	var was_done: bool = st["status"] == "done"
	st["sessions"] = int(st["sessions"]) + 1
	st["last"] = int(Time.get_unix_time_from_system())
	var ratio = float(solved) / maxf(1.0, float(total))
	var first_ratio = float(first_ok) / maxf(1.0, float(total))
	var stars = 0
	if ratio >= 0.6:
		stars = 1
		if first_ratio >= 0.7:
			stars = 2
		if first_ratio >= 0.9:
			stars = 3
	st["best"] = maxi(int(st["best"]), int(round(ratio * 100)))
	if stars > int(st["stars"]):
		progress()["stars"] = int(progress().get("stars", 0)) + stars - int(st["stars"])
		st["stars"] = stars
	if ratio >= 0.6:
		st["status"] = "done"
		add_treats(1)
		add_planks(maxi(1, stars))
		var info = Content.topic_info(topic_id)
		var subj = str(info.get("subject", ""))
		var subj_stickers = {"math": "abacus", "rus": "quill", "world": "dino_globe", "eng": "compass_eng", "read": "magic_book"}
		if subj_stickers.has(subj):
			unlock_sticker(subj_stickers[subj])
	elif st["status"] != "done":
		st["status"] = "started"
	update_streak()
	progress()["sessions"].append({"topic": topic_id, "ts": int(Time.get_unix_time_from_system()), "min": snappedf(minutes, 0.1),
		"total": total, "solved": solved, "first": first_ok, "mode": mode})
	if progress()["sessions"].size() > 1500:
		progress()["sessions"] = progress()["sessions"].slice(-1500)
	save_progress()
	return {"stars": stars, "newly_done": (not was_done) and st["status"] == "done", "ratio": ratio}


func add_minutes(minutes: float) -> void:
	var d: Dictionary = progress()["daily"]
	var key = Time.get_date_string_from_system()
	d[key] = snappedf(float(d.get(key, 0.0)) + minutes, 0.01)


func minutes_today() -> float:
	return float(progress()["daily"].get(Time.get_date_string_from_system(), 0.0))


func open_errors(grade: int = 0) -> Array:
	if grade == 0:
		grade = current_grade()
	var out = []
	var errs: Dictionary = progress()["errors"]
	for tid in errs:
		var e: Dictionary = errs[tid]
		if int(e.get("g", 0)) == grade and e["status"] != "fixed" and str(e.get("topic", "")) != "mult":
			out.append(tid)
	return out


func award(ach_id: String) -> bool:
	var a: Dictionary = progress()["achievements"]
	if a.has(ach_id):
		return false
	a[ach_id] = int(Time.get_unix_time_from_system())
	save_progress()
	achievement.emit(ach_id)
	return true


# ---------------- творчество и развитие мира ----------------
func custom_art_path(kind: String, id: String = "") -> String:
	if id == "":
		id = current_id()
	return "user://custom_%s_%s.png" % [id, kind]


func can_draw(kind: String, story_flag: bool) -> bool:
	var pr = progress()
	match kind:
		"sun":
			return bool(pr.get("intro_cutscene_done", false)) and not has_sun_returned()
		"flag":
			var first := custom_texture("flag") == null and not bool(pr.get("free_flag_used", false))
			var ready := expedition_stage() >= 3 if pr.has("expedition") else int(grade_data()["story_step"]) > 0
			return (first and ready) if story_flag else (not first and int(pr.get("stars", 0)) >= FLAG_PRICE)
		"house_wall":
			return true
	return false


func commit_drawing(kind: String, img: Image, story_flag: bool) -> bool:
	if not can_draw(kind, story_flag):
		return false
	return save_custom_art(kind, img, current_id(), FLAG_PRICE if kind == "flag" and not story_flag else 0, story_flag)


func save_custom_art(kind: String, img: Image, id: String = "", charge: int = 0, story_flag: bool = false) -> bool:
	if id == "":
		id = current_id()
	if id == "" or img == null:
		return false
	var pr = progress(id)
	if int(pr.get("stars", 0)) < charge:
		return false
	var path = custom_art_path(kind, id)
	var buf = img.save_png_to_buffer()
	if buf.is_empty():
		return false
	var f = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(buf)
	f.flush()
	var error := f.get_error()
	f.close()
	if error != OK or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		return false
	_custom_tex_cache[id + ":" + kind] = ImageTexture.create_from_image(img)
	pr["stars"] = int(pr.get("stars", 0)) - charge
	if kind == "flag" and story_flag:
		pr["free_flag_used"] = true
	if typeof(pr.get("world_art")) != TYPE_DICTIONARY:
		pr["world_art"] = {}
	pr["world_art"][kind] = true
	if kind == "sun":
		pr["sun_choice"] = "custom"
	save_progress(id)
	return true


func has_sun_returned(id: String = "") -> bool:
	var pr = progress(id)
	return custom_texture("sun", id) != null or str(pr.get("sun_choice", "")) == "default"


func use_default_sun(id: String = "") -> void:
	var pr = progress(id)
	pr["sun_choice"] = "default"
	save_progress(id)


func sun_texture(id: String = "") -> Texture2D:
	var custom = custom_texture("sun", id)
	if custom != null:
		return custom
	if str(progress(id).get("sun_choice", "")) == "default":
		return ArtLib.tex("world/sun")
	return null


func planks_count(id: String = "") -> int:
	return int(progress(id).get("planks", 0))


func add_planks(amount: int, id: String = "") -> int:
	var pr = progress(id)
	pr["planks"] = maxi(0, int(pr.get("planks", 0)) + amount)
	return int(pr["planks"])


func is_chest_ready(id: String = "") -> bool:
	return str(progress(id).get("chest_claimed_day", "")) != Time.get_date_string_from_system()


func claim_daily_chest(id: String = "") -> Dictionary:
	var pr = progress(id)
	var today = Time.get_date_string_from_system()
	if str(pr.get("chest_claimed_day", "")) == today:
		return {"ok": false}
	pr["chest_claimed_day"] = today
	pr["stars"] = int(pr.get("stars", 0)) + 2
	add_planks(2, id)
	add_treats(1, id)
	save_progress(id)
	return {"ok": true, "stars": 2, "planks": 2, "treats": 1}


func custom_texture(kind: String, id: String = "") -> Texture2D:
	if id == "":
		id = current_id()
	if id == "":
		return null
	var key = id + ":" + kind
	if _custom_tex_cache.has(key):
		return _custom_tex_cache[key]
	var path = custom_art_path(kind, id)
	if not FileAccess.file_exists(path):
		return null
	var buf = FileAccess.get_file_as_bytes(path)
	if buf.is_empty():
		return null
	var img = Image.new()
	if img.load_png_from_buffer(buf) != OK:
		return null
	var tex = ImageTexture.create_from_image(img)
	_custom_tex_cache[key] = tex
	return tex


func start_expedition() -> void:
	var pr := progress()
	if not pr.has("expedition"):
		var previous_step := int(grade_data()["story_step"])
		var legacy_route := false
		for grade in pr["grades"]:
			legacy_route = legacy_route or int(pr["grades"][grade].get("story_step", 0)) > 0
		var old_world := world_state()
		var built := 0
		if previous_step > 0:
			for bridge in old_world["bridges"]:
				if float(bridge) >= 1.0:
					built += 1
		var anchors := maxi(built, mini(previous_step, BRIDGE_COUNT))
		var rope := anchors - built
		var stage := 3 if legacy_route and bool(old_world["unlocks"]["ladder"]) else 0
		pr["expedition"] = {"stage": stage, "bridges": built, "anchors": anchors, "rope": rope, "legacy_route": legacy_route}
		if stage == 3 and planks_count() < rope:
			add_planks(rope - planks_count())
	pr["intro_cutscene_done"] = true
	save_progress()


func expedition_stage() -> int:
	return int(progress().get("expedition", {}).get("stage", 0))


func story_route() -> Array:
	var route := Content.story_route(current_grade())
	if not progress().has("expedition") or bool(progress()["expedition"].get("legacy_route", false)):
		return route
	for subject in ["world", "rus", "info", "eng", "read", "math"]:
		var topics := Content.topics(current_grade(), subject)
		if not topics.is_empty():
			var first: String = topics[0]["id"]
			route.erase(first)
			route.push_front(first)
	return route


func advance_expedition(stage: int) -> bool:
	var trip: Dictionary = progress().get("expedition", {})
	if trip.is_empty() or int(trip["stage"]) != stage or stage not in [0, 1, 2]:
		return false
	if stage == 0:
		add_planks(2)
	elif stage == 1:
		trip["rope"] = int(trip["rope"]) + 1
	else:
		if planks_count() < 2 or int(trip["rope"]) < 1:
			return false
		add_planks(-2)
		trip["rope"] = int(trip["rope"]) - 1
	trip["stage"] = stage + 1
	save_progress()
	return true


func build_story_bridge() -> bool:
	var trip: Dictionary = progress().get("expedition", {})
	if trip.is_empty() or int(trip["stage"]) < 3:
		return false
	var built := int(trip["bridges"])
	if built >= BRIDGE_COUNT or built >= int(trip["anchors"]) or planks_count() < 1 or int(trip["rope"]) < 1:
		return false
	trip["bridges"] = built + 1
	add_planks(-1)
	trip["rope"] = int(trip["rope"]) - 1
	save_progress()
	return true


func complete_story_step(topic_id: String) -> void:
	var gd := grade_data()
	var route := story_route()
	var step := int(gd["story_step"])
	if step >= route.size() or route[step] != topic_id:
		return
	gd["story_step"] = step + 1
	var trip: Dictionary = progress().get("expedition", {})
	if not trip.is_empty() and int(trip["anchors"]) == step and step < BRIDGE_COUNT:
		trip["anchors"] = step + 1
		trip["rope"] = int(trip["rope"]) + 1
	save_progress()


func world_state(id: String = "") -> Dictionary:
	var pr = progress(id)
	var stars = int(pr.get("stars", 0))
	var planks = int(pr.get("planks", 0))
	var power = float(stars) + float(planks) * 0.25
	var bridges = [
		clampf(power / 3.0, 0.0, 1.0),
		clampf((power - 3.0) / 5.0, 0.0, 1.0),
		clampf((power - 8.0) / 7.0, 0.0, 1.0),
		clampf((power - 15.0) / 10.0, 0.0, 1.0),
		clampf((power - 25.0) / 10.0, 0.0, 1.0),
		clampf((power - 35.0) / 10.0, 0.0, 1.0),
	]
	var unlocks = {
		"ladder": stars >= 1 or planks >= 1,
		"boat": stars >= 3,
		"rainbow": stars >= 8,
		"balloon": stars >= 15,
		"lighthouse": stars >= 25,
		"crown": stars >= 40,
	}
	var goals = [
		[1, "🪜 Лестница на первый остров"],
		[3, "⛵ Кораблик"],
		[8, "🌈 Радуга"],
		[15, "🎈 Воздушный шар"],
		[25, "🗼 Волшебный маяк"],
		[40, "👑 Золотое сияние Архипелага"],
	]
	var expedition: Dictionary = pr.get("expedition", {})
	if not expedition.is_empty():
		var built := int(expedition["bridges"])
		for i in BRIDGE_COUNT:
			bridges[i] = 1.0 if i < built else 0.0
		unlocks["ladder"] = int(expedition["stage"]) >= 3
	var next_goal = {}
	for g in goals:
		if stars < int(g[0]):
			next_goal = {"need": int(g[0]) - stars, "target": int(g[0]), "title": str(g[1])}
			break
	var has_sun = custom_texture("sun", id) != null
	var has_sun_ret = has_sun_returned(id)
	var has_flag = custom_texture("flag", id) != null
	var has_wall = custom_texture("house_wall", id) != null
	return {
		"stars": stars,
		"planks": planks,
		"bridges": bridges,
		"unlocks": unlocks,
		"next_goal": next_goal,
		"has_sun": has_sun,
		"has_sun_returned": has_sun_ret,
		"has_flag": has_flag,
		"has_house_wall": has_wall,
	}


# ---------------- серия дней, задачка дня, вкусняшки, наклейки ----------------
const STICKERS := [
	{"id": "abacus", "title": "Золотой счётчик", "desc": "За пройденную тему по математике", "art": "rewards/star", "icon": "🧮"},
	{"id": "quill", "title": "Волшебное перо", "desc": "За пройденную тему по русскому языку", "art": "stickers/quill_scroll", "icon": "🪶"},
	{"id": "dino_globe", "title": "Исследователь мира", "desc": "За пройденную тему по окружающему миру", "art": "rewards/globe", "icon": "🦕"},
	{"id": "compass_eng", "title": "Капитан Hello", "desc": "За пройденную тему по английскому", "art": "rewards/compass", "icon": "🚌"},
	{"id": "magic_book", "title": "Книга сказок", "desc": "За пройденную тему по чтению", "art": "rewards/book", "icon": "📖"},
	{"id": "lightning", "title": "Молния умножения", "desc": "За серию 5+ подряд в умножении", "art": "rewards/rocket", "icon": "⚡"},
	{"id": "blitz_cup", "title": "Кубок блиц-дуэли", "desc": "За победу над Робиком в блиц-дуэли", "art": "rewards/trophy", "icon": "🏆"},
	{"id": "daily_chest", "title": "Сундучок дня", "desc": "За прохождение Задачки дня", "art": "rewards/gem", "icon": "🎁"},
	{"id": "streak_5", "title": "Радужный огонёк", "desc": "За 5 дней занятий подряд", "art": "rewards/rainbow", "icon": "🔥"},
	{"id": "pet_friend", "title": "Верный друг", "desc": "За дружбу с питомцем на своём острове", "art": "rewards/heart_gear", "icon": "🐾"},
]


func _day_index(date_str: String) -> int:
	var parts = date_str.split("-")
	if parts.size() != 3:
		return 0
	var y = int(parts[0])
	var m = int(parts[1])
	var d = int(parts[2])
	return int(Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 12, "minute": 0, "second": 0}) / 86400)


func update_streak(id: String = "") -> int:
	var pr = progress(id)
	var today = Time.get_date_string_from_system()
	var last = str(pr.get("streak_last", ""))
	if last == today:
		if int(pr.get("streak_days", 0)) <= 0:
			pr["streak_days"] = 1
		return int(pr["streak_days"])
	var gap = (_day_index(today) - _day_index(last)) if last != "" else 999
	if gap == 1:
		pr["streak_days"] = int(pr.get("streak_days", 0)) + 1
	elif gap == 2 and int(pr.get("streak_freeze", 0)) > 0 and int(pr.get("streak_days", 0)) > 0:
		pr["streak_freeze"] = int(pr["streak_freeze"]) - 1
		pr["streak_days"] = int(pr.get("streak_days", 0)) + 1
	else:
		pr["streak_days"] = 1
	pr["streak_last"] = today
	if int(pr["streak_days"]) % 5 == 0:
		pr["streak_freeze"] = mini(3, int(pr.get("streak_freeze", 0)) + 1)
		unlock_sticker("streak_5", id)
	return int(pr["streak_days"])


func treats_count(id: String = "") -> int:
	return int(progress(id).get("treats", 0))


func add_treats(amount: int, id: String = "") -> int:
	var pr = progress(id)
	pr["treats"] = maxi(0, int(pr.get("treats", 0)) + amount)
	return int(pr["treats"])


func is_daily_quest_done(id: String = "") -> bool:
	return str(progress(id).get("daily_quest_day", "")) == Time.get_date_string_from_system()


func complete_daily_quest(id: String = "") -> String:
	var pr = progress(id)
	pr["daily_quest_day"] = Time.get_date_string_from_system()
	pr["stars"] = int(pr.get("stars", 0)) + 3
	add_planks(3, id)
	add_treats(2, id)
	update_streak(id)
	var got = unlock_sticker("daily_chest", id)
	if not got:
		for st in STICKERS:
			if unlock_sticker(st["id"], id):
				got = true
				save_progress(id)
				return str(st["title"])
	save_progress(id)
	return "Сундучок дня" if got else ""


func unlock_sticker(sticker_id: String, id: String = "") -> bool:
	var pr = progress(id)
	if typeof(pr.get("stickers")) != TYPE_DICTIONARY:
		pr["stickers"] = {"owned": [], "favorite": ""}
	var owned: Array = pr["stickers"].get("owned", [])
	if owned.has(sticker_id):
		return false
	owned.append(sticker_id)
	pr["stickers"]["owned"] = owned
	if str(pr["stickers"].get("favorite", "")) == "":
		pr["stickers"]["favorite"] = sticker_id
	return true


func favorite_sticker_icon(id: String = "") -> String:
	var pr = progress(id)
	var fav = str(pr.get("stickers", {}).get("favorite", ""))
	if fav == "":
		return ""
	for st in STICKERS:
		if st["id"] == fav:
			return str(st["icon"])
	return ""
