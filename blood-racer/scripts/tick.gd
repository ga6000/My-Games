extends Node3D
# Blood tick: hops at the nearest racer, but stays on its own slab.
const Kit := preload("res://scripts/kit.gd")
var home := Vector3.ZERO
var roam := 4.0
var game: Node
var hop := 0.0
var from := Vector3.ZERO
var to := Vector3.ZERO
var wait := 0.5
var alive := true
var body: MeshInstance3D
static var shared: ArrayMesh

func _ready() -> void:
	if shared == null:
		var k := Kit.new()
		k.box(Vector3(0, 0.62, 0.15), Vector3(1.15, 0.7, 1.25), Kit.BLOOD, 0.75, 0.6)
		k.box(Vector3(0, 0.98, 0.1), Vector3(0.95, 0.3, 1.05), Kit.BONE, 0.45, 1.0)
		k.box(Vector3(0, 0.62, -0.62), Vector3(0.6, 0.42, 0.45), Kit.BONE, 0.7, 0.8)
		for s in [-1.0, 1.0]:
			k.box(Vector3(s * 0.17, 0.68, -0.86), Vector3(0.12, 0.12, 0.08), Color("14101c"))
			k.box(Vector3(s * 0.13, 0.34, -0.8), Vector3(0.09, 0.34, 0.1), Kit.BONE, 1.0, 0.1)
			for z in [-0.35, 0.1, 0.55]:
				k.box(Vector3(s * 0.75, 0.5, z), Vector3(0.6, 0.12, 0.13), Kit.STONE_DARK, 1, 1, Basis(Vector3(0, 0, 1), s * 0.5))
				k.box(Vector3(s * 1.0, 0.27, z), Vector3(0.11, 0.6, 0.11), Kit.STONE_DARK, 1.0, 0.3)
		shared = k.mesh(Kit.mat(true))
	body = Kit.inst(self, shared)
	home = global_position

func _physics_process(dt: float) -> void:
	if not alive or not game.racing:
		return
	var pl: Node3D = game.nearest_player(global_position)
	if hop > 0.0:
		hop = maxf(hop - dt / 0.45, 0.0)
		global_position = from.lerp(to, 1.0 - hop) + Vector3(0, sin(hop * PI) * 1.1, 0)
		return
	if pl == null:
		return
	var d := pl.global_position - global_position
	if d.length() > 9.0:
		return
	d.y = 0.0
	if d.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 8.0 * dt)
	wait -= dt
	body.scale = Vector3(1, 1.0 - 0.25 * clampf(1.0 - wait * 4.0, 0, 1), 1)
	if wait <= 0.0:
		wait = randf_range(0.6, 1.0)
		from = global_position
		to = from + d.limit_length(2.6)
		var off := (to - home).limit_length(roam)
		to = home + off
		to.y = home.y
		hop = 1.0
		body.scale = Vector3.ONE

func die(by: Node = null) -> void:
	if not alive:
		return
	alive = false
	game.blood.burst(global_position, 7)
	game.blood.stain(Vector3(global_position.x, home.y, global_position.z))
	if by:
		by.heal(1)
	queue_free()
