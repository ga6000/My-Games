extends Node
# Pictures from a bot race. --at=seconds,seconds --dir=folder  (run with --test=tour)
var g: Node
var bot: Node
var t := 0.0
var times := []
func _ready() -> void:
	g = get_parent()
	times = Array(str(g.args.get("at", "6,12")).split(",")).map(func(x): return float(x))
	bot = load("res://tests/bots.gd").new()
	g.add_child.call_deferred(bot)
	RenderingServer.render_loop_enabled = false
func _physics_process(dt: float) -> void:
	t += dt
	if times.is_empty():
		get_tree().quit()
		return
	RenderingServer.render_loop_enabled = t > times[0] - 0.08
	if t > times[0]:
		for v in g.views: print("STAT draw calls %d, triangles %d" % [v.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), v.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
		for p in g.players: print("t%.1f %s lock=%s flow=%d v=%.0f" % [t, p.state, p.lock != null, p.flow, p.velocity.length()])
		get_viewport().get_texture().get_image().save_png("%s/t%05.1f.png" % [g.args.dir, times.pop_front()])
