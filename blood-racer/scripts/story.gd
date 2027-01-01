extends RefCounted
# The story, told in woven pictures. INTRO plays once before the first descent, ENDING once after the Heart.
const O := preload("res://scripts/ornate.gd")
const Kit := preload("res://scripts/kit.gd")
const INTRO := [
	["king", "When the king was dying they cut out his heart,", "and dropped it down the well so it could never stop."],
	["fall", "It never did. It beat in the dark, and it was thirsty,", "and it drank until there was no colour left above."],
	["white", "Now everything up here is white. You go down to bring", "the red back. Only one of you will carry it home."]]
const ENDING := [
	["hold", "It weighs almost nothing. It had been waiting,", "all this time, for somebody to carry it up."],
	["bloom", "The first thing to come back was a poppy.", "The well is still open. It moves, now, when nobody looks."]]
# What each racer says at the bottom of each level.
const LINES := {
	"WIZARD": ["White is not a colour. It is an appetite.", "Whoever forged these wanted them found.", "The fire knows my name. I did not tell it.", "I have read about throats. None this long.", "So small, for all that hunger."],
	"KNIGHT": ["I knelt here once. There was a window.", "Good iron. Wrong purpose.", "I have been warmer. Not by much.", "Swallow me, then. I am mostly edges.", "My king. You are late for the war."],
	"RANGER": ["No tracks. Nothing has walked here in years.", "They sing if you hit them right.", "Something has been feeding this.", "Quiet now. It is listening with its teeth.", "There you are."],
	"SCOUT": ["Easy. Too easy. I hate easy.", "Did you see that? Tell me you saw that.", "I am not on fire. I checked twice.", "That was disgusting. Again?", "Race you back up."]}

static func draw(c: Control, page: Array, n: int, of: int) -> void:
	var w := c.size.x
	var h := c.size.y
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(Kit.INK, 0.94))
	var s := minf((h - 250) / 400.0, (w - 120) / 820.0)
	var mid := Vector2(w / 2, 46 + 200 * s)
	var r := Rect2(mid - Vector2(410, 200) * s, Vector2(820, 400) * s)
	c.draw_rect(r.grow(12), Kit.PAPER)
	c.draw_rect(r.grow(8), Kit.INK)
	var bg: Color = {"king": Color("d8d4cc"), "fall": Color("1a1618"), "white": Kit.PAPER, "hold": Color("2c0a10"), "bloom": Kit.PAPER}[page[0]]
	c.draw_rect(r, bg)
	c.draw_set_transform(mid, 0.0, Vector2(s, s))
	_picture(c, page[0])
	for k in 260:   # stitches
		var q := Vector2(fmod(k * 73.7, 800.0) - 400, fmod(k * 41.3, 388.0) - 194)
		c.draw_rect(Rect2(q, Vector2(9, 2)), Color(Kit.INK, 0.10) if bg.v > 0.5 else Color(Kit.PAPER, 0.09))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for side in [-1.0, 1.0]:
		O.gem(c, mid + Vector2(side * (410 * s + 10), 0), 14, Kit.RED, Kit.PAPER)
	for i in 2:
		O.body(c, Vector2(w / 2, r.end.y + 66 + i * 38), page[1 + i], 31, Kit.PAPER, 1)
	for i in of:
		O.gem(c, Vector2(w / 2 + (i - (of - 1) * 0.5) * 28, h - 74), 7, Kit.RED if i == n else Color("4a474a"), Kit.PAPER)
	O.button(c, Vector2(w / 2 - 110, h - 32), "A", "On", Kit.PAPER, Kit.INK)
	O.button(c, Vector2(w / 2 + 30, h - 32), "B", "Skip", Kit.PAPER, Kit.INK)

static func _poly(c: CanvasItem, l: Array, col: Color) -> void:
	var q := PackedVector2Array()
	for v: Array in l:
		q.append(Vector2(v[0], v[1]))
	c.draw_colored_polygon(q, col)

static func heart(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	var h := PackedVector2Array()
	for v: Array in [[0, -0.3], [0.28, -0.6], [0.6, -0.36], [0.5, 0.1], [0, 0.66], [-0.5, 0.1], [-0.6, -0.36], [-0.28, -0.6]]:
		h.append(p + Vector2(v[0], v[1]) * r)
	c.draw_colored_polygon(h, col)
	c.draw_rect(Rect2(p + Vector2(-0.12, -0.9) * r, Vector2(0.12, 0.5) * r), col)
	c.draw_rect(Rect2(p + Vector2(0.06, -0.78) * r, Vector2(0.1, 0.36) * r), col)

static func _tree(c: CanvasItem, p: Vector2, s: float) -> void:
	_poly(c, [[p.x - 7 * s, p.y], [p.x + 7 * s, p.y], [p.x + 2 * s, p.y - 120 * s], [p.x - 2 * s, p.y - 120 * s]], Kit.INK)
	for i in 5:
		var d := 1.0 if i % 2 else -1.0
		var a := p - Vector2(0, (48 + i * 15) * s)
		c.draw_line(a, a + Vector2(d * (40 - i * 4), -26) * s, Kit.INK, 4 * s)
		c.draw_line(a + Vector2(d * 22, -14) * s, a + Vector2(d * 26, -36) * s, Kit.INK, 2.5 * s)

static func _picture(c: CanvasItem, what: String) -> void:
	match what:
		"king":
			for i in 7:   # pillars
				var x := -380 + i * 127
				c.draw_rect(Rect2(x - 15, -200, 30, 330), Color("a8a39c"))
				c.draw_rect(Rect2(x - 23, 118, 46, 14), Kit.INK)
			c.draw_rect(Rect2(-410, 130, 820, 70), Kit.INK)
			_poly(c, [[-150, 130], [-130, 62], [130, 62], [150, 130]], Kit.INK)          # bier
			_poly(c, [[-118, 62], [-104, 36], [64, 30], [112, 62]], Kit.PAPER)
			_poly(c, [[64, 38], [70, 4], [110, 8], [108, 50]], Kit.PAPER)
			_poly(c, [[108, 6], [136, -6], [122, 14], [144, 20], [122, 28], [138, 48], [108, 44]], Kit.INK)   # crown
			heart(c, Vector2(0, -62), 52, Kit.RED)
			for s in [-1.0, 1.0]:   # hooded bearers
				_poly(c, [[s * 210, 130], [s * 226, -10], [s * 250, -58], [s * 276, -8], [s * 296, 130]], Kit.INK)
				_poly(c, [[s * 236, -12], [s * 250, -36], [s * 262, -10], [s * 250, 6]], Kit.PAPER)
				c.draw_line(Vector2(s * 232, 28), Vector2(s * 44, -40), Kit.INK, 11)
			c.draw_line(Vector2(0, -28), Vector2(0, 34), Kit.RED, 5)
		"fall":
			_poly(c, [[-410, -200], [-170, -200], [-96, 200], [-410, 200]], Color("efeae0"))
			_poly(c, [[410, -200], [170, -200], [96, 200], [410, 200]], Color("efeae0"))
			for i in 9:
				var y := -186 + i * 44
				var x := lerpf(170, 96, (y + 200) / 400.0)
				for s in [-1.0, 1.0]:
					c.draw_line(Vector2(s * x, y), Vector2(s * 410, y), Kit.INK, 2)
					for k in 4: c.draw_line(Vector2(s * (x + 30 + k * 66 + (i % 2) * 30), y), Vector2(s * (x + 30 + k * 66 + (i % 2) * 30), y + 44), Kit.INK, 2)
					var red := i * 24.0
					c.draw_line(Vector2(s * (x + red), y + 12), Vector2(s * x, y + 20), Kit.RED, 3 + i)
			heart(c, Vector2(0, 84), 70, Kit.RED)
			for i in 9:
				var a := i * TAU / 9
				c.draw_line(Vector2(0, 84) + Vector2(cos(a), sin(a)) * 74, Vector2(0, 84) + Vector2(cos(a), sin(a)) * (90 + (i % 3) * 10), Kit.RED, 4)
		"white", "bloom":
			var bloom := what == "bloom"
			c.draw_circle(Vector2(230, -104), 44, Kit.INK if not bloom else Kit.RED)
			_poly(c, [[-410, 70], [-200, 40], [60, 64], [260, 34], [410, 60], [410, 200], [-410, 200]], Color("cfcac2"))
			_tree(c, Vector2(-310, 90), 1.25)
			_tree(c, Vector2(330, 92), 0.95)
			_poly(c, [[-90, 92], [90, 92], [70, 166], [-70, 166]], Kit.INK)
			c.draw_rect(Rect2(-102, 80, 204, 18), Kit.INK)
			for i in 6: c.draw_rect(Rect2(-88 + i * 30, 104 + (i % 2) * 20, 22, 12), Kit.PAPER)
			if bloom:
				for i in 15:
					var p := Vector2(-370 + fmod(i * 137.0, 740), 120 + fmod(i * 31.0, 66))
					if absf(p.x) < 110: p.x += 150
					c.draw_line(p, p + Vector2(3, 26), Kit.INK, 3)
					for k in 4: c.draw_circle(p + Vector2(cos(k * PI / 2), sin(k * PI / 2)) * 7, 7.5, Kit.RED)
					c.draw_circle(p, 4, Kit.INK)
			else:
				for i in 4: O.hero(c, Vector2(-240 + i * 160 + (0 if i < 2 else 0), 20), 46, i, Kit.INK, Kit.PAPER)
		"hold":
			for i in 16:
				var a := i * TAU / 16
				_poly(c, [[cos(a) * 110, sin(a) * 110 - 20], [cos(a + 0.09) * 460, sin(a + 0.09) * 460 - 20], [cos(a - 0.09) * 460, sin(a - 0.09) * 460 - 20]], Kit.BLOOD_DEEP)
			for s in [-1.0, 1.0]:
				_poly(c, [[s * 20, 104], [s * 92, 30], [s * 124, 40], [s * 128, 76], [s * 84, 150], [s * 96, 200], [0, 200], [0, 112]], Kit.PAPER)
				for k in 3: c.draw_line(Vector2(s * (50 + k * 20), 100 - k * 18), Vector2(s * (72 + k * 20), 116 - k * 18), Kit.INK, 3)
			heart(c, Vector2(0, 4), 120, Kit.RED)
