extends Control
# Developer panel. Hold D and L together to open or close it. The game keeps running underneath.
const O := preload("res://scripts/ornate.gd")
const Kit := preload("res://scripts/kit.gd")
const Maps := preload("res://scripts/maps.gd")
var game: Node
var frames := PackedFloat32Array()   # last 600 frame times in ms
var was := 0
var shown := {}
var wait := 0.0
var font := SystemFont.new()
const ACTS := ["1 open every level", "2 learn every move", "3 +50 blood", "4 full hearts", "5 skip to the end", "6 next footing", "7 picture size", "8 frame cap", "9 save these numbers"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	font.font_names = ["Consolas", "Courier New", "DejaVu Sans Mono", "monospace"]

func toggle() -> void:
	visible = not visible
	for v in game.views:
		RenderingServer.viewport_set_measure_render_time(v.vp.get_viewport_rid(), visible)

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.physical_keycode in [KEY_D, KEY_L] and Input.is_physical_key_pressed(KEY_D) and Input.is_physical_key_pressed(KEY_L):
		toggle()
	elif visible and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9:
		act(e.physical_keycode - KEY_0)

func act(i: int) -> void:
	match i:
		1: game.store.set_i("all", 1)
		2:
			game.store.learn("starter")
			for m in Maps.MOVES: game.store.learn(m)
		3: for p in game.players: p.blood += 50
		4: for p in game.players: p.health = p.max_health
		5: for p in game.players:
			p.used = 9
			p.spawn_at(game.track.goal + Vector3(0, 0.5, 0))
		6: for p in game.players: p.spawn_on(mini(p.next_i, game.track.spine.size() - 1))
		7:
			game.store.set_i("pixel", (game.store.get_i("pixel") + 1) % 5)
			game._pixels()
		8:
			game.store.set_i("cap", (game.store.get_i("cap") + 1) % 3)
			game.apply_settings()
		9:
			var f := FileAccess.open("user://numbers.txt", FileAccess.READ_WRITE if FileAccess.file_exists("user://numbers.txt") else FileAccess.WRITE)
			f.seek_end()
			f.store_line(Time.get_datetime_string_from_system() + "  " + JSON.stringify(read()))
			game.audio.play("star")

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if was > 0:
		frames.append((now - was) / 1000.0)
		if frames.size() > 600:
			frames = frames.slice(frames.size() - 600)
	was = now
	if visible:
		queue_redraw()

static func stats(f: PackedFloat32Array) -> Dictionary:
	if f.is_empty():
		return {avg = 0.0, low1 = 0.0, worst = 0.0, p95 = 0.0}
	var s := f.duplicate()
	s.sort()
	var sum := 0.0
	for x in s: sum += x
	var n := maxi(s.size() / 100, 1)
	var bad := 0.0
	for i in n: bad += s[s.size() - 1 - i]
	return {avg = 1000.0 * s.size() / sum, low1 = 1000.0 * n / bad, worst = s[-1], p95 = s[int(s.size() * 0.95)]}

func read() -> Dictionary:
	var q := stats(frames)
	var gpu := 0.0
	var draws := 0
	var tris := 0
	for v in game.views:
		if v.box.visible:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(v.vp.get_viewport_rid())
			draws += v.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			tris += v.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	return {fps = Engine.get_frames_per_second(), avg = snappedf(q.avg, 0.1), low1 = snappedf(q.low1, 0.1), worst_ms = snappedf(q.worst, 0.1), p95_ms = snappedf(q.p95, 0.1),
		script_ms = snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01), physics_ms = snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
		hive_ms = snappedf(game.track.swarm.cost_us / 1000.0, 0.01), gpu_ms = snappedf(gpu, 0.01), draw_calls = draws, triangles = tris,
		views = maxi(game.players.size(), 1), view_size = str(game.views[0].vp.size), pixel = game.views[0].box.stretch_shrink, window = str(DisplayServer.window_get_size()),
		screen_hz = snappedf(DisplayServer.screen_get_refresh_rate(), 0.1), cap = Engine.max_fps, vsync = DisplayServer.window_get_vsync_mode(),
		memory_mb = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1), video_mb = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		gpu = RenderingServer.get_video_adapter_name(), level = Maps.LIST[game.map_i].name, stage = game.stage, lesson = game.lesson}

func _draw() -> void:
	wait -= get_process_delta_time()
	if wait <= 0.0 or shown.is_empty():
		wait = 0.25
		shown = read()
	var r := Rect2(12, 12, 420, 486.0 + game.players.size() * 56.0)
	draw_rect(r, Color(Kit.INK, 0.9))
	draw_rect(r, Kit.PAPER, false, 2)
	var y := 42.0
	var line := func(at: float, a: String, b: String) -> void:
		draw_string(font, Vector2(26, at), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("8f8c8c"))
		draw_string(font, Vector2(112, at), b, HORIZONTAL_ALIGNMENT_LEFT, 316, 14, Kit.PAPER)
	draw_string(font, Vector2(26, 50), "%d FPS" % shown.fps, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Kit.PAPER if shown.fps >= 55 else Kit.RED)
	# The last 190 frames: the line across is 16.7 ms.
	var g := Rect2(200, 22, 218, 44)
	draw_rect(g, Color("242224"))
	var m := mini(frames.size(), 109)
	for i in m:
		var ms := frames[frames.size() - m + i]
		var bar := minf(ms / 50.0, 1.0) * g.size.y
		draw_rect(Rect2(g.position.x + i * 2, g.end.y - bar, 2, bar), Kit.PAPER if ms < 18.5 else Kit.RED)
	draw_line(Vector2(g.position.x, g.end.y - 14.7), Vector2(g.end.x, g.end.y - 14.7), Color("8f8c8c"), 1)
	y = 90
	var q := shown
	for l: Array in [["average", "%.0f   1%% low %.0f" % [q.avg, q.low1]], ["frame", "95%% %.1f ms   worst %.1f ms" % [q.p95_ms, q.worst_ms]], ["slowest", "frame work %.1f ms, physics %.1f ms" % [q.script_ms, q.physics_ms]],
		["hive", "%.2f ms" % q.hive_ms], ["graphics", "%.2f ms" % q.gpu_ms if q.gpu_ms > 0.0 else "not reported by this driver"], ["drawn", "%d calls   %dk triangles" % [q.draw_calls, q.triangles / 1000]],
		["picture", "%d x %s   1:%d" % [q.views, q.view_size, q.pixel]], ["window", "%s   %.0f Hz   cap %s" % [q.window, q.screen_hz, "screen" if q.vsync else (str(q.cap) if q.cap else "none")]],
		["video", "%.0f MB of memory" % q.video_mb], ["chip", q.gpu], ["level", "%s  %s" % [q.level, "lesson " + q.lesson if q.lesson != "" else "stage %d" % q.stage]]]:
		line.call(y, l[0], l[1])
		y += 19
	y += 6
	for p in game.players:
		line.call(y, "player %d" % (p.id + 1), "%s  %.1f m/s  up %.1f" % [p.state, Vector2(p.velocity.x, p.velocity.z).length(), p.velocity.y])
		y += 18
		line.call(y, "", "at %s  fell %.1f m, %.0f forgiven" % [p.global_position.round(), maxf(p.fall_from - p.global_position.y, 0.0), p.soft])
		y += 18
		line.call(y, "", "dash %d %.1fs  swirl %d  streak %d  step %d/%d" % [p.air_dashes, p.dash_cd, p.swirls, p.flow, p.next_i, game.track.spine.size()])
		y += 20
	y += 6.0
	for a in ACTS:
		draw_string(font, Vector2(26, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Kit.PAPER)
		y += 17
