extends Node
# Measures the frame rate on this PC: bots race every level while frame times are logged, then the game closes.
# BloodRacer.exe -- --bench --moves=all --out=C:/path/numbers.json [--secs=14]
const Dev := preload("res://scripts/dev.gd")
var RUNS := [[0, 1, 0], [0, 2, 0], [1, 2, 0], [2, 2, 0], [3, 2, 0], [4, 2, 0], [3, 4, 0], [4, 4, 0], [3, 2, 4]]   # level, players, how the picture is paced, see _pace
var g: Node
var bot: Node
var out := []
var i := -1
var t := 0.0
var log := PackedFloat32Array()
var was := 0
var sum := {}
var n := 0

# Where the time of each frame went, in ms: physics scripts, other scripts, panels, handing it to the graphics chip.
class Last extends Node:
	var b: Node
	func _ready() -> void:
		process_priority = 1000
		process_physics_priority = 1000
	func _process(_dt: float) -> void:
		b.part.scripts += (Time.get_ticks_usec() - b.p0) / 1000.0
	func _physics_process(_dt: float) -> void:
		b.part.physics += (Time.get_ticks_usec() - b.f0) / 1000.0
		b.part.ticks += 1
var part := {physics = 0.0, ticks = 0, scripts = 0.0, panels = 0.0, drawing = 0.0}
var p0 := 0
var f0 := 0
var d0 := 0
var worst := []
var sums := {}

func _physics_process(_dt: float) -> void:
	f0 = Time.get_ticks_usec()

# 0 flat out, 1 screen sync, 2 no sync and 60 a second, 3 no sync and 120, 4 sync in exclusive full screen, 5 no sync and 60 in exclusive
func _pace(m: int) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if m >= 4 else DisplayServer.WINDOW_MODE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if m in [1, 4] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = [0, 0, 60, 120, 0, 60][m]

func _ready() -> void:
	g = get_parent()
	if g.args.has("pace"):
		RUNS = [[3, 2, 1], [3, 2, 2], [3, 2, 3], [3, 2, 4], [3, 2, 5], [3, 4, 1], [3, 4, 3], [4, 4, 4]]
	process_priority = -1000
	process_physics_priority = -1000
	var l := Last.new()
	l.b = self
	add_child(l)
	RenderingServer.frame_pre_draw.connect(func(): d0 = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): part.drawing += (Time.get_ticks_usec() - d0) / 1000.0)
	g.store.path = "user://bench.cfg"   # leaves the real save alone
	for m in ["starter"] + g.Maps.MOVES:
		g.store.learn(m)
	for v in g.views:
		RenderingServer.viewport_set_measure_render_time(v.vp.get_viewport_rid(), true)
	_next.call_deferred()

func _next() -> void:
	if bot:
		bot.free()
		var q := Dev.stats(log)
		for k in sum: sum[k] = snappedf(sum[k] / maxi(n, 1), 0.01)
		out.append({level = g.Maps.LIST[g.map_i].name, players = RUNS[i][1], sync = RUNS[i][2], frames = log.size(), avg = snappedf(q.avg, 0.1), low1 = snappedf(q.low1, 0.1), late = Array(log).filter(func(x): return x > 20.0).size(), p95_ms = snappedf(q.p95, 0.01), worst_ms = snappedf(q.worst, 0.1), mean = sum.duplicate(), parts = sums.keys().map(func(k): return "%s %.2f" % [k, sums[k] / maxf(log.size(), 1.0)]), slowest = worst.slice(0, 6).map(func(w): return w[1])})
	i += 1
	if i >= RUNS.size():
		var f := FileAccess.open(g.args.get("out", "user://bench.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({when = Time.get_datetime_string_from_system(), machine = g.dev.read(), runs = out}, "  "))
		f.close()
		get_tree().quit()
		return
	g.to_menu()
	g.map_i = RUNS[i][0]
	g.args.stage = "1" if i < 7 or g.args.has("pace") else "2"
	g.auto_px = 2
	g._pixels()
	g.start_run([])
	g.menu.open("none")
	bot = load("res://tests/bots.gd").new()
	bot.many = RUNS[i][1]
	bot.quiet = true
	g.add_child(bot)
	_pace(RUNS[i][2])
	t = 0.0
	log.clear()
	worst.clear()
	sums = {}
	sum = {}
	n = 0
	was = 0

func _process(dt: float) -> void:
	t += dt
	var now := Time.get_ticks_usec()
	if t > 4.5:   # after the countdown
		if was > 0:
			var ms := (now - was) / 1000.0
			log.append(ms)
			part.panels = g.hud.cost
			for k in part: sums[k] = sums.get(k, 0.0) + part[k]
			if worst.size() < 6 or ms > worst[-1][0]:
				worst.append([ms, "%.1f ms at %.1f s: physics %.1f in %d, scripts %.1f, panels %.1f, drawing %.1f, %s" % [ms, t, part.physics, part.ticks, part.scripts, part.panels, part.drawing, g.players.map(func(p): return "%s x%d" % [p.state, p.flow])]])
				worst.sort_custom(func(a, b): return a[0] > b[0])
				worst = worst.slice(0, 6)
		if n * 0.5 < t - 4.5:
			n += 1
			var q: Dictionary = g.dev.read()
			for k in ["script_ms", "physics_ms", "hive_ms", "gpu_ms", "draw_calls", "triangles", "pixel", "memory_mb", "video_mb"]:
				sum[k] = sum.get(k, 0.0) + q[k]
	for k in part: part[k] = 0
	p0 = Time.get_ticks_usec()
	was = now
	if t > 4.5 + float(g.args.get("secs", "14")):
		_next()
