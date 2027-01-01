extends Node
# A picture of the level select. --at=row --dir=folder
func _ready() -> void:
	var g := get_parent()
	await get_tree().process_frame
	g.to_menu()
	g.map_i = int(g.args.get("at", "2"))
	g.new_stage()
	g.menu.open("maps", g.map_i)
	for j in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(g.args.dir + "/menu%d.png" % g.map_i)
	get_tree().quit()
