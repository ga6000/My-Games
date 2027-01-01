extends Control
# Title, map select, options, pairings and pause. Any controller or the keyboard drives it; the mouse can click too.
const Kit := preload("res://scripts/kit.gd")
const Items := preload("res://scripts/items.gd")
const Maps := preload("res://scripts/maps.gd")
const RED := Color("ff2440")
const GOLD := Color("ffd35c")
const INK := Color(0.07, 0.05, 0.11, 0.86)

var game: Node
var screen := "title"     # title, maps, options, pairs, pause, none
var back_to := "title"
var at := 0
var held := Vector2.ZERO
var repeat := 0.0
var hits: Array[Rect2] = []   # clickable rows of the current screen
var slide := 0.0

const OPTIONS := [
	["master", "VOLUME", 0, 10], ["music", "MUSIC", 0, 10], ["effects", "EFFECTS", 0, 10],
	["turn1", "TURN SPEED, PLAYER 1", 3, 25], ["turn2", "TURN SPEED, PLAYER 2", 3, 25], ["mouse", "MOUSE SPEED", 2, 30],
	["invert", "INVERT LOOK", 0, 1], ["assist", "EASE VIEW WHEN RUNNING SIDEWAYS", 0, 1], ["rumble", "RUMBLE", 0, 1],
	["pixel", "PICTURE", 0, 4], ["cap", "FRAME RATE", 0, 2], ["full", "FULL SCREEN", 0, 1], ["fps", "SHOW FRAME RATE", 0, 1]]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func rows() -> int:
	match screen:
		"title", "pause": return 4
		"maps": return Maps.LIST.size()
		"options": return OPTIONS.size()
	return 1

func open(s: String, row := 0) -> void:
	if screen == "options":
		game.store.save()
	screen = s
	at = row
	slide = 0.0
	hits.clear()

func _process(dt: float) -> void:
	if game.phase == "menu" and screen == "none":
		open("title")
	slide = minf(slide + dt * 5.0, 1.0)
	# The stick and d-pad repeat while held.
	if screen != "none":
		var v := Vector2.ZERO
		for d in 8:
			v += Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
			v.x += float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT))
			v.y += float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP))
		v.x += float(Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A))
		v.y += float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W))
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

func _move(x: int, y: int) -> void:
	if screen == "maps":
		y = x if x != 0 else y
		x = 0
	if y != 0:
		at = posmod(at + y, rows())
		game.audio.play("tick")
		if screen == "maps":
			game.map_i = at
			game.new_stage()
	elif x != 0 and screen == "options":
		_change(x)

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
	var who := -9
	if e is InputEventJoypadButton and e.pressed:
		who = e.device
		ok = e.button_index == JOY_BUTTON_A
		back = e.button_index == JOY_BUTTON_B
		start = e.button_index == JOY_BUTTON_START
	elif e is InputEventKey and e.pressed and not e.echo:
		who = -2 if e.physical_keycode == KEY_KP_0 else -1
		ok = e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_0, KEY_KP_ENTER]
		back = e.physical_keycode in [KEY_ESCAPE, KEY_BACKSPACE]
		start = e.physical_keycode == KEY_ESCAPE
	elif e is InputEventMouse and screen != "none":
		for i in hits.size():
			if hits[i].has_point(e.position):
				if at != i:
					at = i
					if screen == "maps":
						game.map_i = i
						game.new_stage()
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					if screen == "options" and e.position.x < hits[i].get_center().x + hits[i].size.x * 0.2:
						_change(-1)
					elif screen == "options":
						_change(1)
					else:
						ok = true
						who = -1
	if not (ok or back or start):
		return
	if screen == "none":
		if game.phase == "over" and game.phase_t > 1.0:
			get_viewport().set_input_as_handled()
			if ok:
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
	if start and screen != "title" and screen != "maps":
		back = not ok
	elif start:
		ok = not back
	if back:
		game.audio.play("tick", 0.7)
		match screen:
			"maps", "pairs": open("title")
			"options": open(back_to, 1 if back_to == "title" else 2)
			"pause": _resume()
		return
	game.audio.play("go", 1.0, 0.6)
	match screen:
		"title":
			match at:
				0: open("maps", game.map_i)
				1:
					back_to = "title"
					open("options")
				2: open("pairs")
				3: get_tree().quit()
		"maps":
			open("none")
			game.map_i = clampi(game.map_i, 0, Maps.LIST.size() - 1)
			game.start_run(who)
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

static func medal(t: float) -> int:
	for i in 3:
		if t <= Maps.MEDALS[i]:
			return i
	return 3

const MEDAL_NAMES := ["GOLD", "SILVER", "BRONZE", ""]
const MEDAL_COLS := [Color("ffd35c"), Color("c6cbd8"), Color("c98a5a"), Color("8d8296")]

func text(p: Vector2, s: String, size_: int, c: Color, align := 0) -> void:
	game.hud.text_on(self, p, s, size_, c, align)

func _list(names: Array, x: float, y: float, gap: float, fs: int) -> void:
	hits.clear()
	for i in names.size():
		var on := i == at
		var r := Rect2(x - 230, y + i * gap - fs - 12, 460, gap - 6)
		hits.append(r)
		if on:
			draw_rect(r, INK)
			draw_rect(Rect2(r.position, Vector2(8, r.size.y)), RED)
		text(Vector2(x, y + i * gap), names[i], fs, GOLD if on else Kit.BONE, 1)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var x := w / 2
	match screen:
		"title":
			text(Vector2(x, h * 0.3), "BLOOD RACER", 56, RED, 1)
			_list(["PLAY", "OPTIONS", "PAIRINGS  %d OF %d" % [Items.PAIRS.keys().filter(func(p): return game.store.found(p)).size(), Items.PAIRS.size()], "QUIT"], x, h * 0.5, 50, 20)
			draw_rect(Rect2(0, h - 122, w, 100), INK)
			text(Vector2(x, h - 94), "LEFT STICK RUN   RIGHT STICK LOOK   A JUMP   X STRIKE   B DASH   LB SLAM   Y USE", 11, Kit.BONE, 1)
			text(Vector2(x, h - 68), "KEYBOARD   WASD AND MOUSE   SPACE JUMP   F STRIKE   SHIFT DASH   C SLAM   E USE", 9, Color("b9adc4"), 1)
			text(Vector2(x, h - 40), "STRIKE A BAT TO BE PULLED TO IT.   FALL THROUGH GOLD RINGS.   ONLY THE GROUND HURTS.", 11, GOLD, 1)
		"maps":
			text(Vector2(x, 84), "CHOOSE A WELL", 28, RED, 1)
			hits.clear()
			var n := Maps.LIST.size()
			var cw := minf((w - 80) / n, 232)
			for i in n:
				var m: Dictionary = Maps.LIST[i]
				var on := i == at
				var r := Rect2(x - cw * n / 2 + i * cw + 6, h * 0.5 - (12 if on else 0), cw - 12, 190)
				hits.append(r)
				draw_rect(r, INK)
				draw_rect(Rect2(r.position, Vector2(r.size.x, 46)), Color(m.cols[0]))
				draw_rect(Rect2(r.position + Vector2(0, 46), Vector2(r.size.x, 12)), Color(m.cols[4]))
				draw_rect(Rect2(r.position + Vector2(0, 58), Vector2(r.size.x, 6)), Color(m.cols[6]))
				draw_rect(r, GOLD if on else Color("2a2438"), false, 5 if on else 2)
				var words: PackedStringArray = m.name.trim_prefix("THE ").split(" ")
				for j in words.size():
					text(Vector2(r.get_center().x, r.position.y + 92 + j * 20), words[j], 13, GOLD if on else Kit.BONE, 1)
				var b: float = game.store.best(m.name)
				text(Vector2(r.get_center().x, r.position.y + 148), clock(b) if b > 0.0 else "--", 15, MEDAL_COLS[medal(b)] if b > 0.0 else Color("8d8296"), 1)
				if b > 0.0:
					text(Vector2(r.get_center().x, r.position.y + 172), MEDAL_NAMES[medal(b)], 10, MEDAL_COLS[medal(b)], 1)
			var m: Dictionary = Maps.LIST[at]
			draw_rect(Rect2(0, h * 0.5 + 204, w, h * 0.5 - 204), INK)
			text(Vector2(x, h * 0.5 + 232), m.line.to_upper(), 13, Kit.BONE, 1)
			text(Vector2(x, h - 72), "GOLD %s    SILVER %s    BRONZE %s" % [clock(Maps.MEDALS[0]), clock(Maps.MEDALS[1]), clock(Maps.MEDALS[2])], 11, GOLD, 1)
			text(Vector2(x, h - 42), "A  DROP IN      B  BACK      PLAYER 2 PRESSES A ONCE THE RUN STARTS", 11, Kit.BONE, 1)
		"options":
			draw_rect(Rect2(x - 440, 40, 880, h - 80), INK)
			text(Vector2(x, 88), "OPTIONS", 28, RED, 1)
			hits.clear()
			var gap := minf((h - 200) / OPTIONS.size(), 42)
			for i in OPTIONS.size():
				var o: Array = OPTIONS[i]
				var v: int = game.store.get_i(o[0])
				var y := 136 + i * gap
				var on := i == at
				hits.append(Rect2(x - 420, y - 22, 840, gap - 2))
				if on:
					draw_rect(hits[i], Color("2a2438"))
				text(Vector2(x - 400, y), o[1], 13, GOLD if on else Kit.BONE)
				if o[3] >= 10:
					var bar := Rect2(x + 130, y - 14, 180, 14)
					draw_rect(bar, Color("120d1c"))
					draw_rect(Rect2(bar.position, Vector2(bar.size.x * (v - o[2]) / float(o[3] - o[2]), 14)), RED if on else Color("8d8296"))
					text(Vector2(x + 330, y), str(v) if o[3] == 10 else "%.1f" % (v / 10.0), 12, Kit.BONE)
				else:
					var s: String = {"pixel": ["AUTO", "SHARP", "CHUNKY", "CHUNKIER", "BLOCKS"], "cap": ["SCREEN", "120", "NO LIMIT"]}.get(o[0], ["OFF", "ON"])[v]
					text(Vector2(x + 220, y), "<  %s  >" % s, 12, GOLD if on else Kit.BONE, 1)
			text(Vector2(x, h - 58), "LEFT AND RIGHT TO CHANGE      B  BACK", 11, Kit.BONE, 1)
		"pairs":
			draw_rect(Rect2(x - 470, 40, 940, h - 80), INK)
			text(Vector2(x, 88), "PAIRINGS", 28, Items.PAIR_COLOR, 1)
			text(Vector2(x, 116), "TWO ITEMS THAT GO FURTHER TOGETHER. FIND THEM IN A RUN.", 10, Kit.BONE, 1)
			var i := 0
			for p in Items.PAIRS:
				var q: Array = Items.PAIRS[p]
				var y := 156 + i * 48.0
				var f: bool = game.store.found(p)
				text(Vector2(x - 440, y), p if f else "? ? ?", 15, Items.PAIR_COLOR if f else Color("6a5f8f"))
				text(Vector2(x - 190, y - 4), "%s + %s" % [q[0], q[1]] if f else "not found yet", 10, Kit.BONE if f else Color("6a5f8f"))
				text(Vector2(x - 190, y + 14), q[2] if f else "", 9, GOLD)
				i += 1
			text(Vector2(x, h - 58), "B  BACK", 11, Kit.BONE, 1)
		"pause":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.09, 0.6))
			text(Vector2(x, h * 0.3), "PAUSED", 40, RED, 1)
			_list(["RESUME", "RESTART RUN", "OPTIONS", "LEAVE"], x, h * 0.45, 50, 18)
