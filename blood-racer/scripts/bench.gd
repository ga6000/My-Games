extends Node
# Measures the frame rate on this PC: bots race every level while frame times are logged, then the game closes.
# BloodRacer.exe -- --bench --moves=all --out=C:/path/numbers.json [--secs=14]
const Dev := preload("res://scripts/dev.gd")
const RUNS := [[0, 1, 0], [0, 2, 0], [1, 2, 0], [2, 2, 0], [3, 2, 0], [4, 2, 0], [3, 4, 0], [4, 4, 0], [3, 2, 1]]   # level, players, 1 = screen sync on
var g: Node
var bot: Node
var out := []
var i := -1
var t := 0.0
var log := PackedFloat32Array()
var was := 0
var sum := {}
var n := 0

func _ready() -> void:
	g = get_parent()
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
		out.append({level = g.Maps.LIST[g.map_i].name, players = RUNS[i][1], sync = RUNS[i][2], frames = log.size(), avg = snappedf(q.avg, 0.1), low1 = snappedf(q.low1, 0.1), p95_ms = snappedf(q.p95, 0.01), worst_ms = snappedf(q.worst, 0.1), mean = sum.duplicate()})
	i += 1
	if i >= RUNS.size():
		var f := FileAccess.open(g.args.get("out", "user://bench.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({when = Time.get_datetime_string_from_system(), machine = g.dev.read(), runs = out}, "  "))
		f.close()
		get_tree().quit()
		return
	g.to_menu()
	g.map_i = RUNS[i][0]
	g.args.stage = "1" if i < 7 else "2"
	g.auto_px = 2
	g._pixels()
	g.start_run([])
	g.menu.open("none")
	bot = load("res://tests/bots.gd").new()
	bot.many = RUNS[i][1]
	bot.quiet = true
	g.add_child(bot)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if RUNS[i][2] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	t = 0.0
	log.clear()
	sum = {}
	n = 0
	was = 0

func _process(dt: float) -> void:
	t += dt
	var now := Time.get_ticks_usec()
	if t > 4.5:   # after the countdown
		if was > 0:
			log.append((now - was) / 1000.0)
		if n * 0.5 < t - 4.5:
			n += 1
			var q: Dictionary = g.dev.read()
			for k in ["script_ms", "physics_ms", "hive_ms", "gpu_ms", "draw_calls", "triangles", "pixel", "memory_mb", "video_mb"]:
				sum[k] = sum.get(k, 0.0) + q[k]
	was = now
	if t > 4.5 + float(g.args.get("secs", "14")):
		_next()
