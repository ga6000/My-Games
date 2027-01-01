extends Node
# Pictures of the menu screens. --dir=folder
var g: Node
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [g.args.dir, n])
func _ready() -> void:
	g = get_parent()
	for i in 8: await get_tree().process_frame
	await snap("1title")
	g.join(0); g.count = 0.0
	for i in 20: await get_tree().process_frame
	await snap("1solo")
	g.join(1)
	g.racing = true
	var a: Node = g.players[0]
	var b: Node = g.players[1]
	a.blood = 24; b.blood = 9
	a.finished = 41.2; b.finished = 44.0
	g._stage_over()
	for i in 4: await get_tree().process_frame
	await snap("2market")
	g.stage = 5; a.saves = 3; g._stage_over()
	for i in 4: await get_tree().process_frame
	await snap("3over")
	get_tree().quit()
