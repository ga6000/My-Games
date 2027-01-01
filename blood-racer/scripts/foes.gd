extends Node3D
# Everything alive that gets in the way. None of it takes hearts: it shoves, blocks, slows or bounces.
#   tick    hops at you and shoves. Strike it, or jump on it.
#   bat     hangs over a gap. Strike it to be pulled through the air.
#   gazer   spits a slow orb that shoves. Strike it.
#   puffer  swells and shrinks. Land on it for a big bounce; its sides shove while it is swollen. Slash it to clear the way.
#   arm     a bone arm sweeping round a post. Jump it. Nothing kills it.
const Kit := preload("res://scripts/kit.gd")
const REGROW := 5.0      # popped ones come back, so the second racer and the next lap meet them too

var kind := "tick"
var game: Node
var home := Vector3.ZERO
var alive := true
var gone := 0.0
var worth := 2
var hook := true         # can a strike home in on it
var clock := 0.0
var body: MeshInstance3D
# tick
var roam := 4.0
var hop := 0.0
var from := Vector3.ZERO
var to := Vector3.ZERO
var wait := 0.5
# gazer
var orb: MeshInstance3D
var orb_v := Vector3.ZERO
var orb_t := 0.0
# arm
var reach := 6.0
var spin := 1.0
var size := 1.0          # puffer
static var shared := {}

func _ready() -> void:
	home = position
	clock = absf(home.x * 1.7 + home.z * 2.3)
	hook = kind in ["tick", "bat", "gazer"]
	if not shared.has(kind):
		shared[kind] = _model()
	body = Kit.inst(self, shared[kind])
	body.visibility_range_end = 95.0
	if kind == "arm":
		body.scale.x = reach / 6.0
	if kind == "gazer":
		if not shared.has("orb"):
			var k := Kit.new()
			for b in 3:
				k.box(Vector3.ZERO, Vector3.ONE * 0.62, [Color("ff9df2"), Color("ffe3fb"), Color("d65fd0")][b], 1, 1, Basis(Vector3(1, b, 2).normalized(), b * 0.9))
			shared.orb = k.mesh(Kit.mat(false, false))
		orb = Kit.inst(self, shared.orb)
		orb.top_level = true
		orb.visible = false

func _model() -> ArrayMesh:
	var k := Kit.new()
	match kind:
		"tick":
			k.box(Vector3(0, 0.62, 0.15), Vector3(1.15, 0.7, 1.25), Kit.BLOOD, 0.75, 0.6)
			k.box(Vector3(0, 0.98, 0.1), Vector3(0.95, 0.3, 1.05), Kit.BONE, 0.45, 1.0)
			k.box(Vector3(0, 0.62, -0.62), Vector3(0.6, 0.42, 0.45), Kit.BONE, 0.7, 0.8)
			for s in [-1.0, 1.0]:
				k.box(Vector3(s * 0.17, 0.68, -0.86), Vector3(0.12, 0.12, 0.08), Color("14101c"))
				for z in [-0.35, 0.1, 0.55]:
					k.box(Vector3(s * 0.75, 0.5, z), Vector3(0.6, 0.12, 0.13), Color("4a4560"), 1, 1, Basis(Vector3(0, 0, 1), s * 0.5))
					k.box(Vector3(s * 1.0, 0.27, z), Vector3(0.11, 0.6, 0.11), Color("4a4560"), 1.0, 0.3)
		"bat":
			k.box(Vector3.ZERO, Vector3(0.85, 0.8, 0.8), Color("6a5f8f"), 0.7, 0.8)
			k.box(Vector3(0, 0.05, -0.38), Vector3(0.5, 0.42, 0.12), Color("ffd35c"))
			k.box(Vector3(0, 0.05, -0.45), Vector3(0.16, 0.34, 0.06), Color("14101c"))
			for s in [-1.0, 1.0]:
				k.box(Vector3(s * 0.28, 0.5, 0), Vector3(0.2, 0.5, 0.16), Color("6a5f8f"), 0.1, 1.0)
				k.box(Vector3(s * 0.85, 0.15, 0.05), Vector3(1.0, 0.1, 0.62), Color("9c8cc9"), 1, 1, Basis(Vector3(0, 0, 1), s * 0.35))
				k.box(Vector3(s * 1.55, 0.22, 0.1), Vector3(0.75, 0.08, 0.42), Color("6a5f8f"), 1, 1, Basis(Vector3(0, 0, 1), -s * 0.35))
		"gazer":
			k.box(Vector3.ZERO, Vector3(1.3, 1.25, 1.2), Kit.BONE, 0.72, 0.72)
			k.box(Vector3(0, 0, -0.56), Vector3(0.78, 0.72, 0.2), Color("fff6e6"))
			k.box(Vector3(0, 0, -0.68), Vector3(0.36, 0.46, 0.08), Color("d65fd0"))
			for i in 5:
				var a := i * TAU / 5
				k.box(Vector3(cos(a) * 0.4, -0.95, sin(a) * 0.4), Vector3(0.16, 0.9, 0.16), Color("d65fd0"), 1.0, 0.1)
		"puffer":
			for b in 3:
				k.box(Vector3(0, 1.15, 0), Vector3(2.1, 1.9, 2.1), [Color("6fe3c4"), Color("57c2a8"), Color("8af0d6")][b], 0.7, 0.7, Basis(Vector3.UP, b * TAU / 12))
			k.box(Vector3(0, 2.12, 0), Vector3(1.5, 0.16, 1.5), Color("fff6e6"), 0.8, 1.0)
			for i in 8:
				var a := i * TAU / 8
				k.box(Vector3(cos(a) * 1.35, 1.1, sin(a) * 1.35), Vector3(0.7, 0.26, 0.26), Kit.BONE, 1, 1, Basis(Vector3.UP, -a))
		"arm":
			k.box(Vector3(0, 0.9, 0), Vector3(1.0, 1.8, 1.0), Kit.BONE, 0.7, 1.0)
			for i in 6:
				var x := 0.9 + i * 0.95
				k.box(Vector3(x, 0.75, 0), Vector3(0.9, 0.42, 0.42), Kit.BONE if i % 2 else Color("b8ab92"), 0.8, 0.8)
			k.box(Vector3(6.1, 0.75, 0), Vector3(0.7, 0.7, 0.7), Color("d65fd0"), 0.6, 0.6)
	return k.mesh(Kit.mat(true))

func mid() -> Vector3:
	return global_position + Vector3(0, 0.7 if kind == "tick" else (1.0 if kind == "puffer" else 0.0), 0)

func _physics_process(dt: float) -> void:
	clock += dt
	if not alive:
		gone -= dt
		if gone <= 0.0:
			alive = true
			visible = true
			position = home
			reset_physics_interpolation()
		return
	var pl: Node3D = game.nearest_player(global_position)
	if pl == null or pl.global_position.distance_to(global_position) > 50.0:
		return
	call("_" + kind, dt, pl)

func _near(r: float, low: float, high: float) -> Array:
	return game.players.filter(func(p):
		var d: Vector3 = p.global_position - global_position
		return p.solid() and d.y > low and d.y < high and Vector2(d.x, d.z).length() < r)

func _tick(dt: float, pl: Node3D) -> void:
	for p in _near(1.15, -1.2, 1.5):
		if p.global_position.y - global_position.y > 0.3 and p.velocity.y < 0.0:
			pop(p)
			p.bounce(10.0)
		else:
			p.shove(global_position, 9.0)
	if hop > 0.0:
		hop = maxf(hop - dt / 0.45, 0.0)
		global_position = from.lerp(to, 1.0 - hop) + Vector3(0, sin(hop * PI) * 1.1, 0)
		return
	var d := pl.global_position - global_position
	if d.length() > 9.0 or not game.racing:
		return
	d.y = 0.0
	if d.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 8.0 * dt)
	wait -= dt
	body.scale = Vector3(1, 1.0 - 0.25 * clampf(1.0 - wait * 4.0, 0, 1), 1)
	if wait <= 0.0:
		wait = randf_range(0.6, 1.0)
		from = global_position
		to = home + (from + d.limit_length(2.6) - home).limit_length(roam)
		to.y = home.y
		hop = 1.0
		body.scale = Vector3.ONE

func _face(pl: Node3D, dt: float) -> void:
	var d := pl.global_position - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 5.0 * dt)

func _bat(dt: float, pl: Node3D) -> void:
	position = home + Vector3(0, sin(clock * 2.2) * 0.35, 0)
	body.scale.y = 1.0 + 0.18 * sin(clock * 15.0)
	_face(pl, dt)

func _gazer(dt: float, pl: Node3D) -> void:
	position = home + Vector3(0, sin(clock * 1.3) * 0.6, 0)
	_face(pl, dt)
	if not orb.visible:
		orb_t -= dt
		var eye := pl.global_position + Vector3(0, 0.9, 0) - global_position
		if orb_t <= 0.0 and eye.length() < 26.0 and game.racing and pl.solid():
			orb.visible = true
			orb.global_position = global_position + eye.normalized() * 1.2
			orb.reset_physics_interpolation()
			orb_v = eye.normalized() * 10.0
			orb_t = 3.2
		return
	orb_t -= dt
	orb_v = orb_v.lerp((pl.global_position + Vector3(0, 0.9, 0) - orb.global_position).normalized() * 10.0, 0.9 * dt)
	orb.global_position += orb_v * dt
	orb.rotation += Vector3(3, 5, 0) * dt
	for p in game.players:
		if p.global_position.distance_to(orb.global_position - Vector3(0, 0.9, 0)) < 1.1:
			if p.slash_t > 0.0 or not p.solid():
				p.game.blood.sparks(orb.global_position, 8, Color("ff9df2"))
			else:
				p.shove(orb.global_position - orb_v, 10.0)
			orb_t = 0.0
	if orb_t <= 0.0:
		orb.visible = false
		orb_t = 1.6

func _puffer(_dt: float, _pl: Node3D) -> void:
	size = lerpf(0.55, 1.0, smoothstep(-0.35, 0.35, sin(clock * 2.0)))
	body.scale = Vector3.ONE * size
	for p in _near(1.35 * size + 0.4, -1.4, 2.5 * size + 0.3):
		if p.global_position.y - global_position.y > 1.3 * size and p.velocity.y < 1.0:
			p.bounce(17.5)
			game.audio.play("boing")
			p.add_flow(self)
		elif size > 0.8:
			p.shove(global_position, 9.0)

func _arm(dt: float, _pl: Node3D) -> void:
	rotation.y = wrapf(rotation.y + spin * dt, -PI, PI)
	var x := global_transform.basis.x
	for p in _near(reach + 0.9, -0.9, 1.25):
		var d: Vector3 = p.global_position - global_position
		d.y = 0
		var along := clampf(d.dot(x), 0.0, reach + 0.4)
		if d.distance_to(x * along) < 0.62:
			p.shove(p.global_position - x.cross(Vector3.UP) * -signf(spin) - x * 0.2, 11.0)

# Struck, slashed, stomped or slammed.
func pop(by: Node = null) -> void:
	if not alive or kind == "arm":
		return
	alive = false
	gone = REGROW
	visible = false
	if orb:
		orb.visible = false
	if worth > 0:  # a foe that keeps growing back runs dry
		worth -= 1
		game.blood.burst(mid(), 5 if kind == "tick" else 3)
	game.blood.sparks(mid(), 12, {"tick": Color("ff2b45"), "bat": Color("ffd35c"), "gazer": Color("ff9df2"), "puffer": Color("8af0d6")}[kind])
	if by:
		by.killed(1.0 if kind == "tick" else 0.34)
