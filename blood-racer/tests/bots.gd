extends Node
# Two racers driven through real controller events (sticks and buttons), so joining and input are tested too.
# Flags: --shots=dir --every=sec --max=sec --stages=n
var g: Node
var t := 0.0
var shot := 0.0
var down := [{}, {}, {}, {}]
var falls := [0, 0, 0, 0]
var was_dead := [false, false, false, false]
var kills := 0
var log_t := 0.0
var chained := [0, 0, 0, 0]
var ft := []
var peak := 0.0
var hive := []
var ticks := []
var on_line := [null, null, null, null]   # the drop line each bot is following
var lines_done := 0
var strikes := 0
var fast := false            # --route=fast: take the drop lines
var was_zip := [false, false, false, false]
var many := 2
var quiet := false
var skip := 0.0              # --skip=48: always fall to the lowest footing within so many metres, to see how much of a level can be missed
var aim := [-1, -1, -1, -1]
var touched := [0, 0, 0, 0]
var was_on := [true, true, true, true]
var air := [0, 0, 0, 0]       # ticks since leaving the ground
var learnt := []
var stuck := [0, 0, 0, 0]

func _ready() -> void:
	g = get_parent()
	many = int(g.args.get("players", "1" if g.args.has("solo") else str(many)))
	seed(int(g.args.get("luck", "3")))
	skip = float(g.args.get("skip", "0"))
	fast = g.args.get("route", "safe") == "fast"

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
	for i in range(1, many):
		if t > 0.5 + i * 0.25 and t < 0.7 + i * 0.25: btn(i, JOY_BUTTON_A, t < 0.6 + i * 0.25)
	for p in g.players:
		if t > 1.6 and g.phase == "race": drive(p, p.device)
		elif t > 1.6: shop(p, p.device)
	if quiet: return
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
		print("t=%.0f stage=%d fps=%d " % [t, g.stage, Engine.get_frames_per_second()], g.players.map(func(p): return "%s i%d>%d at%s %.0f/%.0f blood=%d %s" % [p.state, p.safe_i, p.next_i, p.global_position.round(), p.progress, g.track.dist[-1], p.blood, "hp%.1f saves%d wins%d %s %s" % [p.health, p.saves, p.wins, p.items, p.pairs]]))
	if g.lesson != "" and not g.lesson in learnt: learnt.append(g.lesson)
	if g.args.has("lesson") and g.lesson == "":
		print("LESSON %s done at t=%.1f falls=%s" % [g.args.lesson, t, falls])
		get_tree().quit(0)
	if g.stage > int(g.args.get("stages", "3")) or g.phase == "over" and g.phase_t > 4.0 or t > float(g.args.get("max", "120")):
		print("RUN map=%s route=%s totals=%s lines=%d strikes=%d pairs=%s gathered=%s" % [g.Maps.LIST[g.map_i].name, "fast" if fast else "safe", g.players.map(func(p): return snappedf(p.total, 0.1)), lines_done, strikes, g.players.map(func(p): return p.pairs), g.players.map(func(p): return [p.gathered, p.top_flow, p.stars])])
		if skip > 0.0: print("SKIP %s: landed on %s footings in all, last stage has %d" % [g.Maps.LIST[g.map_i].name, touched, g.track.spine.size()])
		print("END t=%.1f stage=%d falls=%s chain_frames=%s finish=%s peak_tick_ms=%.2f" % [t, g.stage, falls, chained, ft, peak])
		hive.sort(); ticks.sort()
		print("COST hive ms p50 %.2f p99 %.2f max %.2f | whole tick p50 %.2f p95 %.2f p99 %.2f" % [hive[hive.size() / 2], hive[int(hive.size() * 0.99)], hive[-1], ticks[ticks.size() / 2], ticks[int(ticks.size() * 0.95)], ticks[int(ticks.size() * 0.99)]])
		get_tree().quit(0)

# What landing at height y would cost right now.
func cost(p: Node3D, y: float) -> int:
	return p.fall_damage(p.counted(y)) if p.has_method("counted") else p.fall_damage(p.fall_from - y)

# The lowest footing that can be fallen to from here with nothing in the way: run off the edge, then drop.
func lowest(p: Node3D) -> int:
	var sp: Array = g.track.spine
	var a := p.global_position
	for j in range(sp.size() - 1, p.next_i, -1):
		if sp[j].mover or sp[j].chain >= 0 or a.y - sp[j].p.y > skip or a.y - sp[j].p.y < 4.0: continue
		var to: Vector3 = sp[j].p - a
		var h := -to.y
		to.y = 0
		var at := a + Vector3(0, 0.8, 0)
		var hit := {}
		for s in 40:
			var tt := (s + 1) * 0.08
			var on := a + to.limit_length(minf(8.5 * tt, to.length())) + Vector3(0, 0.8 - 13.5 * maxf(tt - 0.35, 0.0) * minf(tt, 1.1), 0)
			hit = g.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, on, 1))
			if not hit.is_empty(): break
			at = on
		if not hit.is_empty() and absf(hit.position.y - sp[j].p.y) < 1.0: return j
	return -1

func drive(p: Node3D, d: int) -> void:
	var dead: bool = p.state == "dead"
	if dead and not was_dead[d]:
		falls[d] += 1
		print("  fall S%d P%d after %s at %s safe=%d" % [g.stage, d + 1, p.last_ground.round(), p.global_position.round(), p.safe_i])
	was_dead[d] = dead
	if p.state == "chain": chained[d] += 1
	if p.finished > 0 and not ft.has(p.finished): ft.append(p.finished)
	if p.state == "zip" and not was_zip[d]: strikes += 1
	was_zip[d] = p.state == "zip"
	var sp: Array = g.track.spine
	var at := p.global_position
	var on: bool = p.is_on_floor()
	var i: int = p.next_i
	var goal: Vector3 = sp[i].p
	if sp[i].chain >= 0:
		var ch: Dictionary = g.track.chains[sp[i].chain + d % 2]
		goal = ch.a + g.track.chain_dir(ch, 0.0) * 0.5
	elif sp[i].mover: goal = sp[i].mover.global_position
	elif i < sp.size() - 1 and on_line[d] == null: goal += Basis(Vector3.UP, sp[i].yaw) * Vector3((d % 2 * 2 - 1) * 0.3, 0, 0)
	if skip > 0.0 and p.finished == 0.0:
		if on and not was_on[d]: touched[d] += 1
		if on and not was_on[d] or aim[d] < 0 and on and Engine.get_physics_frames() % 10 == 0 or dead: aim[d] = -1 if dead else lowest(p)
		was_on[d] = on
		if aim[d] >= 0:
			i = aim[d]
			goal = sp[i].p
	# On a drop line: walk to the lip, step off, then steer for each ring in turn.
	if fast:
		if on and on_line[d] != null and at.y < on_line[d].lip.y - 8.0:
			if at.distance_to(sp[on_line[d].j].p) < 9.0: lines_done += 1
			on_line[d] = null
		if dead: on_line[d] = null
		if on and on_line[d] == null:
			for l in g.track.lines:
				if l.i == i - 1 and l.got[d] < 0: on_line[d] = l
		if on_line[d] != null:
			var l: Dictionary = on_line[d]
			goal = l.lip + l.dir * 1.2
			if not on and at.y < l.lip.y + 0.5:
				goal = sp[l.j].p
				for q in l.rings:
					if q.y < at.y - 0.3:
						goal = q
						break
	var to := goal - at
	to.y = 0
	var dir := to.normalized()
	if on and at.y - goal.y > 5.0 and to.length() < 3.0:  # standing right above it: walk off the edge
		dir = Basis(Vector3.UP, sp[i - 1].yaw) * Vector3(0, 0, -1)
		to = dir * 3.0
	var go := true
	var edge: bool = on and not ground(at + dir * 0.6)
	if sp[i].chain >= 0 and to.length() < 1.6: edge = on  # hop up to the chain
	if edge and sp[i].mover and to.length() > 5.0: go = false
	if not on and to.length() < 0.3: go = false
	var near := false
	if on:
		for n in g.track.swarm.nests:
			if absf(at.y - n.c.y) < 1.0 and at.distance_to(n.c) < n.r + 1: near = true
		for e in g.track.foes:
			if e.alive and e.kind in ["tick", "puffer"] and e.global_position.distance_to(at) < 3.4 and (e.global_position - at).dot(dir) > -0.5: near = true
	# A long drop: P1 dashes late, P2 slams when there is a hive underneath.
	var dash := false
	var slam := false
	if not on and p.state == "run" and p.velocity.y < -8:
		var hit: Dictionary = p._floor_below(90.0)
		if not hit.is_empty() and cost(p, hit.position.y) > 0:
			var h: float = at.y - hit.position.y
			var over := false
			for n in g.track.swarm.nests:
				if absf(hit.position.y - n.c.y) < 1.0 and Vector2(at.x - n.c.x, at.z - n.c.z).length() < n.r: over = true
			if skip > 0.0: dash = p.fall_from - at.y > 14.0 and Engine.get_physics_frames() % 8 < 4
			elif (d % 2 == 1 or sp[i].need == "slam") and over and g.can("slam") and on_line[d] == null: slam = h < 22.0
			elif on_line[d] == null and g.can("dash"): dash = h < 13.0 and to.length() > 2.0 or h < 5.0
	# The moves a footing needs.
	air[d] = 0 if on or p.state != "run" else air[d] + 1
	var need: String = sp[i].need if on_line[d] == null and aim[d] < 0 else ""
	var pole := {}
	if need == "pole":
		for q in g.track.poles:
			var base: Vector3 = sp[i - 1].p
			if absf(q.top - 5.5 - base.y) < 1.5 and Vector2(q.x - base.x, q.z - base.z).length() < 9.0: pole = q
		if not pole.is_empty() and p.state == "run" and at.y > pole.low + 1.0:
			goal = Vector3(pole.x, at.y, pole.z)
			to = goal - at
			to.y = 0
			dir = to.normalized()
			edge = on and not ground(at + dir * 0.6)
	if need == "dash" and not on and p.velocity.y < 3.0 and p.velocity.y > -6.0 and to.length() > 3.5: dash = true
	if need == "swirl" and not on and goal.y > at.y - 1.0:
		dash = (air[d] > 9 and p.swirls > 0 and p.swirl_t <= 0.0) and air[d] % 8 < 4
	if need == "slam" and sp[i - 1].p.y - goal.y > 25.0 and not on and at.y < sp[i - 1].p.y - 6.0 and p.slam <= 0.0: slam = air[d] % 8 < 4
	var s: Vector3 = dir.rotated(Vector3.UP, -p.yaw) if go else Vector3.ZERO
	# Ease off in the air when the landing is reached before the fall ends.
	if not on and p.state == "run" and not (need == "swirl" and goal.y > at.y):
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
	# Strike whenever the reticle sits on something ahead of us.
	var hit: bool = is_instance_valid(p.lock) and p.lock.alive and p.slash_cd <= 0.0 and p.state == "run" and on_line[d] == null and (p.lock.mid() - at).slide(Vector3.UP).normalized().dot(dir) > 0.75 and (p.lock.mid() - at).slide(Vector3.UP).length() < to.length() + 1.0 and (not on or p.lock.kind != "gazer") and p.lock.kind != "gazer"
	if need == "swirl" and not on and is_on_wall_near(p): s = dir.rotated(Vector3.UP, -p.yaw)
	btn(d, JOY_BUTTON_X, ((near or hit) and p.slash_cd <= 0.0) and Engine.get_physics_frames() % 4 < 2)
	btn(d, JOY_BUTTON_LEFT_SHOULDER, slam)
	btn(d, JOY_BUTTON_B, dash)
	btn(d, JOY_BUTTON_A, (edge and go and aim[d] < 0 and (goal.y > at.y - 9.0 or need in ["dash", "pole"]) and not (need == "dash" and at.y - goal.y > 9.0) and on_line[d] == null) or (not on and p.velocity.y > 0.5 and p.state == "run") or (p.state == "hang" and p.hang_t > 0.2 and Engine.get_physics_frames() % 10 < 5))
	if g.args.has("trace") and d == int(g.args.get("who", "0")) and t > float(g.args.trace) and t < float(g.args.trace) + 3.0 and Engine.get_physics_frames() % 4 == 0:
		print("%.2f %s i%d need=%s at%s v%s goal%s stick%s dash%s dt%.2f sw%d/%.2f slam%.2f wall%s lock=%s cd%.2f" % [t, p.state, i, need, at.snappedf(0.1), p.velocity.snappedf(0.1), goal.snappedf(0.1), s.snappedf(0.1), dash, p.dash_t, p.swirls, p.swirl_t, p.slam, p.is_on_wall(), p.lock.mid() if is_instance_valid(p.lock) else null, p.slash_cd])
	btn(d, JOY_BUTTON_Y, g.prompt(p) != "" and Engine.get_physics_frames() % 20 < 10)

func is_on_wall_near(p: Node3D) -> bool:
	return p.is_on_wall()

func shop(p: Node3D, d: int) -> void:
	var f := Engine.get_physics_frames() % 40
	axis(d, JOY_AXIS_LEFT_X, 0)
	btn(d, JOY_BUTTON_X, false)
	btn(d, JOY_BUTTON_LEFT_SHOULDER, false)
	btn(d, JOY_BUTTON_B, false)
	btn(d, JOY_BUTTON_A, f < 6 and g.phase == "market")
	btn(d, JOY_BUTTON_Y, g.phase_t > 3.0 and f > 20 and f < 26)
