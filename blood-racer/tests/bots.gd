extends Node
# Two racers driven through real controller events (sticks and buttons), so joining and input are tested too.
# Flags: --shots=dir --every=sec --max=sec --stages=n
var g: Node
var t := 0.0
var shot := 0.0
var down := [{}, {}]
var falls := [0, 0]
var was_dead := [false, false]
var kills := 0
var log_t := 0.0
var chained := [0, 0]
var ft := []
var peak := 0.0
var hive := []
var ticks := []

func _ready() -> void:
	g = get_parent()
	seed(3)

func btn(d: int, b: int, on: bool) -> void:
	if down[d].get(b, false) == on: return
	down[d][b] = on
	var e := InputEventJoypadButton.new()
	e.device = d; e.button_index = b; e.pressed = on
	Input.parse_input_event(e)

func axis(d: int, a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = d; e.axis = a; e.axis_value = v
	Input.parse_input_event(e)

func ground(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p - Vector3(0, 1.6, 0), 1)
	return not g.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _physics_process(dt: float) -> void:
	t += dt
	if t > 0.3: btn(0, JOY_BUTTON_A, t < 0.4)
	if t > 0.8 and t < 1.0: btn(1, JOY_BUTTON_A, t < 0.9)
	for p in g.players:
		if t > 1.2 and g.phase == "race": drive(p, p.device)
		elif t > 1.2: shop(p, p.device)
	if g.args.has("shots"):
		shot += dt
		RenderingServer.render_loop_enabled = shot > float(g.args.get("every", "3")) - 0.1  # draw only frames about to be saved; needs --fixed-fps
		if shot > float(g.args.get("every", "3")):
			shot = 0.0
			get_viewport().get_texture().get_image().save_png("%s/s%05.1f.png" % [g.args.shots, t])
	var ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	if ms > 5.0 and ms != peak: print("  slow second at t=%.1f: %.1f ms" % [t, ms])
	peak = maxf(peak, ms)
	hive.append(g.track.swarm.cost_us / 1000.0)
	ticks.append(ms)
	log_t += dt
	if log_t > 5.0:
		log_t = 0
		print("t=%.0f stage=%d fps=%d " % [t, g.stage, Engine.get_frames_per_second()], g.players.map(func(p): return "%s i%d>%d at%s %.0f/%.0f blood=%d %s" % [p.state, p.safe_i, p.next_i, p.global_position.round(), p.progress, g.track.dist[-1], p.blood, "hp%.1f saves%d wins%d %s" % [p.health, p.saves, p.wins, p.items]]))
	if g.stage > int(g.args.get("stages", "1")) or g.phase == "over" and g.phase_t > 4.0 or t > float(g.args.get("max", "120")):
		print("END t=%.1f stage=%d falls=%s chain_frames=%s finish=%s peak_tick_ms=%.2f" % [t, g.stage, falls, chained, ft, peak])
		hive.sort(); ticks.sort()
		print("COST hive ms p50 %.2f p99 %.2f max %.2f | whole tick p50 %.2f p95 %.2f p99 %.2f" % [hive[hive.size() / 2], hive[int(hive.size() * 0.99)], hive[-1], ticks[ticks.size() / 2], ticks[int(ticks.size() * 0.95)], ticks[int(ticks.size() * 0.99)]])
		get_tree().quit(0)

func drive(p: Node3D, d: int) -> void:
	var dead: bool = p.state == "dead"
	if dead and not was_dead[d]:
		falls[d] += 1
		print("  fall P%d after %s at %s order-safe=%d" % [d + 1, p.last_ground.round(), p.global_position.round(), p.safe_i])
	was_dead[d] = dead
	if p.state == "chain": chained[d] += 1
	if p.finished > 0 and not ft.has(p.finished): ft.append(p.finished)
	var sp: Array = g.track.spine
	var at := p.global_position
	var on: bool = p.is_on_floor()
	var i: int = p.next_i
	var goal: Vector3 = sp[i].p
	if sp[i].chain >= 0:
		var ch: Dictionary = g.track.chains[sp[i].chain + d]
		goal = ch.a + g.track.chain_dir(ch, 0.0) * 0.5
	elif sp[i].mover: goal = sp[i].mover.global_position
	elif i < sp.size() - 1: goal += Basis(Vector3.UP, sp[i].yaw) * Vector3((d * 2 - 1) * 0.3, 0, 0)
	var to := goal - at
	to.y = 0
	var dir := to.normalized()
	var go := true
	var edge: bool = on and not ground(at + dir * 0.6)
	if sp[i].chain >= 0 and to.length() < 1.6: edge = on  # hop up to the chain
	if edge and sp[i].mover and to.length() > 5.0: go = false
	if not on and to.length() < 0.3: go = false
	var near := false
	if on:
		for n in g.track.swarm.nests:
			if absf(at.y - n.c.y) < 1.0 and at.distance_to(n.c) < n.r + 1: near = true
		for e in g.track.get_children():
			if e.has_method("die") and e.global_position.distance_to(at) < 2.8: near = true
	# A long drop: P1 dashes late, P2 slams when there is a hive underneath.
	var dash := false
	var slam := false
	if not on and p.state == "run" and p.velocity.y < -8:
		var hit: Dictionary = p._floor_below(90.0)
		if not hit.is_empty() and p.fall_damage(p.fall_from - hit.position.y) > 0:
			var h: float = at.y - hit.position.y
			var over := false
			for n in g.track.swarm.nests:
				if absf(hit.position.y - n.c.y) < 1.0 and Vector2(at.x - n.c.x, at.z - n.c.z).length() < n.r: over = true
			if d == 1 and over and "SLAM" in p.items: slam = h < 15.0
			else: dash = h < 13.0 and to.length() > 2.0 or h < 5.0
	var s: Vector3 = dir.rotated(Vector3.UP, -p.yaw) if go else Vector3.ZERO
	# Ease off in the air when the landing is reached before the fall ends.
	if not on and p.state == "run":
		var h := maxf(at.y - goal.y, 0.1)
		var left: float = (p.velocity.y + sqrt(maxf(p.velocity.y * p.velocity.y + 2.0 * p.GRAV * h, 0.0))) / p.GRAV
		var v := Vector3(p.velocity.x, 0, p.velocity.z)
		s = ((to / maxf(left, 0.08)) / p.RUN).limit_length(1.0).rotated(Vector3.UP, -p.yaw)
		if (to / maxf(left, 0.08) - v).length() < 0.6 and v.length() > 1.0: s = (v / p.RUN).rotated(Vector3.UP, -p.yaw)
	axis(d, JOY_AXIS_LEFT_X, s.x)
	axis(d, JOY_AXIS_LEFT_Y, s.z)
	# The camera is turned with the right stick, as a player would.
	var turn := angle_difference(p.yaw, atan2(-dir.x, -dir.z)) if to.length() > 1.5 else 0.0
	axis(d, JOY_AXIS_RIGHT_X, clampf(-turn * 1.2, -1.0, 1.0))
	btn(d, JOY_BUTTON_X, (near and p.slash_cd <= 0.0) or slam)
	btn(d, JOY_BUTTON_B, dash)
	btn(d, JOY_BUTTON_A, (edge and go and goal.y > at.y - 9.0) or (not on and p.velocity.y > 0.5 and p.state == "run"))
	btn(d, JOY_BUTTON_Y, g.prompt(p) != "" and Engine.get_physics_frames() % 20 < 10)

func shop(p: Node3D, d: int) -> void:
	var f := Engine.get_physics_frames() % 40
	axis(d, JOY_AXIS_LEFT_X, 0)
	btn(d, JOY_BUTTON_X, false)
	btn(d, JOY_BUTTON_A, f < 6 and g.phase == "market")
	btn(d, JOY_BUTTON_Y, g.phase_t > 3.0 and f > 20 and f < 26)
