extends Node3D
# All blood in one place: flying drops and floor stains, each a single draw call.
const Kit := preload("res://scripts/kit.gd")
const MAX := 160
const STAINS := 48

var drops: Array[Dictionary] = []
var mm := MultiMesh.new()
var stains := MultiMesh.new()
var stain_i := 0
var players: Array = []

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var k := Kit.new()
	k.box(Vector3(0, 0.12, 0), Vector3(0.28, 0.24, 0.28), Color("ff2b45"), 0.0, 1.0)
	k.box(Vector3(0, -0.08, 0), Vector3(0.28, 0.16, 0.28), Kit.BLOOD, 1.0, 0.35)
	_setup(mm, k.mesh(Kit.mat(false)), MAX)
	var s := Kit.new()
	for b in 5:
		var a := b * 2.4
		s.box(Vector3(cos(a) * 0.55 * (b * 0.35), 0, sin(a) * 0.5 * (b * 0.35)), Vector3(1.5 - b * 0.22, 0.02, 1.2 - b * 0.15), Kit.BLOOD_DEEP.lerp(Kit.BLOOD, 0.35), 1, 1, Basis(Vector3.UP, a))
	_setup(stains, s.mesh(Kit.mat(false)), STAINS)

func _setup(m: MultiMesh, me: Mesh, n: int) -> void:
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = me
	m.instance_count = n
	m.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = m
	i.custom_aabb = AABB(Vector3(-500, -500, -1500), Vector3(1000, 1000, 2000))
	add_child(i)

func clear() -> void:
	drops.clear()
	stain_i = 0
	stains.visible_instance_count = 0

func burst(pos: Vector3, n: int, avoid: Node = null) -> void:
	for i in n:
		if drops.size() >= MAX:
			break
		var a := randf() * TAU
		drops.append({p = pos + Vector3(0, 0.6, 0), v = Vector3(cos(a) * randf_range(1, 4.5), randf_range(4, 8), sin(a) * randf_range(1, 4.5)), floor = pos.y + 0.25, t = 0.0, avoid = avoid})

func stain(pos: Vector3) -> void:
	var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.3))
	stains.set_instance_transform(stain_i % STAINS, Transform3D(b, pos + Vector3(0, 0.03 + (stain_i % 5) * 0.004, 0)))
	stain_i += 1
	stains.visible_instance_count = mini(stain_i, STAINS)

func _physics_process(dt: float) -> void:
	var i := drops.size() - 1
	while i >= 0:
		var d := drops[i]
		d.t += dt
		var gone: bool = d.t > 14.0
		var pulled := false
		if d.t > 0.35:
			for pl in players:
				if pl.state == "dead" or (pl == d.avoid and d.t < 1.6):
					continue
				var to: Vector3 = pl.global_position + Vector3(0, 0.9, 0) - d.p
				if to.length() < 0.9:
					pl.gain_blood(1)
					gone = true
					break
				if to.length() < pl.magnet:
					d.v = to.normalized() * (12.0 + d.t)
					pulled = true
					break
		if not pulled:
			d.v.y -= 22.0 * dt
			if d.p.y <= d.floor and d.v.y < 0:
				d.v = Vector3.ZERO
				d.p.y = d.floor
		d.p += d.v * dt
		if gone:
			drops.remove_at(i)
		i -= 1
	mm.visible_instance_count = drops.size()
	for j in drops.size():
		mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, drops[j].t * 3.0), drops[j].p))
