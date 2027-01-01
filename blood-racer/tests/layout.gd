extends Node
# Checks many wells without playing them: gaps, headroom between footings, staying inside the wall. --count=n
const Track := preload("res://scripts/track.gd")
func _ready() -> void:
	var g := get_parent()
	var bad := 0
	var deep := []
	for s in range(int(g.args.get("from", "0")), int(g.args.get("from", "0")) + int(g.args.get("count", "40"))):
		var t := Track.new()
		t.game = g
		t.stage = int(g.args.get("as", str(s % 5 + 1)))
		add_child(t)
		t.build(s)
		deep.append(roundi(-t.bottom))
		for i in t.placed.size():
			var q: Dictionary = t.placed[i]
			if Vector2(q.c.x, q.c.z).length() + q.r > t.WALL + 0.5:
				bad += 1; print("seed %d piece %d r%.1f pokes into the wall" % [s, i, q.r])
			for j in range(i + 1, t.placed.size()):
				var o: Dictionary = t.placed[j]
				var flat := Vector2(o.c.x - q.c.x, o.c.z - q.c.z).length()
				if flat < q.r + o.r - 0.3 and absf(q.c.y - o.c.y) < (1.2 if j == i + 1 else 3.6):
					bad += 1; print("seed %d pieces %d,%d overlap, %.1f apart in height" % [s, i, j, q.c.y - o.c.y])
		if g.args.has("dump"):
			for i in t.placed.size(): print("placed ", i, t.placed[i])
			for i in t.spine.size():
				var d: Vector3 = t.spine[mini(i + 1, t.spine.size() - 1)].p - t.spine[i].p
				print(i, " mover" if t.spine[i].mover else "", t.spine[i].p.snapped(Vector3.ONE * 0.1), " next: flat %.1f drop %.1f chain %d" % [Vector2(d.x, d.z).length(), -d.y, t.spine[i].chain])
		t.free()
	print("LAYOUT %d problems, depth %d to %d m" % [bad, deep.min(), deep.max()])
	get_tree().quit(bad)
