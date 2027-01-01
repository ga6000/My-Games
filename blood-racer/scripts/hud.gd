extends Control
# What each racer sees over their view, drawn at one size and scaled to fit: one, two or four views.
const Kit := preload("res://scripts/kit.gd")
const Items := preload("res://scripts/items.gd")
const Menu := preload("res://scripts/menu.gd")
const Maps := preload("res://scripts/maps.gd")
const Heroes := preload("res://scripts/heroes.gd")
const Story := preload("res://scripts/story.gd")
const Descent := preload("res://scripts/descent.gd")
const O := preload("res://scripts/ornate.gd")
const SOFT := Color("b5b0a8")
const PLACES := ["1st", "2nd", "3rd", "4th"]
var game: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# Thirty times a second is plenty for numbers and hearts.
var due := 0.0
func _process(dt: float) -> void:
	due -= dt
	if due <= 0.0:
		due = 0.03
		queue_redraw()

func big(p: Vector2, s: String, fs: int, c: Color, align := 0.0) -> void:
	O.title(self, p, O.nice(s), fs, c, align, Kit.INK)

func small(p: Vector2, s: String, fs: int, c: Color, align := 0.0) -> void:
	O.body(self, p, O.nice(s), fs, c, align, Kit.INK)

func heart(p: Vector2, r: float, full: float) -> void:
	for o: float in [1.35, 1.0]:
		var q := r * o
		var pts := PackedVector2Array([p + Vector2(0, -q * 0.45), p + Vector2(q * 0.5, -q), p + Vector2(q, -q * 0.45), p + Vector2(q, q * 0.1), p + Vector2(0, q * 1.1), p + Vector2(-q, q * 0.1), p + Vector2(-q, -q * 0.45), p + Vector2(-q * 0.5, -q)])
		O.solid(self, pts, (Kit.PAPER if Kit.DARK else Kit.INK) if o > 1.0 else Color("3a383a"))
		if o == 1.0 and full > 0.05:
			var x := p.x - r + r * 2.0 * full
			var cut := PackedVector2Array([p + Vector2(-r - 1, -r - 1), Vector2(x, p.y - r - 1), Vector2(x, p.y + r * 1.2), p + Vector2(-r - 1, r * 1.2)])
			for part in Geometry2D.intersect_polygons(pts, cut):
				O.solid(self, part, Kit.RED)

# Lesson text uses each racer's own buttons.
func words(p: Node, s: String) -> String:
	for m in ["run", "look", "jump", "dash", "strike", "slam"]:
		s = s.replace("{%s}" % m, game.key(p, m))
	return s.left(1).to_upper() + s.substr(1)

var cost := 0.0   # ms of the last drawing, for the developer numbers
func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	_all()
	cost = (Time.get_ticks_usec() - t0) / 1000.0

var warm := 3
func _all() -> void:
	if warm > 0:
		warm -= 1
		O.warm(self)
	if game.phase == "menu":
		return
	var n: int = game.players.size()
	if n == 0:
		big(size * 0.5, "Press A to drop in", 40, Kit.PAPER, 1)
		return
	for p in game.players:
		var r: Rect2 = game.views[p.id].box.get_global_rect()
		var s := clampf(minf(r.size.y / 720.0, r.size.x / 620.0), 0.62, 1.5)
		draw_set_transform(r.position, 0.0, Vector2(s, s))
		var z := r.size / s
		if game.phase == "race":
			_racer(p, z, n)
		else:
			_panel(p, z, n)
	draw_set_transform(Vector2.ZERO)
	if n == 3:
		_standings(Rect2(game.views[3].box.position, game.views[3].box.size))
	if game.phase == "race":
		var top := Vector2(size.x * 0.5, 30)
		if game.lesson == "":
			var line := "%s    %d of %d" % [Menu.clock(game.players[0].total + game.time), game.stage, game.STAGES]
			if n >= 3:
				top.y = size.y * 0.5 - 8
			elif n == 2:   # the top middle belongs to the places and portraits
				top.y = size.y - 12
			draw_rect(Rect2(top.x - 104, top.y - 23, 208, 32), Kit.INK)
			for g in [-1.0, 1.0]:
				O.gem(self, top + Vector2(g * 104, -7), 9, Kit.RED, Kit.PAPER)
			O.body(self, top, line, 24, Kit.PAPER, 1)
		if not game.racing and not get_tree().paused:
			big(size * 0.5 + Vector2(0, -50), str(ceili(game.count)), 130, Kit.PAPER, 1)
		elif game.time < 0.8 and not get_tree().paused:
			big(size * 0.5 + Vector2(0, -50), "Drop", 120, Kit.RED, 1)
	if game.store.get_i("fps"):
		small(Vector2(size.x / 2, size.y - 12), "%d fps" % Engine.get_frames_per_second(), 20, Kit.PAPER, 1)

func _racer(p: Node, z: Vector2, n: int) -> void:
	var fl: float = game.views[p.id].flash
	if fl > 0.0:
		draw_rect(Rect2(Vector2.ZERO, z), Color(Kit.RED, fl * fl * 0.5))
	_speed(p, z)
	# Who you are, your blood, your hearts.
	Descent.portrait(self, Vector2(46, 48), 27, p.hero, p.id)
	O.drop(self, Vector2(100, 42), 11, Kit.RED)
	O.body(self, Vector2(118, 50), str(p.blood), 32, Kit.PAPER, 0, Kit.INK)
	for i in int(p.max_health):
		heart(Vector2(98 + i * 25, 72), 8.5, clampf(p.health - i, 0.0, 1.0))
	var y := 112.0
	for it in p.items:
		for k in Items.tier(it) + 1:
			O.gem(self, Vector2(26 + k * 11, y - 6), 5, Kit.RED, Kit.PAPER)
		small(Vector2(64, y), it + ("  x%d" % p.items[it] if p.items[it] > 1 else ""), 19, Kit.PAPER)
		y += 21
	for q in p.pairs:
		big(Vector2(22, y + 8), q, 30, Kit.RED)
		y += 30
	if n > 1 and game.lesson == "":
		big(Vector2(z.x - 54, 56), PLACES[p.place - 1], 48, Kit.PAPER, 2)
	if p.flow > 1:
		var k: float = clampf(p.flow_t / p.FLOW_TIME, 0.0, 1.0)
		big(Vector2(z.x - 92, 120), "x%d" % p.flow, 44 if p.flow < 5 else (54 if p.flow < 10 else 64), Kit.RED, 1)
		draw_line(Vector2(z.x - 138, 132), Vector2(z.x - 138 + 92 * k, 132), Kit.RED, 5)
	# The well, with everyone in it.
	var a := Vector2(z.x - 22, z.y * 0.24)
	var b := Vector2(z.x - 22, z.y * 0.82)
	draw_line(a, b, Kit.INK, 9)
	draw_line(a, b, Kit.PAPER, 3)
	O.gem(self, b, 8, Kit.RED, Kit.PAPER)
	for o in game.players:
		var q := a.lerp(b, clampf(o.global_position.y / game.track.bottom, 0, 1))
		O.gem(self, q + Vector2(-9 if o != p else 0, 0), 9 if o == p else 7, Kit.P_COLORS[o.id], Kit.RED if o == p else Kit.PAPER)
	var mid := z * 0.5
	if game.lesson != "":
		_lesson(p, z)
	if p.finished > 0.0:
		big(Vector2(mid.x, mid.y - 90), "Well done" if game.lesson != "" else Menu.clock(p.total + p.finished), 66, Kit.PAPER, 1)
	elif p.msg_t > 0.0:
		var save: bool = p.msg == "UNDYING"
		big(Vector2(mid.x, z.y * (0.76 if save else 0.36)), p.msg, 74 if save else 42, Kit.RED if save else p.msg_col, 1)
		small(Vector2(mid.x, z.y * 0.36 + 32), p.msg_small, 23, Kit.PAPER, 1)
	else:
		var s: String = game.prompt(p)
		if s == "" and p.state == "hang":
			s = "%s or %s to swing off" % [game.key(p, "jump"), game.key(p, "run")]
		elif s != "" or game.lesson != "":
			pass
		elif game.can("strike") and p.zips < 3 and p.state == "run" and is_instance_valid(p.lock) and p.lock.alive:
			s = game.key(p, "strike") + "  Strike"
		elif game.can("slam") and p.saves == 0 and p.slam <= 0.0 and p.velocity.y < -20.0:
			s = game.key(p, "slam") + "  Slam"
		if s != "":
			small(Vector2(mid.x, z.y * 0.84), s, 28, Kit.PAPER, 1)
	if n == 1 and game.lesson == "" and game.time < 6.0 and Input.get_connected_joypads().size() > 1:
		small(Vector2(z.x - 40, z.y - 20), "Another player can press A", 19, SOFT, 2)

func _lesson(p: Node, z: Vector2) -> void:
	var sign := {}
	for g in game.track.signs:
		if g.i <= p.next_i:
			sign = g
	if sign.is_empty():
		return
	var w := minf(z.x - 60, 600)
	var r := Rect2(z.x / 2 - w / 2, 34 if z.x > 1000 else 142, w, 122)   # high up: racer and landing stay in sight
	# Two lines if it does not fit on one.
	var s := words(p, sign.s)
	var fs := 25
	var lines := [s]
	if O.BODY.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 70:
		var at := s.find(" ", s.length() / 2)
		lines = [s.left(at), s.substr(at + 1)]
	while fs > 15 and lines.any(func(l): return O.BODY.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 56):
		fs -= 1
	O.frame(self, r, Color(Kit.INK, 0.9), Kit.PAPER)
	O.title(self, Vector2(r.get_center().x, r.position.y + 44), sign.t, 38, Kit.RED, 1)
	for i in lines.size():
		O.body(self, Vector2(r.get_center().x, r.position.y + (82 if lines.size() == 1 else 74) + i * 27), lines[i], fs, Kit.PAPER, 1)
	var goal: int = game.lesson_goal()
	for i in goal:   # how often the door wants to see it
		O.gem(self, Vector2(r.get_center().x + (i - (goal - 1) * 0.5) * 34, r.position.y - 16), 11, Kit.RED if p.used > i else Kit.INK, Kit.PAPER)

func _standings(r: Rect2) -> void:
	draw_rect(r, Kit.INK)
	O.frame(self, r.grow(-16), Kit.INK, Kit.PAPER)
	var c := r.get_center()
	O.title(self, Vector2(c.x, r.position.y + 74), Maps.LIST[game.map_i].name, 46, Kit.PAPER, 1)
	var order: Array = game.players.duplicate()
	order.sort_custom(func(a, b): return a.place < b.place)
	for i in order.size():
		var y := r.position.y + 128 + i * 62
		Descent.portrait(self, Vector2(c.x - 120, y), 21, order[i].hero, order[i].id)
		O.title(self, Vector2(c.x - 74, y + 12), "%s  %s" % [PLACES[i], O.nice(Heroes.LIST[order[i].hero].name)], 36, Kit.PAPER)

# Blood market between stages, and the result of the run.
func _panel(p: Node, z: Vector2, n: int) -> void:
	var w := minf(z.x - 40, 620)
	var r := Rect2(z.x / 2 - w / 2, 24, w, z.y - 48)
	var x := r.get_center().x
	O.frame(self, r, Color(Kit.INK, 0.95), Kit.PAPER)
	if game.phase == "over":
		_result(p, r, n)
		return
	O.title(self, Vector2(x, r.position.y + 64), "Blood Market", 54, Kit.PAPER, 1)
	O.drop(self, Vector2(x - 24, r.position.y + 98), 11, Kit.RED)
	O.body(self, Vector2(x - 6, r.position.y + 106), str(p.blood), 30, Kit.PAPER)
	var size_: int = p.offers.size()
	var gap := minf((r.size.y - 250) / 3.0, 118.0)
	for i in size_:
		var it: String = p.offers[i]
		var b := Rect2(r.position.x + 38, r.position.y + 128 + i * gap, w - 76, gap - 12)
		var on: bool = i == p.pick and not p.ready_up
		var made: String = Items.completes(it, p.items)
		var tier: int = Items.tier(it)
		draw_rect(b, Color("2a282a") if on else Color("1a181a"))
		if on:
			draw_rect(b, Kit.PAPER, false, 2)
			for s in [-1.0, 1.0]:
				O.gem(self, Vector2(b.get_center().x + s * b.size.x / 2, b.get_center().y), 10, Kit.RED, Kit.PAPER)
		O.title(self, b.position + Vector2(24, 36), O.nice(it) + ("  x%d" % (p.n(it) + 1) if p.n(it) else ""), 34, Kit.PAPER if on else SOFT)
		O.body(self, b.position + Vector2(24, 61), Items.LIST[it][1], 21, SOFT)
		if made != "":
			O.body(self, b.position + Vector2(24, 85), "Pairs up: " + (O.nice(made) if game.store.found(made) else "something unknown"), 21, Kit.RED)
		for k in tier + 1:
			O.gem(self, Vector2(b.end.x - 30 - k * 15, b.position.y + 22), 6, Kit.RED, Kit.PAPER)
		var cost: int = Items.PRICE[tier]
		O.drop(self, Vector2(b.end.x - 66, b.position.y + 59), 8, Kit.RED)
		O.body(self, Vector2(b.end.x - 24, b.position.y + 66), str(cost), 28, Kit.PAPER if p.blood >= cost else Color("7a7678"), 2)
	if p.ready_up:
		O.title(self, Vector2(x, r.end.y - 52), "Ready", 46, Kit.RED, 1)
	else:
		O.body(self, Vector2(x, r.end.y - 62), "%s buy     %s reroll for %d     %s go on" % [game.key(p, "jump"), game.key(p, "strike"), game.REROLL, game.key(p, "use")], 23, Kit.PAPER, 1)
		O.body(self, Vector2(x, r.end.y - 32), str(ceili(game.MARKET_TIME - game.phase_t)), 20, SOFT, 1)

func _result(p: Node, r: Rect2, n: int) -> void:
	var x := r.get_center().x
	var y := r.position.y
	var m: Dictionary = Maps.LIST[game.map_i]
	var hero: String = Heroes.LIST[p.hero].name
	var best: int = game.players.map(func(o): return o.wins).max()
	O.title(self, Vector2(x, y + 62), m.name if n == 1 else ("First to the bottom" if p.wins == best else "Beaten"), 50, Kit.PAPER if n == 1 or p.wins != best else Kit.RED, 1)
	O.rule(self, Vector2(x, y + 86), 190, Kit.PAPER)
	for i in 5:
		var on: bool = i < p.stars and game.phase_t > 0.35 + i * 0.22
		O.star(self, Vector2(x - 128 + i * 64, y + 138), 30 if on else 26, on, Kit.RED, Kit.PAPER)
	O.title(self, Vector2(x - 24, y + 222), Menu.clock(p.total) if not p.dnf else "Late", 50, Kit.PAPER, 2)
	O.body(self, Vector2(x - 24, y + 248), "haste", 20, SOFT, 2)
	O.drop(self, Vector2(x + 40, y + 212), 13, Kit.RED)
	O.title(self, Vector2(x + 62, y + 222), str(p.gathered + p.top_flow), 50, Kit.PAPER)
	O.body(self, Vector2(x + 62, y + 248), "blood", 20, SOFT)
	var line := "A new best" if game.record and p.stars == game.stars else ""
	if game.stars_new and game.stars >= 3 and game.map_i < 5:
		line = "A door opens below"
	O.title(self, Vector2(x, y + 300), line, 36, Kit.RED, 1)
	var say: String = Story.LINES[hero][game.map_i] if game.map_i < 5 and not p.dnf else ""
	O.body(self, Vector2(x, y + 342), say, 23, Kit.PAPER, 1)
	var k := 0
	for q in p.pairs:
		O.title(self, Vector2(x, y + 388 + k * 30), O.nice(q), 30, Kit.RED, 1)
		k += 1
	O.body(self, Vector2(x, r.end.y - 72), "%d items     best streak %d     saved from death %d" % [p.items.values().reduce(func(a, v): return a + v, 0), p.top_flow, p.saves], 20, SOFT, 1)
	O.body(self, Vector2(x, r.end.y - 38), "%s again     %s leave" % ([ "A", "B"] if p.device >= 0 else ["Space", "Esc"]), 24, Kit.PAPER, 1)

# Streaks at the edge of the view when falling or flying fast.
func _speed(p: Node3D, z: Vector2) -> void:
	var v: float = p.velocity.length()
	if v < 15.0 or p.state == "dead":
		return
	var k := clampf((v - 15.0) / 18.0, 0.0, 1.0)
	var c := z * 0.5
	var tick := Engine.get_process_frames() / 3
	var col := Kit.PAPER if Kit.DARK else Kit.INK
	for i in 16:
		var a := i * TAU / 16 + fmod((tick + i * 7) * 1.37, 0.35)
		var d := Vector2(cos(a) * z.x, sin(a) * z.y) * 0.5
		var s := 0.82 + 0.12 * fmod((tick * 0.37 + i * 0.61), 1.0)
		draw_line(c + d * s, c + d * (s + 0.1 + 0.16 * k), Color(col, 0.16 + 0.3 * k), 2.0 + 2.0 * k)
