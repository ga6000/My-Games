extends Node
# Sets up one moment: P1 falling at the hive, P2 saved by a slam. --after = frames past the save. Flag: --out=file
var g: Node
var f := 0
var mark := 0
func _ready() -> void:
	g = get_parent()
	seed(5)
	g.join(0)
	g.join(1)
	g.count = 0.0
	g.time = 2.0
func _physics_process(_dt: float) -> void:
	f += 1
	var a: Node3D = g.players[0]
	var b: Node3D = g.players[1]
	var sp: Array = g.track.spine
	if f == 1:
		var nest: Dictionary = g.track.swarm.nests[0]
		a.global_position = nest.c + Vector3(-1.0, 24, 3)
		a.fall_from = nest.c.y + 38; a.drop_from = nest.c.y + 38; a.pitch = -0.75
		a.velocity = Vector3(0, -20, 0)
		b.global_position = nest.c + Vector3(1.5, 10, 1.5)
		b.fall_from = nest.c.y + 38; b.drop_from = nest.c.y + 38
	if f == 5:
		a.blood = 26; b.blood = 11; a.health = 3.0; b.health = 1.6
		a.items = ["DOUBLE JUMP", "SLAM"] as Array[String]
		b.items = ["DOUBLE JUMP", "SLAM"] as Array[String]
		b.slam = 0.3
	for p in [a, b]:
		if f == 6: g._snap(p.id)
	if b.state == "saved" and mark == 0:
		mark = f
	if mark > 0 and f == mark + int(g.args.get("after", "24")):
		await RenderingServer.frame_post_draw
		for v in g.views: print("STAT draw calls %d, triangles %d" % [v.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), v.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
		get_viewport().get_texture().get_image().save_png(g.args.out)
		get_tree().quit()
