extends Node
# Checks wells without playing them: headroom between footings, staying inside the wall, and how much the drop lines skip.
# --map=i --count=n --from=seed [--as=stage] : random seeds on that map's rooms.   --dump prints the path.
const Track := preload("res://scripts/track.gd")
const Maps := preload("res://scripts/maps.gd")
func _ready() -> void:
	var g := get_parent()
	var m: Dictionary = Maps.LIST[g.map_i]
	var total := 0
	var first := int(g.args.get("from", "0"))
	var score := []
	for s in range(first, first + int(g.args.get("count", "40"))):
		var bad := 0
		var skip := []
		var deep := []
		for st in range(1, 4):
			if g.args.has("as") and st != int(g.args.as): continue
			var t := Track.new()
			t.game = g
			t.stage = st
			add_child(t)
			t.build(s * 100 + st, m.stages[st - 1] if m.stages.size() >= st else [], m)
			for i in t.placed.size():
				var q: Dictionary = t.placed[i]
				if Vector2(q.c.x, q.c.z).length() + q.r > t.wall + 0.5:
					bad += 1
					if g.args.has("why"): print("seed %d.%d piece %d r%.1f pokes into the wall" % [s, st, i, q.r])
				for j in range(i + 1, t.placed.size()):
					var o: Dictionary = t.placed[j]
					var flat := Vector2(o.c.x - q.c.x, o.c.z - q.c.z).length()
					if flat < q.r + o.r - 0.3 and absf(q.c.y - o.c.y) < (1.2 if j == i + 1 else 3.6):
						bad += 1
						if g.args.has("why"): print("seed %d.%d pieces %d,%d overlap, %.1f apart in height" % [s, st, i, j, q.c.y - o.c.y])
			var d := 0.0
			for l in t.lines: d += t.spine[l.i].p.y - t.spine[l.j].p.y
			skip.append("%d/%d" % [d, t.lines.size()])
			deep.append(roundi(-t.bottom))
			if g.args.has("dump"):
				for i in t.spine.size(): print(i, t.spine[i].p.snapped(Vector3.ONE * 0.1))
				for l in t.lines: print("line %d to %d, %d rings" % [l.i, l.j, l.rings.size()])
			score.append(d / -t.bottom)
			t.free()
		total += bad
		print("seed %d  depth %s  metres skipped/lines %s  problems %d" % [s, deep, skip, bad])
	print("LAYOUT %d problems" % total)
	get_tree().quit(total)
