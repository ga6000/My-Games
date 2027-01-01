extends Node
# Walks the menus with a controller and the keyboard, saving pictures. --dir=folder
var g: Node
var bad := 0
func ok(n: String, c: bool) -> void:
	print(("PASS " if c else "FAIL ") + n)
	if not c: bad += 1
func snap(n: String) -> void:
	if not g.args.has("dir"): return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [g.args.dir, n])
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func btn(b: int, d := 0) -> void:
	for on in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = d; e.button_index = b; e.pressed = on
		Input.parse_input_event(e)
		await frames(4)
func key(k: int) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k; e.keycode = k; e.pressed = on
		Input.parse_input_event(e)
		await frames(4)
func stick(a: int, v: float, d := 0) -> void:
	for x in [v, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.device = d; e.axis = a; e.axis_value = x
		Input.parse_input_event(e)
		await frames(4)
func _ready() -> void:
	g = get_parent()
	g.store.set_i("full", 0)
	g.store.cfg.set_value("pairings", "PINBALL", true); g.store.cfg.set_value("pairings", "DRILL", true)
	await frames(8)
	ok("starts on the title", g.menu.screen == "title" and g.phase == "menu")
	await snap("1title")
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	await btn(JOY_BUTTON_A)
	ok("stick and A open options", g.menu.screen == "options")
	await btn(JOY_BUTTON_DPAD_LEFT)
	ok("d-pad left turns the volume down", g.store.get_i("master") == g.store.DEFAULTS.master - 1)
	for i in 3: await btn(JOY_BUTTON_DPAD_DOWN)
	var was: int = g.store.get_i("turn1")
	for i in 5: await stick(JOY_AXIS_LEFT_X, 1.0)
	ok("turn speed goes up", g.store.get_i("turn1") == was + 5)
	await snap("2options")
	await btn(JOY_BUTTON_B)
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	await btn(JOY_BUTTON_A)
	ok("pairings list opens", g.menu.screen == "pairs")
	await snap("3pairs")
	await btn(JOY_BUTTON_B)
	g.menu.at = 0
	await btn(JOY_BUTTON_A)
	ok("the story comes first, once", g.menu.screen == "story")
	for i in 3:
		await snap("4story%d" % i)
		await btn(JOY_BUTTON_A)
	ok("then who is playing", g.menu.screen == "join" and g.menu.places() == 2)
	await btn(JOY_BUTTON_A)
	for d in [1, 2, 3]: await btn(JOY_BUTTON_A, d)
	ok("four controllers take four seats", g.seats.size() == 4 and g.menu.places() == 4)
	ok("four different racers", range(4).all(func(h): return g.seats.any(func(q): return q.hero == h)))
	await btn(JOY_BUTTON_A, 2)
	await snap("5join")
	await key(KEY_SPACE)
	ok("no fifth seat", g.seats.size() == 4)
	await btn(JOY_BUTTON_B, 3)
	await stick(JOY_AXIS_LEFT_X, 1.0, 1)
	ok("player 2 picks the free racer (%d)" % g.seats[1].hero, g.seats.size() == 3 and g.seats[1].hero == 3)
	g.menu._plugged(2, false)
	ok("pulling a controller frees its seat", g.seats.size() == 2)
	await btn(JOY_BUTTON_A); await btn(JOY_BUTTON_A, 1)
	ok("all ready opens the levels", g.menu.screen == "maps")
	await stick(JOY_AXIS_LEFT_X, 1.0)
	await btn(JOY_BUTTON_A)
	ok("level 2 is locked", g.menu.screen == "maps" and g.phase == "menu")
	await frames(30)
	await snap("6maps")
	await stick(JOY_AXIS_LEFT_X, -1.0)
	g.args.teach = "1"
	await btn(JOY_BUTTON_A)
	ok("first run starts with the first steps, two players", g.phase == "race" and g.players.size() == 2 and g.lesson == "starter")
	await frames(3)
	g._lesson_over()
	ok("then the dash lesson", g.lesson == "dash")
	g._lesson_over()
	ok("then the level itself", g.lesson == "" and g.stage == 1)
	while not g.racing: await frames(1)
	await btn(JOY_BUTTON_START)
	ok("Start pauses", get_tree().paused and g.menu.screen == "pause")
	await snap("7pause")
	var t: float = g.time
	await frames(20)
	ok("the clock stops while paused", g.time == t)
	await btn(JOY_BUTTON_START)
	ok("Start again resumes", not get_tree().paused and g.menu.screen == "none")
	# Two stages done, the third ends now: 200 seconds for player 1, much slower for player 2.
	g.stage = 3; g.time = 20.0
	g.players[0].total = 180.0; g.players[0].finished = 20.0
	g.players[1].total = 480.0; g.players[1].finished = 20.0
	g._stage_over()
	ok("200 seconds earns three stars, 500 earns one", g.players[0].stars == 3 and g.players[1].stars == 1)
	ok("the time is saved", absf(g.store.best("The White Stair") - 200.0) < 0.1 and g.record)
	ok("three stars open level 2", g.open_levels() == 2)
	await frames(110)
	await snap("8over")
	await btn(JOY_BUTTON_B)
	ok("B goes back to the levels", g.phase == "menu" and g.menu.screen == "maps" and g.players.is_empty())
	await btn(JOY_BUTTON_X)
	ok("X practises the learnt move", g.lesson == "dash" and g.practice)
	g._lesson_over()
	ok("and comes back", g.menu.screen == "maps" and not g.practice)
	await btn(JOY_BUTTON_A)
	ok("no lessons the second time", g.lesson == "" and g.phase == "race")
	await key(KEY_ESCAPE)
	ok("Esc does nothing when nobody is on the keyboard", g.menu.screen == "none")
	g.to_menu(); g.menu.open("join"); g.seats.clear()
	await key(KEY_SPACE); await key(KEY_SPACE)
	ok("the keyboard can play alone", g.menu.screen == "maps" and g.seats.size() == 1)
	await key(KEY_ENTER)
	ok("Enter starts it", g.players.size() == 1 and g.players[0].device == -1)
	for on in [true, false]:
		for k in [KEY_D, KEY_L]:
			var e := InputEventKey.new()
			e.physical_keycode = k; e.pressed = on
			Input.parse_input_event(e)
		await frames(4)
	ok("D and L together open the developer panel", g.dev.visible)
	await frames(30)
	await snap("9dev")
	var b: int = g.players[0].blood
	await key(KEY_3)
	ok("its keys work", g.players[0].blood == b + 50)
	await key(KEY_ESCAPE)
	ok("Esc pauses", g.menu.screen == "pause")
	await key(KEY_S); await key(KEY_ENTER)
	ok("begin again", g.phase == "race" and g.stage == 1 and not get_tree().paused)
	print("MENUS %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(bad)
