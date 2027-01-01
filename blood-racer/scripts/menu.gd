extends Control
# Title, story, join, level select, options, pairings and pause. Any controller or the keyboard drives it; the mouse can click too.
const Kit := preload("res://scripts/kit.gd")
const Items := preload("res://scripts/items.gd")
const Maps := preload("res://scripts/maps.gd")
const Descent := preload("res://scripts/descent.gd")
const Heroes := preload("res://scripts/heroes.gd")
const Story := preload("res://scripts/story.gd")
const O := preload("res://scripts/ornate.gd")
const SOFT := Color("b5b0a8")
const DIM := Color("7a7678")

var game: Node
var screen := "title"     # title, story, join, maps, options, pairs, pause, none
var back_to := "title"
var at := 0
var held := Vector2.ZERO
var repeat := 0.0
var hits: Array[Rect2] = []   # clickable rows of the current screen
var pages: Array = []         # story being told
var then := ""                # where the story leads
var pads := {}                # every controller seen, by number
var turned := {}              # join screen: last stick side of each device
var shake := 0.0              # a locked door was tried

const OPTIONS := [
	["master", "Volume", 0, 10], ["music", "Music", 0, 10], ["effects", "Effects", 0, 10],
	["turn1", "Turn speed, player 1", 3, 25], ["turn2", "Turn speed, player 2", 3, 25], ["turn3", "Turn speed, player 3", 3, 25], ["turn4", "Turn speed, player 4", 3, 25], ["mouse", "Mouse speed", 2, 30],
	["invert", "Invert look", 0, 1], ["assist", "Ease view when running sideways", 0, 1], ["rumble", "Rumble", 0, 1],
	["pixel", "Picture", 0, 4], ["cap", "Frame rate", 0, 2], ["full", "Full screen", 0, 1], ["fps", "Show frame rate", 0, 1]]
const WORDS := {"pixel": ["Auto", "Sharp", "Chunky", "Chunkier", "Blocks"], "cap": ["Screen", "120", "No limit"]}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.joy_connection_changed.connect(_plugged)

# The join screen follows the controllers as they come and go. Losing one in a race pauses it.
func _plugged(d: int, on: bool) -> void:
	if on:
		pads[d] = true
		return
	pads.erase(d)
	if screen == "join":
		game.seats = game.seats.filter(func(q): return q.device != d)
	elif screen == "none" and game.phase == "race" and game.players.any(func(p): return p.device == d):
		get_tree().paused = true
		open("pause")

func rows() -> int:
	match screen:
		"title", "pause": return 4
		"maps": return Descent.rows(game)
		"options": return OPTIONS.size()
	return 1

func open(s: String, row := 0) -> void:
	if screen == "options":
		game.store.save()
	screen = s
	at = row
	hits.clear()

func tell(what: Array, next: String) -> void:
	pages = what
	then = next
	open("story")

func _process(dt: float) -> void:
	if game.phase == "menu" and screen == "none":
		open("title")
	shake = maxf(shake - dt, 0.0)
	for d in Input.get_connected_joypads():
		pads[d] = true
	if screen == "join":
		_join_sticks()
	elif screen != "none":
		# The stick and d-pad repeat while held.
		var v := Vector2.ZERO
		for d in 8:
			v += _push(d)
		v += _push(-1)
		var s := Vector2.ZERO
		if absf(v.y) > 0.5 and absf(v.y) >= absf(v.x):
			s.y = signf(v.y)
		elif absf(v.x) > 0.5:
			s.x = signf(v.x)
		repeat -= dt
		if s != Vector2.ZERO and (s != held or repeat <= 0.0):
			repeat = 0.35 if s != held else 0.1
			_move(int(s.x), int(s.y))
		held = s
	queue_redraw()

func _push(d: int) -> Vector2:
	if d >= 0:
		return Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X) + float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT)),
			Input.get_joy_axis(d, JOY_AXIS_LEFT_Y) + float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP)))
	var k := func(a: int) -> float: return float(Input.is_physical_key_pressed(a))
	var wasd := Vector2(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_S) - k.call(KEY_W))
	var arrows := Vector2(k.call(KEY_RIGHT) - k.call(KEY_LEFT), k.call(KEY_DOWN) - k.call(KEY_UP))
	if screen == "join" and game.seats.any(func(q): return q.device == -2):
		return arrows if d == -2 else wasd
	return wasd + arrows

# --- join screen: every seat picks its racer with its own stick -----------
func places() -> int:
	return clampi(maxi(game.seats.size(), pads.size() + 1), 1, game.MAX_PLAYERS)

func _join_sticks() -> void:
	for q in game.seats:
		var x := _push(q.device).x
		var s := int(signf(x)) if absf(x) > 0.5 else 0
		if s != 0 and s != turned.get(q.device, 0) and not q.ready:
			_swap(q, s)
		turned[q.device] = s

func _swap(q: Dictionary, s: int) -> void:
	for i in 4:
		q.hero = posmod(q.hero + s, 4)
		if game.seats.all(func(o): return o == q or o.hero != q.hero):
			break
	game.audio.play("tick")

func _join_press(who: int, ok: bool, back: bool, start: bool) -> void:
	var mine: Array = game.seats.filter(func(q): return q.device == who)
	if mine.is_empty():
		if back:
			if game.seats.is_empty():
				open("title")
		elif game.seats.size() < game.MAX_PLAYERS and who > -9:
			var q := {device = who, hero = 0, ready = false}
			while game.seats.any(func(o): return o.hero == q.hero):
				q.hero += 1
			game.seats.append(q)
			turned[who] = int(signf(_push(who).x)) if absf(_push(who).x) > 0.5 else 0
			game.audio.play("item0")
		return
	if back:
		if mine[0].ready:
			mine[0].ready = false
		else:
			game.seats.erase(mine[0])
		game.audio.play("tick", 0.7)
	elif ok or start:
		mine[0].ready = not mine[0].ready or start
		game.audio.play("go", 1.0, 0.6)
		if game.seats.all(func(q): return q.ready):
			open("maps", mini(game.map_i, game.open_levels() - 1))
			game.map_i = at
			game.new_stage()

func _move(x: int, y: int) -> void:
	if screen == "maps":
		y = x if x != 0 else y
		x = 0
	if y != 0 and rows() > 1:
		at = posmod(at + y, rows())
		game.audio.play("tick")
		if screen == "maps":
			_pick(at)
	elif x != 0 and screen == "options":
		_change(x)

func _pick(i: int) -> void:
	at = i
	game.map_i = i
	game.new_stage()

func _change(x: int) -> void:
	var o: Array = OPTIONS[at]
	var v: int = game.store.get_i(o[0]) + x
	v = posmod(v, o[3] + 1) if o[3] - o[2] <= 4 else clampi(v, o[2], o[3])
	game.store.set_i(o[0], v)
	game.apply_settings()
	game.audio.play("tick")

func _input(e: InputEvent) -> void:
	var ok := false
	var back := false
	var start := false
	var extra := false
	var who := -9
	if e is InputEventJoypadButton and e.pressed:
		who = e.device
		pads[e.device] = true
		ok = e.button_index == JOY_BUTTON_A
		back = e.button_index == JOY_BUTTON_B
		start = e.button_index == JOY_BUTTON_START
		extra = e.button_index == JOY_BUTTON_X
	elif e is InputEventKey and e.pressed and not e.echo:
		who = -2 if e.physical_keycode == KEY_KP_0 else -1
		ok = e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_0, KEY_KP_ENTER]
		back = e.physical_keycode in [KEY_ESCAPE, KEY_BACKSPACE]
		start = e.physical_keycode == KEY_ESCAPE
		extra = e.physical_keycode == KEY_F
	elif e is InputEventMouse and screen not in ["none", "join"]:
		for i in hits.size():
			if hits[i].has_point(e.position):
				if at != i:
					if screen == "maps":
						if e is InputEventMouseButton and e.pressed:
							_pick(i)
							return
						continue
					at = i
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					if screen == "options":
						_change(-1 if e.position.x < hits[i].get_center().x + hits[i].size.x * 0.2 else 1)
					else:
						ok = true
						who = -1
	if not (ok or back or start or extra):
		return
	if screen == "none":
		if game.phase == "over" and game.phase_t > 1.6 and not extra:
			get_viewport().set_input_as_handled()
			if Maps.LIST[game.map_i].name == "The Heart" and not game.store.seen("ending") and game.players.any(func(p): return not p.dnf):
				game.store.see("ending")
				game.to_menu()
				tell(Story.ENDING, "maps")
			elif ok:
				game.retry()
			elif back:
				game.to_menu()
				open("maps", game.map_i)
		elif start and game.phase in ["race", "market"] and game.players.any(func(p): return p.device == who):
			get_viewport().set_input_as_handled()
			get_tree().paused = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			open("pause")
		return
	get_viewport().set_input_as_handled()
	if screen == "join":
		_join_press(who, ok, back or (start and who == -1), start and who != -1)
		return
	if extra:
		var m: String = Maps.LIST[game.map_i].move
		if screen == "maps" and m != "" and game.store.learned(m):
			game.practice = true
			game.start_run(game.seats)
		return
	if start and not screen in ["title", "maps", "story"]:
		back = not ok
	elif start and who != -1:
		ok = not back
	if back:
		game.audio.play("tick", 0.7)
		match screen:
			"maps":
				for q in game.seats:
					q.ready = false
				open("join")
			"pairs": open("title", 2)
			"options": open(back_to, 1 if back_to == "title" else 2)
			"pause": _resume()
			"story": open(then, game.map_i if then == "maps" else 0)
		return
	game.audio.play("go", 1.0, 0.6)
	match screen:
		"title":
			match at:
				0:
					if not game.store.seen("intro"):
						game.store.see("intro")
						tell(Story.INTRO, "join")
					else:
						open("join")
				1:
					back_to = "title"
					open("options")
				2: open("pairs")
				3: get_tree().quit()
		"story":
			at += 1
			if at >= pages.size():
				open(then, game.map_i if then == "maps" else 0)
		"maps":
			if at >= game.open_levels():
				game.audio.play("no")
				shake = 0.35
				return
			game.start_run(game.seats)
		"options": _change(1)
		"pairs": open("title", 2)
		"pause":
			match at:
				0: _resume()
				1:
					open("none")
					game.retry()
				2:
					back_to = "pause"
					open("options")
				3:
					game.to_menu()
					open("maps", game.map_i)

func _resume() -> void:
	open("none")
	get_tree().paused = false
	for p in game.players:
		p.was = {"jump": true, "dash": true}
		if p.device == -1:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

static func clock(t: float) -> String:
	return "%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]

# --- drawing -------------------------------------------------------------
func _list(names: Array, x: float, y: float, gap: float, fs: int) -> void:
	hits.clear()
	for i in names.size():
		var on := i == at
		var p := Vector2(x, y + i * gap)
		hits.append(Rect2(x - 200, p.y - gap * 0.7, 400, gap))
		O.title(self, p, names[i], fs + (8 if on else 0), Kit.PAPER if on else SOFT, 1, Kit.INK)
		if on:
			var w := O.BIG.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs + 8).x * 0.5 + 34
			for s in [-1.0, 1.0]:
				O.gem(self, p + Vector2(s * (w + 4.0 * sin(Time.get_ticks_msec() * 0.005)), -fs * 0.3), 10, Kit.RED, Kit.PAPER)
				O.spiral(self, p + Vector2(s * (w + 30), -fs * 0.3), 11, PI if s > 0 else 0.0, s, Kit.PAPER)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var x := w / 2
	match screen:
		"title":
			draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.INK, 0.35))
			var y := h * 0.30
			O.title(self, Vector2(x, y), "Blood Racer", 170, Kit.PAPER, 1, Kit.INK)
			for i in 9:   # it drips
				var q := Vector2(x - 330 + i * 82 + (i * 37) % 23, y + 8)
				var l := 14 + (i * 53) % 46 + 5 * sin(Time.get_ticks_msec() * 0.0011 + i)
				draw_line(q, q + Vector2(0, l), Kit.RED, 5)
				O.drop(self, q + Vector2(0, l + 5), 7, Kit.RED)
			O.rule(self, Vector2(x, y + 92), 300, Kit.PAPER)
			_list(["Descend", "Options", "Pairings", "Leave"], x, h * 0.58, 62, 46)
			O.body(self, Vector2(x, h - 26), "%d of %d pairings found" % [Items.PAIRS.keys().filter(func(p): return game.store.found(p)).size(), Items.PAIRS.size()], 21, SOFT, 1, Kit.INK)
		"story":
			Story.draw(self, pages[mini(at, pages.size() - 1)], at, pages.size())
		"join": _draw_join()
		"maps":
			draw_set_transform(Vector2(sin(shake * 60.0) * shake * 18.0, 0))
			hits = Descent.draw(self, at, game)
			draw_set_transform(Vector2.ZERO)
		"options":
			draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.INK, 0.35))
			var r := Rect2(x - 450, 22, 900, h - 44)
			O.frame(self, r, Color(Kit.INK, 0.96), Kit.PAPER)
			O.title(self, Vector2(x, 82), "Options", 56, Kit.PAPER, 1)
			hits.clear()
			var gap := minf((h - 190) / OPTIONS.size(), 42)
			for i in OPTIONS.size():
				var o: Array = OPTIONS[i]
				var v: int = game.store.get_i(o[0])
				var y := 124 + i * gap
				var on := i == at
				var c: Color = Kit.PAPER if on else SOFT
				hits.append(Rect2(x - 400, y - gap * 0.7, 800, gap))
				if on:
					O.gem(self, Vector2(x - 392, y - 7), 7, Kit.RED, Kit.PAPER)
				O.body(self, Vector2(x - 370, y), o[1], 24, c)
				if o[3] >= 10:
					var a := Vector2(x + 110, y - 7)
					draw_line(a, a + Vector2(190, 0), DIM, 3)
					var k: float = (v - o[2]) / float(o[3] - o[2])
					draw_line(a, a + Vector2(190 * k, 0), Kit.RED if on else c, 5)
					O.gem(self, a + Vector2(190 * k, 0), 9, Kit.RED if on else Kit.INK, c)
					O.body(self, Vector2(x + 330, y), str(v) if o[3] == 10 else "%.1f" % (v / 10.0), 24, c)
				else:
					O.body(self, Vector2(x + 205, y), WORDS.get(o[0], ["Off", "On"])[v], 24, c, 1)
					if on:
						for s in [-1.0, 1.0]:
							draw_colored_polygon(PackedVector2Array([Vector2(x + 205 + s * 84, y - 16), Vector2(x + 205 + s * 84, y + 2), Vector2(x + 205 + s * 98, y - 7)]), Kit.RED)
			O.button(self, Vector2(x - 40, h - 52), "B", "Back", Kit.PAPER, Kit.INK)
		"pairs":
			draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.INK, 0.35))
			O.frame(self, Rect2(x - 500, 22, 1000, h - 44), Color(Kit.INK, 0.96), Kit.PAPER)
			O.title(self, Vector2(x, 82), "Pairings", 56, Kit.PAPER, 1)
			O.body(self, Vector2(x, 116), "Two items that go further together. Find them on the way down.", 22, SOFT, 1)
			var i := 0
			var gap := minf((h - 230) / Items.PAIRS.size(), 50)
			for p in Items.PAIRS:
				var q: Array = Items.PAIRS[p]
				var y := 158 + i * gap
				var f: bool = game.store.found(p)
				O.gem(self, Vector2(x - 440, y - 8), 8, Kit.RED if f else Kit.INK, Kit.PAPER if f else DIM)
				O.title(self, Vector2(x - 418, y), O.nice(p) if f else "Unknown", 32, Kit.PAPER if f else DIM)
				O.body(self, Vector2(x - 180, y), "%s and %s: %s" % [O.nice(q[0]), O.nice(q[1]), q[2]] if f else "", 20, SOFT)
				i += 1
			O.button(self, Vector2(x - 40, h - 52), "B", "Back", Kit.PAPER, Kit.INK)
		"pause":
			draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.INK, 0.72))
			O.frame(self, Rect2(x - 270, h * 0.14, 540, h * 0.72), Color(Kit.INK, 0.96), Kit.PAPER)
			O.title(self, Vector2(x, h * 0.28), "Held breath", 62, Kit.PAPER, 1)
			O.rule(self, Vector2(x, h * 0.32), 180, Kit.PAPER)
			_list(["Resume", "Begin again", "Options", "Leave"], x, h * 0.45, 66, 42)

func _draw_join() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.INK, 0.6))
	O.title(self, Vector2(w / 2, 82), "Who goes down?", 66, Kit.PAPER, 1, Kit.INK)
	var n := places()
	var cw := minf((w - 80) / n, 300)
	var free: Array = pads.keys().filter(func(d): return game.seats.all(func(q): return q.device != d))
	free.sort()
	var keys: bool = game.seats.all(func(q): return q.device != -1)
	for i in n:
		var r := Rect2(w / 2 - cw * n / 2 + i * cw + 10, 122, cw - 20, h - 250)
		var c := r.get_center().x
		if i < game.seats.size():
			var q: Dictionary = game.seats[i]
			O.frame(self, r, Color(Kit.INK, 0.96), Kit.PAPER if not q.ready else Kit.RED)
			O.title(self, Vector2(c, r.position.y + 62), "Player %d" % (i + 1), 38, Kit.PAPER, 1)
			var bob := 3.0 * sin(Time.get_ticks_msec() * 0.003 + i)
			Descent.portrait(self, Vector2(c, r.position.y + 158 + bob), 66, q.hero, i)
			O.title(self, Vector2(c, r.position.y + 276), O.nice(Heroes.LIST[q.hero].name), 42, Kit.PAPER, 1)
			O.body(self, Vector2(c, r.position.y + 310), "carries", 19, DIM, 1)
			O.body(self, Vector2(c, r.position.y + 334), O.nice(Heroes.LIST[q.hero].item), 23, SOFT, 1)
			O.body(self, Vector2(c, r.position.y + 358), Items.LIST[Heroes.LIST[q.hero].item][1], 18, DIM, 1)
			if q.ready:
				O.title(self, Vector2(c, r.end.y - 40), "Ready", 42, Kit.RED, 1)
			else:
				O.body(self, Vector2(c, r.end.y - 42), ("A" if q.device >= 0 else ("Space" if q.device == -1 else "Num 0")) + " when ready", 23, Kit.PAPER, 1)
				for s in [-1.0, 1.0]:
					var g := Vector2(c + s * 98, r.position.y + 158)
					draw_colored_polygon(PackedVector2Array([g + Vector2(-s * 7, -13), g + Vector2(-s * 7, 13), g + Vector2(s * 9, 0)]), Kit.RED)
		else:
			O.frame(self, r, Color(Kit.INK, 0.72), DIM)
			O.title(self, Vector2(c, r.position.y + 62), "Player %d" % (i + 1), 38, DIM, 1)
			draw_arc(Vector2(c, r.position.y + 158), 66, 0, TAU, 28, DIM, 2)
			O.drop(self, Vector2(c, r.position.y + 164), 18, Color("3a383a"))
			var k: int = i - game.seats.size()
			var s := ""
			if k < free.size():
				s = "Controller %d: press A" % (free[k] + 1)
			elif keys:
				s = "Keyboard: press Space"
			else:
				s = "Number pad: press 0"
			O.body(self, Vector2(c, r.position.y + 276), s, 23, SOFT, 1)
	var line := "No controllers found. Plug one in any time" if pads.is_empty() else "%d controller%s connected" % [pads.size(), "" if pads.size() == 1 else "s"]
	O.body(self, Vector2(w / 2, h - 84), line, 22, SOFT, 1, Kit.INK)
	O.button(self, Vector2(w / 2 - 260, h - 42), "A", "Join, then ready", Kit.PAPER, Kit.INK)
	O.button(self, Vector2(w / 2 + 20, h - 42), "B", "Back", Kit.PAPER, Kit.INK)
	O.body(self, Vector2(w / 2 + 140, h - 34), "left and right: choose", 23, Kit.PAPER)
