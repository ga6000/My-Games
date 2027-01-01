extends Node3D
# Builds one stage: a round well with a path spiralling down inside it. Rooms are shuffled by the seed.
const Kit := preload("res://scripts/kit.gd")
const Foe := preload("res://scripts/foes.gd")
const Swarm := preload("res://scripts/swarm.gd")
var wall := 31.0             # inside radius of the well
var near := 13.0             # the path runs on one of two rings
var far := 21.0
const HEADROOM := 4.5

var game: Node
var swarm: Node3D
var rng := RandomNumberGenerator.new()
var k: RefCounted
var body: StaticBody3D
var th := 0.0                # where the path has got to: angle, ring, height, direction
var ring := 13.0
var y := 0.0
var way := 1.0
var shape := [0.0, 0.0, Basis()]  # half width, half length and turn of the last slab; [radius] for a round floor
var half := 0.0              # half length of the last piece, along the path
var placed: Array[Dictionary] = []  # {c, r}: every footing so far, to keep headroom
var spine: Array[Dictionary] = []   # {p: point, safe: can respawn here, mover: node or null, chain: index or -1, yaw}
var chains: Array[Dictionary] = []
var poles: Array[Dictionary] = []    # hanging chains: {x, z, top, low, hoop}
var signs: Array[Dictionary] = []    # lesson text: {i: from this footing on, t: title, s: what to do}
var need := ""                       # the move the next footing cannot be reached without
var movers: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var altars: Array[Vector3] = []
var given: Array = []                # [altar, racer] pairs already used
var foes: Array[Node3D] = []
var lines: Array[Dictionary] = []   # drop lines: {i, j, rings, got}: gold rings from footing i straight down to footing j
var solids: Array[Dictionary] = []  # extra things a drop line must miss: {c, r}
var goal := Vector3.ZERO
var bottom := 0.0
var dist: PackedFloat32Array = []
var links: Array[Transform3D] = []
var clock := 0.0
var stage := 1
var dive := 32.0

func build(stage_seed: int, order: Array = [], map: Dictionary = {}, lesson := "") -> void:
	dive = map.get("dive", 32.0)
	if not map.is_empty():
		wall = map.wall
		near = map.near
		far = map.far
	ring = near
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
	if lesson != "":
		order = []
		call("lesson_" + lesson)
	elif order.is_empty():
		order = _pick_rooms()
	if game.args.has("dump"): print(order)
	var since := 0
	for i in order.size():
		call("room_" + order[i])
		since += 1
		if since > 1 and not order[i] in ["chain", "fork"]:  # a fork's side stones sit where the turn would land
			_flip()
			since = 0
	if lesson != "":
		_gate()
	else:
		_finish()
		_drop_lines()
	_well()
	for m in k.storeys(Kit.mat(false), 18.0):
		Kit.inst(self, m)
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
	var extra := _shuffled(["fight", "movers", "fork", "altar", "beams", "hop", "bats", "puff", "sweep", "gaze", "gap", "span", "rise", "abyss", "pole"])
	var rooms: Array = ["plunge", "chain"] + extra.slice(0, 2 + stage)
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
	spine.append({p = p, safe = safe, mover = mover, chain = chain, yaw = 0.0, shape = shape, need = need})
	need = ""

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
	ring = far if ring == near else near
	way = -way
	var gap := 8.0 - 2.2
	half = 0.0
	if placed[-1].r > 3.2:  # leaving something wide: walk on a little first so the gap stays jumpable
		ring = far if ring == near else near
		way = -way
		half = placed[-1].r
		slab(4.4, 4.4, 1.8, 1.8)
		ring = far if ring == near else near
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
	shape = [w * 0.5, d * 0.5, b]
	_solid(c - Vector3(0, 0.4, 0), Vector3(w, 0.8, d), b)
	_solid(c - Vector3(0, 0.8 + minf(minf(w, d) * 0.6, 3.0) * 0.4, 0), Vector3(w * 0.65, minf(minf(w, d) * 0.6, 3.0) * 0.8, d * 0.65), b)
	k.box(c - Vector3(0, 0.19, 0), Vector3(w, 0.24, d), Kit.TRIM, 1, 1, b)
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
	shape = [r]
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
	r = minf(r, wall - ring - 1.0)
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
		slab(rng.randf_range(4.0, 5.0), rng.randf_range(3.8, 4.6), rng.randf_range(1.4, 2.0), rng.randf_range(1.6, 2.5), rng.randf_range(-1, 1))

func room_beams() -> void:
	for i in 3:
		slab(1.7, 7.0, 1.5, 1.7, 0.8 if i % 2 else -0.8)

# A free drop: long enough to feel, short enough to cost nothing.
func room_hop() -> void:
	slab(4.6, 4.6, 1.8, 1.8)
	arena(5.5, 0.6, rng.randf_range(11.0, 14.0))

func room_fight() -> void:
	var c := arena(7.5, 1.6, 2.2)
	_chest(c - fwd() * 1.0, 6, false)
	swarm.add_nest(c, minf(7.5, wall - ring - 1.0), 70 + stage * 8)
	foe("tick", c + out() * 3.5, 2.6)
	foe("tick", c - out() * 3.0 + fwd() * 2.0, 2.6)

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
		mk.box(Vector3(0, -0.17, 0), Vector3(4.2, 0.2, 4.2), Kit.GOLD)
		mk.box(Vector3(0, 0.01, 0), Vector3(3.7, 0.03, 3.7), Kit.IRON)
		mk.box(Vector3(0, -0.45, 0), Vector3(4.0, 0.5, 4.0), Kit.IRON, 1.0, 0.5)
		Kit.inst(m, mk.mesh(Kit.mat(false)))
		m.position = c
		m.basis = along()
		add_child(m)
		shape = [2.1, 2.1, along()]
		movers.append({n = m, c = c, ph = i * 2.1, v = out() * 2.4})
		mark(c, false, m)
	slab(4.6, 4.6, 1.7, 1.9)

# The plain path carries on; two smaller stones lead off towards the middle and a chest.
func room_fork() -> void:
	slab(4.4, 4.4, 1.8, 1.9)
	var a := step(5.0, 1.7, 1.9, 3.0)
	var inward := -out() if ring == far else out()
	var b := along()
	for tries in 8:   # the side stones need air around them too
		var clash := false
		for q in placed.slice(0, placed.size() - 2):
			for s: Array in [[5.6, 1.4], [9.6, 2.5]]:
				var c: Vector3 = a + inward * s[0] + Vector3(0, 1.0, 0)
				clash = clash or (Vector2(q.c.x - c.x, q.c.z - c.z).length() < q.r + s[1] + 0.6 and absf(q.c.y - c.y) < 4.2)
		if not clash:
			break
		y -= 1.0
		a = at()
		placed[-1].c = a
	_slab_at(a, b, 6.0, 5.0)
	mark(a)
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

# Bats over the gaps of an ordinary stair: strike from one to the next instead of jumping.
func room_bats() -> void:
	var p := at() + fwd() * half
	for i in 5:
		var c := slab(3.8, 3.8, 2.0, 2.0)
		foe("bat", (p + c - fwd() * 1.9) * 0.5 + Vector3(0, 2.9, 0))
		p = c + fwd() * 1.9
	slab(5.0, 5.0, 1.8, 1.8)

# Puffers in the middle of the way: walk round them, or bounce off the top and skip a stone.
func room_puff() -> void:
	for i in 4:
		var c := slab(5.6, 5.0, 1.8, 1.9)
		if i % 2 == 0:
			foe("puffer", c)

# Bone arms sweep a round floor. The chest sits just inside their reach.
func room_sweep() -> void:
	var r := minf(7.5, wall - ring - 1.0)
	var c := arena(r, 1.6, 2.2)
	foe("arm", c, r - 1.2, 1.15 * way)
	if stage >= 2:
		foe("arm", c + Vector3(0, 0.02, 0), r - 1.2, 1.15 * way)
		foes[-1].rotation.y = PI
	_chest(c + out() * (r - 2.6), 6, false)
	slab(4.4, 4.4, 1.8, 1.8)

# A gazer out in the open spits at whoever is on the stair.
func room_gaze() -> void:
	var inward := -out() if ring == far else out() * -0.6
	for i in 4:
		var c := slab(4.2, 4.2, 1.9, 2.0)
		if i == 1 or i == 3:
			foe("gazer", c + inward * 8.0 + Vector3(0, 2.4, 0))

# Too wide to jump: a dash in the air carries it.
func room_gap() -> void:
	slab(4.6, 4.6, 1.8, 1.8)
	for i in 2:
		need = "dash"
		slab(4.6, 4.6, 6.6, 1.0)

# A fall that hurts unless a dash breaks it on the way.
func room_dive() -> void:
	slab(4.6, 4.6, 1.8, 1.8)
	need = "dash"
	arena(7.5, -1.0, 23.0)

# Nothing to stand on but air and bats.
func room_span() -> void:
	slab(4.6, 4.6, 1.8, 1.8)
	for i in 2:
		var p := at() + fwd() * half
		need = "strike"
		var c := slab(5.0, 5.0, 11.0, 1.5)
		var q := c - fwd() * 2.5
		foe("bat", p.lerp(q, 0.36) + Vector3(0, 2.3, 0))
		foe("bat", p.lerp(q, 0.72) + Vector3(0, 2.9, 0))

# Down a little, then a ledge far above any jump.
func room_rise() -> void:
	slab(4.6, 4.6, 1.8, 7.5, 0.0, HEADROOM + 7.0)
	slab(4.6, 4.6, 1.6, 1.0, 0.0, HEADROOM + 7.0)
	need = "swirl"
	slab(5.4, 5.4, 5.6, -5.0)

# Far past deadly, with the hive at the bottom to land on.
func room_abyss() -> void:
	var c := slab(5.5, 5.0, 1.8, 1.9)
	need = "slam"
	var a := arena(8.5, -2.0, 41.0)
	swarm.add_nest(a, minf(8.5, wall - ring - 1.0), 130 + stage * 10)
	solids.append({c = (a + c) * 0.5 - Vector3(0, 400, 0), r = 1.0})

# Chains hanging straight down. The hooped one leaves you over nothing: swing off it.
func room_pole() -> void:
	slab(5.0, 5.0, 1.8, 1.9)
	_pole(3.0, 15.0, true)
	need = "pole"
	slab(5.0, 5.0, 7.4, 18.5)
	_pole(3.0, 13.0, false)
	need = "pole"
	arena(6.0, -2.4, 24.0)

# A chain `out` metres past the last footing, from above head height down `length` metres.
func _pole(gap: float, length: float, hoop: bool) -> void:
	var b := along(th + way * (half + gap * 0.5) / ring)
	var p := at() + fwd() * (half + gap)
	var top := p.y + 5.5
	poles.append({x = p.x, z = p.z, top = top, low = p.y - length, hoop = hoop})
	var n := int((top - p.y + length) / 0.62)
	for i in n:
		var bas := Basis(Vector3(1, 0, 0), PI / 2)
		if i % 2 == 0:
			bas = bas * Basis(Vector3(0, 0, 1), PI / 2)
		links.append(Transform3D(bas, Vector3(p.x, top - (i + 0.5) * 0.62, p.z)))
	# The gallows stand to one side, out of the run-up.
	var foot := at() + out() * 1.9 + fwd() * (half - 0.7)
	k.box(foot + Vector3(0, 3.0, 0), Vector3(0.6, 6.0, 0.6), Kit.IRON, 0.8, 1.1, b)
	_solid(foot + Vector3(0, 3.0, 0), Vector3(0.5, 6.0, 0.5), b)
	var arm := Vector3(p.x, foot.y, p.z) - foot
	k.box(foot + arm * 0.5 + Vector3(0, 5.8, 0), Vector3(0.5, 0.5, arm.length() + 0.8), Kit.IRON, 1, 1, Basis.looking_at(arm.normalized(), Vector3.UP))
	if hoop:
		for i in 10:
			var a := i * TAU / 10
			k.box(Vector3(p.x, p.y - length - 0.75, p.z) + b * Vector3(cos(a) * 0.75, sin(a) * 0.75, 0), Vector3(0.18, 0.52, 0.18), Kit.RED, 1, 1, b * Basis(Vector3(0, 0, 1), a))

# --- lessons -------------------------------------------------------------
# Short courses. Each can only be crossed with the move it teaches. {jump} and friends become the racer's own buttons.
func say(t: String, s: String) -> void:
	signs.append({i = spine.size(), t = t, s = s})

func lesson_starter() -> void:
	say("Run", "{run} to run, {look} to look around")
	slab(5.0, 5.0, 0.3, 0.6)
	say("Jump", "{jump} to jump. Hold it to go higher")
	slab(4.6, 4.6, 2.0, 0.4)
	slab(4.6, 4.6, 2.6, 0.4)
	slab(4.6, 4.6, 2.6, -1.2)
	say("Drop", "Step off. A short fall is free, and the mark below shows where you land")
	arena(5.0, 0.6, 7.0)
	slab(4.6, 4.6, 1.6, 1.6)
	say("Drop", "Deeper now. A black or white mark is safe, a red ring will hurt")
	arena(5.5, 0.4, 13.0)
	say("Chain", "Jump at the chain to ride it. {jump} lets go early")
	room_chain()

func lesson_dash() -> void:
	slab(4.6, 4.6, 1.6, 1.2)
	say("Dash", "Too far to jump. Jump, then {dash} in the air")
	need = "dash"
	slab(5.0, 5.0, 6.6, 1.0)
	need = "dash"
	slab(5.0, 5.0, 6.8, 1.0)
	say("Break a fall", "This one hurts. Step off, and {dash} on the way down: it takes 10 metres off the fall. Dash late and you land running")
	need = "dash"
	arena(7.5, -1.0, 24.0)

func lesson_strike() -> void:
	slab(4.6, 4.6, 1.6, 1.2)
	say("Homing strike", "Jump, and when the brackets close on the bat press {strike}. It pulls you through")
	for i in 2:
		var p := at() + fwd() * half
		need = "strike"
		var c := slab(5.0, 5.0, 8.4 if i == 0 else 12.5, 1.2)
		if i == 0:
			foe("bat", p.lerp(c - fwd() * 2.5, 0.5) + Vector3(0, 2.6, 0))
			say("Chain them", "Two bats, one breath. {strike}, and {strike} again")
		else:
			foe("bat", p.lerp(c - fwd() * 2.5, 0.34) + Vector3(0, 2.3, 0))
			foe("bat", p.lerp(c - fwd() * 2.5, 0.70) + Vector3(0, 2.9, 0))

func lesson_swirl() -> void:
	slab(5.0, 5.0, 1.6, 9.0, 0.0, HEADROOM + 7.0)
	say("Swirl", "Press {dash} twice. The second dash swirls up and forward")
	need = "swirl"
	slab(5.4, 5.4, 4.6, -4.6)
	say("Swirl", "Higher. Jump, {dash}, {dash}")
	need = "swirl"
	slab(5.4, 5.4, 5.8, -5.4)

func lesson_slam() -> void:
	slab(5.0, 5.0, 1.6, 1.2)
	say("Slam", "{slam} while falling. It homes in on what is below and bounces off it")
	need = "slam"
	var a := arena(7.0, -2.0, 30.0)
	swarm.add_nest(a, minf(7.0, wall - ring - 1.0), 90)
	slab(5.0, 5.0, 1.6, 1.8)
	say("Slam", "Deep enough to kill. Hit something alive and the fall is forgiven. Bare stone forgives nothing")
	need = "slam"
	var b := arena(8.0, -2.0, 42.0)
	swarm.add_nest(b, minf(8.0, wall - ring - 1.0), 130)

func lesson_pole() -> void:
	slab(5.0, 5.0, 1.6, 1.2)
	say("Long chain", "Jump to the hanging chain and slide down it")
	_pole(3.0, 12.0, false)
	need = "pole"
	arena(5.5, -2.0, 22.0)
	slab(5.0, 5.0, 1.6, 1.8)
	say("The hoop", "You will hang from the hoop. {jump} or push {run} to swing off it")
	_pole(3.0, 15.0, true)
	need = "pole"
	slab(5.4, 5.4, 7.0, 18.5)

# The end of a lesson: a red door on the next footing.
func _gate() -> void:
	arena(5.0, 1.4, 1.4)
	goal = at() + fwd() * 2.0
	bottom = y - 26.0
	mark(goal)
	_arch_gate(goal, along(), 0.55)

func _arch_gate(p: Vector3, b: Basis, s: float) -> void:
	for x in [-1.0, 1.0]:
		k.box(p + b * Vector3(x * 4.2 * s, 3.0 * s, 0), Vector3(1.0, 6.0, 1.0) * s, Kit.BONE, 0.6, 1.0, b * Basis(Vector3(0, 0, 1), x * 0.12))
		_solid(p + b * Vector3(x * 4.2 * s, 3.0 * s, 0), Vector3(0.9, 6.0, 0.9) * s, b)
	k.box(p + Vector3(0, 6.1, 0) * s, Vector3(8.6, 0.8, 1.1) * s, Kit.BONE, 0.85, 1.0, b)
	k.box(p + Vector3(0, 5.3, 0) * s, Vector3(7.0, 0.7, 0.3) * s, Kit.RED, 1, 1, b)

# One deadly drop. Beams on the way down are the careful route; the hive at the bottom is the bold one.
func room_plunge() -> void:
	var c := slab(6.5, 5.5, 1.7, 1.9)
	var lip := c + fwd() * 2.7
	var b := along()
	for i in 2:
		var q := lip + b * Vector3(3.4 if i == 0 else -3.4, -12.5 - i * 11.5, -3.0 - i * 2.4)
		k.box(q - Vector3(0, 0.12, 0), Vector3(5.6, 0.24, 2.6), Kit.TRIM, 1, 1, b)
		k.box(q - Vector3(0, 0.55, 0), Vector3(5.4, 0.7, 2.4), Kit.STONE, 1.0, 0.8, b)
		_solid(q - Vector3(0, 0.45, 0), Vector3(5.6, 0.9, 2.6), b)
		solids.append({c = q, r = 3.0})
	var a := arena(9.0, -2.0, 35.0)
	swarm.add_nest(a, minf(9.0, wall - ring - 1.0), 140 + stage * 12)
	foe("tick", a + out() * 4.0, 2.4)

func _solid(c: Vector3, size: Vector3, b := Basis()) -> void:
	var s := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	s.shape = sh
	s.transform = Transform3D(b, c)
	body.add_child(s)

func foe(kind: String, p: Vector3, roam := 2.5, spin := 1.0) -> void:
	var t := Foe.new()
	t.kind = kind
	t.game = game
	t.roam = roam
	t.reach = roam
	t.spin = spin
	t.position = p
	foes.append(t)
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

func _chest(c: Vector3, cost := 0, good := true) -> void:
	var n := Node3D.new()
	n.position = c
	add_child(n)
	var b := Kit.new()
	b.box(Vector3(0, 0.4, 0), Vector3(1.5, 0.8, 0.95), Kit.STONE_DARK, 1.0, 0.85)
	for s in [-1.0, 0.0, 1.0]:
		b.box(Vector3(s * 0.62, 0.42, 0), Vector3(0.16, 0.86, 1.02), Kit.GOLD if good else Kit.IRON_LIGHT, 1.0, 0.86)
	Kit.inst(n, b.mesh(Kit.mat(true)))
	var l := Kit.new()
	l.box(Vector3(0, 0.22, 0.48), Vector3(1.55, 0.44, 1.0), Kit.STONE_DARK, 0.7, 1.0)
	for s in [-1.0, 0.0, 1.0]:
		l.box(Vector3(s * 0.62, 0.23, 0.48), Vector3(0.17, 0.48, 1.06), Kit.GOLD if good else Kit.IRON_LIGHT, 0.72, 1.0)
	l.box(Vector3(0, 0.0, 1.02), Vector3(0.3, 0.36, 0.14), Kit.BLOOD)
	var lid := Kit.inst(n, l.mesh(Kit.mat(true)), Vector3(0, 0.8, -0.48))
	chests.append({p = c, lid = lid, open = [], cost = cost, good = good})

# The last lip hangs over the floor of the well: one more dive into a hive, then run for the gate.
func _finish() -> void:
	slab(5.0, 5.0, 1.7, 2.0)
	var lip := at()
	bottom = y - dive
	disc(Vector3(0, bottom, 0), wall + 0.5)
	var land := lip + fwd() * 7.0
	land.y = bottom
	goal = -Vector3(land.x, 0, land.z).normalized() * minf(16.0, wall - 7.0) + Vector3(0, bottom, 0)
	if dive > 30.0:
		swarm.add_nest(land, 9.0, 130 + stage * 10)
	mark(land)
	mark(goal)
	var b := Basis.looking_at((goal - land).normalized(), Vector3.UP)
	_arch_gate(goal, b, 1.0)
	for i in 6:
		k.box(goal + b * Vector3(-2.5 + i, 0.06, 0), Vector3(0.96, 0.06, 1.0), Kit.BONE if i % 2 else Kit.BLOOD_DEEP, 1, 1, b)

# --- drop lines ----------------------------------------------------------
# Look for places where a racer can step off one footing and steer a fall down to a much later one, then mark the way with rings.
# The rings are laid on the real arc of a fall, so the line always works. A ring cancels the fall so far.
const GRAV := 27.0
const TOP := 30.0

func fall_time(h: float) -> float:
	var v := 0.0
	var t := 0.0
	while h > 0.0:
		v = minf(v + GRAV / 60.0, TOP)
		h -= v / 60.0
		t += 1.0 / 60.0
	return t

# How far it is from the middle of a footing to its edge, going towards d.
func _edge(i: int, d: Vector3) -> float:
	var q: Array = spine[i].shape
	if q.size() == 1:
		return q[0]
	return minf(q[0] / maxf(absf(d.dot(q[2].x)), 0.001), q[1] / maxf(absf(d.dot(q[2].z)), 0.001))

func _try_line(i: int, j: int) -> Dictionary:
	var a: Vector3 = spine[i].p
	var b: Vector3 = spine[j].p
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var h := a.y - b.y
	if h < 20.0 or h > 62.0 or flat.length() < 3.5 or flat.length() > 19.0:
		return {}
	var d := flat.normalized()
	var lip := a + d * (_edge(i, d) + 0.5)
	var left := flat.length() - _edge(i, d) - 0.5
	if left < 0.5 and _edge(j, -d) < -left + 1.5:
		return {}
	left = maxf(left, 0.0)
	var t := fall_time(h)
	if left / t > 6.3:
		return {}
	var n := maxi(2, roundi(h / 11.0))
	var rings: Array[Vector3] = []
	var s := 5.0
	while s < h - 2.5:
		rings.append(lip + d * left * minf(fall_time(s) / t, 1.0) - Vector3(0, s, 0))
		s += (h - 5.0) / n
	# Anything in the way?
	var y := 1.5
	while y < h - 1.5:
		var p := lip + d * left * (fall_time(y) / t) - Vector3(0, y, 0)
		for list in [placed, solids]:
			for q in list:
				if q.c.distance_squared_to(a) < 0.5 or q.c.distance_squared_to(b) < 0.5:
					continue
				if p.y < q.c.y + 3.5 and p.y > q.c.y - 4.0 and Vector2(p.x - q.c.x, p.z - q.c.z).length() < q.r * (1.0 if q.r > 5.0 else 1.25) + 1.5:
					return {}
		for q in poles:
			if p.y < q.top and p.y > q.low - 3.0 and Vector2(p.x - q.x, p.z - q.z).length() < 2.6:
				return {}
		for ch in chains:
			for u in 12:
				if chain_at(ch, u / 11.0).distance_to(p) < 2.2:
					return {}
		y += 1.0
	return {i = i, j = j, lip = lip, dir = d, rings = rings, got = [-1, -1, -1, -1]}

func _drop_lines() -> void:
	# Keep the set that skips the most height without overlapping.
	var all: Array[Dictionary] = []
	for i in range(1, spine.size() - 2):
		if spine[i].mover or spine[i].chain >= 0:
			continue
		for j in range(i + 3, mini(i + 26, spine.size() - 1)):
			if spine[j].mover or spine[j].chain >= 0 or not spine[j].safe:
				continue
			if j == i + 1:
				continue
			var l := _try_line(i, j)
			if not l.is_empty():
				all.append(l)
	var best := {}
	var pick := func(self_ref: Callable, from: int) -> Array:
		if best.has(from):
			return best[from]
		var top := [0.0, []]
		for l in all:
			if l.i >= from:
				var rest: Array = self_ref.call(self_ref, l.j)
				var score: float = spine[l.i].p.y - spine[l.j].p.y - 6.0 + rest[0]
				if score > top[0]:
					top = [score, [l] + rest[1]]
		best[from] = top
		return top
	lines.assign(pick.call(pick, 1)[1])
	# A few shorter ones besides, so there is more than one way down.
	all.sort_custom(func(a, b): return a.rings.size() < b.rings.size())
	var extra := 0
	for l in all:
		if extra < 3 and lines.all(func(o): return absi(o.i - l.i) > 2 and absi(o.j - l.j) > 2 and o.rings.all(func(r): return l.rings.all(func(q): return q.distance_to(r) > 5.5))):
			lines.append(l)
			extra += 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var rk := Kit.new()
	for i in 12:
		var a := i * TAU / 12
		rk.box(out(a) * 2.3, Vector3(0.22, 0.3, 1.25), Kit.RED if i % 2 else Kit.PAPER, 1, 1, Basis(Vector3.UP, -a))
	mm.mesh = rk.mesh(Kit.near_fade(Kit.glow()))
	var spots: Array[Vector3] = []
	for l in lines:
		spots.append_array(l.rings)
		# Gold arrows on the floor point at the lip where the line starts.
		var b := Basis.looking_at(l.dir, Vector3.UP)
		for u in 3:
			for s in [-1.0, 1.0]:
				k.box(l.lip - l.dir * (0.9 + u * 0.75) + b * Vector3(s * 0.34, 0.06, 0), Vector3(0.95, 0.05, 0.26), Kit.RED, 1, 1, b * Basis(Vector3.UP, -s * 0.7))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i]))
	if not spots.is_empty():
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		add_child(inst)

func finished(p: Vector3) -> bool:
	return absf(p.y - goal.y) < 2.0 and Vector2(p.x - goal.x, p.z - goal.z).length() < 3.2

# The stone wall, with lanterns to read height by. Looks only: racers are kept in by their own script.
func _well() -> void:
	var n := 30
	var row := 3.6
	var top := 12.0
	var h := top
	var r := 0
	k.tile = Kit.BRICK if Kit.RED_DEEP < 0.4 else Kit.HIDE
	while h > bottom - row:
		var deep := clampf((top - h) / (top - bottom), 0, 1)
		var bleed := lerpf(Kit.RED_TOP, Kit.RED_DEEP, deep)
		for i in n:
			var a0 := (i + (r % 2) * 0.5) * TAU / n
			var a1 := a0 + TAU / n
			var tint: Color = Kit.WELL.lerp(Kit.WELL_DEEP, deep).lerp(Kit.STONE_DARK, rng.randf() * 0.22)
			if rng.randf() < bleed * 0.55:
				tint = Kit.BLOOD_DEEP.lerp(Kit.BLOOD, rng.randf() * bleed)
			var rr := wall + 1.0 + rng.randf() * 0.7
			k.quad(out(a0) * rr + Vector3(0, h - row, 0), out(a0) * rr + Vector3(0, h, 0), out(a1) * rr + Vector3(0, h, 0), out(a1) * rr + Vector3(0, h - row, 0), tint)
		h -= row
		r += 1
	# Black behind the blocks, so every joint reads as an ink line.
	for i in n:
		var a0 := i * TAU / n
		var a1 := a0 + TAU / n
		k.quad(out(a0) * (wall + 2.4) + Vector3(0, bottom - row, 0), out(a0) * (wall + 2.4) + Vector3(0, top, 0), out(a1) * (wall + 2.4) + Vector3(0, top, 0), out(a1) * (wall + 2.4) + Vector3(0, bottom - row, 0), Kit.INK)
	_dress(top)
	k.tile = Kit.STONE_TILE
	for i in n:  # rim
		var a := (i + 0.5) * TAU / n
		k.box(out(a) * (wall + 2.0) + Vector3(0, top + rng.randf_range(-0.5, 1.5), 0), Vector3(6.4, 2.5, 3.4), Kit.STONE, 0.95, 1, Basis.looking_at(out(a), Vector3.UP))

# What hangs on the wall: ribs, black arches, and then, deeper, pipes that carry the blood and the engine that drinks it.
func _dress(top: float) -> void:
	var ribs := 10
	for i in ribs:
		var a := (i + 0.5) * TAU / ribs
		var b := Basis.looking_at(-out(a), Vector3.UP)
		var h := top
		var seg := 0
		while h > bottom:
			var deep := clampf((top - h) / (top - bottom), 0, 1)
			var bleed := lerpf(Kit.RED_TOP, Kit.RED_DEEP, deep)
			var wc: Color = Kit.WELL.lerp(Kit.WELL_DEEP, deep)
			var c := out(a) * (wall + 0.5) + Vector3(0, h - 7.2, 0)
			k.tile = Kit.STONE_TILE
			k.box(c, Vector3(1.7, 14.4, 1.6), wc.lerp(Kit.STONE_DARK, 0.25), 1, 1, b)
			k.box(c + Vector3(0, 6.9, 0) - out(a) * 0.2, Vector3(2.5, 0.7, 2.2), Kit.TRIM, 1, 0.8, b)
			# Between the ribs: an arch with nothing behind it, or a piece of the engine.
			var m := a + TAU / ribs * 0.5
			var mb := Basis.looking_at(-out(m), Vector3.UP)
			var mc := out(m) * (wall + 0.9) + Vector3(0, h - 7.5, 0)
			if rng.randf() < 0.55 - bleed * 0.5:
				_arch(mc, mb, Kit.INK if not Kit.DARK else Kit.BLOOD_DEEP, wc.lerp(Kit.STONE_DARK, 0.4))
			elif rng.randf() < bleed * 1.6:
				k.tile = Kit.MACHINE
				var iron := Color("2a272a") if not Kit.DARK else Color("3a3438")
				k.box(mc, Vector3(5.5, 9.0, 1.8), iron, 0.9, 0.9, mb)
				for s in [-1.0, 0.0, 1.0]:
					k.lathe([[-5.4, 0.55, 0.55], [1.5, 0.55, 0.55], [1.6, 0.8, 0.8], [2.6, 0.8, 0.8]], 6, Kit.BLOOD if s == 0.0 else iron.lightened(0.15), mc + mb * Vector3(s * 1.7, 0, -1.3))
				k.box(mc + mb * Vector3(0, 3.4, -1.0), Vector3(4.6, 0.7, 0.8), Kit.BONE, 1, 1, mb)
			# Blood runs down the ribs, and it always runs towards the bottom.
			if rng.randf() < 0.1 + bleed * 1.3:
				var l := rng.randf_range(4.0, 14.0)
				k.box(c + mbase(b, rng.randf_range(-0.5, 0.5)) - out(a) * 0.86 + Vector3(0, 7.0 - l * 0.5, 0), Vector3(rng.randf_range(0.3, 0.9), l, 0.12), Kit.BLOOD, 1.0, 0.4, b)
			if bleed > 0.12:
				k.tile = Kit.MACHINE
				k.lathe([[-7.2, 0.42, 0.42], [7.2, 0.42, 0.42]], 6, Kit.BLOOD_DEEP.lerp(Kit.BLOOD, bleed), c + b * Vector3(1.7, 0, -0.5))
				k.lathe([[0.0, 0.62, 0.62], [0.9, 0.62, 0.62]], 6, Kit.IRON, c + b * Vector3(1.7, 0, -0.5))
			h -= 14.4
			seg += 1

func mbase(b: Basis, x: float) -> Vector3:
	return b * Vector3(x, 0, 0)

func _arch(c: Vector3, b: Basis, hole: Color, frame: Color) -> void:
	var w := 2.0
	var pts: Array[Vector3] = [Vector3(-w, -4.0, -0.95), Vector3(-w, 1.6, -0.95), Vector3(-w * 0.55, 3.2, -0.95), Vector3(0, 4.3, -0.95), Vector3(w * 0.55, 3.2, -0.95), Vector3(w, 1.6, -0.95), Vector3(w, -4.0, -0.95)]
	for i in 3:
		k.quad(c + b * pts[6 - i], c + b * pts[5 - i], c + b * pts[i + 1], c + b * pts[i], hole)
	for i in 6:
		var mid := (pts[i] + pts[i + 1]) * 0.5
		var d := pts[i + 1] - pts[i]
		k.box(c + b * mid, Vector3(0.45, d.length() + 0.3, 0.7), frame, 1, 1, b * Basis(Vector3(0, 0, 1), atan2(-d.x, d.y)))

func _physics_process(dt: float) -> void:
	clock += dt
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
			# How far outside that piece, by its own shape.
			var s: Array = spine[i].shape
			var v := p - q
			v.y = 0.0
			var d: float = v.length() - s[0]
			if s.size() > 1:
				v = v * s[2]
				d = maxf(absf(v.x) - s[0], absf(v.z) - s[1])
			if d < bd and v.length() < 14.0:
				bd = d
				here = i
	return mini(here + 1, spine.size() - 1) if here >= 0 else low
