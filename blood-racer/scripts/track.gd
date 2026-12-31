extends Node3D
# Builds one stage from room pieces. The middle rooms are shuffled by the seed.
const Kit := preload("res://scripts/kit.gd")
const Tick := preload("res://scripts/tick.gd")
const Swarm := preload("res://scripts/swarm.gd")

var game: Node
var swarm: Node3D
var rng := RandomNumberGenerator.new()
var k: RefCounted
var body: StaticBody3D
var cur := Vector3.ZERO          # middle of the last slab's far edge
var spine: Array[Dictionary] = []  # {p: point, safe: can respawn here, mover: node or null, chain: index or -1}
var chains: Array[Dictionary] = []
var movers: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var altars: Array[Vector3] = []
var pickups: Array[Dictionary] = []  # power-ups: each racer can take each one once
var finish_z := 0.0
var dist: PackedFloat32Array = []
var links: Array[Transform3D] = []
var clock := 0.0
var stage := 1

func build(stage_seed: int, order: Array = []) -> void:
	rng.seed = stage_seed
	k = Kit.new()
	k.baked = true
	body = StaticBody3D.new()
	add_child(body)
	swarm = Swarm.new()
	swarm.game = game
	add_child(swarm)
	slab(12, 13, 0, 0, 0)
	for i in 2:
		post(Vector3(-5.2 + i * 10.4, 0, -1.2), 3.0)
	if order.is_empty():
		order = _pick_rooms()
	for r: String in order:
		call("room_" + r)
	_finish()
	_scenery()
	Kit.inst(self, k.mesh(Kit.mat(false)))
	_build_links()
	swarm.finish()
	dist = [0.0]
	for i in range(1, spine.size()):
		dist.append(dist[i - 1] + spine[i].p.distance_to(spine[i - 1].p))

# Every stage has ledges, a plunge and a chain; later stages add more rooms and a second plunge.
# Stage 1 always opens with ledges then the plunge, so both power-ups come early.
func _pick_rooms() -> Array:
	var extra := _shuffled(["fight", "movers", "fork", "altar", "steps"])
	var rooms: Array = ["ledges", "plunge", "chain"] + extra.slice(0, mini(1 + stage, 5))
	if stage >= 4:
		rooms.append("plunge")
	if stage == 1:
		return ["ledges", "plunge"] + _shuffled(rooms.slice(2))
	for tries in 20:
		rooms = _shuffled(rooms)
		var ok := true
		for i in rooms.size() - 1:
			ok = ok and rooms[i] != rooms[i + 1]
		if ok:
			break
	return rooms

func _shuffled(a: Array) -> Array:
	a = a.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a

func mark(p: Vector3, safe := true, mover: Node3D = null, chain := -1) -> void:
	spine.append({p = p, safe = safe, mover = mover, chain = chain})

# gap = empty space before the slab, x = sideways offset, dy = height change. Returns the centre of its top.
func slab(w: float, d: float, gap: float, x: float, dy: float, advance := true, on_spine := true) -> Vector3:
	var c := cur + Vector3(x, dy, -gap - d * 0.5)
	_solid(c - Vector3(0, 0.4, 0), Vector3(w, 0.8, d))
	k.box(c - Vector3(0, 0.12, 0), Vector3(w, 0.24, d), Kit.TRIM)
	k.box(c - Vector3(0, 0.5, 0), Vector3(w, 0.55, d), Kit.STONE, 1.0, 0.94)
	k.box(c - Vector3(0, 0.8 + minf(w, d) * 0.35, 0), Vector3(w * 0.9, minf(w, d) * 0.7, d * 0.9), Kit.STONE_DARK, 1.0, 0.3)
	var nx := maxi(1, roundi(w / 2.6))
	var nz := maxi(1, roundi(d / 2.6))
	var tw := (w - 0.5) / nx
	var td := (d - 0.5) / nz
	for i in nx:
		for j in nz:
			var tint: Color = Kit.STONE.lerp(Kit.STONE_DARK, rng.randf() * 0.35)
			k.box(c + Vector3(-w * 0.5 + 0.25 + tw * (i + 0.5), 0.01, -d * 0.5 + 0.25 + td * (j + 0.5)), Vector3(tw - 0.1, 0.04, td - 0.1), tint)
	if on_spine:
		mark(c)
	if advance:
		cur = c + Vector3(0, 0, -d * 0.5)
	return c

func _solid(c: Vector3, size: Vector3, b := Basis()) -> void:
	var s := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	s.shape = sh
	s.transform = Transform3D(b, c)
	body.add_child(s)

func post(p: Vector3, h: float, crown := true) -> void:
	k.box(p + Vector3(0, h * 0.5, 0), Vector3(0.55, h, 0.55), Kit.IRON, 0.7, 1.1)
	if crown:
		k.box(p + Vector3(0, h + 0.18, 0), Vector3(0.8, 0.36, 0.8), Kit.BONE, 0.5, 1.0)
	_solid(p + Vector3(0, h * 0.5, 0), Vector3(0.5, h, 0.5))

func tick(p: Vector3, roam: float) -> void:
	var t := Tick.new()
	t.game = game
	t.roam = roam
	t.position = p
	add_child(t)

func room_steps() -> void:
	for i in 5:
		var side := 1.0 if i % 2 == 0 else -1.0
		slab(3.0, 3.0, rng.randf_range(2.8, 3.6), side * rng.randf_range(1.2, 2.4), rng.randf_range(-2.6, -0.8))

# Small ledges stacked down a shaft. Each step is safe; skipping some is faster but needs a dash.
func room_ledges() -> void:
	var c := slab(7, 5, 3.0, 0, -4)
	pickup(c + Vector3(0, 0, -0.5), "DOUBLE JUMP")
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	for i in 5:
		slab(4.2, 4.2, 0.6, side * (2.6 if i == 0 else 5.0), rng.randf_range(-12.5, -9.0))
		side = -side

# One deadly drop. Beams on the way down are the careful route; ticks at the bottom are the bold one.
func room_plunge() -> void:
	var c := slab(8, 6, 3.0, 0, -2)
	pickup(c + Vector3(0, 0, -0.5), "SLAM")
	var lip := cur
	for i in 2:
		var b := lip + Vector3(3.6 if i == 0 else -3.6, -13.5 - i * 12.5, -3.4 - i * 3.0)
		k.box(b - Vector3(0, 0.12, 0), Vector3(6.0, 0.24, 2.4), Kit.TRIM)
		k.box(b - Vector3(0, 0.55, 0), Vector3(5.8, 0.7, 2.2), Kit.STONE, 1.0, 0.8)
		_solid(b - Vector3(0, 0.45, 0), Vector3(6.0, 0.9, 2.4))
	cur = lip
	var a := slab(17, 20, 1.0, 0, -38)
	swarm.add_nest(a, 17, 20, 150 + stage * 14)
	tick(a + Vector3(4.5, 0, -6), 2.4)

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

func room_fight() -> void:
	var c := slab(13, 17, 2.5, 0, -11)
	for s in [-1, 1]:
		post(c + Vector3(s * 5.6, 0, 6.5), 2.2)
		post(c + Vector3(s * 5.6, 0, -6.5), 2.2)
	swarm.add_nest(c, 13, 17, 80 + stage * 8)
	tick(c + Vector3(-2.6, 0, 1.5), 2.6)
	tick(c + Vector3(2.4, 0, -4.5), 2.6)

func room_chain() -> void:
	var c := slab(8, 5, 3.0, 0, -3)
	var dx := rng.randf_range(-7, 7)
	var drop := rng.randf_range(11, 15)
	var run := rng.randf_range(34, 42)
	var end := c + Vector3(dx, -drop, -run)
	for s in [-1.0, 1.0]:
		var a := c + Vector3(s * 2.0, 4.2, -2.0)
		var b := end + Vector3(s * 2.0, 3.0, 2.0)
		k.box(c + Vector3(s * 3.2, 2.3, -1.9), Vector3(0.6, 4.8, 0.6), Kit.IRON, 0.75, 1.1)
		k.box(c + Vector3(s * 2.4, 4.4, -1.9), Vector3(2.2, 0.45, 0.5), Kit.IRON_LIGHT)
		_solid(c + Vector3(s * 3.2, 2.3, -1.9), Vector3(0.5, 4.8, 0.5))
		k.box(b + Vector3(s * 1.2, -0.9, -1.5), Vector3(0.6, 4.4, 0.6), Kit.IRON, 0.75, 1.1)
		k.box(b + Vector3(s * 0.5, 0.2, -0.8), Vector3(1.9, 0.45, 0.5), Kit.IRON_LIGHT)
		_add_chain(a, b, 2.6)
	mark(c.lerp(end, 0.5) + Vector3(0, 1, 0), false, null, chains.size() - 2)
	cur = end + Vector3(0, 0, 5.0)
	slab(11, 13, 0, 0, 0)

func _add_chain(a: Vector3, b: Vector3, sag: float) -> void:
	var ch := {a = a, b = b, sag = sag, len = a.distance_to(b)}
	chains.append(ch)
	var n := int(ch.len / 0.62)
	for i in n:
		var t := (i + 0.5) / n
		var dir := chain_dir(ch, t)
		var bas := Basis.looking_at(dir, Vector3.UP)
		if i % 2 == 0:
			bas = bas * Basis(Vector3(0, 0, 1), PI * 0.5)
		links.append(Transform3D(bas, chain_at(ch, t)))

func chain_at(ch: Dictionary, t: float) -> Vector3:
	return ch.a.lerp(ch.b, t) - Vector3(0, ch.sag * 4.0 * t * (1.0 - t), 0)

func chain_dir(ch: Dictionary, t: float) -> Vector3:
	return (chain_at(ch, minf(t + 0.01, 1.0)) - chain_at(ch, maxf(t - 0.01, 0.0))).normalized()

# Closest chain to a point: {i, t, d}
func nearest_chain(p: Vector3) -> Dictionary:
	var best := {i = -1, t = 0.0, d = INF}
	for i in chains.size():
		var ch := chains[i]
		if p.z > ch.a.z + 3 or p.z < ch.b.z - 3:
			continue
		var t := clampf((p.z - ch.a.z) / (ch.b.z - ch.a.z), 0.0, 1.0)
		var d: float = chain_at(ch, t).distance_to(p)
		if d < best.d:
			best = {i = i, t = t, d = d}
	return best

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

func room_movers() -> void:
	slab(6, 5, 3.0, 0, -8)
	for i in 2:
		var m := AnimatableBody3D.new()
		m.sync_to_physics = false
		var s := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(4.0, 0.5, 4.0)
		s.shape = sh
		s.position.y = -0.25
		m.add_child(s)
		var mk := Kit.new()
		mk.baked = true
		mk.box(Vector3(0, -0.1, 0), Vector3(4, 0.2, 4), Kit.GOLD)
		mk.box(Vector3(0, 0.01, 0), Vector3(3.5, 0.03, 3.5), Kit.IRON)
		mk.box(Vector3(0, -0.45, 0), Vector3(3.8, 0.5, 3.8), Kit.IRON, 1.0, 0.5)
		Kit.inst(m, mk.mesh(Kit.mat(false)))
		var c := cur + Vector3(0, 0, -3.0 - 2.0 - i * 6.6)
		m.position = c
		add_child(m)
		movers.append({n = m, c = c, ph = i * PI, w = 3.0})
		mark(c, false, m)
	cur += Vector3(0, 0, -3.0 - 4.0 - 6.6)
	slab(6, 5, 3.0, 0, -2)

func room_fork() -> void:
	var a := slab(9, 6, 3.0, 0, -9)
	var keep := cur
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	# The harder side path: two small stones up to a chest.
	cur = a + Vector3(side * 4.5, 0, 0)
	slab(2.2, 2.2, 2.2, side * 2.6, 1.0, true, false)
	slab(2.2, 2.2, 2.6, side * 1.0, 1.0, true, false)
	var c := slab(4.5, 4.5, 2.8, -side * 0.6, 0.6, true, false)
	_chest(c)
	cur = keep
	# The plain path: a narrow beam.
	slab(1.6, 9, 2.6, 0, -1)
	slab(8, 7, 3.0, 0, -6)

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

func room_altar() -> void:
	var c := slab(9, 8, 3.0, 0, -7)
	var p := c + Vector3(2.8, 0, -1.0)
	k.box(p + Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 1.1), Kit.BONE, 1.0, 0.7)
	k.box(p + Vector3(0, 0.95, 0), Vector3(1.8, 0.2, 1.4), Kit.TRIM)
	k.box(p + Vector3(0, 1.06, 0), Vector3(1.3, 0.04, 0.95), Kit.BLOOD)
	k.box(p + Vector3(-0.85, 1.5, -0.6), Vector3(0.24, 3.0, 0.24), Kit.BONE, 0.2, 1.0, Basis(Vector3(0, 0, 1), -0.15))
	k.box(p + Vector3(0.85, 1.5, -0.6), Vector3(0.24, 3.0, 0.24), Kit.BONE, 0.2, 1.0, Basis(Vector3(0, 0, 1), 0.15))
	_solid(p + Vector3(0, 0.5, 0), Vector3(1.7, 1.0, 1.3))
	altars.append(p)

func _finish() -> void:
	var c := slab(12, 16, 2.0, 0, -18)
	finish_z = c.z
	for s in [-1.0, 1.0]:
		k.box(c + Vector3(s * 4.2, 3.0, 0), Vector3(1.0, 6.0, 1.0), Kit.BONE, 0.6, 1.0, Basis(Vector3(0, 0, 1), s * 0.12))
		_solid(c + Vector3(s * 4.2, 3.0, 0), Vector3(0.9, 6.0, 0.9))
	k.box(c + Vector3(0, 6.1, 0), Vector3(8.6, 0.8, 1.1), Kit.BONE, 0.85, 1.0)
	k.box(c + Vector3(0, 5.3, 0), Vector3(7.0, 0.7, 0.2), Kit.BLOOD)
	for i in 6:
		k.box(c + Vector3(-2.5 + i, 0.04, 0), Vector3(0.96, 0.05, 1.0), Kit.BONE if i % 2 else Kit.BLOOD_DEEP)

func _course_x(z: float) -> float:
	for i in spine.size() - 1:
		if z <= spine[i].p.z and z >= spine[i + 1].p.z:
			return lerpf(spine[i].p.x, spine[i + 1].p.x, (spine[i].p.z - z) / maxf(spine[i].p.z - spine[i + 1].p.z, 0.01))
	return spine[0].p.x if z > 0 else spine[-1].p.x

func _scenery() -> void:
	var z := 20.0
	while z > cur.z - 70.0:
		for s in [-1.0, 1.0]:
			var h := rng.randf_range(60, 130)
			var w := rng.randf_range(4, 10)
			var y := cur.y * clampf(z / cur.z, 0, 1) - rng.randf_range(0, 30)
			var p := Vector3(_course_x(z) + s * rng.randf_range(24, 60), y - 28 + h * 0.18, z + rng.randf_range(-5, 5))
			k.box(p, Vector3(w, h, w), Kit.STONE_DARK, rng.randf_range(0.25, 0.7), 1.2, Basis(Vector3.UP, rng.randf() * TAU))
		z -= 11.0

func _physics_process(dt: float) -> void:
	clock += dt
	for u in pickups:
		u.n.rotation.y = clock * 2.0
		u.n.visible = u.taken.size() < maxi(1, game.players.size())
	for m in movers:
		m.n.position = m.c + Vector3(sin(clock * 1.1 + m.ph) * m.w, 0, 0)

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
