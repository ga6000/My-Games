extends Node3D
# Builds one stage: a round well with a path spiralling down inside it. Rooms are shuffled by the seed.
const Kit := preload("res://scripts/kit.gd")
const Tick := preload("res://scripts/tick.gd")
const Swarm := preload("res://scripts/swarm.gd")
const WALL := 31.0           # inside radius of the well
const NEAR := 13.0           # the path runs on one of two rings
const FAR := 21.0
const HEADROOM := 4.5

var game: Node
var swarm: Node3D
var rng := RandomNumberGenerator.new()
var k: RefCounted
var body: StaticBody3D
var th := 0.0                # where the path has got to: angle, ring, height, direction
var ring := NEAR
var y := 0.0
var way := 1.0
var half := 0.0              # half length of the last piece, along the path
var placed: Array[Dictionary] = []  # {c, r}: every footing so far, to keep headroom
var spine: Array[Dictionary] = []   # {p: point, safe: can respawn here, mover: node or null, chain: index or -1, yaw}
var chains: Array[Dictionary] = []
var movers: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var altars: Array[Vector3] = []
var pickups: Array[Dictionary] = []  # power-ups: each racer can take each one once
var goal := Vector3.ZERO
var bottom := 0.0
var dist: PackedFloat32Array = []
var links: Array[Transform3D] = []
var clock := 0.0
var stage := 1

func build(stage_seed: int, order: Array = []) -> void:
	rng.seed = stage_seed
	th = rng.randf() * TAU
	k = Kit.new()
	k.baked = true
	body = StaticBody3D.new()
	add_child(body)
	swarm = Swarm.new()
	swarm.game = game
	add_child(swarm)
	_start()
	if order.is_empty():
		order = _pick_rooms()
	if game.args.has("dump"): print(order)
	var since := 0
	for i in order.size():
		call("room_" + order[i])
		since += 1
		if since > 1 and not order[i] in ["chain", "fork"]:  # a fork's side stones sit where the turn would land
			_flip()
			since = 0
	_finish()
	_well()
	Kit.inst(self, k.mesh(Kit.mat(false)))
	_build_links()
	swarm.finish()
	dist = [0.0]
	for i in range(1, spine.size()):
		dist.append(dist[i - 1] + spine[i].p.distance_to(spine[i - 1].p))
	for i in spine.size():
		var d: Vector3 = spine[mini(i + 1, spine.size() - 1)].p - spine[maxi(0, mini(i, spine.size() - 2))].p
		spine[i].yaw = atan2(-d.x, -d.z)

# Every stage opens with easy steps and has a plunge and a chain; later stages add more rooms.
func _pick_rooms() -> Array:
	var extra := _shuffled(["fight", "movers", "fork", "altar", "beams", "hop"])
	var rooms: Array = ["plunge", "chain"] + extra.slice(0, mini(2 + stage, 6))
	if stage >= 4:
		rooms.append("plunge")
	for tries in 20:
		rooms = _shuffled(rooms)
		var ok := true
		for i in rooms.size() - 1:
			ok = ok and rooms[i] != rooms[i + 1]
		if ok:
			break
	return ["steps"] + rooms

func _shuffled(a: Array) -> Array:
	a = a.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a

func mark(p: Vector3, safe := true, mover: Node3D = null, chain := -1) -> void:
	spine.append({p = p, safe = safe, mover = mover, chain = chain, yaw = 0.0})

# --- placing pieces along the spiral -------------------------------------
func out(a := th) -> Vector3:
	return Vector3(cos(a), 0, sin(a))

func fwd(a := th) -> Vector3:
	return Vector3(-sin(a), 0, cos(a)) * way

func at() -> Vector3:
	return out() * ring + Vector3(0, y, 0)

# Basis for a piece: -Z runs along the path, X points across it.
func along(a := th) -> Basis:
	return Basis.looking_at(fwd(a), Vector3.UP)

# Move the path on by a gap, a piece of this length, and a drop. Returns the new centre.
func step(length: float, gap: float, drop: float, r := 0.0, room := HEADROOM) -> Vector3:
	th += way * (half + gap + length * 0.5) / ring
	y -= drop
	half = length * 0.5
	r = maxf(r, half)
	_clear(r, room)
	placed.append({c = at(), r = r})
	return at()

func _clear(r: float, room := HEADROOM) -> void:
	for tries in 12:  # never tuck a piece right under an older one
		var low := false
		for q in placed.slice(0, maxi(placed.size() - 2, 0)):
			if Vector2(q.c.x - at().x, q.c.z - at().z).length() < q.r + r + 0.6 and q.c.y - y < room + q.r * 0.45 and q.c.y - y > -HEADROOM:
				low = true
		if not low:
			break
		y -= 1.0

# Cross to the other ring and turn round, so the path winds both ways.
func _flip() -> void:
	ring = FAR if ring == NEAR else NEAR
	way = -way
	var gap := 8.0 - 2.2
	half = 0.0
	if placed[-1].r > 3.2:  # leaving something wide: walk on a little first so the gap stays jumpable
		ring = FAR if ring == NEAR else NEAR
		way = -way
		half = placed[-1].r
		slab(4.4, 4.4, 1.8, 1.8)
		ring = FAR if ring == NEAR else NEAR
		way = -way
	half = 0.0
	y -= 2.2
	_clear(2.4)
	placed.append({c = at(), r = 2.4})
	_slab_at(at(), along(), 4.6, 4.6)
	mark(at())
	half = 2.3

func slab(w: float, d: float, gap: float, drop: float, side := 0.0, room := HEADROOM) -> Vector3:
	var c := step(d, gap, drop, w * 0.5, room) + out() * side
	_slab_at(c, along(), w, d)
	mark(c)
	return c

func _slab_at(c: Vector3, b: Basis, w: float, d: float) -> void:
	_solid(c - Vector3(0, 0.4, 0), Vector3(w, 0.8, d), b)
	_solid(c - Vector3(0, 0.8 + minf(minf(w, d) * 0.6, 3.0) * 0.4, 0), Vector3(w * 0.65, minf(minf(w, d) * 0.6, 3.0) * 0.8, d * 0.65), b)
	k.box(c - Vector3(0, 0.12, 0), Vector3(w, 0.24, d), Kit.TRIM, 1, 1, b)
	k.box(c - Vector3(0, 0.5, 0), Vector3(w, 0.55, d), Kit.STONE, 1.0, 0.94, b)
	var deep := minf(minf(w, d) * 0.6, 3.0)
	k.box(c - Vector3(0, 0.8 + deep * 0.5, 0), Vector3(w * 0.9, deep, d * 0.9), Kit.STONE_DARK, 1.0, 0.3, b)
	var nx := maxi(1, roundi(w / 2.3))
	var nz := maxi(1, roundi(d / 2.3))
	var tw := (w - 0.5) / nx
	var td := (d - 0.5) / nz
	for i in nx:
		for j in nz:
			var tint: Color = Kit.STONE.lerp(Kit.STONE_DARK, rng.randf() * 0.35)
			k.box(c + b * Vector3(-w * 0.5 + 0.25 + tw * (i + 0.5), 0.01, -d * 0.5 + 0.25 + td * (j + 0.5)), Vector3(tw - 0.1, 0.04, td - 0.1), tint, 1, 1, b)

# Round floor for fights and landings.
func disc(c: Vector3, r: float) -> void:
	# The collision is crossed boxes that add up to the same 16 sides; real cylinders cost far more per tick.
	for i in 8:
		var turn := Basis(Vector3.UP, (i + 0.5) * TAU / 16)
		_solid(c - Vector3(0, 0.4, 0), Vector3(2.0 * r * cos(PI / 16), 0.8, 2.0 * r * sin(PI / 16)), turn)
		if i % 2 == 0:
			_solid(c - Vector3(0, 2.0, 0), Vector3(r * 1.3, 2.4, r * 0.55), turn)
	var n := 16
	for i in n:
		var a := out((i + 1) * TAU / n)
		var b := out(i * TAU / n)
		var up := Vector3(0, 0.02, 0)
		for q: Array in [[0.0, 0.34, 0.2], [0.34, 0.67, 0.0], [0.67, 0.95, 0.12]]:
			var tint: Color = Kit.STONE.lerp(Kit.STONE_DARK, q[2] + rng.randf() * 0.2)
			k.quad(c + up + a * r * q[1], c + up + a * r * maxf(q[0], 0.001), c + up + b * r * maxf(q[0], 0.01), c + up + b * r * q[1], tint)
		k.quad(c + a * r, c + a * r * 0.95, c + b * r * 0.95, c + b * r, Kit.TRIM)
		k.quad(c + a * r - Vector3(0, 0.3, 0), c + a * r, c + b * r, c + b * r - Vector3(0, 0.3, 0), Kit.TRIM)
		var d := Vector3(0, 1.2, 0)
		var e := Vector3(0, minf(r * 0.7, 6.0), 0)
		k.quad(c + a * r * 0.97 - d, c + a * r - Vector3(0, 0.3, 0), c + b * r - Vector3(0, 0.3, 0), c + b * r * 0.97 - d, Kit.STONE)
		k.quad(c + a * r * 0.35 - e, c + a * r * 0.97 - d, c + b * r * 0.97 - d, c + b * r * 0.35 - e, Kit.STONE_DARK)

func arena(r: float, gap: float, drop: float) -> Vector3:
	var c := step(r * 2.0, gap, drop, r)
	disc(c, r)
	mark(c)
	return c

func post(p: Vector3, h: float, crown := true) -> void:
	k.box(p + Vector3(0, h * 0.5, 0), Vector3(0.55, h, 0.55), Kit.IRON, 0.7, 1.1)
	if crown:
		k.box(p + Vector3(0, h + 0.18, 0), Vector3(0.8, 0.36, 0.8), Kit.BONE, 0.5, 1.0)
	_solid(p + Vector3(0, h * 0.5, 0), Vector3(0.5, h, 0.5))

# --- rooms ---------------------------------------------------------------
func _start() -> void:
	arena(6.0, 0.0, 0.0)
	for s in [-1.0, 1.0]:
		post(at() + along() * Vector3(s * 3.6, 0, -4.0), 3.0)

func room_steps() -> void:
	for i in 5:
		var c := slab(rng.randf_range(4.0, 5.0), rng.randf_range(3.8, 4.6), rng.randf_range(1.5, 2.2), rng.randf_range(1.6, 2.5), rng.randf_range(-1, 1))
		if i == 1:
			pickup(c, "DOUBLE JUMP")

func room_beams() -> void:
	for i in 3:
		slab(1.7, 7.0, 1.5, 1.7, 0.8 if i % 2 else -0.8)

# A free drop: long enough to feel, short enough to cost nothing.
func room_hop() -> void:
	slab(4.6, 4.6, 1.8, 1.8)
	arena(5.5, 0.6, rng.randf_range(11.0, 14.0))

func room_fight() -> void:
	var c := arena(7.5, 1.6, 2.2)
	swarm.add_nest(c, 7.5, 70 + stage * 8)
	tick(c + out() * 3.5, 2.6)
	tick(c - out() * 3.0 + fwd() * 2.0, 2.6)

# Two chains side by side, right across the well.
func room_chain() -> void:
	var c := slab(5.0, 8.5, 1.8, 1.8, 0.0, HEADROOM + 3.0)  # the frame is tall
	var start_th := th
	var away := -out()
	var side := away.cross(Vector3.UP)
	var drop := rng.randf_range(12, 15)
	var end := c - out() * 2.0 * ring - Vector3(0, drop, 0)
	var b := Basis.looking_at(away, Vector3.UP)
	for s in [-1.0, 1.0]:
		var p0: Vector3 = c + side * s * 1.9 + away * 1.8 + Vector3(0, 4.2, 0)
		var p1: Vector3 = end + side * s * 1.9 - away * 1.5 + Vector3(0, 3.0, 0)
		k.box(c + side * s * 3.3 + away * 1.8 + Vector3(0, 2.3, 0), Vector3(0.6, 4.8, 0.6), Kit.IRON, 0.75, 1.1, b)
		_solid(c + side * s * 3.3 + away * 1.8 + Vector3(0, 2.3, 0), Vector3(0.5, 4.8, 0.5), b)
		k.box(c + side * s * 2.5 + away * 1.8 + Vector3(0, 4.4, 0), Vector3(2.2, 0.45, 0.5), Kit.IRON_LIGHT, 1, 1, b)
		k.box(p1 + side * s * 1.3 + away * 1.2 - Vector3(0, 0.9, 0), Vector3(0.6, 4.4, 0.6), Kit.IRON, 0.75, 1.1, b)
		k.box(p1 + side * s * 0.6 + away * 0.6 + Vector3(0, 0.2, 0), Vector3(1.9, 0.45, 0.5), Kit.IRON_LIGHT, 1, 1, b)
		_add_chain(p0, p1, 2.2)
	mark(c.lerp(end, 0.5) + Vector3(0, 1, 0), false, null, chains.size() - 2)
	th = start_th + PI
	y = end.y
	half = 5.5
	placed.append({c = end, r = 5.5})
	disc(end, 5.5)
	mark(end)

func _add_chain(a: Vector3, b: Vector3, sag: float) -> void:
	var ch := {a = a, b = b, sag = sag, len = a.distance_to(b)}
	chains.append(ch)
	var n := int(ch.len / 0.62)
	for i in n:
		var t := (i + 0.5) / n
		var bas := Basis.looking_at(chain_dir(ch, t), Vector3.UP)
		if i % 2 == 0:
			bas = bas * Basis(Vector3(0, 0, 1), PI * 0.5)
		links.append(Transform3D(bas, chain_at(ch, t)))

# Closest chain to a point: {i, t, d}
func nearest_chain(p: Vector3) -> Dictionary:
	var best := {i = -1, t = 0.0, d = INF}
	for i in chains.size():
		var ch := chains[i]
		var ab := Vector2(ch.b.x - ch.a.x, ch.b.z - ch.a.z)
		var t := clampf(Vector2(p.x - ch.a.x, p.z - ch.a.z).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d: float = chain_at(ch, t).distance_to(p)
		if d < best.d:
			best = {i = i, t = t, d = d}
	return best

func room_movers() -> void:
	for i in 3:
		var c := step(4.2, 1.7, 1.9, 4.6)
		var m := AnimatableBody3D.new()
		m.sync_to_physics = false
		var s := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(4.2, 0.5, 4.2)
		s.shape = sh
		s.position.y = -0.25
		m.add_child(s)
		var mk := Kit.new()
		mk.baked = true
		mk.box(Vector3(0, -0.1, 0), Vector3(4.2, 0.2, 4.2), Kit.GOLD)
		mk.box(Vector3(0, 0.01, 0), Vector3(3.7, 0.03, 3.7), Kit.IRON)
		mk.box(Vector3(0, -0.45, 0), Vector3(4.0, 0.5, 4.0), Kit.IRON, 1.0, 0.5)
		Kit.inst(m, mk.mesh(Kit.mat(false)))
		m.position = c
		m.basis = along()
		add_child(m)
		movers.append({n = m, c = c, ph = i * 2.1, v = out() * 2.4})
		mark(c, false, m)
	slab(4.6, 4.6, 1.7, 1.9)

# The plain path carries on; two smaller stones lead off towards the middle and a chest.
func room_fork() -> void:
	slab(4.4, 4.4, 1.8, 1.9)
	var a := slab(6.0, 5.0, 1.7, 1.9)
	var inward := -out() if ring == FAR else out()
	var b := along()
	_slab_at(a + inward * 5.6 + Vector3(0, 0.8, 0), b, 2.4, 2.4)
	_slab_at(a + inward * 9.6 - fwd() * 0.8 + Vector3(0, 1.5, 0), b, 4.2, 4.2)
	placed.append({c = a + inward * 5.6 + Vector3(0, 0.8, 0), r = 1.4})
	placed.append({c = a + inward * 9.6 - fwd() * 0.8 + Vector3(0, 1.5, 0), r = 2.5})
	_chest(a + inward * 9.6 - fwd() * 0.8 + Vector3(0, 1.5, 0))
	slab(4.4, 4.4, 1.8, 2.0)

func room_altar() -> void:
	var c := slab(8.0, 7.0, 1.7, 2.0)
	var b := Basis.looking_at(-out(), Vector3.UP)
	var p := c + out() * 2.4
	k.box(p + Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 1.1), Kit.BONE, 1.0, 0.7, b)
	k.box(p + Vector3(0, 0.95, 0), Vector3(1.8, 0.2, 1.4), Kit.TRIM, 1, 1, b)
	k.box(p + Vector3(0, 1.06, 0), Vector3(1.3, 0.04, 0.95), Kit.BLOOD, 1, 1, b)
	for s in [-1.0, 1.0]:
		k.box(p + b * Vector3(s * 0.85, 1.5, 0.6), Vector3(0.24, 3.0, 0.24), Kit.BONE, 0.2, 1.0, b * Basis(Vector3(0, 0, 1), s * 0.15))
	_solid(p + Vector3(0, 0.5, 0), Vector3(1.7, 1.0, 1.3), b)
	altars.append(p)

# One deadly drop. Beams on the way down are the careful route; the hive at the bottom is the bold one.
func room_plunge() -> void:
	var c := slab(6.5, 5.5, 1.7, 1.9)
	pickup(c, "SLAM")
	var lip := c + fwd() * 2.7
	var b := along()
	for i in 2:
		var q := lip + b * Vector3(3.4 if i == 0 else -3.4, -12.5 - i * 11.5, -3.0 - i * 2.4)
		k.box(q - Vector3(0, 0.12, 0), Vector3(5.6, 0.24, 2.6), Kit.TRIM, 1, 1, b)
		k.box(q - Vector3(0, 0.55, 0), Vector3(5.4, 0.7, 2.4), Kit.STONE, 1.0, 0.8, b)
		_solid(q - Vector3(0, 0.45, 0), Vector3(5.6, 0.9, 2.6), b)
	var a := arena(9.0, -2.0, 35.0)
	swarm.add_nest(a, 9.0, 140 + stage * 12)
	tick(a + out() * 4.0, 2.4)

func _solid(c: Vector3, size: Vector3, b := Basis()) -> void:
	var s := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	s.shape = sh
	s.transform = Transform3D(b, c)
	body.add_child(s)

func tick(p: Vector3, roam: float) -> void:
	var t := Tick.new()
	t.game = game
	t.roam = roam
	t.position = p
	add_child(t)

func chain_at(ch: Dictionary, t: float) -> Vector3:
	return ch.a.lerp(ch.b, t) - Vector3(0, ch.sag * 4.0 * t * (1.0 - t), 0)

func chain_dir(ch: Dictionary, t: float) -> Vector3:
	return (chain_at(ch, minf(t + 0.01, 1.0)) - chain_at(ch, maxf(t - 0.01, 0.0))).normalized()

func _build_links() -> void:
	if links.is_empty():
		return
	var lk := Kit.new()
	lk.baked = true
	for s in [-1.0, 1.0]:
		lk.box(Vector3(s * 0.17, 0, 0), Vector3(0.1, 0.11, 0.8), Kit.IRON_LIGHT)
		lk.box(Vector3(0, 0, s * 0.36), Vector3(0.34, 0.11, 0.1), Kit.IRON_LIGHT)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lk.mesh(Kit.mat(false))
	mm.instance_count = links.size()
	for i in links.size():
		mm.set_instance_transform(i, links[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	add_child(inst)

func _chest(c: Vector3) -> void:
	var n := Node3D.new()
	n.position = c
	add_child(n)
	var b := Kit.new()
	b.box(Vector3(0, 0.4, 0), Vector3(1.5, 0.8, 0.95), Kit.STONE_DARK, 1.0, 0.85)
	for s in [-1.0, 0.0, 1.0]:
		b.box(Vector3(s * 0.62, 0.42, 0), Vector3(0.16, 0.86, 1.02), Kit.GOLD, 1.0, 0.86)
	Kit.inst(n, b.mesh(Kit.mat(true)))
	var l := Kit.new()
	l.box(Vector3(0, 0.22, 0.48), Vector3(1.55, 0.44, 1.0), Kit.STONE_DARK, 0.7, 1.0)
	for s in [-1.0, 0.0, 1.0]:
		l.box(Vector3(s * 0.62, 0.23, 0.48), Vector3(0.17, 0.48, 1.06), Kit.GOLD, 0.72, 1.0)
	l.box(Vector3(0, 0.0, 1.02), Vector3(0.3, 0.36, 0.14), Kit.BLOOD)
	var lid := Kit.inst(n, l.mesh(Kit.mat(true)), Vector3(0, 0.8, -0.48))
	chests.append({p = c, lid = lid, open = false})

func pickup(p: Vector3, kind: String) -> void:
	var n := Node3D.new()
	n.position = p + Vector3(0, 1.1, 0)
	add_child(n)
	var b := Kit.new()
	var gold := Color("ffd35c")
	if kind == "SLAM":   # a heavy spike pointing down
		b.box(Vector3(0, -0.2, 0), Vector3(0.6, 0.8, 0.6), gold, 1.0, 0.0)
		b.box(Vector3(0, 0.36, 0), Vector3(0.95, 0.3, 0.95), Kit.BONE)
	else:                # two stacked arrows pointing up
		for y in [-0.3, 0.3]:
			b.box(Vector3(0, y, 0), Vector3(0.85, 0.5, 0.85), gold if y > 0 else Kit.BONE, 0.0, 1.0)
	Kit.inst(n, b.mesh(Kit.mat(false, false)))
	pickups.append({n = n, p = p + Vector3(0, 1.0, 0), kind = kind, taken = []})

# The last lip hangs over the floor of the well: one more dive into a hive, then run for the gate.
func _finish() -> void:
	slab(5.0, 5.0, 1.7, 2.0)
	var lip := at()
	bottom = y - 32.0
	disc(Vector3(0, bottom, 0), WALL + 0.5)
	var land := lip + fwd() * 7.0
	land.y = bottom
	goal = -Vector3(land.x, 0, land.z).normalized() * 16.0 + Vector3(0, bottom, 0)
	swarm.add_nest(land, 9.0, 130 + stage * 10)
	mark(land)
	mark(goal)
	var b := Basis.looking_at((goal - land).normalized(), Vector3.UP)
	for s in [-1.0, 1.0]:
		k.box(goal + b * Vector3(s * 4.2, 3.0, 0), Vector3(1.0, 6.0, 1.0), Kit.BONE, 0.6, 1.0, b * Basis(Vector3(0, 0, 1), s * 0.12))
		_solid(goal + b * Vector3(s * 4.2, 3.0, 0), Vector3(0.9, 6.0, 0.9), b)
	k.box(goal + Vector3(0, 6.1, 0), Vector3(8.6, 0.8, 1.1), Kit.BONE, 0.85, 1.0, b)
	k.box(goal + Vector3(0, 5.3, 0), Vector3(7.0, 0.7, 0.2), Kit.BLOOD, 1, 1, b)
	for i in 6:
		k.box(goal + b * Vector3(-2.5 + i, 0.06, 0), Vector3(0.96, 0.06, 1.0), Kit.BONE if i % 2 else Kit.BLOOD_DEEP, 1, 1, b)

func finished(p: Vector3) -> bool:
	return absf(p.y - goal.y) < 2.0 and Vector2(p.x - goal.x, p.z - goal.z).length() < 3.2

# The stone wall, with lanterns to read height by. Looks only: racers are kept in by their own script.
func _well() -> void:
	var n := 30
	var row := 3.6
	var top := 12.0
	var h := top
	var r := 0
	while h > bottom - row:
		var deep := clampf((top - h) / (top - bottom), 0, 1)
		for i in n:
			var a0 := (i + (r % 2) * 0.5) * TAU / n
			var a1 := a0 + TAU / n
			var tint: Color = Kit.WELL.lerp(Kit.WELL_DEEP, deep).lerp(Kit.STONE_DARK, rng.randf() * 0.35)
			var rr := WALL + 1.0 + rng.randf() * 0.7
			k.quad(out(a0) * rr + Vector3(0, h - row, 0), out(a0) * rr + Vector3(0, h, 0), out(a1) * rr + Vector3(0, h, 0), out(a1) * rr + Vector3(0, h - row, 0), tint)
			if rng.randf() < 0.07:
				var m := (a0 + a1) * 0.5
				k.box(out(m) * (WALL + 0.6) + Vector3(0, h - row * 0.5, 0), Vector3(rng.randf_range(2, 5), row * 0.8, 2.4), tint.lightened(0.06), 1, 0.8, Basis.looking_at(out(m), Vector3.UP))
		if r % 4 == 2:
			for i in 3:
				var a := (i + r * 0.13) * TAU / 3
				var p := out(a) * (WALL + 0.2) + Vector3(0, h, 0)
				var b := Basis.looking_at(out(a), Vector3.UP)
				k.box(p + Vector3(0, 0.9, 0), Vector3(1.5, 0.25, 1.3), Kit.IRON, 1, 1, b)
				k.box(p, Vector3(0.95, 1.4, 0.95), Color("ffd98a"), 1, 1, b)
				k.box(p - Vector3(0, 0.85, 0), Vector3(1.3, 0.25, 1.1), Kit.IRON, 1, 1, b)
		h -= row
		r += 1
	for i in n:  # rim
		var a := (i + 0.5) * TAU / n
		k.box(out(a) * (WALL + 2.0) + Vector3(0, top + rng.randf_range(-0.5, 1.5), 0), Vector3(6.4, 2.5, 3.4), Kit.STONE, 0.95, 1, Basis.looking_at(out(a), Vector3.UP))

func _physics_process(dt: float) -> void:
	clock += dt
	for u in pickups:
		u.n.rotation.y = clock * 2.0
		u.n.visible = u.taken.size() < maxi(1, game.players.size())
	for m in movers:
		m.n.position = m.c + m.v * sin(clock * 0.9 + m.ph)

# Where a racer is along the course: {i: segment, d: distance, dir: flat heading}
func locate(p: Vector3) -> Dictionary:
	var best := 0
	var bt := 0.0
	var bd := INF
	for i in spine.size() - 1:
		var a: Vector3 = spine[i].p
		var ab: Vector3 = spine[i + 1].p - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0, 1)
		var d := (a + ab * t).distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
			bt = t
	return {i = best, d = lerpf(dist[best], dist[best + 1], bt), t = bt, y = lerpf(spine[best].p.y, spine[best + 1].p.y, bt)}

# The next landing for someone standing at p: one on from the piece they are on, or the first one below them.
func next_from(p: Vector3) -> int:
	var here := -1
	var low := spine.size() - 1
	var bd := INF
	for i in spine.size():
		var q: Vector3 = spine[i].p
		if q.y < p.y - 1.6:
			low = mini(low, i)
		elif absf(q.y - p.y) < 1.6 and spine[i].chain < 0:
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < bd and d < 14.0:
				bd = d
				here = i
	return mini(here + 1, spine.size() - 1) if here >= 0 else low
