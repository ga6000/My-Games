extends Node
# The eight pieces side by side: front row black, back row white. --dir=folder
func _ready() -> void:
	await get_tree().process_frame
	var g := get_parent()
	g.set_process(false)
	g.hud.visible = false
	var at := Vector3(0, 300, 0)
	var k := preload("res://scripts/kit.gd").new()
	k.baked = true
	k.tile = 1
	var K := preload("res://scripts/kit.gd")
	k.box(at - Vector3(0, 0.3, 0), Vector3(22, 0.6, 14), K.STONE)
	k.box(at + Vector3(0, 3, -4.6), Vector3(22, 9, 0.5), K.WELL)
	K.inst(g.world, k.mesh(K.mat(false)))
	var back: bool = g.args.has("back")
	for w in 2:
		for i in 4:
			var r := Node3D.new()
			g.world.add_child(r)
			r.position = at + Vector3((i - 1.5) * 2.5 + (w - 0.5) * 1.2, 0, 0.6 - w * 0.5)
			r.rotation.y = 0.3 + (0.0 if back else PI)
			var h: Dictionary = load("res://scripts/heroes.gd").build(r, i, w == 1)
			h.arms[0].rotation.x = 0.35
			h.arms[1].rotation.x = 0.5
			h.legs[0].rotation.x = 0.2
			h.legs[1].rotation.x = -0.2
	var v: Dictionary = g.views[0]
	v.box.stretch_shrink = int(g.args.get("px", "2"))
	v.cam.fov = 42
	v.cam.look_at_from_position(at + Vector3(0.0, 2.0, 9.4), at + Vector3(0.0, 1.35, 0))
	for j in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(g.args.dir + ("/back.png" if back else "/front.png"))
	get_tree().quit()
