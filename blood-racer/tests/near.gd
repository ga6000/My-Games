extends Node
# Lists the solid boxes around a point: --p=x,y,z
func _ready() -> void:
	var g := get_parent()
	var a: PackedStringArray = str(g.args.p).split(",")
	var p := Vector3(float(a[0]), float(a[1]), float(a[2]))
	await get_tree().physics_frame
	for s in g.track.body.get_children():
		var l: Vector3 = (s.transform.affine_inverse() * p).abs() - s.shape.size * 0.5
		if maxf(l.x, maxf(l.y, l.z)) < 2.0: print(s.position.snappedf(0.1), " size ", s.shape.size.snappedf(0.1), " off ", l.snappedf(0.1))
	for i in g.track.spine.size():
		if g.track.spine[i].p.distance_to(p) < 14.0: print("spine ", i, " ", g.track.spine[i].p.snappedf(0.1), " ", g.track.spine[i].need)
	get_tree().quit()
