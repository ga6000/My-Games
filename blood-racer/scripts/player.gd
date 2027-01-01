extends CharacterBody3D
# One racer: run, jump, dash, slash, slide on chains. Reads one controller (or a keyboard half).
const Kit := preload("res://scripts/kit.gd")

const RUN := 7.8
const JUMP := 10.2
const GRAV := 27.0
const COYOTE := 0.13     # can still jump this long after leaving a ledge
const BUFFER := 0.14     # a jump pressed this early still counts on landing
const DASH_SPEED := 16.0
const DASH_TIME := 0.18
const DASH_WAIT := 0.8
const TANK_FULL := 40.0
const HEARTS := 5
const SAFE_FALL := 16.0      # metres you can drop for free
const FALL_STEP := 3.5       # every this many metres past that costs one heart
const MAX_FALL := 36.0
const LOST := 48.0           # fall further than this past your last footing and the well takes you, dash or no dash
const SLAM_SPEED := 46.0

var game: Node
var id := 0
var device := 0          # controller number, or -1 / -2 for the two keyboard halves
var state := "run"       # run, chain, saved (death-save animation), dead
var health := float(HEARTS)
var max_health := float(HEARTS)
var bite_cd := 0.0
var fall_from := 0.0     # height the current fall is measured from; dash and double jump reset it
var air_dashes := 1
var slam := 0.0          # above 0 while slamming
var saved_t := 0.0
var saves := 0
var blood := 0
var items: Array[String] = []
var magnet := 2.6
var place := 1
var progress := 0.0
var finished := 0.0
var yaw := 0.0           # the camera belongs to the player: right stick or mouse turns it, nothing else takes it over
var pitch := -0.5
var tilt := 0.0          # a little extra down-look while falling fast
var drop_from := 0.0     # height of the last footing
var next_i := 1          # the next landing on the path
var facing := 0.0
var safe_i := 0
var last_ground := Vector3.ZERO
var coyote := 0.0
var buffer := 0.0
var jumped := false      # rising from a jump, so letting go cuts it short
var air_jumps := 0
var dash_t := 0.0
var dash_cd := 0.0
var slash_t := 0.0
var slash_cd := 0.0
var hurt_t := 0.0
var dead_t := 0.0
var chain_i := -1
var chain_t := 0.0
var chain_v := 0.0
var chain_cd := 0.0
var was := {}
var wins := 0
var total := 0.0
var offers: Array = []
var pick := 0
var last_side := 0
var ready_up := false
var anim := 0.0
var msg := ""
var msg_t := 0.0

var rig: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var fill: MeshInstance3D
var arc: MeshInstance3D
var guide: MeshInstance3D    # gold chevrons over the next landing, drawn only in this racer's view
var marks: Array[MeshInstance3D] = []  # landing marker: safe, hurts, deadly

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	var s := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.38
	sh.height = 1.6
	s.shape = sh
	s.position.y = 0.8
	add_child(s)
	_build_rig()

func _build_rig() -> void:
	var c: Color = Kit.P_COLORS[id]
	var dark := Color("2a2438")
	var m := Kit.mat(true)
	rig = Node3D.new()
	add_child(rig)
	var t := Kit.new()
	t.box(Vector3(0, 1.0, 0), Vector3(0.62, 0.62, 0.4), dark, 1.0, 0.75)
	t.box(Vector3(0, 0.95, 0), Vector3(0.68, 0.2, 0.46), c.darkened(0.25))
	t.box(Vector3(0, 1.36, 0), Vector3(0.78, 0.2, 0.55), c)
	t.box(Vector3(0, 1.66, -0.02), Vector3(0.52, 0.5, 0.54), c, 0.72, 1.0)
	t.box(Vector3(0, 1.62, -0.27), Vector3(0.34, 0.26, 0.08), Color("14101c"))
	for e in [-0.09, 0.09]:
		t.box(Vector3(e, 1.63, -0.32), Vector3(0.07, 0.09, 0.03), Kit.BONE)
	# The blood tank on the back is the blood meter.
	t.box(Vector3(0, 0.78, 0.36), Vector3(0.46, 0.09, 0.32), Kit.IRON_LIGHT)
	t.box(Vector3(0, 1.4, 0.36), Vector3(0.46, 0.09, 0.32), Kit.IRON_LIGHT)
	for e in [-0.19, 0.19]:
		t.box(Vector3(e, 1.09, 0.48), Vector3(0.05, 0.6, 0.05), Kit.IRON_LIGHT)
	t.box(Vector3(0, 1.09, 0.3), Vector3(0.36, 0.56, 0.16), Color("1a1626"))
	Kit.inst(rig, t.mesh(m))
	var f := Kit.new()
	f.box(Vector3(0, 0.28, 0), Vector3(0.34, 0.56, 0.2), Color("ff2440"))
	fill = Kit.inst(rig, f.mesh(Kit.mat(false)), Vector3(0, 0.82, 0.4))
	for x in [-0.17, 0.17]:
		legs.append(_limb(Vector3(x, 0.72, 0), Vector3(0.22, 0.72, 0.24), dark, Kit.BONE, m))
	for x in [-0.44, 0.44]:
		arms.append(_limb(Vector3(x, 1.36, 0), Vector3(0.17, 0.62, 0.19), c.darkened(0.25), Kit.BONE, m))
	for m2: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		m2.visibility_range_begin = 2.2  # a racer right up against a camera is not drawn in that view
	var a := Kit.new()
	for i in 9:
		var g := lerpf(-1.25, 1.25, i / 8.0)
		var w := 0.55 * sin((i + 1) / 10.0 * PI)
		a.box(Vector3(sin(g) * 1.75, 1.0, -cos(g) * 1.75), Vector3(0.52, 0.06, w), Color("fff3e0"), 1, 1, Basis(Vector3.UP, -g))
	arc = Kit.inst(rig, a.mesh(Kit.mat(false)))
	arc.visible = false
	for col: Color in [Color("120d1c"), Color("ffb02e"), Color("ff3df2")]:
		var q := Kit.new()
		for i in 2:
			q.box(Vector3.ZERO, Vector3(0.9, 0.01, 0.9), col, 1, 1, Basis(Vector3.UP, i * PI / 4))
		if marks.size() > 0:
			for i in 8:
				var g := i * TAU / 8
				q.box(Vector3(cos(g), 0, sin(g)) * 1.25, Vector3(0.18, 0.01, 0.75), col, 1, 1, Basis(Vector3.UP, -g))
		var mk := Kit.inst(self, q.mesh(Kit.mat(false, marks.is_empty())))
		mk.top_level = true
		mk.layers = 2 << id
		mk.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		marks.append(mk)

	var g := Kit.new()
	for i in 2:
		for x in [-1.0, 1.0]:
			for r in 2:
				g.box(Basis(Vector3.UP, r * PI / 2) * Vector3(x * 0.3, i * 0.6, 0), Vector3(0.85, 0.22, 0.22), Color("ffd35c"), 1, 1, Basis(Vector3.UP, r * PI / 2) * Basis(Vector3(0, 0, 1), x * 0.75))
	var gm := Kit.mat(false, false)
	gm.no_depth_test = true
	gm.render_priority = 5
	guide = Kit.inst(self, g.mesh(gm))
	guide.top_level = true
	guide.layers = 2 << id
	guide.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _limb(p: Vector3, size: Vector3, c: Color, tip: Color, m: Material) -> Node3D:
	var k := Kit.new()
	k.box(Vector3(0, -size.y * 0.42, 0), Vector3(size.x, size.y * 0.84, size.z), c, 1.0, 0.8)
	k.box(Vector3(0, -size.y * 0.9, -0.03), Vector3(size.x * 1.1, size.y * 0.2, size.z * 1.3), tip)
	return Kit.inst(rig, k.mesh(m), p)

# --- input ---------------------------------------------------------------
func _stick() -> Vector2:
	var v := Vector2.ZERO
	if device >= 0:
		v = Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT): v.x = -1
		if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT): v.x = 1
		if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP): v.y = -1
		if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN): v.y = 1
		var l := v.length()
		return Vector2.ZERO if l < 0.18 else v / l * minf((l - 0.18) / 0.72, 1.0)
	var ks: Array = [KEY_A, KEY_D, KEY_W, KEY_S] if device == -1 else [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
	v.x = float(Input.is_physical_key_pressed(ks[1])) - float(Input.is_physical_key_pressed(ks[0]))
	v.y = float(Input.is_physical_key_pressed(ks[3])) - float(Input.is_physical_key_pressed(ks[2]))
	return v.limit_length(1.0)

# --- looking -------------------------------------------------------------
func _process(dt: float) -> void:
	if state != "dead" and game.phase == "race":
		var look := Vector2.ZERO
		if device >= 0:
			look = Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
			var l := look.length()
			look = Vector2.ZERO if l < 0.15 else look / l * pow(minf((l - 0.15) / 0.8, 1.0), 2.0)
		yaw -= look.x * 3.5 * dt
		pitch -= look.y * 2.5 * dt
		if look == Vector2.ZERO and device != -1 and game.racing:
			yaw -= _stick().x * (1.9 if device == -2 else 0.7) * dt  # running sideways eases the view round
		pitch = clampf(pitch, -1.45, 0.7)
	var fast := clampf((-velocity.y - 11.0) / 18.0, 0.0, 1.0) if state == "run" else 0.0
	tilt = move_toward(tilt, fast * 0.42, dt * 0.9)
	if guide:
		var tr: Node3D = game.track
		var sp: Dictionary = tr.spine[clampi(next_i, 0, tr.spine.size() - 1)]
		var p: Vector3 = sp.p
		if sp.mover:
			p = sp.mover.global_position
		elif sp.chain >= 0:
			p = tr.chains[mini(sp.chain + id, tr.chains.size() - 1)].a - Vector3(0, 1.6, 0)
		guide.visible = state != "dead" and finished == 0.0 and game.phase == "race"
		guide.global_position = p + Vector3(0, 2.0 + sin(Time.get_ticks_msec() * 0.005) * 0.25, 0)
		guide.scale = Vector3.ONE * clampf(p.distance_to(global_position) * 0.07, 0.6, 2.2)

func mouse_look(d: Vector2) -> void:
	yaw -= d.x * 0.0028
	pitch = clampf(pitch - d.y * 0.0028, -1.45, 0.7)

# Face the next landing: on spawning, or when the player asks for it.
func face_next() -> void:
	var tr: Node3D = game.track
	var d: Vector3 = tr.spine[clampi(next_i, 0, tr.spine.size() - 1)].p - global_position
	if Vector2(d.x, d.z).length() > 0.5:
		yaw = atan2(-d.x, -d.z)
	pitch = -0.5

func _held(b: String) -> bool:
	if device >= 0:
		match b:
			"jump": return Input.is_joy_button_pressed(device, JOY_BUTTON_A)
			"slash": return Input.is_joy_button_pressed(device, JOY_BUTTON_X)
			"dash": return Input.is_joy_button_pressed(device, JOY_BUTTON_B) or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.5
			"use": return Input.is_joy_button_pressed(device, JOY_BUTTON_Y)
			"face": return Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_STICK)
	if device == -1 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if b == "slash" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or b == "dash" and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			return true
	var keys := {"jump": KEY_SPACE, "slash": KEY_F, "dash": KEY_SHIFT, "use": KEY_E, "face": KEY_Q} if device == -1 else {"jump": KEY_KP_0, "slash": KEY_KP_1, "dash": KEY_KP_2, "use": KEY_KP_3, "face": KEY_KP_5}
	return Input.is_physical_key_pressed(keys[b])

func _pressed(b: String) -> bool:
	var h := _held(b)
	var p: bool = h and not was.get(b, false)
	was[b] = h
	return p

# --- rules ---------------------------------------------------------------
func say(t: String) -> void:
	msg = t
	msg_t = 1.8

func gain_blood(n: int) -> void:
	blood += n

func spill(n: int) -> void:
	n = mini(n, blood)
	blood -= n
	if n > 0:
		game.blood.burst(last_ground if state == "dead" else global_position, n, self)

func heal(n: float) -> void:
	if n > 0.0 and state != "dead":
		health = minf(health + n, max_health)

# A squirmer bite: small, no knockback, so a crowd wears you down instead of stunning you.
func bite() -> void:
	bite_cd = 0.35
	health -= 0.25
	rumble(0.25, 0.08)
	if health <= 0.01:
		_die()

func fall_damage(metres: float) -> int:
	var safe := SAFE_FALL + (6.0 if "IRON KNEES" in items else 0.0)
	return 0 if metres <= safe else ceili((metres - safe) / FALL_STEP)

# Any landing. gain = hearts earned by the slam that just hit. Half a heart or more saves you from a deadly fall.
func land_hit(gain: float) -> void:
	var dmg := fall_damage(fall_from - global_position.y)
	fall_from = global_position.y
	if dmg <= 0:
		heal(gain)
		return
	health -= dmg
	if health <= 0.01 and gain >= 0.5:
		health = minf(gain, max_health)
		saves += 1
		state = "saved"
		saved_t = 0.9
		velocity = Vector3.ZERO
		say("UNDYING")
		game.undying(self)
		rumble(1.0, 0.7)
		return
	if health <= 0.01:
		_die()
		return
	heal(gain)
	hurt_t = maxf(hurt_t, 0.7)
	say("FALL  -%d" % dmg)
	rumble(0.8, 0.25)

func hurt(from: Vector3, n: int, hearts: int) -> void:
	if hurt_t > 0.0 or state in ["dead", "saved"] or finished > 0.0:
		return
	hurt_t = 1.0
	slam = 0.0
	spill(n)
	health -= hearts
	if health <= 0.01:
		_die()
		return
	if state == "chain":
		_leave_chain(false)
	var away := global_position - from
	away.y = 0
	velocity = away.normalized() * 8.0 + Vector3(0, 6, 0)
	dash_t = 0.0
	rumble(0.6, 0.25)

func rumble(power: float, time: float) -> void:
	if device >= 0:
		Input.start_joy_vibration(device, power * 0.5, power, time)

func give(item: String) -> void:
	items.append(item)
	match item:
		"DOUBLE JUMP": air_jumps = 1
		"SECOND DASH": air_dashes = 2
		"BLOOD MAGNET": magnet = 6.0
		"BIG HEART":
			max_health += 1.0
			health += 1.0
	say(item)
	rumble(0.4, 0.2)

# Stand on a path point, side by side at the start and one behind the other elsewhere (beams are narrow).
func spawn_on(i: int) -> void:
	var s: Dictionary = game.track.spine[i]
	var b := Basis(Vector3.UP, s.yaw)
	spawn_at(s.p + b * (Vector3((id * 2 - 1) * 1.1, 0, 1.0) if i == 0 else Vector3(0, 0, (id * 2 - 1) * 0.9)))
	next_i = mini(i + 1, game.track.spine.size() - 1)
	face_next()
	facing = yaw

func spawn_at(p: Vector3) -> void:
	global_position = p + Vector3(0, 0.1, 0)
	velocity = Vector3.ZERO
	dash_t = 0.0
	buffer = 0.0
	state = "run"
	last_ground = p
	fall_from = p.y
	drop_from = p.y
	tilt = 0.0
	slam = 0.0
	health = maxf(health, 1.0)
	rig.visible = true
	chain_cd = 0.0
	reset_physics_interpolation()

func _die() -> void:
	state = "dead"
	dead_t = 0.7
	slam = 0.0
	velocity = Vector3.ZERO
	health = 0
	for mk in marks:
		mk.visible = false
	rig.visible = false
	game.blood.stain(last_ground)
	say("DEAD")
	spill(ceili(blood * (0.12 if "THICK BLOOD" in items else 0.3)))
	rumble(0.8, 0.3)

func reset_run() -> void:
	items.clear()
	blood = 0
	wins = 0
	total = 0.0
	saves = 0
	magnet = 2.6
	air_jumps = 0
	max_health = float(HEARTS)

func _physics_process(dt: float) -> void:
	if game.phase != "race":
		msg_t = maxf(msg_t - dt, 0.0)
		return
	var jump := _pressed("jump")
	var slash := _pressed("slash")
	var dash := _pressed("dash")
	var use := _pressed("use")
	if _pressed("face"):
		face_next()
	var stick := _stick()
	for n in ["dash_cd", "slash_cd", "slash_t", "hurt_t", "chain_cd", "msg_t", "bite_cd", "coyote", "buffer"]:
		set(n, maxf(get(n) - dt, 0.0))
	var track: Node3D = game.track
	var loc: Dictionary = track.locate(global_position)
	progress = loc.d
	var sp: Array = track.spine
	if not game.racing or finished > 0.0:
		stick = Vector2.ZERO
		jump = false
		slash = false
		dash = false
	if state == "dead":
		rig.visible = false
		dead_t -= dt
		if dead_t <= 0.0:
			health = max_health
			spawn_on(safe_i)
		return
	if state == "saved":
		saved_t -= dt
		if saved_t <= 0.0:
			state = "run"
			hurt_t = 1.0
			velocity.y = 9.0
		_animate(dt)
		return
	if jump:
		buffer = BUFFER
	if slash and state == "run" and not is_on_floor() and "SLAM" in items and slam <= 0.0:
		slam = 0.1  # a short hang, then straight down
		velocity = Vector3.ZERO
		dash_t = 0.0
	elif slash and slash_cd <= 0.0 and state == "run" and slam <= 0.0:
		slash_t = 0.18
		slash_cd = 0.38
		game.slash(self)
	if use:
		game.use(self)
	if state == "chain":
		_on_chain(dt)
	else:
		_run(dt, stick, dash)
	if state == "dead":
		return
	for i in range(safe_i + 1, sp.size()):
		if sp[i].safe and progress >= track.dist[i] - 1.5 and is_on_floor():
			safe_i = i
	for u in track.pickups:
		if not id in u.taken and u.p.distance_to(global_position + Vector3(0, 0.9, 0)) < 1.7:
			u.taken.append(id)
			if u.kind in items:
				heal(1)
				gain_blood(3)
				say("+1 HEART")
			else:
				give(u.kind)
	# Kept inside the well by its round wall.
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > track.WALL - 1.3:
		flat = flat.normalized() * (track.WALL - 1.3)
		global_position = Vector3(flat.x, global_position.y, flat.y)
	if is_on_floor() or state == "chain":
		drop_from = global_position.y
		next_i = track.next_from(global_position)
	elif drop_from - global_position.y > LOST:
		_die()
		return
	_animate(dt)

func _run(dt: float, stick: Vector2, dash: bool) -> void:
	var want := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw)
	var on := is_on_floor()
	if on:
		coyote = COYOTE
		air_dashes = 2 if "SECOND DASH" in items else 1
		last_ground = global_position
		if "DOUBLE JUMP" in items:
			air_jumps = 1
	if want.length() > 0.1:
		facing = lerp_angle(facing, atan2(-want.x, -want.z), 16.0 * dt)
	if not on:
		fall_from = maxf(fall_from, global_position.y)
	if slam > 0.0:
		dash = dash and air_dashes > 0  # a dash also breaks out of a slam
		buffer = 0.0
	if dash and dash_cd <= 0.0 and (on or air_dashes > 0):
		if not on:
			air_dashes -= 1
		slam = 0.0
		fall_from = global_position.y
		dash_t = DASH_TIME
		dash_cd = DASH_WAIT
		var d := want.normalized() if want.length() > 0.1 else Vector3(-sin(facing), 0, -cos(facing))
		velocity = d * DASH_SPEED
	if slam > 0.0:
		slam += dt
		var drift := want * 3.0
		velocity = Vector3(drift.x, 0.0 if slam < 0.22 else -SLAM_SPEED, drift.z)
	elif dash_t > 0.0:
		dash_t -= dt
		velocity.y = 0.0
		fall_from = global_position.y
		if dash_t <= 0.0:
			velocity = velocity.limit_length(RUN * 1.15)
	else:
		var flat := Vector3(velocity.x, 0, velocity.z)
		var rate := 70.0 if on else (32.0 if want.length() > 0.1 else 10.0)
		if hurt_t > 0.75:
			rate = 5.0
		flat = flat.move_toward(want * RUN, rate * dt)
		velocity.x = flat.x
		velocity.z = flat.z
		velocity.y -= GRAV * dt
		velocity.y = maxf(velocity.y, -MAX_FALL)
		if jumped and velocity.y > 4.0 and not _held("jump") and hurt_t < 0.7:
			velocity.y = lerpf(velocity.y, 4.0, 14.0 * dt)
	if buffer > 0.0 and (coyote > 0.0 or air_jumps > 0):
		if coyote <= 0.0:
			air_jumps -= 1
		buffer = 0.0
		coyote = 0.0
		dash_t = 0.0
		velocity.y = JUMP
		jumped = true
		fall_from = global_position.y
	move_and_slide()
	_pull_up(want)
	if is_on_floor() and not on:
		var gain := 0.0
		if slam > 0.0:
			slam = 0.0
			slash_t = 0.18
			gain = game.slam_hit(self)
			rumble(0.9, 0.2)
		else:
			game.track.swarm.kill(global_position, 0.8)  # squashed, but only a slam heals
		land_hit(gain)
		if state != "run":
			return
	if slam > 0.0:
		return  # nothing else interrupts a slam
	if not is_on_floor() and chain_cd <= 0.0 and velocity.y < 7.0:
		var c: Dictionary = game.track.nearest_chain(global_position + Vector3(0, 2.0, 0))
		if c.i >= 0 and c.d < 1.5 and c.t < 0.94:
			state = "chain"
			air_dashes = 2 if "SECOND DASH" in items else 1
			chain_i = c.i
			chain_t = c.t
			chain_v = maxf(9.0, velocity.dot(game.track.chain_dir(game.track.chains[c.i], c.t)))
			if "DOUBLE JUMP" in items:
				air_jumps = 1
			rumble(0.3, 0.12)
	game.touch(self)

# Short of a ledge but touching it: push towards it and the racer hauls themself up.
func _pull_up(want: Vector3) -> void:
	if is_on_floor() or slam > 0.0 or dash_t > 0.0 or velocity.y > 3.0 or velocity.y < -22.0 or not is_on_wall() or want.dot(get_wall_normal()) > -0.3:
		return
	var n := get_wall_normal()
	n = Vector3(n.x, 0, n.z).normalized()
	var top := global_position - n * 0.75 + Vector3(0, 2.0, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top - Vector3(0, 1.9, 0), 1))
	if not hit.is_empty() and hit.normal.y > 0.7:
		velocity = -n * 3.0
		jumped = false
		velocity.y = sqrt(2.0 * GRAV * (hit.position.y - global_position.y + 0.3))
		rumble(0.2, 0.08)

func _on_chain(dt: float) -> void:
	var tr: Node3D = game.track
	var ch: Dictionary = tr.chains[chain_i]
	var top := 25.0 if "GREASED GLOVES" in items else 20.0
	chain_v = minf(chain_v + (12.0 if top > 20.0 else 9.0) * dt, top)
	chain_t += chain_v * dt / ch.len
	var d: Vector3 = tr.chain_dir(ch, clampf(chain_t, 0, 1))
	velocity = d * chain_v
	var goal: Vector3 = tr.chain_at(ch, minf(chain_t, 1.0)) - Vector3(0, 2.0, 0)
	global_position = global_position.lerp(goal, 1.0 - exp(-22.0 * dt))
	facing = lerp_angle(facing, atan2(-d.x, -d.z), 12.0 * dt)
	if buffer > 0.0:
		buffer = 0.0
		_leave_chain(true)
	elif chain_t >= 0.97:
		_leave_chain(false)

func _leave_chain(jumped: bool) -> void:
	state = "run"
	chain_cd = 0.4
	fall_from = global_position.y
	velocity = velocity.limit_length(13.0)
	velocity.y = JUMP * 0.85 if jumped else minf(velocity.y, 0.0)

func _animate(dt: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	anim += sp * dt * 1.5
	rig.rotation.y = facing
	rig.visible = hurt_t <= 0.0 or int(hurt_t * 16.0) % 2 == 0
	var sw := sin(anim) * clampf(sp / RUN, 0, 1) * 0.95
	var la := [sw, -sw]
	var ar := [-sw, sw]
	var lean := -0.16 * clampf(sp / RUN, 0, 1)
	if state == "chain":
		la = [0.5 + sin(anim) * 0.05, 0.25]
		ar = [PI * 0.98, PI * 0.98]
		lean = 0.22
	elif not is_on_floor():
		la = [0.8, -0.5]
		ar = [-0.6, 0.9]
	if state == "run" and velocity.y < -16.0:  # skydive
		la = [0.7 + sin(anim) * 0.1, 0.4]
		ar = [2.3, 2.3]
		lean = -0.75
	if slam > 0.0:
		la = [0.1, 0.1]
		ar = [2.9, 2.9]
		lean = 0.0
	if state == "saved":
		ar = [2.6, 2.6]
		lean = 0.15
	if dash_t > 0.0:
		lean = -0.6
	if slash_t > 0.0:
		ar[1] = 1.7
	for i in 2:
		legs[i].rotation.x = lerpf(legs[i].rotation.x, la[i], 20.0 * dt)
		arms[i].rotation.x = lerpf(arms[i].rotation.x, ar[i], 20.0 * dt)
	rig.rotation.x = lerpf(rig.rotation.x, lean, 14.0 * dt)
	arc.visible = slash_t > 0.0
	arc.rotation.y = lerpf(-0.8, 0.8, slash_t / 0.18)
	fill.scale.y = clampf(blood / TANK_FULL, 0.02, 1.0)
	# Landing marker: dark = safe, amber = will hurt, magenta = will kill (red is kept for blood) at your current health.
	var hit := _floor_below(90.0)
	var dmg := 0 if hit.is_empty() else fall_damage(maxf(fall_from, global_position.y) - hit.position.y)
	var kind := 0 if dmg == 0 or is_on_floor() or state == "chain" else (1 if dmg < health - 0.01 else 2)
	for i in 3:
		marks[i].visible = not hit.is_empty() and i == kind
	if not hit.is_empty():
		var h: float = global_position.y - hit.position.y
		marks[kind].global_position = hit.position + Vector3(0, 0.05, 0)
		marks[kind].scale = Vector3.ONE * clampf(0.9 + h * 0.035, 0.9, 2.0)

func _floor_below(reach: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, reach, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q)
