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
	a.state = "run"; a.health = 5.0; a.drop_from = c.y + h; a.prev_y = c.y + h; a.cling = 0.0; a.hurt_t = 0.0; a.saves = 0
	a.global_position = c + Vector3(0, h, 0); a.velocity = Vector3.ZERO; a.fall_from = c.y + h; a.drop_from = c.y + h; a.air_dashes = 1
	a.slam = 0.0; a.dash_cd = 0.0; a.finished = 0.0
	a.reset_physics_interpolation()
	var did := false
	for i in 300:
		await wait(1)
		if a.global_position.y - c.y < (5.5 if how == "late" else 9.0) and not did:
			did = true
			if how in ["dash", "late"]: tap(0, JOY_BUTTON_B)
			if how == "slam": tap(0, JOY_BUTTON_LEFT_SHOULDER)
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

func put(a: Node3D, p: Vector3) -> void:
	a.spawn_at(p); a.state = "run"; a.hurt_t = 0.0; a.slash_cd = 0.0; a.dash_cd = 0.0; a.cling = 0.0; a.flow = 0; a.health = a.max_health; a.lock = null

func near_foe(kind: String) -> Node3D:
	for f in g.track.foes:
		if f.kind == kind and f.alive: return f
	return null

func strikes(a: Node3D) -> void:
	var bat := near_foe("bat")
	put(a, bat.home + Vector3(0, 1, 0) - bat.home * Vector3(1, 0, 1) * 8.0 / 15.0)
	a.face_next()
	var d: Vector3 = bat.home - a.global_position
	a.yaw = atan2(-d.x, -d.z); a.velocity.y = 4.0; a.air_dashes = 0
	await wait(4)
	ok("a bat in front gets the reticle", a.lock != null and a.lock.hook)
	var hp: float = a.health
	await tap(0, JOY_BUTTON_X, 2)
	var t := 0
	while a.state == "zip" and t < 60: await wait(1); t += 1
	ok("the swing flies to it and pops it", a.flow >= 1 and t < 40)
	ok("and throws the racer on, with dashes back (%.1f m/s)" % Vector2(a.velocity.x, a.velocity.z).length(), Vector2(a.velocity.x, a.velocity.z).length() > 9.0 and a.air_dashes >= 1 and a.velocity.y > 2.0)
	await wait(400)
	ok("the bat grows back", bat.alive)

func foes(a: Node3D) -> void:
	for kind in ["tick", "puffer", "arm", "gazer"]:
		var f := near_foe(kind)
		if f == null: ok("there is a " + kind, false); continue
		var moved := false
		var side := f.global_transform.basis.x
		put(a, f.home + (Vector3(1.3, 0, 0) if kind != "arm" else side * 3.0) + (Vector3(0, 0, 5) if kind == "gazer" else Vector3.ZERO))
		for i in 360:
			if kind == "gazer": a.velocity = Vector3.ZERO; a.global_position = f.home + Vector3(0, -1, 5); a.fall_from = a.global_position.y; a.drop_from = a.fall_from; a.slash_t = 0.0
			await wait(1)
			if a.hurt_t > 0.0: moved = true; break
			if kind == "tick" or kind == "puffer": a.global_position = f.global_position + Vector3(1.0, 0.05, 0); a.velocity = Vector3.ZERO; a.fall_from = a.global_position.y
		ok("%s shoves, and takes no hearts" % kind, moved and a.health == a.max_health)
	var p := near_foe("puffer")
	put(a, p.home + Vector3(0, 5, 0)); a.fall_from = a.global_position.y
	var up := false
	for i in 90: await wait(1); up = up or a.velocity.y > 12.0
	ok("landing on a puffer bounces high", up)
	var nest: Dictionary = g.track.swarm.nests[0]
	put(a, nest.c + Vector3(1, 0, 1))
	var sp: float = a.top_speed()
	for i in 240: await wait(1); a.hurt_t = 0.0
	ok("squirmers hang on and slow you, hearts untouched (%.0f%%)" % (100.0 * a.top_speed() / sp), a.cling >= 2.0 and a.health == a.max_health)
	await tap(0, JOY_BUTTON_B); await wait(2)
	ok("a dash shakes them off", a.cling < 2.0)
	# Rings.
	var l: Dictionary = g.track.lines[0]
	put(a, l.rings[0] + Vector3(0, 3, 0)); a.fall_from = a.global_position.y + 30.0; a.drop_from = a.fall_from
	for i in 60:
		await wait(1)
		if a.global_position.y < l.rings[0].y - 0.5: break
	ok("a gold ring cancels the fall so far", a.fall_from < l.rings[0].y + 1.0 and a.flow >= 1)

func moves(a: Node3D) -> void:
	a.items.clear(); a.pairs.clear()
	var c: Vector3 = g.track.spine[0].p
	put(a, c); await wait(20)
	var y := a.global_position.y
	var top := y
	tap(0, JOY_BUTTON_B)
	await wait(12)
	tap(0, JOY_BUTTON_B)
	for i in 50: await wait(1); top = maxf(top, a.global_position.y)
	ok("dash, dash swirls up %.1f m, past a %.1f m ledge" % [top - y, 4.6], top - y > 4.7)
	var q: Dictionary = g.track.poles[0]
	put(a, Vector3(q.x, q.top - 4.0, q.z)); a.velocity.y = -2.0
	await wait(20)
	ok("a hanging chain is caught in passing", a.state == "pole")
	stick(JOY_AXIS_LEFT_Y, -1.0)
	for i in 200:
		await wait(1)
		if a.state == "hang": break
	ok("its hoop holds you, even with the stick pushed", a.state == "hang")
	stick(JOY_AXIS_LEFT_Y, 0.0); await wait(90)
	ok("for as long as you like", a.state == "hang")
	stick(JOY_AXIS_LEFT_Y, -1.0); await wait(6)
	var v := Vector3(a.velocity.x, 0, a.velocity.z).normalized()
	ok("a push lets go that way", a.state == "run" and v.dot(Vector3(-sin(a.yaw), 0, -cos(a.yaw))) > 0.9)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	put(a, Vector3(q.x, q.low + 1.0, q.z)); a.velocity.y = -2.0
	await wait(60)
	await tap(0, JOY_BUTTON_A)
	ok("so does jump (%s)" % a.state, a.state == "run" and a.jumped)
	var n: Dictionary = g.track.swarm.nests[0]
	var beat := 0.0
	put(a, n.c + Vector3(3.0, 20.0, 3.0)); a.velocity.y = -5.0
	await wait(5); tap(0, JOY_BUTTON_LEFT_SHOULDER)
	for i in 80: await wait(1); beat = maxf(beat, a.velocity.y)
	ok("a slam bounces off what it hits (%.0f m/s up)" % beat, beat > 9.0)

func press(k: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.pressed = on
	Input.parse_input_event(e)

func keyboard() -> void:
	press(KEY_SPACE, true); await wait(4); press(KEY_SPACE, false)
	ok("the keyboard is a third player, in a quarter", g.players.size() == 3 and g.views[2].box.size.y < g.row.size.y * 0.6)
	var c: Node3D = g.players[2]
	put(c, g.track.spine[0].p); await wait(20)
	c.yaw = 0.0
	press(KEY_W, true); await wait(20)
	ok("W runs forward", c.velocity.z < -5.0)
	press(KEY_W, false); press(KEY_D, true); await wait(20)
	ok("D runs right", c.velocity.x > 5.0)
	press(KEY_D, false); await wait(20)
	press(KEY_SPACE, true); await wait(4)
	ok("Space jumps", c.velocity.y > 5.0)
	press(KEY_SPACE, false)
	press(KEY_SHIFT, true); await wait(3)
	ok("Shift dashes", c.dash_t > 0.0)
	press(KEY_SHIFT, false); await wait(8)
	press(KEY_SHIFT, true); await wait(3); press(KEY_SHIFT, false)
	ok("Shift again swirls", c.swirl_t > 0.0)
	await wait(15)
	press(KEY_C, true); await wait(3); press(KEY_C, false)
	ok("C slams", c.slam > 0.0)
	await wait(20)
	put(c, g.track.spine[0].p); await wait(10)
	press(KEY_F, true); await wait(3); press(KEY_F, false)
	ok("F swings (%s %.2f cd%.2f slam%.2f)" % [c.state, c.slash_t, c.slash_cd, c.slam], c.slash_t > 0.0)
	await tap(3, JOY_BUTTON_A)
	ok("a fourth fits, a fifth does not", g.players.size() == 4)
	var bat := near_foe("bat")
	var d: Node3D = g.players[3]
	put(d, bat.home + Vector3(0, 0.2, 3.0)); d.velocity.y = 3.0; d.yaw = 0.0
	await wait(6)
	ok("player 4 locks on like everyone else", d.lock != null)
	await tap(4, JOY_BUTTON_A)
	ok("four at most", g.players.size() == 4)

const Items := preload("res://scripts/items.gd")
func pairings(a: Node3D, c: Vector3) -> void:
	var bad_pairs := []
	for p in Items.PAIRS:
		a.reset_run()
		a.give(Items.PAIRS[p][0]); a.give(Items.PAIRS[p][1])
		if a.pairs != [p]: bad_pairs.append([p, a.pairs])
	ok("all %d pairings switch on, one each %s" % [Items.PAIRS.size(), bad_pairs], bad_pairs.is_empty())
	var all := {}
	for p in Items.PAIRS: all[Items.PAIRS[p][0]] = 1; all[Items.PAIRS[p][1]] = 1
	ok("every pairing uses items a run can roll", all.keys().all(func(i): return Items.LIST.has(i)))
	# CANNONBALL: a deadly fall costs nothing.
	a.reset_run(); a.give("IRON KNEES"); a.give("COMET")
	var r: Array = await drop(a, c, 40.0, "")
	ok("CANNONBALL: 40 m is free and turns into speed (+%.0f%%)" % (a.rush * 100), r[1] == 0 and a.health > 4.9 and a.rush_t > 0.0)
	# DRILL: slam through a slab.
	a.reset_run(); a.give("GHOST SKIN"); a.give("WIDE SLAM"); pass
	var s: Vector3 = g.track.spine[3].p
	put(a, s + Vector3(0, 6, 0)); await wait(3); await tap(0, JOY_BUTTON_LEFT_SHOULDER); await wait(50)
	ok("DRILL: the slam goes through the floor (%.0f m down)" % (s.y - a.global_position.y), a.global_position.y < s.y - 4.0)
	# THUNDER: a long slam throws high.
	a.reset_run(); a.give("AFTERSHOCK"); pass
	var hi := [0.0, 0.0]
	for k in 2:
		if k == 1: a.give("COMET")
		await wait(40)
		put(a, c + Vector3(0, 15, 0)); await wait(2); await tap(0, JOY_BUTTON_LEFT_SHOULDER)
		for i in 120:
			await wait(1)
			if a.velocity.y > hi[k]: hi[k] = a.velocity.y
	ok("THUNDER throws harder than AFTERSHOCK (%.0f against %.0f m/s)" % [hi[1], hi[0]], hi[0] > 9.0 and hi[1] > hi[0] * 1.3)
	# VAMPIRE climbs on blood.
	a.reset_run(); a.give("LEECH TOOTH"); a.give("BAT WINGS"); a.blood = 30
	put(a, s + Vector3(0, 8, 0)); await wait(20); btn(0, JOY_BUTTON_A, true); await wait(50); var vy: float = a.global_position.y - s.y; btn(0, JOY_BUTTON_A, false)
	ok("VAMPIRE climbs while blood lasts (%d left)" % a.blood, vy > 7.0 and a.blood < 30)
	# PERPETUAL: no wait between dashes.
	a.reset_run(); a.give("SECOND DASH"); a.give("BLOOD RUSH")
	put(a, c); await wait(5); await tap(0, JOY_BUTTON_B)
	ok("PERPETUAL: no wait after a dash", a.dash_cd == 0.0)
	# PINBALL: one press, several bats.
	a.reset_run(); a.give("LONG HOOK"); a.give("RICOCHET")
	var bat := near_foe("bat")
	put(a, bat.home + Vector3(0, 0.2, 2.0)); a.velocity.y = 3.0; a.yaw = 0.0
	await wait(4)
	await tap(0, JOY_BUTTON_X, 2)
	for i in 30:
		await wait(1)
	await wait(40)
	ok("PINBALL: one swing hits %d %s %s" % [a.hitlist.size(), a.pairs, a.state], a.hitlist.size() >= 3)
	# SECOND HEART.
	put(a, c); await wait(30); a.reset_run(); a.give("SECOND HEART")
	r = await drop(a, c, 42.0, "")
	ok("SECOND HEART: a deadly fall is undone once", r[1] == 0 and a.heart_used)
	# Stacking.
	a.reset_run(); var v0: float = a.top_speed(); a.give("SWIFT MARROW"); a.give("SWIFT MARROW")
	ok("items stack", absf(a.top_speed() / v0 - 1.2) < 0.01)
	a.reset_run()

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
	a.spawn_at(g.track.altars[0] - (g.track.altars[0] * Vector3(1, 0, 1)).normalized() * 1.8); await wait(10)
	a.health = 5.0
	await tap(0, JOY_BUTTON_Y)
	ok("altar takes 2 hearts for an item", a.items.size() == 1 and (a.health <= 4.0))
	await tap(0, JOY_BUTTON_Y)
	ok("and only once", a.items.values().reduce(func(m, v): return m + v, 0) == 1)
	var ch: Dictionary = g.track.chests[0]
	a.spawn_at(ch.p + Vector3(0, 0, 1.4)); await wait(10)
	a.blood = ch.cost
	var had: int = a.items.values().reduce(func(m, v): return m + v, 0)
	await tap(0, JOY_BUTTON_Y)
	ok("chest gives an item", a.items.values().reduce(func(m, v): return m + v, 0) == had + 1 and a.blood == 0)
	await strikes(a)
	await foes(a)
	# Fall rules, measured above the hive arena.
	var nest: Dictionary = g.track.swarm.nests.reduce(func(m, n): return n if m == null or n.r > m.r else m, null)
	a.items.clear(); a.pairs.clear(); a.max_health = 5.0
	var res: Array = await drop(a, nest.c, 14.0, "")
	ok("14 m is free", res[0] > 4.4 and res[1] == 0)
	res = await drop(a, nest.c, 24.0, "")
	ok("24 m hurts but does not kill (%.1f left)" % res[0], res[0] > 0.5 and res[0] < 4.0 and res[1] == 0)
	res = await drop(a, nest.c, 24.0, "dash")
	ok("a dash makes the same fall free (%.1f left)" % res[0], res[0] > 4.9)
	res = await drop(a, nest.c, 24.0, "late")
	ok("a late dash pays in speed", a.rush_t > 1.0 and a.msg == "CLEAN BREAK")
	res = await drop(a, nest.c, 32.0, "dash")
	ok("a dash does not make 32 m free (%.1f left)" % res[0], res[0] < 3.1)
	res = await drop(a, nest.c, 44.0, "dash")
	ok("44 m kills even with a dash", res[1] == 1)
	await wait(60)
	res = await drop(a, nest.c, 38.0, "")
	await wait(3)
	ok("38 m kills, and the racer is hidden", res[1] == 1 and not a.rig.visible)
	await wait(60)
	ok("respawns with full hearts", a.health == a.max_health and a.rig.visible)
	a.items = {}
	res = await drop(a, nest.c, 38.0, "slam")
	ok("slam into the hive saves the same fall (%.1f hearts back)" % a.health, res[2] == 1 and res[1] == 0)
	a.items = {}
	res = await drop(a, g.track.spine[-1].p * Vector3(1.5, 1, 1.5), 38.0, "slam")
	ok("slam onto bare stone does not save", res[1] == 1 and res[2] == 0)
	await wait(60)
	await pairings(a, nest.c)
	a.items = {"DOUBLE JUMP": 1}; a.pairs.clear()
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
	await moves(a)
	await keyboard()
	print("RULES %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(bad)
