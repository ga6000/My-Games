extends RefCounted
# Level select: a tapestry of the well. The red thread is how far you have got; each level is woven darker and redder than the last.
const O := preload("res://scripts/ornate.gd")
const Kit := preload("res://scripts/kit.gd")
const Heroes := preload("res://scripts/heroes.gd")
const Maps := preload("res://scripts/maps.gd")
const NUM := ["I", "II", "III", "IV", "V", "VI"]
const STORY := [
	["Snow does not fall here. This is only", "what is left when the colour drains away."],
	["They built the chains to haul the blood", "back up. The chains pull down now."],
	["The fires were lit to keep it warm.", "Nobody remembers lighting them."],
	["The walls have learned to swallow.", "Keep falling. It is slower than you."],
	["It was a king's once. It has been", "drinking the world ever since."],
	["With the heart gone, the well dreams.", "It is never the same dream twice."]]

static func rows(game: Node) -> int:
	return 6 if game.open_levels() > 5 else 5

static func draw(c: Control, at: int, game: Node) -> Array[Rect2]:
	var n := rows(game)
	var open: int = game.open_levels()
	var stars: Array = Maps.LIST.map(func(m): return game.store.stars(m.name))
	var m: Dictionary = Maps.LIST[at]
	var w := c.size.x
	var h := c.size.y
	var hits: Array[Rect2] = []
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(Kit.INK, 0.42))
	# --- the tapestry
	var t := Rect2(46, 26, 392, h - 76)
	c.draw_rect(Rect2(t.position - Vector2(18, 8), Vector2(t.size.x + 36, 16)), Kit.INK)
	for s in [0.0, 1.0]:
		O.gem(c, Vector2(t.position.x - 22 + s * (t.size.x + 44), t.position.y), 13, Kit.RED, Kit.PAPER)
	var band := t.size.y / n
	var cloth := [Color("f4f1ea"), Color("b9b5b0"), Color("6e6a6b"), Color("38181e"), Color("0d0b0d"), Color("d8d4cc")]
	for i in n:
		var r := Rect2(t.position + Vector2(0, i * band), Vector2(t.size.x, band + 1))
		c.draw_rect(r, cloth[i])
		# Weave: short stitches, more of them red the deeper they are.
		for k in 150:
			var q := Vector2(fmod(k * 47.3 + i * 13.0, r.size.x - 60) + 30, fmod(k * 29.7 + i * 7.0, band - 4) + 2)
			var red: bool = fmod(k * 0.37 + i * 0.1, 1.0) < [0.02, 0.08, 0.2, 0.45, 0.7, 0.3][i]
			c.draw_rect(Rect2(r.position + q, Vector2(7, 2)), Color(Kit.BLOOD, 0.75) if red else Color(Kit.INK if i < 3 or i == 5 else Kit.PAPER, 0.13))
	for s in [0, 1]:   # border of triangles down both sides
		var x := t.position.x if s == 0 else t.end.x - 24
		c.draw_rect(Rect2(x, t.position.y, 24, t.size.y), Kit.INK)
		var y := t.position.y + 4
		while y < t.end.y - 16:
			c.draw_colored_polygon(PackedVector2Array([Vector2(x + 3, y), Vector2(x + 21, y), Vector2(x + 12, y + 13)]), Kit.PAPER)
			y += 18
	for k in 33:    # fringe
		var x := t.position.x + 6 + k * (t.size.x - 12) / 32.0
		c.draw_line(Vector2(x, t.end.y), Vector2(x + (k % 3 - 1) * 2, t.end.y + 17 + (k * 7) % 6), Kit.RED if k % 4 == 0 else Kit.INK, 3.0)
	var spot := func(i: int) -> Vector2: return t.position + Vector2(112 if i % 2 == 0 else t.size.x - 112, band * (i + 0.5))
	for i in n - 1:     # the thread
		var a: Vector2 = spot.call(i)
		var b: Vector2 = spot.call(i + 1)
		var pts := PackedVector2Array()
		for k in 21:
			var u := k / 20.0
			pts.append(Vector2(lerpf(a.x, b.x, smoothstep(0.0, 1.0, u)) + sin(u * TAU) * 30, lerpf(a.y, b.y, u)))
		if i + 1 < open:
			c.draw_polyline(pts, Kit.INK, 10.0)
			c.draw_polyline(pts, Kit.RED, 6.0)
		else:
			for k in range(0, 20, 2):
				c.draw_line(pts[k], pts[k + 1], Color("8f8c8c"), 3.0)
	var big := minf(band * 0.33, 42.0)
	for i in n:
		var p: Vector2 = spot.call(i)
		var locked: bool = i >= open
		O.scene(c, p, big if i == at else big * 0.86, i, Kit.INK if not locked else Color("4a474a"), Kit.PAPER if not locked else Color("8f8c8c"))
		hits.append(Rect2(t.position + Vector2(0, i * band), Vector2(t.size.x, band)))
		if i == at:
			for k in 4:     # cursor: four red thorns
				var a := PI / 4 + k * PI / 2 + Time.get_ticks_msec() * 0.0006
				var d := Vector2(cos(a), sin(a))
				c.draw_colored_polygon(PackedVector2Array([p + d * (big + 10), p + d * (big + 30) + d.orthogonal() * 9, p + d * (big + 30) - d.orthogonal() * 9]), Kit.RED)
		var side := 1.0 if i % 2 == 0 else -1.0
		var x := p.x + side * 116
		var light: bool = i >= 2 and i < 5
		O.body(c, Vector2(x, p.y - 4), NUM[i], 42, Kit.PAPER if light else Kit.INK, 1)
		for k in 5:
			O.star(c, Vector2(x - 48 + k * 24, p.y + 18), 10, k < stars[i], Kit.RED, Kit.PAPER if light else Kit.INK)
	# --- the page
	var r := Rect2(480, 34, w - 480 - 40, h - 190)
	O.frame(c, r, Color(Kit.INK, 0.96), Kit.PAPER)
	var x := r.get_center().x
	O.title(c, Vector2(x, r.position.y + 76), m.name, 70, Kit.PAPER, 1)
	O.rule(c, Vector2(x, r.position.y + 104), 210, Kit.PAPER)
	for i in 2:
		O.body(c, Vector2(x, r.position.y + 150 + i * 33), STORY[at][i], 27, Color("cfcbc4"), 1)
	for i in 5:
		O.star(c, Vector2(x - 128 + i * 64, r.position.y + 252), 27 if i != 2 else 31, i < stars[at], Kit.RED, Kit.PAPER)
	var shut: bool = at >= open
	O.body(c, Vector2(x, r.position.y + 318), "Earn three stars in %s to open this door." % Maps.LIST[at - 1].name if shut else "Three stars open the next door.  Be fast, or be bloody.", 22, Color("cfcbc4"), 1)
	var best: float = game.store.best(m.name)
	var most: int = game.store.most(m.name)
	for row in 2:
		var y := r.position.y + 376 + row * 48
		O.title(c, Vector2(r.position.x + 52, y), ["Haste", "Blood"][row], 36, Kit.RED)
		for i in 5:
			var mark: int = [m.time, m.blood][row][i]
			var got: bool = best > 0.0 and best <= mark if row == 0 else most >= mark
			var q := Vector2(r.position.x + 212 + i * 92, y)
			O.body(c, q, "%d:%02d" % [mark / 60, mark % 60] if row == 0 else str(mark), 26, Kit.PAPER if got else Color("7a7678"), 1)
			if got:
				c.draw_line(q + Vector2(-26, 9), q + Vector2(26, 9), Kit.RED, 3.0)
		O.title(c, Vector2(r.end.x - 52, y), ("%d:%02d" % [int(best) / 60, int(best) % 60] if best > 0.0 else "-") if row == 0 else (str(most) if most > 0 else "-"), 38, Kit.PAPER, 2)
	O.body(c, Vector2(r.end.x - 52, r.position.y + 342), "best", 20, Color("8f8c8c"), 2)
	if m.move != "":
		O.body(c, Vector2(x, r.end.y - 38), ("You know " if game.store.learned(m.move) else "Here you learn ") + Maps.MOVE_NAMES[m.move].to_lower(), 23, Color("cfcbc4"), 1)
	# --- who goes down
	var base := Vector2(r.position.x, r.end.y + 62)
	for i in game.seats.size():
		var q: Dictionary = game.seats[i]
		var p := base + Vector2(62 + i * 112, 0)
		portrait(c, p, 40, q.hero, i)
		O.body(c, p + Vector2(0, 66), Heroes.LIST[q.hero].name.capitalize(), 22, Kit.PAPER, 1, Kit.INK)
	var bx := base.x + 500
	O.button(c, Vector2(bx, base.y - 26), "A", "Descend" if not shut else "Locked", Kit.PAPER if not shut else Color("8f8c8c"), Kit.INK)
	O.button(c, Vector2(bx, base.y + 12), "B", "Back", Kit.PAPER, Kit.INK)
	if m.move != "" and game.store.learned(m.move):
		O.button(c, Vector2(bx, base.y + 50), "X", "Practise " + Maps.MOVE_NAMES[m.move].to_lower(), Kit.PAPER, Kit.INK)
	return hits

# A racer in their player's colours.
static func portrait(c: CanvasItem, p: Vector2, r: float, hero: int, player: int) -> void:
	var back: Color = Kit.P_COLORS[player]
	var ink: Color = Kit.PAPER if player in [0, 3] else Kit.INK
	c.draw_circle(p, r + 5, Kit.RED if player != 3 else Kit.PAPER)
	c.draw_circle(p, r + 1, back)
	O.hero(c, p + Vector2(0, 2), r * 0.88, hero, ink, back)
