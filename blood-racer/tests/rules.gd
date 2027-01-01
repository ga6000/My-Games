extends Node
# Rule checks through real controller events: solo start, buy, chest, double jump, late join, slash, falls, keyboard.
var g: Node
var bad := 0
func ok(n: String, c: bool) -> void:
	print(("PASS " if c else "FAIL ") + n)
	if not c: bad += 1
func btn(d: int, b: int, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = d; e.button_index = b; e.pressed = on
	Input.parse_input_event(e)
func wait(n: int) -> void:
	for i in n: await get_tree().physics_frame
func tap(d: int, b: int, hold := 4) -> void:
	btn(d, b, true); await wait(hold); btn(d, b, false); await wait(4)
# Returns [health on landing, died, saved]
func drop(a: Node3D, c: Vector3, h: float, how: String) -> Array:
	await wait(60)
	a.state = "run"; a.health = 5.0; a.hurt_t = 0.0; a.saves = 0
	a.global_position = c + Vector3(0, h, 0); a.velocity = Vector3.ZERO; a.fall_from = c.y + h; a.drop_from = c.y + h; a.air_dashes = 1
	a.slam = 0.0; a.dash_cd = 0.0; a.finished = 0.0
	a.reset_physics_interpolation()
	var did := false
	for i in 300:
		await wait(1)
		if a.global_position.y - c.y < 9.0 and not did:
			did = true
			if how == "dash": tap(0, JOY_BUTTON_B)
			if how == "slam": tap(0, JOY_BUTTON_X)
		if a.state == "dead": return [0.0, 1, 0]
		if a.state == "saved": return [a.health, 0, 1]
		if a.is_on_floor() and i > 5: return [a.health, 0, 0]
	return [a.health, 0, 0]

func stick(ax: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0; e.axis = ax; e.axis_value = v
	Input.parse_input_event(e)

func look(a: Node3D) -> void:
	a.spawn_on(0); await wait(10)
	var y0: float = a.yaw
	stick(JOY_AXIS_RIGHT_X, 1.0); await wait(30); stick(JOY_AXIS_RIGHT_X, 0.0); await wait(2)
	var y1: float = a.yaw
	ok("right stick turns the view (%.2f rad in half a second)" % (y0 - y1), y0 - y1 > 1.2 and y0 - y1 < 2.4)
	await wait(60)
	ok("the view stays where it was put", absf(a.yaw - y1) < 0.001)
	var p0: Vector3 = a.global_position
	var far := 0.0
	stick(JOY_AXIS_LEFT_Y, -1.0)
	for i in 14:
		await wait(1); g._process(0.0)
		far = maxf(far, absf(g.views[0].cam.global_position.distance_to(a.get_global_transform_interpolated().origin + Vector3(0, 1.55, 0)) - g.CAM_DIST))
	stick(JOY_AXIS_LEFT_Y, 0.0)
	var went: Vector3 = (a.global_position - p0).normalized()
	ok("stick up runs where the camera looks", went.dot(Vector3(-sin(y1), 0, -cos(y1))) > 0.97)
	ok("the camera does not trail (%.3f m off)" % far, far < 0.05)
	await tap(0, JOY_BUTTON_RIGHT_STICK)
	var d: Vector3 = g.track.spine[a.next_i].p - a.global_position
	ok("clicking the stick faces the next landing", absf(angle_difference(a.yaw, atan2(-d.x, -d.z))) < 0.1)

func ledge(a: Node3D) -> void:
	# Hang just below the second slab, hold towards it, and expect to end up standing on it.
	var s: Dictionary = g.track.spine[2]
	var f := Basis(Vector3.UP, s.yaw) * Vector3(0, 0, 1)
	a.spawn_at(s.p + f * 3.1 + Vector3(0, -0.2, 0)); a.yaw = atan2(f.x, f.z); a.velocity = Vector3(0, -2, 0)
	stick(JOY_AXIS_LEFT_Y, -1.0); await wait(36); stick(JOY_AXIS_LEFT_Y, 0.0); await wait(20)
	ok("a jump that falls a little short hauls up the ledge", a.is_on_floor() and absf(a.global_position.y - s.p.y) < 0.2)

func _ready() -> void:
	g = get_parent()
	await wait(5)
	await tap(0, JOY_BUTTON_A)
	ok("pad 1 joins, one full-width view", g.players.size() == 1 and not g.views[1].box.visible)
	var a: Node3D = g.players[0]
	await wait(190)
	ok("countdown ends", g.racing)
	var y := a.global_position.y
	btn(0, JOY_BUTTON_A, true); var top := y
	for i in 40: await wait(1); top = maxf(top, a.global_position.y)
	btn(0, JOY_BUTTON_A, false); await wait(20)
	var full := top - y; top = y
	btn(0, JOY_BUTTON_A, true); await wait(3); btn(0, JOY_BUTTON_A, false)
	for i in 40: await wait(1); top = maxf(top, a.global_position.y)
	print("jump heights: held %.2f, tapped %.2f" % [full, top - y])
	ok("tap jump is lower than held jump", top - y < full * 0.7)
	await look(a)
	await ledge(a)
	a.items.clear()
	if g.track.altars.size() > 0:
		a.spawn_at(g.track.altars[0] - (g.track.altars[0] * Vector3(1, 0, 1)).normalized() * 1.8); await wait(10)
		await tap(0, JOY_BUTTON_Y)
		ok("altar refuses without blood", a.items.is_empty() and a.blood == 0)
		a.blood = 12
		await tap(0, JOY_BUTTON_Y)
		ok("altar sells for 10 blood", a.items.size() == 1 and a.blood == 2)
	if g.track.chests.size() > 0:
		a.spawn_at(g.track.chests[0].p + Vector3(0, 0, 1.4)); await wait(10)
		var had: int = a.items.size()
		await tap(0, JOY_BUTTON_Y)
		ok("chest gives an item", a.items.size() == had + 1 and g.track.chests[0].open)
	# Fall rules, measured above the hive arena.
	var nest: Dictionary = g.track.swarm.nests.reduce(func(m, n): return n if m == null or n.r > m.r else m, null)
	a.items.clear(); a.max_health = 5.0
	var res: Array = await drop(a, nest.c, 14.0, "")
	ok("14 m is free", res[0] > 4.4 and res[1] == 0)
	res = await drop(a, nest.c, 24.0, "")
	ok("24 m hurts but does not kill (%.1f left)" % res[0], res[0] > 0.5 and res[0] < 4.0 and res[1] == 0)
	res = await drop(a, nest.c, 24.0, "dash")
	ok("a dash cancels the same fall (%.1f left)" % res[0], res[0] > 4.0)
	res = await drop(a, nest.c, 38.0, "")
	await wait(3)
	ok("38 m kills, and the racer is hidden", res[1] == 1 and not a.rig.visible)
	await wait(60)
	ok("respawns with full hearts", a.health == a.max_health and a.rig.visible)
	a.items = ["SLAM"] as Array[String]
	res = await drop(a, nest.c, 38.0, "slam")
	ok("slam into the hive saves the same fall (%.1f hearts back)" % a.health, res[2] == 1 and res[1] == 0)
	a.items = ["SLAM"] as Array[String]
	res = await drop(a, g.track.spine[-1].p * Vector3(1.5, 1, 1.5), 38.0, "slam")
	ok("slam onto bare stone does not save", res[1] == 1 and res[2] == 0)
	await wait(60)
	a.items = ["DOUBLE JUMP"] as Array[String]
	a.spawn_at(g.track.spine[0].p); await wait(10)
	y = a.global_position.y
	await tap(0, JOY_BUTTON_A, 22); btn(0, JOY_BUTTON_A, true); top = y
	for i in 40: await wait(1); top = maxf(top, a.global_position.y)
	btn(0, JOY_BUTTON_A, false)
	ok("double jump goes higher (%.1f)" % (top - y), top - y > full * 1.4)
	a.safe_i = 3; a.spawn_on(3); await wait(20)
	await tap(1, JOY_BUTTON_START)
	ok("pad 2 drops in mid-run beside player 1", g.players.size() == 2 and g.views[1].box.visible and g.players[1].global_position.distance_to(a.global_position) < 5)
	var b: Node3D = g.players[1]
	b.blood = 10; b.global_position = a.global_position - Vector3(sin(a.facing), 0, cos(a.facing)) * 1.6; b.hurt_t = 0.0; await wait(2)
	await tap(0, JOY_BUTTON_X)
	ok("slash spills the rival's blood", b.blood < 10)
	b.blood = 10; b.drop_from = b.global_position.y; b.global_position += Vector3(0, -49, 0)
	await wait(260)
	ok("falling past everything costs 30%% and respawns (%d left)" % b.blood, b.blood <= 7 and b.state == "run" and b.is_on_floor())
	var e := InputEventKey.new(); e.physical_keycode = KEY_SPACE; e.pressed = true
	Input.parse_input_event(e); await wait(3)
	ok("no third player", g.players.size() == 2)
	print("RULES %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(bad)
