extends CharacterBody3D
# One racer: run, jump, dash, strike, slam, slide on chains. Reads one controller (or a keyboard half).
const Kit := preload("res://scripts/kit.gd")
const Items := preload("res://scripts/items.gd")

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
const STRIKE := 12.0         # how far a swing can home in
const ZIP_SPEED := 38.0
const FLOW_TIME := 4.0       # seconds a streak lasts without a new trick

var game: Node
var id := 0
var device := 0          # controller number, or -1 / -2 for the two keyboard halves
var state := "run"       # run, zip (pulled to a struck enemy), chain, saved (death-save animation), dead
var health := float(HEARTS)
var max_health := float(HEARTS)
var bite_cd := 0.0
var fall_from := 0.0     # height the current fall is measured from; dash and double jump reset it
var air_dashes := 1
var slam := 0.0          # above 0 while slamming
var saved_t := 0.0
var saves := 0
var blood := 0
var items := {}          # name: how many
var pairs: Array[String] = []
var lock: Node3D         # the enemy a swing would home in on now
var prey: Node3D         # the one being zipped to
var zip_t := 0.0
var skips := 0           # how many more enemies this strike jumps on to
var hitlist: Array = []
var zips := 0            # strikes landed since joining; the button hint goes away after three
var flow := 0            # streak of tricks: each is worth 1% speed, up to 20%
var last_trick: Object    # the same enemy twice in a row does not count twice
var best_flow := 0       # pays out once per stage, so nobody farms one puffer
var flow_t := 0.0
var rush_t := 0.0        # BLOOD RUSH / GHOST TRAIN speed-up
var rush := 0.0
var cling := 0.0         # squirmers hanging on: each slows you
var jump_n := 0          # air jumps used since the last footing
var heart_used := false
var slam_from := 0.0
var drill := 0.0
var glide := false
var glide_burn := 0.0
var prev_y := 0.0
var hangers: Array[Node3D] = []
var reticle: MeshInstance3D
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
var dnf := false
var total := 0.0
var offers: Array = []
var pick := 0
var last_side := 0
var ready_up := false
var anim := 0.0
var msg := ""
var msg_small := ""
var msg_col := Color.WHITE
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

	var h := Kit.new()
	h.box(Vector3(0, 0, 0), Vector3(0.42, 0.34, 0.6), Color("e0203c"), 0.7, 0.9)
	h.box(Vector3(0, 0, -0.36), Vector3(0.3, 0.26, 0.24), Kit.BONE, 0.7, 0.9)
	var hm := h.mesh(Kit.mat(false))
	for i in 6:
		var n := Kit.inst(rig, hm, [Vector3(0.34, 0.5, 0), Vector3(-0.34, 0.75, 0.1), Vector3(0.2, 0.3, -0.25), Vector3(-0.25, 0.35, 0.2), Vector3(0.42, 1.2, 0), Vector3(-0.42, 1.15, -0.1)][i])
		n.rotation = Vector3(i * 1.3, i * 2.1, i * 0.7)
		n.visible = false
		hangers.append(n)
	var r := Kit.new()
	for i in 4:
		var b := Basis(Vector3(0, 0, 1), i * PI / 2)
		r.box(b * Vector3(0.95, 0.95, 0), Vector3(0.6, 0.16, 0.05), Color("ffffff"), 1, 1, b * Basis(Vector3(0, 0, 1), 0.0))
		r.box(b * Vector3(1.17, 0.73, 0), Vector3(0.16, 0.6, 0.05), Color("ffffff"), 1, 1, b)
	reticle = Kit.inst(self, r.mesh(gm))
	reticle.top_level = true
	reticle.layers = 2 << id
	reticle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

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
		var turn: float = game.store.get_i("turn%d" % (id + 1)) / 10.0
		yaw -= look.x * 3.5 * turn * dt
		pitch -= look.y * 2.5 * turn * dt * (-1.0 if game.store.get_i("invert") else 1.0)
		if look == Vector2.ZERO and device != -1 and game.racing and (device == -2 or game.store.get_i("assist")):
			yaw -= _stick().x * (1.9 if device == -2 else 0.7) * dt  # running sideways eases the view round
		pitch = clampf(pitch, -1.45, 0.7)
	var fast := clampf((-velocity.y - 11.0) / 18.0, 0.0, 1.0) if state == "run" else 0.0
	tilt = move_toward(tilt, fast * 0.42, dt * 0.9)
	var spot: bool = is_instance_valid(lock) and lock.alive and state in ["run", "zip"] and game.phase == "race"
	reticle.visible = spot
	if spot:
		reticle.global_transform = Transform3D(Basis.from_euler(Vector3(pitch - tilt, yaw, Time.get_ticks_msec() * 0.003)).scaled(Vector3.ONE * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.015))), lock.mid())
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
	d *= game.store.get_i("mouse") / 10.0
	if game.store.get_i("invert"):
		d.y = -d.y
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
			"dash": return Input.is_joy_button_pressed(device, JOY_BUTTON_B) or Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.5
			"use": return Input.is_joy_button_pressed(device, JOY_BUTTON_Y)
			"slam": return Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.5
			"face": return Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_STICK)
	if device == -1 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if b == "slash" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or b == "dash" and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			return true
	var keys := {"jump": KEY_SPACE, "slash": KEY_F, "dash": KEY_SHIFT, "use": KEY_E, "face": KEY_Q, "slam": KEY_C} if device == -1 else {"jump": KEY_KP_0, "slash": KEY_KP_1, "dash": KEY_KP_2, "use": KEY_KP_3, "face": KEY_KP_5, "slam": KEY_KP_6}
	return Input.is_physical_key_pressed(keys.get(b, KEY_NONE))

func _pressed(b: String) -> bool:
	var h := _held(b)
	var p: bool = h and not was.get(b, false)
	was[b] = h
	return p

# --- rules ---------------------------------------------------------------
func say(t: String, small := "", col := Kit.BONE) -> void:
	msg = t
	msg_small = small
	msg_col = col
	msg_t = 2.0

func gain_blood(c: int) -> void:
	blood += c
	game.audio.play("blood", randf_range(0.9, 1.2), 0.5)
	if pair("BLOOD ROCKET"):
		_rush(0.06, 2.0)

func n(item: String) -> int:
	return items.get(item, 0)

func pair(p: String) -> bool:
	return p in pairs

func magnet() -> float:
	return 2.8 + 3.0 * n("BLOOD MAGNET")

# Can things touch this racer right now?
func solid() -> bool:
	return state == "run" and finished == 0.0 and not (dash_t > 0.0 and n("GHOST SKIN") > 0)

func top_speed() -> float:
	var v := RUN * (1.0 + 0.10 * n("SWIFT MARROW") + 0.01 * mini(flow, 20) + (rush if rush_t > 0.0 else 0.0))
	if pair("HEART ENGINE"):
		v *= 1.0 + 0.08 * floorf(health)
	return v * (1.0 - 0.09 * floorf(cling))

func jump_speed() -> float:
	return JUMP * sqrt(1.0 + 0.12 * n("SPRING TENDON"))

func _rush(add: float, t: float) -> void:
	rush = minf((rush if rush_t > 0.0 else 0.0) + add, 1.2)
	rush_t = maxf(rush_t, t)

# One more trick in the streak: a higher note, a little more speed, and blood at every fifth.
func add_flow(from: Object = null) -> void:
	if from != null and from == last_trick:
		flow_t = FLOW_TIME
		return
	last_trick = from
	flow += 1
	flow_t = FLOW_TIME
	game.audio.step("note", flow - 1, 0.7)
	if flow % 5 == 0 and flow > best_flow:
		best_flow = flow
		blood += flow / 5
		game.audio.step("ring", flow / 5 + 2)

# worth = hearts healed
func killed(worth: float) -> void:
	heal(worth * (1.0 + 0.5 * n("LEECH TOOTH")))
	if n("BLOOD RUSH"):
		_rush(0.15 * n("BLOOD RUSH"), 3.0)
	if pair("PERPETUAL"):
		air_dashes = 1 + n("SECOND DASH")
		dash_cd = 0.0

func _refill() -> void:
	air_dashes = 1 + n("SECOND DASH")
	air_jumps = n("DOUBLE JUMP")
	jump_n = 0

func bounce(v: float) -> void:
	next_i = game.track.next_from(global_position - Vector3(0, 1.5, 0))
	velocity.y = v
	jumped = false
	fall_from = global_position.y
	drop_from = global_position.y
	_refill()

# Enemies and hazards push; they never cost hearts.
func shove(src: Vector3, force: float) -> void:
	if hurt_t > 0.0 or not solid():
		return
	hurt_t = 0.9
	slam = 0.0
	dash_t = 0.0
	flow = 0
	var away := global_position - src
	away.y = 0
	velocity = (away.normalized() if away.length() > 0.05 else Vector3(1, 0, 0)) * force + Vector3(0, 6, 0)
	jumped = false
	game.audio.play("bump")
	game.blood.sparks(global_position + Vector3(0, 1, 0), 8, Color.WHITE)
	rumble(0.6, 0.25)

func spill(n: int) -> void:
	n = mini(n, blood)
	blood -= n
	if n > 0:
		game.blood.burst(last_ground if state == "dead" else global_position, n, self)

func heal(n: float) -> void:
	if n > 0.0 and state != "dead":
		health = minf(health + n, max_health)

# A squirmer grabs hold. Up to six hang on and slow you; a dash, slash, strike or slam throws them off.
func bite() -> void:
	bite_cd = 0.3
	if cling < 5.5:
		cling = minf(cling + 1.0, 6.0)
		game.audio.play("squish", 0.7, 0.5)
		rumble(0.25, 0.08)

func shake_off() -> void:
	if cling >= 1.0:
		game.blood.sparks(global_position + Vector3(0, 0.8, 0), int(cling) * 3, Color("ff2b45"))
	cling = 0.0

func fall_damage(metres: float) -> int:
	if pair("CANNONBALL"):
		return 0
	var safe := SAFE_FALL + 5.0 * n("IRON KNEES")
	return 0 if metres <= safe else ceili((metres - safe) / FALL_STEP)

# Any landing. gain = hearts earned by the slam that just hit. Half a heart or more saves you from a deadly fall.
func land_hit(gain: float) -> void:
	var far := fall_from - global_position.y
	var dmg := fall_damage(far)
	fall_from = global_position.y
	if far > 6.0:
		game.audio.play("land", 1.0, clampf(far / 16.0, 0.3, 1.0))
	if n("COMET") and far > 10.0:
		_rush(0.25 * n("COMET") + far * 0.006, 3.5)
		if velocity.length() > 0.5:
			velocity += Vector3(velocity.x, 0, velocity.z).normalized() * 6.0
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
	flow = 0
	game.audio.play("hurt")
	say("FALL  -%d" % dmg)
	rumble(0.8, 0.25)

func rumble(power: float, time: float) -> void:
	if device >= 0 and game.store.get_i("rumble"):
		Input.start_joy_vibration(device, power * 0.5, power, time)

func give(item: String) -> void:
	var made := Items.completes(item, items) if Items.LIST.has(item) else ""
	items[item] = n(item) + 1
	if item == "BIG HEART":
		max_health += 1.0
		health += 1.0
	if item == "DOUBLE JUMP":
		air_jumps += 1
	say(item + ("  x%d" % n(item) if n(item) > 1 else ""), Items.LIST[item][1] if Items.LIST.has(item) else "", Items.COLORS[Items.tier(item)])
	game.audio.play("item%d" % Items.tier(item))
	game.blood.sparks(global_position + Vector3(0, 1, 0), 14, Items.COLORS[Items.tier(item)])
	rumble(0.4, 0.2)
	if made != "":
		pairs.append(made)
		say(made, Items.PAIRS[made][2], Items.PAIR_COLOR)
		msg_t = 3.5
		game.found_pair(self, made)
		rumble(0.9, 0.6)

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
	cling = 0.0
	prev_y = p.y
	_refill()
	rig.visible = true
	chain_cd = 0.0
	reset_physics_interpolation()

func _die() -> void:
	if n("SECOND HEART") and not heart_used:
		heart_used = true
		health = max_health
		var at := last_ground
		spawn_at(at)
		say("SECOND HEART", "", Items.COLORS[2])
		game.undying(self)
		hurt_t = 1.0
		return
	game.audio.play("die")
	flow = 0
	lock = null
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
	spill(ceili(blood * 0.3 * pow(0.5, n("THICK BLOOD"))))
	rumble(0.8, 0.3)

func reset_run() -> void:
	items.clear()
	pairs.clear()
	flow = 0
	rush_t = 0.0
	heart_used = false
	blood = 0
	wins = 0
	dnf = false
	total = 0.0
	saves = 0
	air_jumps = 0
	max_health = float(HEARTS)

func _physics_process(dt: float) -> void:
	if game.phase != "race":
		msg_t = maxf(msg_t - dt, 0.0)
		return
	var jump := _pressed("jump")
	var slash := _pressed("slash")
	var down := _pressed("slam")
	var dash := _pressed("dash")
	var use := _pressed("use")
	if _pressed("face"):
		face_next()
	var stick := _stick()
	for n in ["dash_cd", "slash_cd", "slash_t", "hurt_t", "chain_cd", "msg_t", "bite_cd", "coyote", "buffer", "flow_t", "rush_t", "drill"]:
		set(n, maxf(get(n) - dt, 0.0))
	if flow_t <= 0.0:
		flow = 0
	cling = maxf(cling - dt * 0.7, 0.0)
	var track: Node3D = game.track
	var loc: Dictionary = track.locate(global_position)
	progress = loc.d
	var sp: Array = track.spine
	if not game.racing or finished > 0.0:
		stick = Vector2.ZERO
		jump = false
		slash = false
		dash = false
		down = false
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
		glide = false
		buffer = BUFFER
	if state == "run" and Engine.get_physics_frames() % 3 == id:
		lock = game.find_lock(self)
	if down and state == "run" and not is_on_floor() and n("SLAM") and slam <= 0.0:
		slam = 0.1  # a short hang, then straight down
		slam_from = global_position.y
		velocity = Vector3.ZERO
		dash_t = 0.0
	elif slash and slash_cd <= 0.0 and state == "run" and slam <= 0.0:
		slash_t = 0.18
		slash_cd = 0.3
		shake_off()
		if is_instance_valid(lock) and lock.alive:
			_zip(lock)
			skips = 99 if pair("PINBALL") else n("RICOCHET")
			hitlist = [lock]
		else:
			game.audio.play("swing", randf_range(0.9, 1.1), 0.7)
			game.slash(self)
	if use:
		game.use(self)
	match state:
		"chain": _on_chain(dt)
		"zip": _on_zip(dt, stick)
		_: _run(dt, stick, dash)
	if state == "dead":
		return
	for i in range(safe_i + 1, sp.size()):
		if sp[i].safe and progress >= track.dist[i] - 1.5 and is_on_floor():
			safe_i = i
	for u in track.pickups:
		if not id in u.taken and u.p.distance_to(global_position + Vector3(0, 0.9, 0)) < 1.7:
			u.taken.append(id)
			if n(u.kind):
				heal(1)
				gain_blood(3)
				say("+1 HEART")
			else:
				give(u.kind)
	_rings(track)
	# Kept inside the well by its round wall.
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > track.wall - 1.3:
		flat = flat.normalized() * (track.wall - 1.3)
		global_position = Vector3(flat.x, global_position.y, flat.y)
	if (is_on_floor() and state == "run") or state == "chain":
		drop_from = global_position.y
		next_i = track.next_from(global_position)
	elif drop_from - global_position.y > LOST:
		_die()
		return
	_animate(dt)

func _run(dt: float, stick: Vector2, dash: bool) -> void:
	if drill <= 0.0:
		collision_mask = 1
	var want := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw)
	var on := is_on_floor()
	if on:
		coyote = COYOTE
		_refill()
		last_ground = global_position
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
		dash_t = DASH_TIME * (1.0 + 0.4 * minf(n("GHOST SKIN"), 1.0))
		dash_cd = 0.0 if pair("PERPETUAL") else DASH_WAIT
		shake_off()
		game.audio.play("dash", randf_range(0.95, 1.1))
		var d := want.normalized() if want.length() > 0.1 else Vector3(-sin(facing), 0, -cos(facing))
		velocity = d * maxf(DASH_SPEED, top_speed() * 1.6)
	if slam > 0.0:
		slam += dt
		var drift := want * 3.0
		velocity = Vector3(drift.x, 0.0 if slam < 0.22 else -SLAM_SPEED, drift.z)
	elif dash_t > 0.0:
		dash_t -= dt
		velocity.y = 0.0
		fall_from = global_position.y
		if dash_t <= 0.0:
			velocity = velocity.limit_length(top_speed() * 1.35)
	else:
		var flat := Vector3(velocity.x, 0, velocity.z)
		var top := top_speed()
		var rate := 70.0 if on else (32.0 if want.length() > 0.1 else 10.0)
		if hurt_t > 0.55:
			rate = 5.0
		if flat.length() > top + 0.3 and want.dot(flat) > 0.0 and hurt_t <= 0.55:
			# Faster than running: keep the speed and steer it. It fades slowly in the air and sooner on stone.
			var fast := move_toward(flat.length(), top, (9.0 if on else 3.0) * dt)
			flat = flat.normalized().slerp(want.normalized(), minf(6.0 * dt, 1.0)).normalized() * fast
		else:
			flat = flat.move_toward(want * top, rate * dt)
		velocity.x = flat.x
		velocity.z = flat.z
		velocity.y -= GRAV * dt
		velocity.y = maxf(velocity.y, -MAX_FALL)
		glide = n("BAT WINGS") > 0 and _held("jump") and (velocity.y < 0.0 or glide) and not on
		if glide:
			velocity.y = maxf(velocity.y, -6.0 / n("BAT WINGS"))
			fall_from = minf(fall_from, global_position.y + 8.0)
			if pair("VAMPIRE") and blood > 0:
				velocity.y = 5.0
				glide_burn += dt
				if glide_burn > 0.22:
					glide_burn = 0.0
					blood -= 1
					game.blood.sparks(global_position, 3, Color("ff2b45"), 4.0)
		if jumped and velocity.y > 4.0 and not _held("jump") and hurt_t < 0.7:
			velocity.y = lerpf(velocity.y, 4.0, 14.0 * dt)
	if buffer > 0.0 and (coyote > 0.0 or air_jumps > 0):
		var air := coyote <= 0.0
		if air:
			air_jumps -= 1
			jump_n += 1
		game.audio.play("jump2" if air else "jump", randf_range(0.95, 1.08), 0.7)
		buffer = 0.0
		coyote = 0.0
		dash_t = 0.0
		velocity.y = jump_speed() * (1.0 + 0.3 * jump_n if air and pair("MOON BOOTS") else 1.0)
		jumped = true
		fall_from = global_position.y
	move_and_slide()
	_pull_up(want)
	if is_on_floor() and not on:
		var gain := 0.0
		if slam > 0.0:
			if pair("DRILL") and global_position.y > game.track.bottom + 3.0:
				# Straight through the floor, still slamming.
				game.slam_hit(self)
				drill = 0.13
				collision_mask = 0
				fall_from = global_position.y
				drop_from = global_position.y
				velocity = Vector3(0, -SLAM_SPEED, 0)
				return
			slam = 0.0
			slash_t = 0.18
			shake_off()
			gain = game.slam_hit(self)
			rumble(0.9, 0.2)
			if n("AFTERSHOCK"):
				var h := slam_from - global_position.y
				var hard := 1.0 + (clampf(h / 12.0, 0.0, 2.2) if pair("THUNDER") else 0.0)
				if pair("THUNDER"):
					fall_from = global_position.y
				land_hit(gain)
				if state == "run":
					bounce((9.0 + 2.5 * n("AFTERSHOCK")) * minf(hard, 1.9))
					var f := want if want.length() > 0.1 else Vector3(-sin(yaw), 0, -cos(yaw))
					velocity += f.normalized() * 12.0 * hard
				return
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
			_refill()
			game.audio.play("chain")
			chain_i = c.i
			chain_t = c.t
			chain_v = maxf(9.0, velocity.dot(game.track.chain_dir(game.track.chains[c.i], c.t)))
			rumble(0.3, 0.12)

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
	var top := 20.0 * (1.0 + 0.25 * n("GREASED GLOVES"))
	chain_v = minf(chain_v + top * 0.45 * dt, top)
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

func _leave_chain(jumped_off: bool) -> void:
	state = "run"
	chain_cd = 0.4
	fall_from = global_position.y
	velocity = velocity.limit_length(13.0 * (1.0 + 0.15 * n("GREASED GLOVES")) * (2.0 if pair("GHOST TRAIN") else 1.0))
	if pair("GHOST TRAIN"):
		_rush(1.0, 4.0)
	velocity.y = JUMP * 0.85 if jumped_off else minf(velocity.y, 0.0)

# --- the strike ----------------------------------------------------------
func _zip(e: Node3D) -> void:
	state = "zip"
	prey = e
	zip_t = 0.0
	zips += 1
	slam = 0.0
	dash_t = 0.0
	game.audio.play("zip", randf_range(0.95, 1.1))

func _on_zip(dt: float, stick: Vector2) -> void:
	zip_t += dt
	slash_t = 0.1
	if not is_instance_valid(prey) or not prey.alive or zip_t > 0.8:
		state = "run"
		fall_from = global_position.y
		return
	var to: Vector3 = prey.mid() - Vector3(0, 0.8, 0) - global_position
	facing = lerp_angle(facing, atan2(-to.x, -to.z), 30.0 * dt)
	velocity = to.normalized() * ZIP_SPEED
	if to.length() > ZIP_SPEED * dt + 0.5:
		global_position += velocity * dt
		return
	global_position += to
	prey.pop(self)
	add_flow()
	next_i = game.track.next_from(global_position)
	game.audio.step("hit", flow - 1)
	game.views[id].shake = 0.18
	rumble(0.5, 0.12)
	state = "run"
	_refill()
	dash_cd = 0.0
	drop_from = global_position.y
	# Thrown on: the way the stick points, or straight through.
	var on := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw)
	to.y = 0
	var d := on.normalized() if on.length() > 0.3 else (to.normalized() if to.length() > 0.1 else Vector3(-sin(yaw), 0, -cos(yaw)))
	velocity = d * maxf(11.0, top_speed() * 1.3) + Vector3(0, 8.5, 0)
	jumped = false
	fall_from = global_position.y
	hurt_t = 0.0
	if skips > 0:
		var nxt: Node3D = game.find_lock(self, hitlist)
		if nxt:
			skips -= 1
			hitlist.append(nxt)
			_zip(nxt)

# Falling through a gold ring cancels the fall so far. The last ring of a line pays extra.
func _rings(track: Node3D) -> void:
	var y := global_position.y
	if y < prev_y and not is_on_floor():
		for l in track.lines:
			for i in l.rings.size():
				var r: Vector3 = l.rings[i]
				if prev_y > r.y and y <= r.y and Vector2(global_position.x - r.x, global_position.z - r.z).length() < 2.5:
					fall_from = y
					drop_from = y
					var new: bool = i > l.got[id]
					l.got[id] = maxi(i, l.got[id])
					add_flow()
					game.blood.sparks(r, 10, Color("ffd35c"))
					rumble(0.3, 0.08)
					if new:
						blood += 1
					if i == l.rings.size() - 1:
						_rush(0.25, 2.5)
						if new:
							blood += 3
							say("DROP LINE", "+%d BLOOD" % (3 + l.rings.size()), Items.COLORS[2])
						game.audio.play("ring")
	prev_y = y

func _animate(dt: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	anim += sp * dt * 1.5
	rig.rotation.y = facing
	rig.visible = hurt_t <= 0.0 or int(hurt_t * 16.0) % 2 == 0
	var sw := sin(anim) * clampf(sp / RUN, 0, 1) * 0.95
	var la := [sw, -sw]
	var ar := [-sw, sw]
	var lean := -0.16 * clampf(sp / RUN, 0, 1)
	for i in 6:
		hangers[i].visible = cling >= i + 1.0
	if state == "zip":
		ar = [1.5, 1.5]
		la = [-0.6, -0.9]
		lean = -1.0
	elif glide:
		ar = [1.57, 1.57]
		lean = -0.5
	elif state == "chain":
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
