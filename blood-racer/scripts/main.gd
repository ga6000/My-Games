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
const Heroes := preload("res://scripts/heroes.gd")
const Dev := preload("res://scripts/dev.gd")
const MAX_PLAYERS := 4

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
var lesson := ""          # "", "starter" or the move being taught
var lessons: Array = []   # still to come before stage 1
var practice := false     # a lesson chosen from the level select: afterwards back to the menu
var seats: Array = []     # who is playing: {device, hero, ready}
var stars := 0            # earned by the run that just ended
var stars_new := false
var row: Control
var dev: Control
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
		if args.test != "menus":
			store.learn("starter")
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
	row = Control.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.resized.connect(_layout)
	add_child(row)
	for i in MAX_PLAYERS:
		_view(row, i)
	_layout()
	hud = Hud.new()
	hud.game = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(hud)
	menu = Menu.new()
	menu.game = self
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	dev = Dev.new()
	dev.game = self
	dev.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dev)
	apply_settings()
	new_stage()
	if not args.has("test"):
		_warm()
	if args.has("test"):
		if args.test != "menus":
			start_run([])
		add_child(load("res://tests/" + args.test + ".gd").new())
	elif args.has("bench"):
		add_child(load("res://scripts/bench.gd").new())

# Draws every kind of surface once, tiny and under the title, so the graphics chip has prepared them before the first race.
func _warm() -> void:
	var box := Node3D.new()
	views[0].cam.add_child(box)
	box.position.z = -4.0
	for m: Material in [Kit.mat(false), Kit.mat(true), Kit.mat(true, true, 0.4), Kit.mat(false, false, 0.3), Kit.glow(), Kit.near_fade(Kit.glow()), Track.Swarm.skin]:
		var k := Kit.new()
		k.box(Vector3.ZERO, Vector3.ONE * 0.01, Color.WHITE)
		var me := k.mesh(m)
		Kit.inst(box, me)
		for tint in [false, true]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = tint
			mm.use_custom_data = m == Track.Swarm.skin
			mm.mesh = me
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D())
			if tint:
				mm.set_instance_color(0, Color.WHITE)
			var i := MultiMeshInstance3D.new()
			i.multimesh = mm
			box.add_child(i)
	var u := Undying.new()
	box.add_child(u)
	u.scale = Vector3.ONE * 0.01
	await get_tree().create_timer(0.5).timeout
	box.queue_free()

# Has this move been learnt (or is it being learnt now)?
func can(move: String) -> bool:
	return move == "" or args.get("moves", "") == "all" or lesson == move or (lesson == "swirl" and move == "dash") or store.learned(move)

func open_levels() -> int:
	var n := 1
	while n < Maps.LIST.size() and store.stars(Maps.LIST[n - 1].name) >= 3:
		n += 1
	return Maps.LIST.size() if store.get_i("all") else n

func apply_settings() -> void:
	audio.apply()
	var cap: int = store.get_i("cap")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if cap == 0 else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = [0, 120, 0][cap]
	if not args.has("test"):
		var w := get_window()
		# Exclusive: measured steadier than borderless on the Surface (4 players: 0 late frames against 13).
		var mode := Window.MODE_EXCLUSIVE_FULLSCREEN if store.get_i("full") else Window.MODE_WINDOWED
		if w.mode != mode and not (mode == Window.MODE_WINDOWED and w.mode == Window.MODE_MAXIMIZED):
			w.mode = mode
	_pixels()

func _pixels() -> void:
	var px: int = store.get_i("pixel")
	for v in views:
		v.box.stretch_shrink = px if px > 0 else auto_px
		if v.box.visible and v.box.size.x > 1:
			v.box.size = v.box.size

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
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.75
	e.fog_enabled = true
	e.fog_light_color = Kit.HORIZON
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_begin = 12.0
	e.fog_depth_end = Kit.FOG
	e.fog_density = 0.92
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
	env.fog_depth_end = Kit.FOG
	for v in views:
		v.cam.environment.fog_depth_end = Kit.FOG
		v.cam.far = maxf(Kit.FOG + 10.0, 100.0)   # the fog is solid by then
	for c in dome.get_children():
		c.queue_free()
	var k := Kit.new()
	var moon := Vector3(20, 25, -181)
	for i in 14:
		var a := i * TAU / 14
		var b := (i + 1) * TAU / 14
		var u := Basis.looking_at(moon.normalized(), Vector3.UP)
		k.quad(moon * 1.004, moon * 1.004 + u * Vector3(cos(b), sin(b), 0) * 25, moon * 1.004 + u * Vector3(cos(a), sin(a), 0) * 25, moon * 1.004, Kit.RED if Kit.RED_TOP > 0.1 else Kit.PAPER)
		k.quad(moon, moon + u * Vector3(cos(b), sin(b), 0) * 23, moon + u * Vector3(cos(a), sin(a), 0) * 23, moon, Kit.INK)
	var m := Kit.glow()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Kit.inst(dome, k.mesh(m))

func _view(row: Control, i: int) -> void:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.stretch_shrink = 2
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.material = Kit._shader(Kit.PRINT)
	row.add_child(c)
	var v := SubViewport.new()
	v.world_3d = get_viewport().find_world_3d()
	v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	c.add_child(v)
	var cam := Camera3D.new()
	cam.fov = FOV
	cam.cull_mask = 1 | (2 << i)  # each view sees its own landing marker and guide
	cam.far = 260
	cam.environment = env.duplicate()  # each racer has their own fog: it darkens as they fall
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	v.add_child(cam)
	c.visible = i == 0
	views.append({box = c, vp = v, cam = cam, pivot = Vector3.ZERO, far = CAM_DIST, flash = 0.0, shake = 0.0})

# One view fills the screen, two sit side by side, three or four take a quarter each.
func _layout() -> void:
	var n := maxi(players.size(), 1)
	var g := 4.0
	var z := row.size
	for i in views.size():
		var c: Control = views[i].box
		c.visible = i < n
		if n == 1:
			c.position = Vector2.ZERO
			c.size = z
		elif n == 2:
			c.size = Vector2((z.x - g) / 2, z.y)
			c.position = Vector2(i * (c.size.x + g), 0)
		else:
			c.size = (z - Vector2(g, g)) / 2
			c.position = Vector2(i % 2, i / 2) * (c.size + Vector2(g, g))
	_pixels()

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

func join(device: int, hero := -1) -> void:
	if players.size() >= MAX_PLAYERS or players.any(func(p): return p.device == device):
		return
	var p := Racer.new()
	p.game = self
	p.id = players.size()
	p.device = device
	if hero < 0:
		var free := range(4).filter(func(h): return players.all(func(o): return o.hero != h))
		hero = free[0]
	p.hero = int(args.get("hero%d" % (p.id + 1), str(hero)))
	world.add_child(p)
	if not racing:
		count = 3.0
	elif not players.is_empty():
		p.safe_i = players[0].safe_i  # dropping in late: start at the leader's last safe footing
	players.append(p)
	p.give(Heroes.LIST[p.hero].item, true)
	for o in players:   # make room on the start line
		if not racing:
			o.spawn_on(o.safe_i)
	p.spawn_on(p.safe_i)
	if device == -1:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	p.was = {"jump": true}
	_layout()
	_snap(p.id)

# --- runs ----------------------------------------------------------------
# who = seats from the join screen. Empty: whoever presses A drops in.
func start_run(who: Array) -> void:
	menu.open("none")
	_clear_players()
	_begin()
	for q in who:
		join(q.device, q.hero)
	stage = int(args.get("stage", "1"))

func _begin() -> void:
	get_tree().paused = false
	stage = int(args.get("stage", "1"))
	if Maps.LIST[map_i].seed == 0 and not args.has("seed"):
		run_seed = randi() % 100000
	lessons = []
	if args.has("lesson"):
		lessons = [args.lesson]
	elif practice:
		lessons = [Maps.LIST[map_i].move]
	elif not args.has("test") or args.has("teach"):
		if not store.learned("starter"):
			lessons.append("starter")
		for m in Maps.MOVES.slice(0, map_i + 1):   # a level reached by other means teaches what was skipped too
			if not store.learned(m):
				lessons.append(m)
	lesson = lessons.pop_front() if not lessons.is_empty() else ""
	phase = "race"
	new_stage()

func _clear_players() -> void:
	for p in players:
		p.queue_free()
	players.clear()
	_layout()

func to_menu() -> void:
	get_tree().paused = false
	_clear_players()
	phase = "menu"
	lesson = ""
	lessons = []
	practice = false
	racing = false
	stage = 1
	audio.want_heat = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	new_stage()

func retry() -> void:
	for p in players:
		p.reset_run()
	_begin()

func new_stage() -> void:
	if track:
		track.queue_free()
	var m: Dictionary = Maps.LIST[map_i]
	Kit.palette(m.cols)
	audio.depth = [0, 1, 3, 5, 7, 2][map_i]
	_sky()
	track = Track.new()
	track.game = self
	track.stage = stage
	world.add_child(track)
	var order: Array = Array(str(args.order).split(",")) if args.has("order") else (m.stages[stage - 1] if m.stages.size() >= stage else [])
	track.build((11 if lesson != "" else (int(m.seed) * 100 if m.seed > 0 and not args.has("seed") else run_seed * 10) + stage), order, m, lesson)
	blood.clear()
	if phase == "market":
		phase = "race"
	for p in players:
		p.used = 0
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
	var order := players.duplicate()
	order.sort_custom(func(x, y): return _rank(x) > _rank(y))
	for i in order.size():
		order[i].place = i + 1
	for p in players:
		if p.finished == 0.0 and p.is_on_floor() and track.finished(p.global_position):
			if lesson != "" and p.used < lesson_goal():
				p.say("The door is shut", "Use what you were taught: %d more" % (lesson_goal() - p.used))
				audio.play("no")
				p.safe_i = 0
				p.spawn_on(0)
				continue
			p.finished = time
			p.rumble(0.7, 0.4)
			audio.play("finish")
	if players.any(func(p): return p.finished > 0.0):
		over_t += dt
		var all: bool = players.all(func(p): return p.finished > 0.0)
		if (all and over_t > (0.9 if lesson != "" else 1.6)) or over_t > (12.0 if lesson != "" else 20.0):
			_stage_over()

# How often the move has to be used before the door opens.
func lesson_goal() -> int:
	return {"dash": 2, "strike": 3, "swirl": 2, "slam": 2, "pole": 2}.get(lesson, 0)

func _lesson_over() -> void:
	store.learn(lesson)
	if practice:
		to_menu()
		menu.open("maps", map_i)
		return
	lesson = lessons.pop_front() if not lessons.is_empty() else ""
	for p in players:
		p.reset_run()
	new_stage()

func _stage_over() -> void:
	if lesson != "":
		_lesson_over()
		return
	var order := players.duplicate()
	order.sort_custom(func(x, y): return _rank(x) > _rank(y))
	order[0].wins += 1
	for i in order.size():
		if order[i].finished > 0.0:
			order[i].gain_blood(maxi(6 - i * 2, 2))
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
		stars = 0
		var had: int = store.stars(Maps.LIST[map_i].name)
		for p in players:
			# Left behind on a stage: the time does not count, the blood still does.
			p.stars = Maps.stars(Maps.LIST[map_i], INF if p.dnf else p.total, p.gathered + p.top_flow)
			stars = maxi(stars, p.stars)
			if not p.dnf and store.finish(Maps.LIST[map_i].name, p.total):
				record = true
			store.score(Maps.LIST[map_i].name, p.gathered + p.top_flow, p.stars)
		stars_new = stars > had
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
		p.offers.append(Items.roll(p.items, ODDS.market, can, p.offers))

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
				p.say("Not enough blood")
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

# What a slam would fall on to: the living thing below that is closest to straight down. Returns [point] or [].
func slam_target(p: Node3D) -> Array:
	var at: Vector3 = p.global_position
	var best := []
	var score := INF
	var spots: Array = []
	for f in track.foes:
		if f.alive and f.kind != "arm":
			spots.append(f.global_position)
	var near: Vector3 = track.swarm.below(at)
	if near != Vector3.INF:
		spots.append(near)
	for q: Vector3 in spots:
		var h := at.y - q.y
		var flat := Vector2(q.x - at.x, q.z - at.z).length()
		if h < 1.2 or h > 60.0 or flat > 3.0 + minf(h * 0.4, 9.0):
			continue
		var c := flat + h * 0.25
		if c < score and world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), q + Vector3(0, 0.6, 0), 1)).is_empty():
			score = c
			best = [q]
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
				p.say("Need %d blood" % c.cost)
				audio.play("no")
				return
			p.blood -= c.cost
			c.open.append(p.id)
			create_tween().tween_property(c.lid, "rotation:x", -1.9, 0.25)
			p.give(Items.roll(p.items, ODDS.good if c.good else ODDS.small, can))
			return
	for i in track.altars.size():
		if track.altars[i].distance_to(p.global_position) < 2.8 and not [i, p.id] in track.given:
			if p.health <= ALTAR_HEARTS:
				p.say("Too weak to give")
				audio.play("no")
			else:
				p.health -= ALTAR_HEARTS
				track.given.append([i, p.id])
				audio.play("hurt")
				blood.burst(track.altars[i] + Vector3(0, 1, 0), 4)
				p.give(Items.roll(p.items, ODDS.altar, can))
			return

# The name of a move's button on this racer's controls.
func key(p: Node3D, move: String) -> String:
	var i := 0 if p.device >= 0 else (1 if p.device == -1 else 2)
	return {"run": ["left stick", "W A S D", "the arrows"], "look": ["right stick", "the mouse", "Num 5"], "jump": ["A", "Space", "Num 0"], "strike": ["X", "F", "Num 1"], "dash": ["B", "Shift", "Num 2"], "slam": ["LB", "C", "Num 6"], "use": ["Y", "E", "Num 3"]}[move][i]

func prompt(p: Node3D) -> String:
	var b := key(p, "use")
	for c in track.chests:
		if not p.id in c.open and c.p.distance_to(p.global_position) < 2.4:
			return b + ("  Open" if c.cost == 0 else "  Open for %d blood" % c.cost)
	for i in track.altars.size():
		if track.altars[i].distance_to(p.global_position) < 2.8 and not [i, p.id] in track.given:
			return b + "  Give %d hearts" % ALTAR_HEARTS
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
		_fog(v)
		mid += v.cam.global_position / players.size()
	if players.is_empty():  # title: look down the well
		var a := Time.get_ticks_msec() * 0.00008
		mid = Vector3(cos(a) * 24, 9, sin(a) * 24)
		views[0].cam.look_at_from_position(mid, Vector3(0, -14, 0))
		_fog(views[0])
	dome.global_position = mid
	for p in players:
		var mask := 0
		for v in players.size():
			if views[v].cam.global_position.distance_to(p.global_position + Vector3(0, 1.0, 0)) > 2.2:
				mask |= 2 << v
		p.show_in(mask)

func _fog(v: Dictionary) -> void:
	var k := clampf(v.cam.global_position.y / track.bottom, 0.0, 1.0)
	v.cam.environment.fog_light_color = Kit.HORIZON.lerp(Kit.ZENITH, k)
	v.cam.environment.background_color = v.cam.environment.fog_light_color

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
