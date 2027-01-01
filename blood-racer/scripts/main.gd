extends Node
# Game flow: maps, joining, split screen, race state, strikes, chests, altars, market. Test flags go after "--".
const Kit := preload("res://scripts/kit.gd")
const Track := preload("res://scripts/track.gd")
const Racer := preload("res://scripts/player.gd")
const Blood := preload("res://scripts/blood.gd")
const Hud := preload("res://scripts/hud.gd")
const Menu := preload("res://scripts/menu.gd")
const Items := preload("res://scripts/items.gd")
const Maps := preload("res://scripts/maps.gd")
const Store := preload("res://scripts/store.gd")
const Audio := preload("res://scripts/audio.gd")
const Undying := preload("res://scripts/undying.gd")

const STAGES := Maps.STAGES
const MARKET_TIME := 25.0
const ALTAR_HEARTS := 2.0
const REROLL := 3
const FOV := 72.0
const CAM_DIST := 5.6
# Chance of a common and of an uncommon item; the rest is legendary.
const ODDS := {small = [0.68, 0.27], good = [0.3, 0.5], altar = [0.2, 0.52], market = [0.55, 0.35]}

var world: Node3D
var env: Environment
var track: Node3D
var blood: Node3D
var dome: Node3D
var store: RefCounted
var audio: Node
var players: Array = []
var views: Array[Dictionary] = []
var hud: Control
var menu: Control
var racing := false
var count := 3.0
var phase := "menu"       # menu, race, market, over
var phase_t := 0.0
var stage := 1
var map_i := 0
var run_seed := 7
var time := 0.0
var over_t := 0.0
var record := false       # this run set a new best
var old_best := 0.0
var args := {}
var slow_t := 0.0
var auto_px := 2
var last_beep := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	store = Store.new("user://test.cfg" if args.has("test") else "")
	if args.has("test"):
		store.cfg.clear()
	stage = int(args.get("stage", "1"))
	map_i = int(args.get("map", "0"))
	run_seed = int(args.get("seed", str(randi() % 100000)))
	get_viewport().disable_3d = true
	audio = Audio.new()
	audio.store = store
	add_child(audio)
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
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
	menu = Menu.new()
	menu.game = self
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	apply_settings()
	new_stage()
	if args.has("test"):
		if args.test != "menus":
			start_run(-9)
		add_child(load("res://tests/" + args.test + ".gd").new())

func apply_settings() -> void:
	audio.apply()
	var cap: int = store.get_i("cap")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if cap == 0 else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = [0, 120, 0][cap]
	if not args.has("test"):
		var w := get_window()
		var mode := Window.MODE_FULLSCREEN if store.get_i("full") else Window.MODE_WINDOWED
		if w.mode != mode and not (mode == Window.MODE_WINDOWED and w.mode == Window.MODE_MAXIMIZED):
			w.mode = mode
	_pixels()

func _pixels() -> void:
	var px: int = store.get_i("pixel")
	for v in views:
		v.box.stretch_shrink = px if px > 0 else auto_px

# On AUTO the 3D picture gets chunkier by itself when this PC can't keep up, so the frame rate comes first.
func _auto_pixel(dt: float) -> void:
	if store.get_i("pixel") != 0 or phase != "race" or not racing or get_tree().paused or args.has("test"):
		return
	slow_t = slow_t + dt if Engine.get_frames_per_second() < 54 else maxf(slow_t - dt, 0.0)
	if slow_t > 2.5 and auto_px < 4:
		auto_px += 1
		slow_t = 0.0
		_pixels()

func _environment() -> void:
	env = Environment.new()
	var e := env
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

# Sky, fog and stone colours of the chosen map.
func _sky() -> void:
	env.background_color = Kit.HORIZON
	env.fog_light_color = Kit.HORIZON
	for c in dome.get_children():
		c.queue_free()
	var k := Kit.new()
	var ring := func(a: float, h: float) -> Vector3: return Vector3(cos(a) * 200, h, sin(a) * 200)
	var bands := [[-120, Kit.HORIZON], [6, Kit.HORIZON], [45, Kit.HORIZON.lerp(Kit.ZENITH, 0.6)], [110, Kit.ZENITH], [190, Kit.ZENITH]]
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
		k.quad(moon * 1.004, moon * 1.004 + u * Vector3(cos(b), sin(b), 0) * 32, moon * 1.004 + u * Vector3(cos(a), sin(a), 0) * 32, moon * 1.004, Kit.HORIZON.lightened(0.2))
		k.quad(moon, moon + u * Vector3(cos(b), sin(b), 0) * 23, moon + u * Vector3(cos(a), sin(a), 0) * 23, moon, Color("e9dfc8"))
	for c: Vector3 in [Vector3(-7, 6, 4), Vector3(6, -5, 6), Vector3(3, 10, 3), Vector3(-9, -8, 3)]:
		k.box(moon + Basis.looking_at(moon.normalized(), Vector3.UP) * Vector3(c.x, c.y, 1.0), Vector3(c.z * 1.4, c.z, 0.2), Color("d3c6ae"))
	var m := Kit.mat(false, false)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Kit.inst(dome, k.mesh(m))

func _view(row: Control, i: int) -> void:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.stretch_shrink = 2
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
	views.append({box = c, vp = v, cam = cam, pivot = Vector3.ZERO, far = CAM_DIST, flash = 0.0, shake = 0.0})

# --- joining -------------------------------------------------------------
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_F3:
				store.set_i("fps", 1 - store.get_i("fps"))
			KEY_F2:  # chunkier picture, less work for the graphics chip
				store.set_i("pixel", store.get_i("pixel") % 4 + 1)
				_pixels()
			KEY_F11:
				store.set_i("full", 1 - store.get_i("full"))
				apply_settings()
	if phase != "race" or get_tree().paused:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		for p in players:
			if p.device == -1:
				p.mouse_look(e.relative)
	elif e is InputEventMouseButton and e.pressed and players.any(func(p): return p.device == -1):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_START, JOY_BUTTON_A]:
		join(e.device)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_SPACE:
			join(-1)
		elif e.physical_keycode == KEY_KP_0:
			join(-2)

func join(device: int) -> void:
	if players.size() >= 2 or players.any(func(p): return p.device == device):
		return
	var p := Racer.new()
	p.game = self
	p.id = players.size()
	p.device = device
	world.add_child(p)
	if not racing:
		count = 3.0
	elif not players.is_empty():
		p.safe_i = players[0].safe_i  # dropping in late: start at the leader's last safe footing
	players.append(p)
	p.spawn_on(p.safe_i)
	if device == -1:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	p.was = {"jump": true}
	views[p.id].box.visible = true
	_snap(p.id)

# --- runs ----------------------------------------------------------------
# device = who pressed start: a pad number, -1 or -2 for the keyboard halves, -9 for nobody yet.
func start_run(device: int) -> void:
	menu.open("none")
	_clear_players()
	stage = int(args.get("stage", "1"))
	if Maps.LIST[map_i].seed == 0 and not args.has("seed"):
		run_seed = randi() % 100000
	phase = "race"
	new_stage()
	if device > -9:
		join(device)

func _clear_players() -> void:
	for p in players:
		p.queue_free()
	players.clear()
	views[0].box.visible = true
	views[1].box.visible = false

func to_menu() -> void:
	get_tree().paused = false
	_clear_players()
	phase = "menu"
	racing = false
	stage = 1
	audio.want_heat = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	new_stage()

func retry() -> void:
	get_tree().paused = false
	stage = 1
	if Maps.LIST[map_i].seed == 0:
		run_seed = randi() % 100000
	for p in players:
		p.reset_run()
	phase = "race"
	new_stage()

func new_stage() -> void:
	if track:
		track.queue_free()
	var m: Dictionary = Maps.LIST[map_i]
	Kit.palette(m.cols)
	_sky()
	track = Track.new()
	track.game = self
	track.stage = stage
	world.add_child(track)
	var order: Array = Array(str(args.order).split(",")) if args.has("order") else (m.stages[stage - 1] if m.stages.size() >= stage else [])
	track.build((int(m.seed) * 100 if m.seed > 0 and not args.has("seed") else run_seed * 10) + stage, order, m)
	blood.clear()
	if phase == "market":
		phase = "race"
	racing = false
	count = 3.0
	last_beep = 4
	time = 0.0
	over_t = 0.0
	for p in players:
		p.safe_i = 0
		p.finished = 0.0
		p.heart_used = false
		p.best_flow = 0
		p.health = p.max_health
		p.spawn_on(0)
		_snap(p.id)

func _physics_process(dt: float) -> void:
	if players.is_empty() or get_tree().paused:
		return
	if phase == "market":
		_market(dt)
		return
	if phase != "race":
		phase_t += dt
		return
	if not racing:
		count -= dt
		if ceili(count) < last_beep and count > 0.0:
			last_beep = ceili(count)
			audio.play("tick")
		if count <= 0.0:
			racing = true
			audio.play("go")
		return
	time += dt
	audio.want_heat = clampf(players.map(func(p): return p.flow).max() / 6.0 + (0.25 if stage == STAGES else 0.0), 0.0, 1.0)
	if players.size() == 2:
		var ahead: int = 0 if _rank(players[0]) >= _rank(players[1]) else 1
		players[ahead].place = 1
		players[1 - ahead].place = 2
	for p in players:
		if p.finished == 0.0 and p.is_on_floor() and track.finished(p.global_position):
			p.finished = time
			p.rumble(0.7, 0.4)
			audio.play("finish")
	if players.any(func(p): return p.finished > 0.0):
		over_t += dt
		var all: bool = players.all(func(p): return p.finished > 0.0)
		if (all and over_t > 1.6) or over_t > 20.0:
			_stage_over()

func _stage_over() -> void:
	var order := players.duplicate()
	order.sort_custom(func(x, y): return _rank(x) > _rank(y))
	order[0].wins += 1
	order[0].gain_blood(6)
	if order.size() > 1 and order[1].finished > 0.0:
		order[1].gain_blood(4)
	for p in players:
		if p.finished == 0.0:
			p.dnf = true
		p.total += p.finished if p.finished > 0.0 else time
	racing = false
	audio.want_heat = 0.0
	phase_t = 0.0
	if stage >= STAGES:
		phase = "over"
		record = false
		old_best = store.best(Maps.LIST[map_i].name)
		for p in players:
			if not p.dnf and store.finish(Maps.LIST[map_i].name, p.total):
				record = true
		if record:
			audio.play("undying")
		return
	phase = "market"
	for p in players:
		p.ready_up = false
		_deal(p)

func _deal(p: Node) -> void:
	p.pick = 0
	p.offers = []
	for i in 3:
		p.offers.append(Items.roll(p.items, ODDS.market, p.offers))

# Between stages the clock stops: spend blood. Stick up/down to choose, A to buy, X for three new ones, Y when done.
func _market(dt: float) -> void:
	phase_t += dt
	for p in players:
		var st: Vector2 = p._stick()
		var side := int(signf(st.y)) if absf(st.y) > 0.5 else 0
		if side != 0 and side != p.last_side and not p.offers.is_empty():
			p.pick = clampi(p.pick + side, 0, p.offers.size() - 1)
			audio.play("tick")
		p.last_side = side
		var a: bool = p._pressed("jump")
		var x: bool = p._pressed("slash")
		var y: bool = p._pressed("use")
		p.msg_t = maxf(p.msg_t - dt, 0.0)
		if phase_t < 0.5 or p.ready_up:
			continue
		if a and p.pick < p.offers.size():
			var item: String = p.offers[p.pick]
			var cost: int = Items.PRICE[Items.tier(item)]
			if p.blood >= cost:
				p.blood -= cost
				p.offers.remove_at(p.pick)
				p.pick = clampi(p.pick, 0, maxi(p.offers.size() - 1, 0))
				p.give(item)
			else:
				p.say("NOT ENOUGH BLOOD")
				audio.play("no")
		if x:
			if p.blood >= REROLL:
				p.blood -= REROLL
				_deal(p)
				audio.play("swing")
			else:
				audio.play("no")
		if y:
			p.ready_up = true
			audio.play("go")
	if players.all(func(p): return p.ready_up) or phase_t > MARKET_TIME:
		stage += 1
		new_stage()

func found_pair(p: Node3D, pair: String) -> void:
	audio.play("pair")
	views[p.id].flash = 0.8
	store.find(pair)

func _rank(p: Node) -> float:
	return 100000.0 - p.finished if p.finished > 0.0 else p.progress

func nearest_player(pos: Vector3) -> Node3D:
	var best: Node3D = null
	for p in players:
		if p.state != "dead" and (best == null or p.global_position.distance_to(pos) < best.global_position.distance_to(pos)):
			best = p
	return best

# --- strikes -------------------------------------------------------------
# The enemy a swing would fly to: close, in front of the stick (or the camera), and in plain sight.
# With `skip` it is a follow-on hit: the nearest in any direction that is not in the list.
func find_lock(p: Node3D, skip: Array = []) -> Node3D:
	var head: Vector3 = p.global_position + Vector3(0, 0.9, 0)
	var reach: float = p.STRIKE + 4.0 * p.n("LONG HOOK")
	var st: Vector2 = p._stick()
	var aim := Vector3(st.x, 0, st.y).rotated(Vector3.UP, p.yaw) if st.length() > 0.4 else Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var found := []
	for f in track.foes:
		if not f.alive or not f.hook or f in skip:
			continue
		var d: Vector3 = f.mid() - head
		var l := d.length()
		if l > reach:
			continue
		var turn := 0.0 if l < 1.5 else absf(Vector2(d.x, d.z).angle_to(Vector2(aim.x, aim.z)))
		if skip.is_empty() and turn > 1.0:
			continue
		found.append([l + turn * 7.0, f])
	found.sort_custom(func(a, b): return a[0] < b[0])
	for q in found.slice(0, 3):
		if world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, q[1].mid(), 1)).is_empty():
			return q[1]
	return null

func slash(p: Node3D) -> void:
	var f := Vector3(-sin(p.facing), 0, -cos(p.facing))
	var reach: float = 3.0 + 0.8 * p.n("LONG HOOK")
	var c: int = track.swarm.kill(p.global_position, reach, f)
	if c > 0:
		p.killed(c * track.swarm.HEAL)
		p.rumble(0.4, 0.1)
		audio.play("squish", randf_range(0.9, 1.2))
		if c >= 5:
			p.add_flow()
	for t in track.foes:
		if t.alive and t.kind != "arm":
			var d: Vector3 = t.mid() - p.global_position - Vector3(0, 0.9, 0)
			if d.length() < reach + 0.6 and (d.normalized().dot(f) > 0.1 or d.length() < 1.4):
				t.pop(p)
				p.add_flow()
				p.rumble(0.5, 0.12)
	for o in players:
		if o != p and o.state != "dead":
			var d: Vector3 = o.global_position - p.global_position
			if d.length() < 2.6 and d.normalized().dot(f) > 0.1 and o.hurt_t <= 0.0:
				o.shove(p.global_position, 8.0)
				o.spill(4)

# A slam landing: kills everything in reach and returns the hearts it is worth.
func slam_hit(p: Node3D) -> float:
	var reach: float = 5.0 + 2.5 * p.n("WIDE SLAM")
	var c: int = track.swarm.kill(p.global_position, reach)
	var worth: float = c * track.swarm.HEAL
	for t in track.foes:
		if t.alive and t.kind != "arm" and t.global_position.distance_to(p.global_position) < reach:
			t.pop()
			worth += 1.0
			c += 5
	for o in players:
		if o != p and o.state == "run" and o.global_position.distance_to(p.global_position) < 4.0 and o.hurt_t <= 0.0:
			o.shove(p.global_position, 10.0)
			o.spill(4)
	audio.play("slam")
	views[p.id].shake = 0.35
	blood.sparks(p.global_position + Vector3(0, 0.3, 0), 18, Kit.TRIM, 13.0)
	if c > 0:
		p.killed(0.0)
		p.add_flow()
		audio.play("squish", 0.8)
	return worth * (1.0 + 0.5 * p.n("LEECH TOOTH"))

func undying(p: Node3D) -> void:
	var u := Undying.new()
	u.who = p
	world.add_child(u)
	views[p.id].flash = 1.0
	audio.play("undying")

func use(p: Node3D) -> void:
	for c in track.chests:
		if not p.id in c.open and c.p.distance_to(p.global_position) < 2.4:
			if p.blood < c.cost:
				p.say("NEED %d BLOOD" % c.cost)
				audio.play("no")
				return
			p.blood -= c.cost
			c.open.append(p.id)
			create_tween().tween_property(c.lid, "rotation:x", -1.9, 0.25)
			p.give(Items.roll(p.items, ODDS.good if c.good else ODDS.small))
			return
	for i in track.altars.size():
		if track.altars[i].distance_to(p.global_position) < 2.8 and not [i, p.id] in track.given:
			if p.health <= ALTAR_HEARTS:
				p.say("TOO WEAK TO GIVE")
				audio.play("no")
			else:
				p.health -= ALTAR_HEARTS
				track.given.append([i, p.id])
				audio.play("hurt")
				blood.burst(track.altars[i] + Vector3(0, 1, 0), 4)
				p.give(Items.roll(p.items, ODDS.altar))
			return

func prompt(p: Node3D) -> String:
	var b := "Y" if p.device >= 0 else ("E" if p.device == -1 else "NUM 3")
	for c in track.chests:
		if not p.id in c.open and c.p.distance_to(p.global_position) < 2.4:
			return b + ("  OPEN" if c.cost == 0 else "  OPEN FOR %d BLOOD" % c.cost)
	for i in track.altars.size():
		if track.altars[i].distance_to(p.global_position) < 2.8 and not [i, p.id] in track.given:
			return b + "  GIVE %d HEARTS" % ALTAR_HEARTS
	return ""

# --- cameras -------------------------------------------------------------
func _snap(i: int) -> void:
	views[i].pivot = players[i].global_position + Vector3(0, 1.55, 0)
	views[i].far = CAM_DIST

# The camera sits a fixed distance behind where the player is looking and never trails. It only comes closer when stone is in the way.
func _process(dt: float) -> void:
	_auto_pixel(dt)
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
		v.shake = maxf(v.shake - dt, 0.0)
		var jolt: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * v.shake * 0.7
		v.cam.global_transform = Transform3D(b, v.pivot + b.z * v.far + b * jolt)
		var wide: float = FOV + p.tilt / 0.42 * 12.0 + (7.0 if p.dash_t > 0.0 or p.state == "zip" else clampf(Vector2(p.velocity.x, p.velocity.z).length() - 9.0, 0.0, 10.0))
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
	var r: float = track.wall - 0.8
	var h := o.dot(e)
	return (-h + sqrt(maxf(h * h - a * (o.length_squared() - r * r), 0.0))) / a
