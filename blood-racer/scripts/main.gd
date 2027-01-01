extends Node
# Game flow: joining, split screen, race state, slashes, chests, altars. Test flags go after "--".
const Kit := preload("res://scripts/kit.gd")
const Track := preload("res://scripts/track.gd")
const Racer := preload("res://scripts/player.gd")
const Blood := preload("res://scripts/blood.gd")
const Hud := preload("res://scripts/hud.gd")

const Undying := preload("res://scripts/undying.gd")

const ITEMS: Array[String] = ["SECOND DASH", "IRON KNEES", "BLOOD MAGNET", "GREASED GLOVES", "BIG HEART", "WIDE SLAM", "LONG BLADE", "THICK BLOOD"]
const PRICES := {"SECOND DASH": 16, "IRON KNEES": 12, "BLOOD MAGNET": 8, "GREASED GLOVES": 8, "BIG HEART": 14, "WIDE SLAM": 14, "LONG BLADE": 10, "THICK BLOOD": 8}
const ABOUT := {"SECOND DASH": "two dashes per fall", "IRON KNEES": "fall 6 m further free", "BLOOD MAGNET": "blood flies to you", "GREASED GLOVES": "faster on chains", "BIG HEART": "one more heart", "WIDE SLAM": "slam hits wider", "LONG BLADE": "slash reaches further", "THICK BLOOD": "lose less when you die"}
const STAGES := 5
const MARKET_TIME := 25.0
const ALTAR_PRICE := 10
const FOV := 72.0
const CAM_DIST := 5.6
const PIXEL := 2          # 3D is drawn at 1/PIXEL size: chunky look, a quarter of the work

var world: Node3D
var track: Node3D
var blood: Node3D
var dome: Node3D
var players: Array = []
var views: Array[Dictionary] = []
var hud: Control
var racing := false
var count := 3.0
var phase := "race"       # race, market, over
var phase_t := 0.0
var stage := 1
var stage_seed := 7
var time := 0.0
var over_t := 0.0
var show_fps := false
var args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	stage = int(args.get("stage", "1"))
	stage_seed = int(args.get("seed", str(randi() % 100000)))
	get_viewport().disable_3d = true
	world = Node3D.new()
	add_child(world)
	_environment()
	blood = Blood.new()
	blood.players = players
	world.add_child(blood)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	for i in 2:
		_view(row, i)
	hud = Hud.new()
	hud.game = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(hud)
	new_stage()
	if args.has("test"):
		add_child(load("res://tests/" + args.test + ".gd").new())

func _environment() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Kit.HORIZON
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8f95c4")
	e.ambient_light_energy = 0.75
	e.fog_enabled = true
	e.fog_light_color = Kit.HORIZON
	e.fog_density = 0.011
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0dd")
	sun.light_energy = 1.1
	world.add_child(sun)
	sun.look_at_from_position(Kit.SUN, Vector3.ZERO)
	dome = Node3D.new()
	dome.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(dome)
	var k := Kit.new()
	var ring := func(a: float, h: float) -> Vector3: return Vector3(cos(a) * 200, h, sin(a) * 200)
	var bands := [[-120, Kit.HORIZON], [6, Kit.HORIZON], [45, Color("26344f")], [110, Kit.ZENITH], [190, Kit.ZENITH]]
	for i in 20:
		var a := i * TAU / 20
		var b := (i + 1) * TAU / 20
		for j in bands.size() - 1:
			var n := k.cols.size()
			k.quad(ring.call(a, bands[j][0]), ring.call(b, bands[j][0]), ring.call(b, bands[j + 1][0]), ring.call(a, bands[j + 1][0]), Color.WHITE)
			for v in 6:
				k.cols[n + v] = bands[j][1] if v in [0, 1, 3] else bands[j + 1][1]
	var moon := Vector3(20, 25, -181)
	for i in 14:
		var a := i * TAU / 14
		var b := (i + 1) * TAU / 14
		var u := Basis.looking_at(moon.normalized(), Vector3.UP)
		k.quad(moon * 1.004, moon * 1.004 + u * Vector3(cos(b), sin(b), 0) * 32, moon * 1.004 + u * Vector3(cos(a), sin(a), 0) * 32, moon * 1.004, Color("6c8794"))
		k.quad(moon, moon + u * Vector3(cos(b), sin(b), 0) * 23, moon + u * Vector3(cos(a), sin(a), 0) * 23, moon, Color("e9dfc8"))
	for c: Vector3 in [Vector3(-7, 6, 4), Vector3(6, -5, 6), Vector3(3, 10, 3), Vector3(-9, -8, 3)]:
		k.box(moon + Basis.looking_at(moon.normalized(), Vector3.UP) * Vector3(c.x, c.y, 1.0), Vector3(c.z * 1.4, c.z, 0.2), Color("d3c6ae"))
	var m := Kit.mat(false, false)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Kit.inst(dome, k.mesh(m))

func _view(row: Control, i: int) -> void:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.stretch_shrink = PIXEL
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(c)
	var v := SubViewport.new()
	v.world_3d = get_viewport().find_world_3d()
	v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	c.add_child(v)
	var cam := Camera3D.new()
	cam.fov = FOV
	cam.cull_mask = 1 | (2 << i)  # each view sees its own landing marker and guide
	cam.far = 260
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	v.add_child(cam)
	c.visible = i == 0
	views.append({box = c, vp = v, cam = cam, pivot = Vector3.ZERO, far = CAM_DIST, flash = 0.0})

# --- joining -------------------------------------------------------------
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		for p in players:
			if p.device == -1:
				p.mouse_look(e.relative)
	elif e is InputEventMouseButton and e.pressed and players.any(func(p): return p.device == -1):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_START, JOY_BUTTON_A]:
		join(e.device)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_SPACE:
			join(-1)
		elif e.physical_keycode == KEY_KP_0:
			join(-2)
		elif e.physical_keycode == KEY_F3:
			show_fps = not show_fps
		elif e.physical_keycode == KEY_F2:  # chunkier picture, less work for the graphics chip
			for v in views:
				v.box.stretch_shrink = v.box.stretch_shrink % 4 + 1
		elif e.physical_keycode == KEY_F11:
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func join(device: int) -> void:
	if players.size() >= 2 or players.any(func(p): return p.device == device):
		return
	var p := Racer.new()
	p.game = self
	p.id = players.size()
	p.device = device
	world.add_child(p)
	if players.is_empty():
		count = 3.0
	else:
		p.safe_i = players[0].safe_i  # dropping in late: start at the leader's last safe slab
	p.spawn_on(p.safe_i)
	if device == -1:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	players.append(p)
	p.was = {"jump": true}
	views[p.id].box.visible = true
	_snap(p.id)

# --- race ----------------------------------------------------------------
func new_stage() -> void:
	if track:
		track.queue_free()
	track = Track.new()
	track.game = self
	track.stage = stage
	phase = "race"
	world.add_child(track)
	track.build(stage_seed, Array(str(args.order).split(",")) if args.has("order") else [])
	blood.clear()
	racing = false
	count = 3.0
	time = 0.0
	over_t = 0.0
	for p in players:
		p.safe_i = 0
		p.finished = 0.0
		p.health = p.max_health
		p.spawn_on(0)
		_snap(p.id)

func _physics_process(dt: float) -> void:
	if players.is_empty():
		return
	if phase == "market":
		_market(dt)
		return
	if phase == "over":
		_over(dt)
		return
	if not racing:
		count -= dt
		if count <= 0.0:
			racing = true
		return
	time += dt
	if players.size() == 2:
		var ahead: int = 0 if _rank(players[0]) >= _rank(players[1]) else 1
		players[ahead].place = 1
		players[1 - ahead].place = 2
	for p in players:
		if p.finished == 0.0 and p.is_on_floor() and track.finished(p.global_position):
			p.finished = time
			p.rumble(0.7, 0.4)
	if players.any(func(p): return p.finished > 0.0):
		over_t += dt
		var all: bool = players.all(func(p): return p.finished > 0.0)
		if (all and over_t > 3.0) or over_t > 20.0:
			_stage_over()

func _stage_over() -> void:
	var order := players.duplicate()
	order.sort_custom(func(x, y): return _rank(x) > _rank(y))
	order[0].wins += 1
	order[0].gain_blood(6)
	if order.size() > 1 and order[1].finished > 0.0:
		order[1].gain_blood(3)
	for p in players:
		p.total += p.finished if p.finished > 0.0 else time
	racing = false
	phase = "over" if stage >= STAGES else "market"
	phase_t = 0.0
	for p in players:
		p.ready_up = false
		p.pick = 0
		p.offers = _missing(p)
		p.offers.shuffle()
		p.offers = p.offers.slice(0, 3)

# Between stages: spend blood. Stick up/down to choose, A to buy, Y (or Start) when done.
func _market(dt: float) -> void:
	phase_t += dt
	for p in players:
		var st: Vector2 = p._stick()
		var side := int(signf(st.y)) if absf(st.y) > 0.5 else 0
		if side != 0 and side != p.last_side and not p.offers.is_empty():
			p.pick = clampi(p.pick + side, 0, p.offers.size() - 1)
		p.last_side = side
		var a: bool = p._pressed("jump")
		var y: bool = p._pressed("use")
		if phase_t < 0.6:
			continue
		if a and not p.ready_up and p.pick < p.offers.size():
			var item: String = p.offers[p.pick]
			if p.blood >= PRICES[item]:
				p.blood -= PRICES[item]
				p.give(item)
				p.offers.remove_at(p.pick)
				p.pick = clampi(p.pick, 0, maxi(p.offers.size() - 1, 0))
			else:
				p.say("NOT ENOUGH BLOOD")
		if y:
			p.ready_up = true
	if players.all(func(p): return p.ready_up) or phase_t > MARKET_TIME:
		stage += 1
		stage_seed += 1
		new_stage()

func _over(dt: float) -> void:
	phase_t += dt
	for p in players:
		if p._pressed("jump") and phase_t > 1.5:
			new_run()
			return

func new_run() -> void:
	stage = 1
	stage_seed = randi() % 100000
	for p in players:
		p.reset_run()
	new_stage()

func _rank(p: Node) -> float:
	return 100000.0 - p.finished if p.finished > 0.0 else p.progress

func nearest_player(pos: Vector3) -> Node3D:
	var best: Node3D = null
	for p in players:
		if p.state != "dead" and (best == null or p.global_position.distance_to(pos) < best.global_position.distance_to(pos)):
			best = p
	return best

func slash(p: Node3D) -> void:
	var f := Vector3(-sin(p.facing), 0, -cos(p.facing))
	var reach := 4.2 if "LONG BLADE" in p.items else 3.0
	var n: int = track.swarm.kill(p.global_position, reach, f)
	if n > 0:
		p.heal(n * track.swarm.HEAL)
		p.rumble(0.4, 0.1)
	for t in track.get_children():
		if t.has_method("die"):
			var d: Vector3 = t.global_position - p.global_position
			if d.length() < reach and (d.normalized().dot(f) > 0.1 or d.length() < 1.4):
				t.die(p)
				p.rumble(0.5, 0.12)
	for o in players:
		if o != p and o.state != "dead":
			var d: Vector3 = o.global_position - p.global_position
			if d.length() < 2.6 and d.normalized().dot(f) > 0.1:
				o.hurt(p.global_position, 4, 0)

# Enemy contact: landing on one pops it, anything else hurts.
func touch(p: Node3D) -> void:
	for t in track.get_children():
		if t.has_method("die") and t.alive:
			var d: Vector3 = p.global_position - t.global_position
			if Vector2(d.x, d.z).length() < 1.05 and d.y > -1.2 and d.y < 1.5:
				if d.y > 0.3 and p.velocity.y < 0.0:
					t.die(p)
					p.land_hit(0.0)
					p.velocity.y = 10.0
				elif p.dash_t <= 0.0:
					p.hurt(t.global_position, 2, 1)

# A slam landing: kills everything in reach and returns the hearts it is worth.
func slam_hit(p: Node3D) -> float:
	var reach := 7.5 if "WIDE SLAM" in p.items else 5.0
	var n: float = track.swarm.kill(p.global_position, reach) * track.swarm.HEAL
	for t in track.get_children():
		if t.has_method("die") and t.alive and t.global_position.distance_to(p.global_position) < reach:
			t.die(null)
			n += 1.0
	for o in players:
		if o != p and o.state == "run" and o.global_position.distance_to(p.global_position) < 4.0:
			o.hurt(p.global_position, 4, 0)
	return n

func undying(p: Node3D) -> void:
	var u := Undying.new()
	u.who = p
	world.add_child(u)
	views[p.id].flash = 1.0

func use(p: Node3D) -> void:
	for c in track.chests:
		if not c.open and c.p.distance_to(p.global_position) < 2.4:
			c.open = true
			create_tween().tween_property(c.lid, "rotation:x", -1.9, 0.25)
			_reward(p)
			p.heal(2)
			blood.burst(c.p + Vector3(0, 0.6, 0), 5)
			return
	for a in track.altars:
		if a.distance_to(p.global_position) < 2.8:
			if _missing(p).is_empty():
				p.say("NOTHING LEFT")
			elif p.blood < ALTAR_PRICE:
				p.say("NEED %d BLOOD" % ALTAR_PRICE)
			else:
				p.blood -= ALTAR_PRICE
				_reward(p)
			return

func _missing(p: Node) -> Array:
	return ITEMS.filter(func(i): return not i in p.items)

func _reward(p: Node) -> void:
	var left := _missing(p)
	if left.is_empty():
		p.gain_blood(8)
		p.say("+8 BLOOD")
	else:
		p.give(left.pick_random())

func prompt(p: Node3D) -> String:
	var b := "Y" if p.device >= 0 else ("E" if p.device == -1 else "NUM 3")
	for c in track.chests:
		if not c.open and c.p.distance_to(p.global_position) < 2.4:
			return b + "  OPEN"
	for a in track.altars:
		if a.distance_to(p.global_position) < 2.8:
			return b + "  BUY FOR %d BLOOD" % ALTAR_PRICE
	return ""

# --- cameras -------------------------------------------------------------
func _snap(i: int) -> void:
	views[i].pivot = players[i].global_position + Vector3(0, 1.55, 0)
	views[i].far = CAM_DIST

# The camera sits a fixed distance behind where the player is looking and never trails. It only comes closer when stone is in the way.
func _process(dt: float) -> void:
	var mid := Vector3.ZERO
	for p in players:
		var v := views[p.id]
		v.flash = maxf(v.flash - dt * 1.1, 0.0)
		if p.state != "dead":
			v.pivot = p.get_global_transform_interpolated().origin + Vector3(0, 1.55, 0)
		var b := Basis.from_euler(Vector3(maxf(p.pitch - p.tilt, -1.45), p.yaw, 0))
		var want: float = minf(CAM_DIST, _wall_dist(v.pivot, b.z))
		var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(v.pivot, v.pivot + b.z * (want + 0.4), 1))
		if not hit.is_empty():
			want = maxf(v.pivot.distance_to(hit.position) - 0.4, 0.6)
		v.far = want if want < v.far else move_toward(v.far, want, 14.0 * dt)
		v.cam.global_transform = Transform3D(b, v.pivot + b.z * v.far)
		var wide: float = FOV + p.tilt / 0.42 * 12.0 + (5.0 if p.dash_t > 0.0 else 0.0)
		v.cam.fov = lerpf(v.cam.fov, wide, 1.0 - exp(-8.0 * dt))
		mid += v.cam.global_position / players.size()
	if players.is_empty():  # title: look down the well
		var a := Time.get_ticks_msec() * 0.00008
		mid = Vector3(cos(a) * 24, 9, sin(a) * 24)
		views[0].cam.look_at_from_position(mid, Vector3(0, -14, 0))
	dome.global_position = mid

# How far a line from inside the well can go before it meets the round wall.
func _wall_dist(p: Vector3, d: Vector3) -> float:
	var o := Vector2(p.x, p.z)
	var e := Vector2(d.x, d.z)
	var a := e.length_squared()
	if a < 0.0001:
		return INF
	var r: float = track.WALL - 0.8
	var h := o.dot(e)
	return (-h + sqrt(maxf(h * h - a * (o.length_squared() - r * r), 0.0))) / a
