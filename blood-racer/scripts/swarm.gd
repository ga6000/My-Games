extends Node3D
# The hive. Hundreds of small squirmers kept in plain arrays and drawn in one call, so they stay cheap on a small PC.
# Only nests with a racer nearby are simulated.
const Kit := preload("res://scripts/kit.gd")
const HEAL := 0.03          # hearts per squirmer
const SPEED := 5.2
const REGROW := 5.0        # seconds until a dead one crawls back out, so the second racer has a hive to land in

var game: Node
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var yaw := PackedFloat32Array()
var gone := PackedFloat32Array()   # above 0 = dead, counting down
var grow := PackedFloat32Array()   # 0..1 size while crawling out
var fresh := PackedByteArray()     # still carries blood
var nests: Array[Dictionary] = []  # {c, r, a, b}: squirmers a..b live on this round floor
var mm := MultiMesh.new()
var frame := 0
var cost_us := 0           # how long the last tick took, for the F3 readout

func _spot(n: Dictionary) -> Vector3:
	var a := randf() * TAU
	return n.c + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * n.r

func add_nest(c: Vector3, radius: float, n: int) -> void:
	var nest := {c = c, r = radius - 0.7, a = pos.size(), b = pos.size() + n}
	nests.append(nest)
	for i in n:
		pos.append(_spot(nest))
		vel.append(Vector3.ZERO)
		yaw.append(randf() * TAU)
		gone.append(0.0)
		grow.append(1.0)
		fresh.append(1)

# Each one wriggles along its own length, timed by a per-squirmer phase. Made once: a new shader per stage would stall the start.
const SKIN := """
shader_type spatial;
render_mode unshaded;
void vertex() {
	float w = sin(TIME * 13.0 + INSTANCE_CUSTOM.x * 6.28 + VERTEX.z * 6.0);
	VERTEX.x += w * 0.16 * (0.4 + abs(VERTEX.z));
	VERTEX.y *= 1.0 + 0.16 * sin(TIME * 11.0 + INSTANCE_CUSTOM.x * 9.0 + VERTEX.z * 5.0);
	float l = 0.62 + 0.42 * max(NORMAL.y, 0.0) + 0.16 * NORMAL.x;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2)) * l;
}
void fragment() { ALBEDO = COLOR.rgb; }
"""
static var skin := Kit._shader(SKIN)

func finish() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var k := Kit.new()
	k.box(Vector3(0, 0.2, -0.36), Vector3(0.34, 0.3, 0.26), Kit.BONE, 0.7, 0.9)
	k.box(Vector3(0, 0.24, -0.08), Vector3(0.46, 0.42, 0.36), Kit.BLOOD, 0.7, 0.9)
	k.box(Vector3(0, 0.18, 0.24), Vector3(0.36, 0.32, 0.34), Kit.BLOOD_DEEP.lerp(Kit.BLOOD, 0.5), 0.7, 0.9)
	k.box(Vector3(0, 0.12, 0.56), Vector3(0.2, 0.18, 0.4), Kit.BLOOD_DEEP, 0.7, 0.9)
	for s in [-1.0, 1.0]:
		k.box(Vector3(s * 0.1, 0.12, -0.54), Vector3(0.06, 0.08, 0.16), Kit.BONE, 0.6, 0.6)
	var m := skin
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true  # the Compatibility renderer draws black if only custom data is on
	mm.use_custom_data = true
	mm.mesh = k.mesh(m)
	mm.instance_count = pos.size()
	for i in pos.size():
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
		_place(i)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-40, -400, -40), Vector3(80, 420, 80))
	add_child(mi)

func _place(i: int) -> void:
	var s := grow[i] if gone[i] <= 0.0 else 0.0
	mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw[i]).scaled(Vector3.ONE * maxf(s, 0.001) * (0.85 + (i % 5) * 0.09)), pos[i]))

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_step(dt)
	cost_us = Time.get_ticks_usec() - t0

func _step(dt: float) -> void:
	frame += 1
	var dt2 := dt * 2.0  # each squirmer moves every second tick, which halves the work
	for n in nests:
		var prey: Node3D = null
		var pd := INF
		var awake := false
		for p in game.players:
			var d: Vector3 = p.global_position - n.c
			if d.length() < 65.0:
				awake = true
			if p.state == "dead" or p.finished > 0.0 or Vector2(d.x, d.z).length() > n.r + 4 or d.y < -1.5:
				continue
			if d.length() < pd:
				pd = d.length()
				prey = p
		if not awake:
			continue
		for i in range(n.a + (frame + n.a) % 2, n.b, 2):
			if gone[i] > 0.0:
				gone[i] -= dt2
				if gone[i] <= 0.0:
					grow[i] = 0.0
					pos[i] = _spot(n)
				else:
					continue
			grow[i] = minf(grow[i] + dt2 * 2.0, 1.0)
			# Thinking is spread over 6 ticks; moving happens every tick.
			if (i + frame / 2) % 3 == 0:
				var aim: Vector3
				if prey and game.racing:
					# They crowd below a falling racer and ring a standing one.
					var a := i * 2.399 + frame * 0.006
					var r := 0.2 + (i % 23) * 0.25
					aim = prey.global_position + Vector3(cos(a) * r, 0, sin(a) * r) - pos[i]
				else:
					var a := i * 1.7 + floorf(frame * 0.01 + i * 0.37) * 2.1
					aim = Vector3(cos(a), 0, sin(a)) * 1.2
				aim.y = 0
				var sp := SPEED * (0.75 + (i % 7) * 0.08)
				vel[i] = vel[i].lerp(aim.limit_length(1.0) * (sp if prey else 1.2), 0.55)
				if vel[i].length_squared() > 0.1:
					yaw[i] = lerp_angle(yaw[i], atan2(-vel[i].x, -vel[i].z), 0.6)
			pos[i] = n.c + (pos[i] + vel[i] * dt2 - n.c).limit_length(n.r)
			_place(i)
		for p in game.players:
			if p.state == "run" and p.bite_cd <= 0.0 and p.hurt_t <= 0.0 and p.solid() and absf(p.global_position.y - n.c.y) < 0.7:
				for i in range(n.a, n.b):
					if gone[i] <= 0.0 and grow[i] > 0.8 and pos[i].distance_squared_to(p.global_position) < 0.45:
						p.bite()
						break

# The nearest living squirmer to fall on to from p, or INF.
func below(p: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for n in nests:
		if p.y < n.c.y + 1.0 or p.y > n.c.y + 60.0 or Vector2(p.x - n.c.x, p.z - n.c.z).length() > n.r + 12.0:
			continue
		for i in range(n.a, n.b):
			if gone[i] <= 0.0:
				var d: float = Vector2(pos[i].x - p.x, pos[i].z - p.z).length_squared() + (p.y - n.c.y) * 2.0
				if d < bd:
					bd = d
					best = pos[i]
	return best

# Kill everything within r of p (inside the arc facing f, if f is given). Returns how many died.
func kill(p: Vector3, r: float, f := Vector3.ZERO) -> int:
	var c := 0
	for n in nests:
		if absf(p.y - n.c.y) > 3.0 or Vector2(p.x - n.c.x, p.z - n.c.z).length() > n.r + r:
			continue
		for i in range(n.a, n.b):
			if gone[i] > 0.0:
				continue
			var d := pos[i] - p
			d.y = 0
			var l := d.length()
			if l < r and (f == Vector3.ZERO or l < 0.9 or d.dot(f) > 0.1 * l):
				c += 1
				gone[i] = REGROW + randf() * 2.0
				if c % 5 == 1:
					game.blood.stain(pos[i])
				if fresh[i]:
					fresh[i] = 0
					if randf() < 0.18:
						game.blood.burst(pos[i], 1)
				_place(i)
	return c
