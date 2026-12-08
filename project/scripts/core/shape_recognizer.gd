class_name ShapeRecognizer
extends RefCounted
## Дружелюбный к детскому рисованию пальцем распознаватель геометрических фигур
## и обведения (круг, треугольник, квадрат, прямоугольник, линия/отрезок, угол, крестик/плюс).

const LABELS := {
	"circle": "круг ⭕",
	"triangle": "треугольник ▲",
	"square": "квадрат ⬜",
	"rectangle": "прямоугольник ▭",
	"line": "линия / отрезок 📏",
	"angle": "угол ∠",
	"cross": "крестик / плюс ✚",
	"unknown": "непонятная фигура",
}


static func label_for(shape: String) -> String:
	return str(LABELS.get(shape, shape))


static func recognize(strokes: Array) -> Dictionary:
	var valid: Array = []
	for st in strokes:
		if st is PackedVector2Array and st.size() >= 3 and _path_length(st) >= 24.0:
			valid.append(st)
	if valid.is_empty():
		return {"shape": "unknown", "label": label_for("unknown"), "confidence": 0.0}
	if valid.size() >= 2:
		var cross_res = _check_cross(valid)
		if cross_res:
			return {"shape": "cross", "label": label_for("cross"), "confidence": 0.9}
	# Объединяем близкие штрихи в один контур, если ребёнок рисовал фигуру из 2-4 сторон
	var pts: PackedVector2Array = valid[0]
	if valid.size() >= 2:
		pts = _merge_strokes(valid)
	return _recognize_single(pts)


static func _merge_strokes(strokes: Array) -> PackedVector2Array:
	var out = PackedVector2Array()
	for st in strokes:
		for p in st:
			out.append(p)
	return out


static func _check_cross(strokes: Array) -> bool:
	if strokes.size() != 2:
		return false
	var a: PackedVector2Array = strokes[0]
	var b: PackedVector2Array = strokes[1]
	if not _is_nearly_straight(a) or not _is_nearly_straight(b):
		return false
	var a0 = a[0]
	var a1 = a[a.size() - 1]
	var b0 = b[0]
	var b1 = b[b.size() - 1]
	var va = (a1 - a0).normalized()
	var vb = (b1 - b0).normalized()
	if absf(va.dot(vb)) > 0.55:
		return false
	var inter = Geometry2D.segment_intersects_segment(a0, a1, b0, b1)
	return inter != null


static func _is_nearly_straight(pts: PackedVector2Array) -> bool:
	var len_path = _path_length(pts)
	if len_path < 24.0:
		return false
	var direct = pts[0].distance_to(pts[pts.size() - 1])
	return direct / len_path >= 0.85


static func _recognize_single(raw: PackedVector2Array) -> Dictionary:
	var pts = _resample(raw, 48)
	var bbox = _bbox(pts)
	var diag = bbox.size.length()
	if diag < 24.0:
		return {"shape": "unknown", "label": label_for("unknown"), "confidence": 0.0}
	var len_path = _path_length(pts)
	var end_dist = pts[0].distance_to(pts[pts.size() - 1])

	# 1. Прямая линия / отрезок
	if end_dist / maxf(len_path, 1.0) >= 0.88:
		return {"shape": "line", "label": label_for("line"), "confidence": 0.92}

	# 2. Незамкнутая фигура: проверяем угол (2 отрезка)
	var closed = end_dist <= diag * 0.45
	if not closed:
		var simp_open = _rdp(pts, diag * 0.09)
		if simp_open.size() == 3:
			var ang = _turn_angle(simp_open[0], simp_open[1], simp_open[2])
			if ang >= 25.0 and ang <= 160.0:
				return {"shape": "angle", "label": label_for("angle"), "confidence": 0.86}
		if end_dist / maxf(len_path, 1.0) >= 0.78:
			return {"shape": "line", "label": label_for("line"), "confidence": 0.78}

	# 3. Замкнутые фигуры: круг, треугольник, квадрат, прямоугольник
	var center = _centroid(pts)
	var mean_r = 0.0
	for p in pts:
		mean_r += p.distance_to(center)
	mean_r /= float(pts.size())
	var var_r = 0.0
	for p in pts:
		var d = p.distance_to(center) - mean_r
		var_r += d * d
	var cv = sqrt(var_r / float(pts.size())) / maxf(mean_r, 1.0)

	var area = absf(_polygon_area(pts))
	var bbox_area = maxf(bbox.size.x * bbox.size.y, 1.0)
	var fill_ratio = area / bbox_area
	var circularity = (4.0 * PI * area) / maxf(len_path * len_path, 1.0)

	# Упрощаем замкнутый контур: мелкий допуск выявляет острые углы и отличает квадрат от круга
	var loop_pts = pts.duplicate()
	loop_pts.append(pts[0])
	var simp = _rdp(loop_pts, diag * 0.045)
	var sharp_corners = _count_sharp_corners(simp, 125.0)
	var verts_count = _clean_loop_vertices(simp).size()

	# Круг: нет (или не больше 1 на месте стыка) острых углов, высокая округлость и малый разброс радиуса
	if (sharp_corners == 0 and cv < 0.22 and circularity > 0.66) or (verts_count >= 6 and sharp_corners <= 1 and circularity > 0.72 and cv < 0.22):
		return {"shape": "circle", "label": label_for("circle"), "confidence": 0.9}

	# Треугольник: 3 острых угла или малое заполнение bounding box
	if sharp_corners == 3 or (verts_count == 3 and fill_ratio < 0.68):
		return {"shape": "triangle", "label": label_for("triangle"), "confidence": 0.88}

	# Четырёхугольник: квадрат или прямоугольник
	var aspect = minf(bbox.size.x, bbox.size.y) / maxf(bbox.size.x, bbox.size.y)
	if sharp_corners >= 4 or fill_ratio >= 0.60:
		if aspect >= 0.74:
			return {"shape": "square", "label": label_for("square"), "confidence": 0.88}
		return {"shape": "rectangle", "label": label_for("rectangle"), "confidence": 0.88}

	# Запасная эвристика
	if circularity > 0.64 and sharp_corners <= 1:
		return {"shape": "circle", "label": label_for("circle"), "confidence": 0.72}
	if fill_ratio < 0.60:
		return {"shape": "triangle", "label": label_for("triangle"), "confidence": 0.70}
	return {"shape": "unknown", "label": label_for("unknown"), "confidence": 0.2}


static func matches_target(detected: String, target: String, accept: Array = []) -> bool:
	if detected == target:
		return true
	if target == "rectangle" and detected == "square":
		return true
	for a in accept:
		if str(a) == detected:
			return true
	return false


static func point_in_polygon(pt: Vector2, poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	var inside = false
	var j = poly.size() - 1
	for i in poly.size():
		var pi = poly[i]
		var pj = poly[j]
		if ((pi.y > pt.y) != (pj.y > pt.y)) and (pt.x < (pj.x - pi.x) * (pt.y - pi.y) / maxf(absf(pj.y - pi.y), 0.0001) * signf(pj.y - pi.y) + pi.x):
			inside = not inside
		j = i
	return inside


static func pick_circled_item(stroke: PackedVector2Array, rects: Array) -> int:
	if stroke.size() < 6 or _path_length(stroke) < 40.0:
		return -1
	var bbox = _bbox(stroke)
	var center = _centroid(stroke)
	# Сначала проверяем, чей центр внутри полигона обводки
	var best_idx = -1
	var best_dist = INF
	for i in rects.size():
		var r: Rect2 = rects[i]
		var c = r.get_center()
		if Geometry2D.is_point_in_polygon(c, stroke) or bbox.has_point(c):
			var d = c.distance_to(center)
			if d < best_dist:
				best_dist = d
				best_idx = i
	return best_idx


static func _path_length(pts: PackedVector2Array) -> float:
	var total = 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total


static func _resample(pts: PackedVector2Array, n: int) -> PackedVector2Array:
	var total = _path_length(pts)
	if total <= 0.001 or pts.size() < 2:
		return pts
	var step = total / float(n - 1)
	var out = PackedVector2Array([pts[0]])
	var acc = 0.0
	var prev = pts[0]
	var i = 1
	while i < pts.size():
		var cur = pts[i]
		var d = prev.distance_to(cur)
		if acc + d >= step:
			var t = (step - acc) / maxf(d, 0.0001)
			var np = prev.lerp(cur, t)
			out.append(np)
			prev = np
			acc = 0.0
		else:
			acc += d
			prev = cur
			i += 1
	while out.size() < n:
		out.append(pts[pts.size() - 1])
	return out


static func _bbox(pts: PackedVector2Array) -> Rect2:
	var mn = pts[0]
	var mx = pts[0]
	for p in pts:
		mn.x = minf(mn.x, p.x)
		mn.y = minf(mn.y, p.y)
		mx.x = maxf(mx.x, p.x)
		mx.y = maxf(mx.y, p.y)
	return Rect2(mn, mx - mn)


static func _centroid(pts: PackedVector2Array) -> Vector2:
	var sum = Vector2.ZERO
	for p in pts:
		sum += p
	return sum / float(maxi(1, pts.size()))


static func _polygon_area(pts: PackedVector2Array) -> float:
	var a = 0.0
	var n = pts.size()
	for i in n:
		var p1 = pts[i]
		var p2 = pts[(i + 1) % n]
		a += p1.x * p2.y - p2.x * p1.y
	return a * 0.5


static func _rdp(pts: PackedVector2Array, eps: float) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var dmax = 0.0
	var index = 0
	var a = pts[0]
	var b = pts[pts.size() - 1]
	for i in range(1, pts.size() - 1):
		var d = _point_line_dist(pts[i], a, b)
		if d > dmax:
			dmax = d
			index = i
	if dmax > eps:
		var left = _rdp(pts.slice(0, index + 1), eps)
		var right = _rdp(pts.slice(index, pts.size()), eps)
		var res = left.slice(0, left.size() - 1)
		res.append_array(right)
		return res
	return PackedVector2Array([a, b])


static func _point_line_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab = b - a
	var l2 = ab.length_squared()
	if l2 <= 0.0001:
		return p.distance_to(a)
	var t = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _turn_angle(a: Vector2, b: Vector2, c: Vector2) -> float:
	var v1 = (a - b).normalized()
	var v2 = (c - b).normalized()
	return rad_to_deg(acos(clampf(v1.dot(v2), -1.0, 1.0)))


static func _clean_loop_vertices(simp: PackedVector2Array) -> Array[Vector2]:
	var verts: Array[Vector2] = []
	for i in simp.size():
		if verts.is_empty():
			verts.append(simp[i])
		else:
			var prev_v: Vector2 = verts[verts.size() - 1]
			if prev_v.distance_to(simp[i]) > 14.0:
				verts.append(simp[i])
	if verts.size() > 1:
		var last_v: Vector2 = verts[verts.size() - 1]
		if verts[0].distance_to(last_v) < 22.0:
			verts.pop_back()
	return verts


static func _count_sharp_corners(simp: PackedVector2Array, max_angle_deg: float) -> int:
	if simp.size() < 3:
		return 0
	var verts = _clean_loop_vertices(simp)
	if verts.size() < 3:
		return verts.size()
	var count = 0
	var n = verts.size()
	for i in n:
		var prev = verts[(i - 1 + n) % n]
		var cur = verts[i]
		var nxt = verts[(i + 1) % n]
		var ang = _turn_angle(prev, cur, nxt)
		if ang < max_angle_deg:
			count += 1
	return count
