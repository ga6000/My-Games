extends RefCounted
# Drawing kit for menus and HUD: woven borders, curled frames, stars, medallions, button glyphs.
const Kit := preload("res://scripts/kit.gd")
const BIG := preload("res://fonts/Jacquard12-Regular.ttf")
const BODY := preload("res://fonts/Almendra-Bold.ttf")
const P := Kit.PAPER
const I := Kit.INK
const R := Kit.RED

# DOUBLE JUMP -> Double Jump; numbers, short marks and ordinary sentences are left alone.
static func nice(s: String) -> String:
	if s.length() < 3 or s != s.to_upper():
		return s
	var out := PackedStringArray()
	for w in s.split(" "):
		out.append(w.to_lower() if w.left(1).is_valid_int() else w.left(1) + w.substr(1).to_lower())
	return " ".join(out)

static func title(c: CanvasItem, p: Vector2, s: String, fs: int, col: Color, align := 0.0, edge := Color.TRANSPARENT) -> void:
	_put(c, BIG, p, s, fs, col, align, edge)

static func body(c: CanvasItem, p: Vector2, s: String, fs: int, col: Color, align := 0.0, edge := Color.TRANSPARENT) -> void:
	_put(c, BODY, p, s, fs, col, align, edge)

static func _put(c: CanvasItem, f: Font, p: Vector2, s: String, fs: int, col: Color, align: float, edge: Color) -> void:
	p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * align * 0.5
	if edge.a > 0.0:
		c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(5, fs / 6), edge)
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

# Filled shapes as loose triangles. Godot's own polygon, polyline and circle calls make a new graphics buffer
# each time they are drawn, which stalls a small graphics chip when a panel is redrawn all race long.
static func solid(c: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	var t := Geometry2D.triangulate_polygon(pts)
	var tint := PackedColorArray([col])
	for i in range(0, t.size(), 3):
		c.draw_primitive(PackedVector2Array([pts[t[i]], pts[t[i + 1]], pts[t[i + 2]]]), tint, PackedVector2Array())

static func path(c: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	for i in pts.size() - 1:
		c.draw_line(pts[i], pts[i + 1], col, w)

static func dot(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	var n := clampi(int(r), 8, 32) / 2 * 2
	var tint := PackedColorArray([col])
	for i in range(0, n, 2):
		c.draw_primitive(PackedVector2Array([p, p + Vector2.from_angle(i * TAU / n) * r, p + Vector2.from_angle((i + 1) * TAU / n) * r, p + Vector2.from_angle((i + 2) * TAU / n) * r]), tint, PackedVector2Array())

static func star(c: CanvasItem, p: Vector2, r: float, on: bool, col: Color, line: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * TAU / 10
		pts.append(p + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.44))
	if on:
		solid(c, pts, col)
	pts.append(pts[0])
	path(c, pts, line, 2.0)

static func spiral(c: CanvasItem, p: Vector2, r: float, from: float, turn: float, col: Color, w := 2.5) -> void:
	var pts := PackedVector2Array()
	for i in 23:
		var k := i / 22.0
		var a := from + turn * k * TAU * 1.35
		pts.append(p + Vector2(cos(a), sin(a)) * r * (1.0 - k * 0.86))
	path(c, pts, col, w)
	dot(c, pts[-1], w * 1.3, col)

# Double rule, curls at the corners and a red stone in the middle of each side.
static func frame(c: CanvasItem, r: Rect2, fill: Color, line: Color) -> void:
	var n := 26.0
	var q := r.grow(0)
	var oct := PackedVector2Array([q.position + Vector2(n, 0), Vector2(q.end.x - n, q.position.y), Vector2(q.end.x, q.position.y + n), Vector2(q.end.x, q.end.y - n), q.end - Vector2(n, 0), Vector2(q.position.x + n, q.end.y), Vector2(q.position.x, q.end.y - n), q.position + Vector2(0, n)])
	solid(c, oct, fill)
	oct.append(oct[0])
	path(c, oct, line, 4.0)
	var s := r.grow(-9)
	c.draw_line(Vector2(s.position.x + 48, s.position.y), Vector2(s.end.x - 48, s.position.y), line, 1.5)
	c.draw_line(Vector2(s.position.x + 48, s.end.y), Vector2(s.end.x - 48, s.end.y), line, 1.5)
	c.draw_line(Vector2(s.position.x, s.position.y + 48), Vector2(s.position.x, s.end.y - 48), line, 1.5)
	c.draw_line(Vector2(s.end.x, s.position.y + 48), Vector2(s.end.x, s.end.y - 48), line, 1.5)
	for x in [0, 1]:
		for y in [0, 1]:
			var sx := 1.0 if x == 0 else -1.0
			var sy := 1.0 if y == 0 else -1.0
			var k := Vector2(s.position.x if x == 0 else s.end.x, s.position.y if y == 0 else s.end.y)
			spiral(c, k + Vector2(sx * 48, sy * 13), 13, -PI / 2 if y == 0 else PI / 2, -sx * sy, line)
			spiral(c, k + Vector2(sx * 13, sy * 48), 13, PI if x == 0 else 0.0, sx * sy, line)
			gem(c, k + Vector2(sx * 15, sy * 15), 6, R, line)
	for g: Vector2 in [Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y)]:
		gem(c, g, 11, R, line)
		for sx in [-1.0, 1.0]:
			solid(c, PackedVector2Array([g + Vector2(sx * 16, -4), g + Vector2(sx * 54, 0), g + Vector2(sx * 16, 4)]), line)

static func gem(c: CanvasItem, p: Vector2, r: float, col: Color, line: Color) -> void:
	var q := PackedVector2Array([p + Vector2(0, -r * 1.25), p + Vector2(r, 0), p + Vector2(0, r * 1.25), p + Vector2(-r, 0)])
	solid(c, q, col)
	q.append(q[0])
	path(c, q, line, 2.0)

static func rule(c: CanvasItem, p: Vector2, half: float, line: Color) -> void:
	gem(c, p, 5, R, line)
	for s in [-1.0, 1.0]:
		c.draw_line(p + Vector2(s * 12, 0), p + Vector2(s * (half - 14), 0), line, 2.0)
		spiral(c, p + Vector2(s * (half - 8), 0), 7, PI / 2, -s, line, 2.0)

static func button(c: CanvasItem, p: Vector2, s: String, word: String, col: Color, back: Color) -> float:
	dot(c, p, 15, col)
	dot(c, p, 12, back)
	body(c, p + Vector2(0, 7), s, 20, col, 1)
	body(c, p + Vector2(24, 8), word, 24, col)
	return 24 + BODY.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 44

# Small cut-paper portraits of the four racers.
static func hero(c: CanvasItem, p: Vector2, r: float, kind: int, a: Color, b: Color) -> void:
	var poly := func(l: Array, col: Color) -> void:
		var q := PackedVector2Array()
		for v: Array in l:
			q.append(p + Vector2(v[0], v[1]) * r)
		solid(c, q, col)
	match kind:
		0:
			poly.call([[-0.34, 0.1], [0.34, 0.1], [0.28, 0.5], [0, 0.95], [-0.28, 0.5]], b)
			poly.call([[-0.3, 0.05], [0.3, 0.05], [0.24, 0.35], [-0.24, 0.35]], a)
			poly.call([[-0.85, 0.08], [-0.4, -0.12], [0.4, -0.12], [0.85, 0.08], [0.3, 0.16], [-0.3, 0.16]], a)
			poly.call([[-0.42, -0.08], [-0.12, -0.8], [0.35, -0.98], [0.2, -0.65], [0.42, -0.08]], a)
			poly.call([[-0.42, -0.08], [-0.36, -0.24], [0.36, -0.24], [0.42, -0.08]], R)
			for s in [-1.0, 1.0]: dot(c, p + Vector2(s * 0.12, 0.24) * r, r * 0.06, R)
		1:
			poly.call([[-0.45, -0.5], [-0.3, -0.66], [0.3, -0.66], [0.45, -0.5], [0.42, 0.55], [0, 0.85], [-0.42, 0.55]], a)
			poly.call([[-0.34, -0.12], [0.34, -0.12], [0.34, 0.0], [-0.34, 0.0]], b)
			poly.call([[-0.06, -0.3], [0.06, -0.3], [0.06, 0.6], [-0.06, 0.6]], b)
			poly.call([[-0.1, -0.6], [-0.18, -0.95], [0.12, -1.05], [0.5, -0.92], [0.62, -0.5], [0.3, -0.76], [0.1, -0.6]], R)
		2:
			poly.call([[-0.7, 0.85], [-0.52, -0.1], [-0.3, -0.62], [0.08, -0.98], [0.36, -0.6], [0.52, -0.1], [0.7, 0.85]], a)
			poly.call([[-0.3, -0.1], [0, -0.52], [0.3, -0.1], [0.24, 0.42], [-0.24, 0.42]], b)
			for s in [-1.0, 1.0]: poly.call([[s * 0.06, 0.06], [s * 0.2, -0.02], [s * 0.19, 0.09]], R)
			poly.call([[-0.52, 0.42], [0.52, 0.42], [0.58, 0.62], [-0.58, 0.62]], R)
		3:
			poly.call([[-0.4, -0.3], [-0.62, -0.98], [-0.16, -0.58], [0.16, -0.58], [0.62, -0.98], [0.4, -0.3], [0.36, 0.3], [-0.36, 0.3]], a)
			poly.call([[-0.4, -0.16], [0.4, -0.16], [0.38, 0.08], [-0.38, 0.08]], b)
			for s in [-1.0, 1.0]: dot(c, p + Vector2(s * 0.17, -0.04) * r, r * 0.07, R)
			poly.call([[-0.5, 0.22], [0.5, 0.22], [0.46, 0.5], [-0.46, 0.5]], R)
			poly.call([[0.2, 0.45], [0.46, 0.45], [0.9, 0.95], [0.6, 0.95]], R)

# One woven scene per level.
static func scene(c: CanvasItem, p: Vector2, r: float, i: int, a: Color, b: Color) -> void:
	dot(c, p, r + 7, b)
	dot(c, p, r + 4, a)
	dot(c, p, r, b)
	match i:
		0:   # stairs under a black sun
			dot(c, p + Vector2(0, -r * 0.42), r * 0.24, a)
			for k in 4:
				c.draw_rect(Rect2(p + Vector2(-r * 0.7 + k * r * 0.35, r * 0.0 + k * r * 0.17), Vector2(r * 0.36, r * 0.13)), a)
		1:   # crossed chains
			for s in [-1.0, 1.0]:
				for k in 7:
					var q: Vector2 = p + Vector2(s * (k - 3), (k - 3)) * r * 0.21
					c.draw_arc(q, r * 0.14, 0, TAU, 10, a if k != 3 else R, 3.0)
		2:   # a flame in a kiln mouth
			solid(c, PackedVector2Array([p + Vector2(-0.55, 0.65) * r, p + Vector2(-0.55, -0.1) * r, p + Vector2(0, -0.72) * r, p + Vector2(0.55, -0.1) * r, p + Vector2(0.55, 0.65) * r]), a)
			solid(c, PackedVector2Array([p + Vector2(-0.3, 0.6) * r, p + Vector2(-0.32, 0.15) * r, p + Vector2(-0.1, 0.2) * r, p + Vector2(0.06, -0.4) * r, p + Vector2(0.3, 0.15) * r, p + Vector2(0.28, 0.6) * r]), R)
		3:   # teeth
			for s in [-1.0, 1.0]:
				for k in 5:
					var x: float = (k - 2) * r * 0.3
					var y: float = -s * r * 0.62 * sqrt(1.0 - pow((k - 2) * 0.3, 2.0))
					solid(c, PackedVector2Array([p + Vector2(x - r * 0.15, y), p + Vector2(x + r * 0.15, y), p + Vector2(x, y + s * r * 0.5)]), a)
			dot(c, p, r * 0.13, R)
		4:   # the heart
			var h := PackedVector2Array()
			for v: Array in [[0, -0.3], [0.28, -0.6], [0.6, -0.36], [0.5, 0.1], [0, 0.66], [-0.5, 0.1], [-0.6, -0.36], [-0.28, -0.6]]:
				h.append(p + Vector2(v[0], v[1]) * r)
			solid(c, h, R)
			c.draw_rect(Rect2(p + Vector2(-0.08, -0.95) * r, Vector2(0.16, 0.5) * r), R)

static func drop(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	solid(c, PackedVector2Array([p + Vector2(0, -r * 1.6), p + Vector2(r * 0.9, 0.1 * r), p + Vector2(r * 0.55, r * 0.85), p + Vector2(-r * 0.55, r * 0.85), p + Vector2(-r * 0.9, 0.1 * r)]), col)


# Draws every letter once at the sizes the race uses, so none has to be made in the middle of a fall.
static func warm(c: CanvasItem) -> void:
	var all := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789:.-+%,"
	var thin := Color(1, 1, 1, 0.004)
	for fs in [30, 42, 44, 48, 54, 64, 66, 74, 120, 130]:
		c.draw_string_outline(BIG, Vector2(0, 200), all, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(5, fs / 6), thin)
		c.draw_string(BIG, Vector2(0, 200), all, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, thin)
	for fs in [19, 20, 23, 24, 25, 28, 32]:
		c.draw_string_outline(BODY, Vector2(0, 200), all, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(5, fs / 6), thin)
		c.draw_string(BODY, Vector2(0, 200), all, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, thin)
