extends Node3D
# The death-save: a bone idol bursts up around the racer, gold shards spiral out, then it shatters.
const Kit := preload("res://scripts/kit.gd")
const TIME := 1.3
const SHARDS := 36
var t := 0.0
var who: Node3D
var idol: MeshInstance3D
var halo: MeshInstance3D
var mm := MultiMesh.new()

# Built once and kept: making it in the middle of a fall froze the picture for a moment.
static var made := {}
static var skin := Kit.glow()

static func _make() -> void:
	var k := Kit.new()
	var gold := Kit.RED
	k.box(Vector3(0, 0.0, 0), Vector3(1.0, 0.95, 0.5), Kit.BONE, 1.0, 0.55)          # ribs
	for y in [-0.2, 0.05, 0.3]:
		k.box(Vector3(0, y, 0.27), Vector3(0.95, 0.09, 0.08), gold)
	k.box(Vector3(0, 0.05, 0.3), Vector3(0.36, 0.42, 0.2), Kit.RED, 1.0, 0.25)  # heart
	k.box(Vector3(0, 0.95, 0), Vector3(0.85, 0.75, 0.6), Kit.BONE, 1.0, 0.7)           # skull
	for s in [-1.0, 1.0]:
		k.box(Vector3(s * 0.2, 0.98, 0.31), Vector3(0.2, 0.22, 0.06), Kit.RED)
		k.box(Vector3(s * 0.62, 1.5, 0), Vector3(0.22, 0.9, 0.22), gold, 0.1, 1.0, Basis(Vector3(0, 0, 1), -s * 0.45))
		k.box(Vector3(s * 0.85, 0.5, 0), Vector3(0.24, 1.1, 0.24), Kit.BONE, 0.5, 1.0, Basis(Vector3(0, 0, 1), -s * 0.7))
	made.idol = k.mesh(skin)
	var h := Kit.new()
	for i in 12:
		var a := i * TAU / 12
		h.box(Vector3(cos(a), sin(a), 0) * 2.1, Vector3(0.9 if i % 2 else 1.5, 0.16, 0.05), gold, 1, 1, Basis(Vector3(0, 0, 1), a))
	made.halo = h.mesh(skin)
	var s := Kit.new()
	s.box(Vector3.ZERO, Vector3(0.24, 0.5, 0.12), Color.WHITE, 0.0, 1.0)
	made.shard = s.mesh(skin)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if made.is_empty():
		_make()
	idol = Kit.inst(self, made.idol)
	halo = Kit.inst(self, made.halo)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = made.shard
	mm.instance_count = SHARDS
	for i in SHARDS:
		mm.set_instance_color(i, [Kit.RED, Kit.BONE, Kit.RED][i % 3])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3.ONE * -12, Vector3.ONE * 24)
	add_child(mi)
	_process(0.0)

func _process(dt: float) -> void:
	t += dt / TIME
	if t >= 1.0:
		queue_free()
		return
	if is_instance_valid(who):
		global_position = who.global_position
	var rise := ease(minf(t / 0.3, 1.0), 0.3)
	var gone := clampf((t - 0.72) / 0.28, 0.0, 1.0)
	var face: float = who.yaw if is_instance_valid(who) else 0.0
	var spin := (1.0 - rise) * TAU
	idol.position = Vector3(0, 1.0 + rise * 2.3, 0)
	idol.basis = Basis(Vector3.UP, face + spin).scaled(Vector3.ONE * maxf(rise * 1.35 * (1.0 - gone), 0.001))
	halo.position = idol.position + Vector3(0, 0.3, 0)
	halo.basis = Basis(Vector3.UP, face) * Basis(Vector3(0, 0, 1), t * 4.0).scaled(Vector3.ONE * maxf(rise * (1.0 + gone * 1.6) * (1.0 - gone), 0.001))
	for i in SHARDS:
		var a := i * 2.399 + t * 7.0
		var r := 0.7 + rise * 1.7 + gone * 4.0
		var y := 0.2 + fposmod(i * 0.37 + t * 2.2, 1.0) * 4.2
		var b := Basis(Vector3.UP, -a) * Basis(Vector3(1, 0, 0), t * 9.0 + i)
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * maxf(1.0 - gone, 0.001)), Vector3(cos(a) * r, y, sin(a) * r)))
