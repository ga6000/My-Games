extends Control
const Kit := preload("res://scripts/kit.gd")
const F := preload("res://fonts/PressStart2P-Regular.woff2")
const Items := preload("res://scripts/items.gd")
const Menu := preload("res://scripts/menu.gd")
const Maps := preload("res://scripts/maps.gd")
var game: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_dt: float) -> void:
	queue_redraw()

func text(p: Vector2, s: String, fs: int, c: Color, align := 0) -> void:
	text_on(self, p, s, fs, c, align)

func text_on(on: Control, p: Vector2, s: String, fs: int, c: Color, align := 0) -> void:
	var w := F.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	p.x -= w * 0.5 * align
	on.draw_string_outline(F, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, fs / 3), Color("120d1c"))
	on.draw_string(F, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

func drop(p: Vector2, r: float) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -r * 1.5), p + Vector2(r * 0.9, 0.1 * r), p + Vector2(r * 0.55, r * 0.85), p + Vector2(-r * 0.55, r * 0.85), p + Vector2(-r * 0.9, 0.1 * r)])
	draw_colored_polygon(pts, Color("ff2440"))

# Blood market between stages, and the final result.
func panel(p: Node, r: Rect2) -> void:
	var c: Color = Kit.P_COLORS[p.id]
	var x := r.get_center().x
	draw_rect(Rect2(r.position + Vector2(0, 104), Vector2(r.size.x, r.size.y - 104)), Color(0.07, 0.05, 0.11, 0.88))
	var y := r.position.y + 160
	var solo: bool = game.players.size() == 1
	if game.phase == "over":
		var best: int = 0
		for o in game.players: best = maxi(best, o.wins)
		var md := Menu.medal(p.total)
		text(Vector2(x, y + 20), "WELL CLEARED" if solo else ("YOU WIN" if p.wins == best else "YOU LOSE"), 30, c, 1)
		text(Vector2(x, y + 84), Menu.clock(p.total) if not p.dnf else "UNFINISHED", 40, Menu.MEDAL_COLS[md], 1)
		if not p.dnf and md < 3:
			text(Vector2(x, y + 116), Menu.MEDAL_NAMES[md], 16, Menu.MEDAL_COLS[md], 1)
		var line := "NEW BEST" if game.record else ("BEST %s" % Menu.clock(game.old_best) if game.old_best > 0.0 else "")
		text(Vector2(x, y + 150), line if solo else "%d STAGES WON" % p.wins, 16, Color("ffd35c") if game.record and solo else Kit.BONE, 1)
		var k := 0
		for q in p.pairs:
			text(Vector2(x, y + 196 + k * 26), q, 14, Items.PAIR_COLOR, 1)
			k += 1
		text(Vector2(x, y + 200 + k * 26), "%d ITEMS   UNDYING x%d" % [p.items.values().reduce(func(m, v): return m + v, 0), p.saves], 11, Kit.BONE, 1)
		text(Vector2(x, r.end.y - 60), "A  AGAIN      B  MAPS" if p.device >= 0 else "SPACE  AGAIN      ESC  MAPS", 14, Kit.BONE, 1)
		return
	text(Vector2(x, y), "BLOOD MARKET", 24, Color("ff2440"), 1)
	text(Vector2(x, y + 30), ("STAGE WINS %d" % p.wins if not solo else "") + "   CLOCK STOPPED AT " + Menu.clock(p.total), 11, c, 1)
	var n: int = p.offers.size()
	for i in n:
		var it: String = p.offers[i]
		var w := minf(r.size.x * 0.84, 520)
		var b := Rect2(x - w / 2, y + 60 + i * 84, w, 70)
		var on: bool = i == p.pick and not p.ready_up
		draw_rect(b, Color("2a2438"))
		draw_rect(b, c if on else Kit.STONE_DARK, false, 4 if on else 2)
		var made: String = Items.completes(it, p.items)
		var tier: int = Items.tier(it)
		draw_rect(Rect2(b.position, Vector2(8, b.size.y)), Items.COLORS[tier])
		text(b.position + Vector2(20, 28), it + ("  x%d" % (p.n(it) + 1) if p.n(it) else ""), 14, Items.COLORS[tier])
		text(b.position + Vector2(20, 47), Items.LIST[it][1], 9, Color("b9adc4"))
		if made != "":
			text(b.position + Vector2(20, 63), "PAIRS UP: " + (made if game.store.found(made) else "? ? ?"), 9, Items.PAIR_COLOR)
		drop(Vector2(b.end.x - 72, b.position.y + 34), 10)
		text(Vector2(b.end.x - 54, b.position.y + 42), str(Items.PRICE[Items.tier(it)]), 16, Color.WHITE if p.blood >= Items.PRICE[Items.tier(it)] else Color("8a5560"))
	var pad: bool = p.device >= 0
	text(Vector2(x, r.end.y - 44), "READY" if p.ready_up else ("%s BUY   %s REROLL %d   %s READY" % ["A" if pad else "JUMP", "X" if pad else "STRIKE", game.REROLL, "Y" if pad else "USE"]), 11, c if p.ready_up else Kit.BONE, 1)
	text(Vector2(x, r.end.y - 20), str(ceili(game.MARKET_TIME - game.phase_t)), 10, Kit.BONE, 1)

func heart(p: Vector2, r: float, full: float) -> void:
	for o: float in [1.35, 1.0]:
		var q := r * o
		var pts := PackedVector2Array([p + Vector2(0, -q * 0.45), p + Vector2(q * 0.5, -q), p + Vector2(q, -q * 0.45), p + Vector2(q, q * 0.1), p + Vector2(0, q * 1.1), p + Vector2(-q, q * 0.1), p + Vector2(-q, -q * 0.45), p + Vector2(-q * 0.5, -q)])
		draw_colored_polygon(pts, Color("120d1c") if o > 1.0 else Color("3a3148"))
		if o == 1.0 and full > 0.05:
			var x := p.x - r + r * 2.0 * full
			var cut := PackedVector2Array([p + Vector2(-r - 1, -r - 1), Vector2(x, p.y - r - 1), Vector2(x, p.y + r * 1.2), p + Vector2(-r - 1, r * 1.2)])
			for part in Geometry2D.intersect_polygons(pts, cut):
				draw_colored_polygon(part, Color("ff2440"))

func _draw() -> void:
	if game.phase == "menu":
		return
	if game.store.get_i("fps"):
		text(Vector2(size.x / 2, 24), "%d FPS  PIXEL %d  HIVE %.1f MS" % [Engine.get_frames_per_second(), game.views[0].box.stretch_shrink, game.track.swarm.cost_us / 1000.0], 12, Color.WHITE, 1)
	var n: int = game.players.size()
	if n == 0:
		text(Vector2(size.x / 2, size.y * 0.47), "PRESS A TO DROP IN", 20, Kit.BONE, 1)
		return
	for p in game.players:
		var r: Rect2 = game.views[p.id].box.get_global_rect()
		var c: Color = Kit.P_COLORS[p.id]
		drop(r.position + Vector2(38, 46), 15)
		text(r.position + Vector2(64, 58), str(p.blood), 28, Color.WHITE)
		for i in int(p.max_health):
			heart(r.position + Vector2(34 + i * 30, 86), 10, clampf(p.health - i, 0.0, 1.0))
		var fl: float = game.views[p.id].flash
		if fl > 0.0:
			draw_rect(r, Color(1.0, 0.83, 0.36, fl * fl * 0.55))
		for i in p.items.size():
			var it: String = p.items.keys()[i]
			text(r.position + Vector2(24, 124 + i * 16), it + (" x%d" % p.items[it] if p.items[it] > 1 else ""), 9, Items.COLORS[Items.tier(it)])
		for i in p.pairs.size():
			text(r.position + Vector2(24, 132 + (p.items.size() + i) * 16), p.pairs[i], 11, Items.PAIR_COLOR)
		if game.phase == "race":
			_speed(p, r)
			if p.flow > 1:
				var k: float = clampf(p.flow_t / p.FLOW_TIME, 0.0, 1.0)
				var fs := 22 + mini(p.flow, 14)
				text(Vector2(r.end.x - 74, r.position.y + 128), "x%d" % p.flow, fs, Color("ffd35c") if p.flow < 10 else Items.PAIR_COLOR, 1)
				draw_rect(Rect2(r.end.x - 120, r.position.y + 138, 92 * k, 6), Color("ffd35c"))
		if n == 2 and game.phase == "race":
			text(Vector2(r.end.x - 92, r.position.y + 58), "1ST" if p.place == 1 else "2ND", 28, c)
		var mid := r.get_center()
		if game.phase != "race":
			pass
		elif p.finished > 0.0:
			text(Vector2(mid.x, mid.y - 90), Menu.clock(p.total + p.finished), 30, c, 1)
		elif p.msg_t > 0.0:
			var save: bool = p.msg == "UNDYING"
			text(Vector2(mid.x, r.position.y + r.size.y * (0.76 if save else 0.3)), p.msg, 34 if save else 20, Color("ffd35c") if save else p.msg_col, 1)
			text(Vector2(mid.x, r.position.y + r.size.y * 0.3 + 26), p.msg_small, 11, Kit.BONE, 1)
		else:
			var s: String = game.prompt(p)
			var pad: bool = p.device >= 0
			if s == "" and p.zips < 3 and p.state == "run" and is_instance_valid(p.lock) and p.lock.alive:
				s = ("X" if pad else ("F" if p.device == -1 else "NUM 1")) + "  STRIKE"
			elif s == "" and p.n("SLAM") and p.saves == 0 and p.slam <= 0.0 and p.velocity.y < -20.0:
				s = ("LB" if pad else ("C" if p.device == -1 else "NUM 6")) + "  SLAM"
			if s != "":
				text(Vector2(mid.x, r.position.y + r.size.y * 0.82), s, 16, Kit.BONE, 1)
	if game.phase != "race":
		for p in game.players:
			panel(p, game.views[p.id].box.get_global_rect())
		return
	# One depth line down the middle (or the right edge when alone) with both racers on it.
	var x := size.x * 0.5 if n == 2 else size.x - 26.0
	var a := Vector2(x, size.y * 0.2)
	var b := Vector2(x, size.y * 0.8)
	draw_line(a, b, Color("120d1c"), 10)
	draw_line(a, b, Kit.TRIM, 4)
	draw_rect(Rect2(b - Vector2(9, 3), Vector2(18, 6)), Color("ff2440"))
	for p in game.players:
		var q := a.lerp(b, clampf(p.global_position.y / game.track.bottom, 0, 1)) + Vector2((p.id * 2 - 1) * 9 if n == 2 else 0, 0)
		draw_rect(Rect2(q - Vector2(8, 8), Vector2(16, 16)), Color("120d1c"))
		draw_rect(Rect2(q - Vector2(6, 6), Vector2(12, 12)), Kit.P_COLORS[p.id])
	if n == 1:
		text(Vector2(size.x - 24 - 230, 40), "PLAYER 2: PRESS A", 10, Kit.BONE)
	draw_rect(Rect2(size.x * 0.5 - 104, size.y - 62, 208, 22), Color("120d1c"))
	text(Vector2(size.x * 0.5, size.y - 45), "%s   %d OF %d" % [Menu.clock(game.players[0].total + game.time), game.stage, game.STAGES], 10, Kit.BONE, 1)
	if get_tree().paused:
		pass
	elif not game.racing:
		text(size * 0.5 + Vector2(0, -60), str(ceili(game.count)), 72, Kit.BONE, 1)
	elif game.time < 0.8:
		text(size * 0.5 + Vector2(0, -60), "DROP", 60, Color("ff2440"), 1)

# Streaks at the edge of the view when falling or flying fast.
func _speed(p: Node3D, r: Rect2) -> void:
	var v: float = p.velocity.length()
	if v < 17.0 or p.state == "dead":
		return
	var k := clampf((v - 17.0) / 20.0, 0.0, 1.0)
	var c := r.get_center()
	var tick := Engine.get_process_frames() / 3
	for i in 16:
		var a := i * TAU / 16 + fmod((tick + i * 7) * 1.37, 0.35)
		var d := Vector2(cos(a) * r.size.x, sin(a) * r.size.y) * 0.5
		var s := 0.82 + 0.12 * fmod((tick * 0.37 + i * 0.61), 1.0)
		draw_line(c + d * s, c + d * (s + 0.1 + 0.16 * k), Color(1, 1, 1, 0.16 + 0.3 * k), 2.0 + 2.0 * k)
