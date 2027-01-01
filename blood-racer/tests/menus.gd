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
func btn(b: int) -> void:
	for on in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0; e.button_index = b; e.pressed = on
		Input.parse_input_event(e)
		await frames(4)
func key(k: int) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k; e.keycode = k; e.pressed = on
		Input.parse_input_event(e)
		await frames(4)
func stick(a: int, v: float) -> void:
	for x in [v, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.device = 0; e.axis = a; e.axis_value = x
		Input.parse_input_event(e)
		await frames(4)
func _ready() -> void:
	g = get_parent()
	g.store.cfg.clear()
	for k in ["master", "turn1", "invert"]: g.store.set_i(k, g.store.DEFAULTS[k])
	g.store.set_i("full", 0)
	g.store.cfg.set_value("best", "THE WELL", 101.3); g.store.cfg.set_value("best", "THE GULLET", 84.2)
	g.store.cfg.set_value("pairings", "PINBALL", true); g.store.cfg.set_value("pairings", "DRILL", true)
	await frames(8)
	ok("starts on the title", g.menu.screen == "title" and g.phase == "menu")
	await snap("1title")
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	await btn(JOY_BUTTON_A)
	ok("stick and A open options", g.menu.screen == "options")
	await btn(JOY_BUTTON_DPAD_LEFT)
	ok("d-pad left turns the volume down", g.store.get_i("master") == 7)
	for i in 3: await btn(JOY_BUTTON_DPAD_DOWN)
	for i in 5: await stick(JOY_AXIS_LEFT_X, 1.0)
	ok("turn speed goes up (%d)" % g.store.get_i("turn1"), g.store.get_i("turn1") == 15)
	await snap("2options")
	await btn(JOY_BUTTON_B)
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	await btn(JOY_BUTTON_A)
	ok("pairings list opens", g.menu.screen == "pairs")
	await snap("3pairs")
	await btn(JOY_BUTTON_B)
	g.menu.at = 0
	await btn(JOY_BUTTON_A)
	for i in 5:
		ok("map %d is %s" % [i, g.Maps.LIST[g.map_i].name], g.map_i == i)
		await frames(4)
		await snap("4map%d" % i)
		if i < 4: await stick(JOY_AXIS_LEFT_X, 1.0)
	await btn(JOY_BUTTON_A)
	ok("A starts the run with that controller", g.phase == "race" and g.players.size() == 1 and g.players[0].device == 0)
	var s := {n = false}
	while not g.racing: await frames(1)
	var y0: float = g.players[0].yaw
	var e := InputEventJoypadMotion.new()
	e.device = 0; e.axis = JOY_AXIS_RIGHT_X; e.axis_value = 1.0
	Input.parse_input_event(e)
	await frames(30)
	ok("turn speed 1.5 turns half as fast again (%.2f rad in half a second)" % (y0 - g.players[0].yaw), y0 - g.players[0].yaw > 2.3)
	e = e.duplicate(); e.axis_value = 0.0; Input.parse_input_event(e)
	var t: float = g.time
	await btn(JOY_BUTTON_START)
	ok("Start pauses", get_tree().paused and g.menu.screen == "pause")
	await snap("5pause")
	t = g.time
	await frames(20)
	ok("the clock stops while paused", g.time == t)
	await btn(JOY_BUTTON_START)
	ok("Start again resumes", not get_tree().paused and g.menu.screen == "none")
	g.players[0].total = 50.0; g.stage = 3; g.time = 20.0; g.players[0].finished = 20.0; g.players[0].give("BAT WINGS"); g.players[0].give("SPRING TENDON")
	g._stage_over()
	ok("a finished run saves its time", absf(g.store.best("THE SHIFTING WELL") - 70.0) < 0.1 and g.record)
	await frames(4)
	await snap("6over")
	await frames(70)
	await btn(JOY_BUTTON_B)
	ok("B goes back to the maps", g.phase == "menu" and g.menu.screen == "maps" and g.players.is_empty())
	await key(KEY_ENTER)
	ok("Enter starts it on the keyboard", g.players.size() == 1 and g.players[0].device == -1)
	await key(KEY_ESCAPE)
	ok("Esc pauses", g.menu.screen == "pause")
	await key(KEY_S); await key(KEY_ENTER)
	ok("restart run", g.phase == "race" and g.stage == 1 and not get_tree().paused)
	print("MENUS %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(bad)
