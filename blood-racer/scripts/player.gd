extends CharacterBody3D
# One racer: run, jump, dash, strike, slam, slide on chains. Reads one controller (or a keyboard half).
const Kit := preload("res://scripts/kit.gd")
const Items := preload("res://scripts/items.gd")
const Heroes := preload("res://scripts/heroes.gd")

const RUN := 6.6
const JUMP := 10.2
const GRAV := 27.0
const COYOTE := 0.13     # can still jump this long after leaving a ledge
const BUFFER := 0.14     # a jump pressed this early still counts on landing
const DASH_SPEED := 15.0
const DASH_TIME := 0.18
const DASH_WAIT := 0.8
const TANK_FULL := 40.0
const HEARTS := 5
const SAFE_FALL := 16.0      # metres you can drop for free
const DASH_SOFT := 10.0      # metres each dash in the air takes off the fall, whenever it is used
const CLEAN := 0.85          # dash this late before a landing that would have hurt and it pays in speed
const FALL_STEP := 2.5       # every this many metres past that costs one heart
const MAX_FALL := 30.0
const SWIRL_TIME := 0.42
const SWIRL := 11.0         # forward and up at once: 45 degrees
const TOP := 12.0           # nothing makes running faster than this
const LOST := 48.0           # fall further than this past your last footing and the well takes you, whatever you do
const SLAM_SPEED := 42.0
const STRIKE := 12.0         # how far a swing can home in
const ZIP_SPEED := 30.0
const FLOW_TIME := 4.0       # seconds a streak lasts without a new trick

var game: Node
var id := 0
var hero := 0            # which of the four
var device := 0          # controller number, or -1 / -2 for the two keyboard halves
var state := "run"       # run, zip (pulled to a struck enemy), chain, saved (death-save animation), dead
var health := float(HEARTS)
var max_health := float(HEARTS)
var bite_cd := 0.0
var fall_from := 0.0     # height the current fall is measured from; a double jump, a ring or anything you hit or grab resets it
var soft := 0.0          # metres taken off this fall by dashes
var broke_t := 0.0       # seconds since the last of them
var air_dashes := 1
var swirls := 1          # the second dash: once per flight
var swirl_t := 0.0
var prey_at := Vector3.ZERO  # what a slam is falling towards
var aimed := false
var slam_end := 0.0      # just after a slam lands: a jump now turns the fall into speed
var slam_h := 0.0
var pole_i := -1
var hang_t := 0.0
var used := 0            # times this lesson's move has been done
var stars := 0
var gathered := 0        # all blood picked up this run: the score
var top_flow := 0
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
var tricks: Array = []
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
var anim_t := 0.0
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
	rig = Node3D.new()
	add_child(rig)
	var h0: Dictionary = Heroes.build(rig, hero, id)
	legs.assign(h0.legs)
	arms.assign(h0.arms)
	fill = h0.fill
	var a := Kit.new()
	for i in 9:
		var g := lerpf(-1.25, 1.25, i / 8.0)
		var w := 0.55 * sin((i + 1) / 10.0 * PI)
		a.box(Vector3(sin(g) * 1.75, 1.0, -cos(g) * 1.75), Vector3(0.52, 0.06, w), Kit.PAPER, 1, 1, Basis(Vector3.UP, -g))
	arc = Kit.inst(rig, a.mesh(Kit.mat(false)))
	arc.visible = false
	for col: Color in [Kit.INK, Kit.RED, Kit.RED]:
		var q := Kit.new()
		for i in 2:
			q.box(Vector3.ZERO, Vector3(0.9, 0.01, 0.9), col, 1, 1, Basis(Vector3.UP, i * PI / 4))
		if marks.size() > 0:
			for i in 8:
				var g := i * TAU / 8
				q.box(Vector3(cos(g), 0, sin(g)) * 1.25, Vector3(0.18, 0.01, 0.75), col, 1, 1, Basis(Vector3.UP, -g))
		var mk := Kit.inst(self, q.mesh(Kit.glow()))
		mk.top_level = true
		mk.layers = 2 << id
		mk.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		marks.append(mk)

	var g := Kit.new()
	for i in 2:
		for x in [-1.0, 1.0]:
			for r in 2:
				g.box(Basis(Vector3.UP, r * PI / 2) * Vector3(x * 0.3, i * 0.6, 0), Vector3(0.85, 0.22, 0.22), Kit.RED, 1, 1, Basis(Vector3.UP, r * PI / 2) * Basis(Vector3(0, 0, 1), x * 0.75))
	var gm := Kit.glow()
	gm.no_depth_test = true
	gm.render_priority = 5
	guide = Kit.inst(self, g.mesh(gm))
	guide.top_level = true
	guide.layers = 2 << id
	guide.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	var h := Kit.new()
	h.box(Vector3(0, 0, 0), Vector3(0.42, 0.34, 0.6), Kit.BLOOD, 0.7, 0.9)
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
		r.box(b * Vector3(0.95, 0.95, 0), Vector3(0.6, 0.16, 0.05), Kit.PAPER, 1, 1, b * Basis(Vector3(0, 0, 1), 0.0))
		r.box(b * Vector3(1.17, 0.73, 0), Vector3(0.16, 0.6, 0.05), Kit.PAPER, 1, 1, b)
	reticle = Kit.inst(self, r.mesh(gm))
	reticle.top_level = true
	reticle.layers = 2 << id
	reticle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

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
			p = tr.chains[mini(sp.chain + id % 2, tr.chains.size() - 1)].a - Vector3(0, 1.6, 0)
		guide.visible = state != "dead" and finished == 0.0 and game.phase == "race"
		guide.global_position = p + Vector3(0, 2.0 + sin(Time.get_ticks_msec() * 0.005) * 0.25, 0)
		guide.scale = Vector3.ONE * clampf(p.distance_to(global_position) * 0.07, 0.6, 2.2)

# A racer right up against a camera is not drawn in that view. mask = the views that may see this one.
var seen := -1
func show_in(mask: int) -> void:
	if mask == seen:
		return
	seen = mask
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		m.layers = mask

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
	gathered += c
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
	var v := RUN * (1.0 + 0.10 * n("SWIFT MARROW") + 0.01 * mini(flow, 12) + (rush if rush_t > 0.0 else 0.0))
	if pair("HEART ENGINE"):
		v *= 1.0 + 0.08 * floorf(health)
	return minf(v, TOP) * (1.0 - 0.09 * floorf(cling))

func jump_speed() -> float:
	return JUMP * sqrt(1.0 + 0.12 * n("SPRING TENDON"))

func _rush(add: float, t: float) -> void:
	rush = minf((rush if rush_t > 0.0 else 0.0) + add, 0.8)
	rush_t = maxf(rush_t, t)

# One more trick in the streak: a higher note, a little more speed, and blood at every fifth.
func add_flow(from: Object = null) -> void:
	if from != null and from in tricks:   # the last few do not count again, so nobody farms two bats
		flow_t = FLOW_TIME
		return
	tricks.append(from)
	tricks = tricks.slice(-4)
	flow += 1
	flow_t = FLOW_TIME
	top_flow = maxi(top_flow, flow)
	game.audio.step("note", flow - 1, 0.7)
	if flow % 5 == 0 and flow > best_flow:
		best_flow = flow
		blood += flow / 5
		gathered += flow / 5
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
	soft = 0.0
	air_dashes = 1 + n("SECOND DASH")
	swirls = 1
	air_jumps = n("DOUBLE JUMP")
	jump_n = 0

func bounce(v: float) -> void:
	next_i = maxi(next_i, game.track.next_from(global_position - Vector3(0, 1.5, 0)))  # never point back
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
		game.blood.sparks(global_position + Vector3(0, 0.8, 0), int(cling) * 3, Kit.RED)
	cling = 0.0

func fall_damage(metres: float) -> int:
	if pair("CANNONBALL"):
		return 0
	var safe := SAFE_FALL + 5.0 * n("IRON KNEES")
	return 0 if metres <= safe else ceili((metres - safe) / FALL_STEP)

# Metres that count if the fall ends at this height.
func counted(y: float) -> float:
	return maxf(fall_from, global_position.y) - y - soft

# Any landing. gain = hearts earned by the slam that just hit. Half a heart or more saves you from a deadly fall.
func land_hit(gain: float) -> void:
	var far := fall_from - global_position.y
	var dmg := fall_damage(far - soft)
	if dmg == 0 and soft > 0.0 and broke_t < CLEAN and fall_damage(far) > 0:
		say("CLEAN BREAK")
		add_flow()
		_rush(0.35, 2.5)
		game.audio.play("ring", 1.2)
		game.blood.sparks(global_position, 12, Kit.RED)
	soft = 0.0
	fall_from = global_position.y
	if far > 6.0:
		game.audio.play("land", 1.0, clampf(far / 16.0, 0.3, 1.0))
	if n("COMET") and far > 10.0:
		_rush(0.25 * n("COMET") + far * 0.006, 3.5)
		if velocity.length() > 0.5:
			velocity += Vector3(velocity.x, 0, velocity.z).normalized() * 6.0
	if dmg <= 0 or (gain > 0.0 and dmg < health):
		heal(gain)
		return
	health -= dmg
	if health <= 0.01 and gain > 0.0:
		health = clampf(gain, 1.0, max_health)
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

func give(item: String, quiet := false) -> void:
	var made := Items.completes(item, items) if Items.LIST.has(item) else ""
	items[item] = n(item) + 1
	if item == "BIG HEART":
		max_health += 1.0
		health += 1.0
	if item == "DOUBLE JUMP":
		air_jumps += 1
	if quiet:
		return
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
	var wide: float = (id - (maxi(game.players.size(), 1) - 1) * 0.5)
	spawn_at(s.p + b * (Vector3(wide * 2.0, 0, 1.0) if i == 0 else Vector3(0, 0, clampf(wide * 1.2, -1.5, 1.5))))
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
	swirl_t = 0.0
	slam_end = 0.0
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
	spill(ceili(blood * 0.3))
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
	health = max_health
	gathered = 0
	top_flow = 0
	give(Heroes.LIST[hero].item, true)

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
	for n in ["dash_cd", "slash_cd", "slash_t", "hurt_t", "chain_cd", "msg_t", "bite_cd", "coyote", "buffer", "flow_t", "rush_t", "drill", "slam_end"]:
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
			velocity.y = 12.0
		_animate(dt)
		return
	if jump:
		glide = false
		buffer = BUFFER
	if state == "run" and Engine.get_physics_frames() % 4 == id:
		lock = game.find_lock(self)
	if down and state == "run" and not is_on_floor() and game.can("slam") and slam <= 0.0:
		slam = 0.1  # a short hang, then down onto whatever is alive below
		swirl_t = 0.0
		var t: Array = game.slam_target(self)
		aimed = not t.is_empty()
		if aimed:
			prey_at = t[0]
		slam_from = global_position.y
		velocity = Vector3.ZERO
		dash_t = 0.0
	elif slash and slash_cd <= 0.0 and state == "run" and slam <= 0.0:
		slash_t = 0.18
		slash_cd = 0.3
		shake_off()
		if game.can("strike") and is_instance_valid(lock) and lock.alive:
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
		"pole": _on_pole(dt, stick)
		"hang": _on_hang(dt, stick)
		_: _run(dt, stick, dash)
	if state == "dead":
		return
	for i in range(safe_i + 1, sp.size()):
		if sp[i].safe and progress >= track.dist[i] - 1.5 and is_on_floor():
			safe_i = i
	_rings(track)
	# Kept inside the well by its round wall.
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > track.wall - 1.3:
		flat = flat.normalized() * (track.wall - 1.3)
		global_position = Vector3(flat.x, global_position.y, flat.y)
	if (is_on_floor() and state == "run") or state in ["chain", "pole", "hang"]:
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
	broke_t += dt
	if slam > 0.0:
		dash = dash and air_dashes > 0  # a dash also breaks out of a slam
	if dash and game.can("dash"):
		var d := want.normalized() if want.length() > 0.1 else Vector3(-sin(facing), 0, -cos(facing))
		if dash_cd <= 0.0 and (on or air_dashes > 0):
			if not on:
				air_dashes -= 1
				soft += DASH_SOFT
				broke_t = 0.0
			slam = 0.0
			swirl_t = 0.0
			dash_t = DASH_TIME * (1.0 + 0.4 * minf(n("GHOST SKIN"), 1.0))
			dash_cd = 0.0 if pair("PERPETUAL") else DASH_WAIT
			shake_off()
			did("dash")
			game.audio.play("dash", randf_range(0.95, 1.1))
			velocity = d * maxf(DASH_SPEED, top_speed() * 1.5)
		elif swirls > 0 and game.can("swirl") and swirl_t <= 0.0:
			# The second dash: a corkscrew, forward and up at 45 degrees.
			swirls -= 1
			slam = 0.0
			dash_t = 0.0
			swirl_t = SWIRL_TIME
			shake_off()
			did("swirl")
			game.audio.play("swirl", randf_range(0.97, 1.05))
			velocity = d * SWIRL + Vector3(0, SWIRL, 0)
			jumped = false
			rumble(0.4, 0.2)
	if slam > 0.0:
		slam += dt
		var drift := want * 3.0
		velocity = Vector3(drift.x, 0.0 if slam < 0.22 else -SLAM_SPEED, drift.z)
		if aimed and slam >= 0.22:
			var to := prey_at - global_position
			if to.y > -0.5:
				aimed = false
			else:
				velocity = to.normalized() * SLAM_SPEED
			if to.length() < SLAM_SPEED * dt + 1.0:
				_slam_hit(want)
				return
	elif swirl_t > 0.0:
		swirl_t -= dt   # height, not a softer fall
		velocity.y = SWIRL if swirl_t > 0.0 else 5.0
		if Engine.get_physics_frames() % 2 == 0:
			var a := swirl_t / SWIRL_TIME * TAU * 2.0
			game.blood.sparks(global_position + Vector3(cos(a) * 0.9, 0.5, sin(a) * 0.9), 1, Kit.RED, 1.0)
	elif dash_t > 0.0:
		dash_t -= dt
		velocity.y = 0.0
		if dash_t <= 0.0:
			velocity = velocity.limit_length(top_speed() * 1.35)
	else:
		var flat := Vector3(velocity.x, 0, velocity.z)
		var top := top_speed()
		var rate := 62.0 if on else (30.0 if want.length() > 0.1 else 12.0)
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
					game.blood.sparks(global_position, 3, Kit.RED, 4.0)
		if jumped and velocity.y > 4.0 and not _held("jump") and hurt_t < 0.7:
			velocity.y = lerpf(velocity.y, 4.0, 14.0 * dt)
	if buffer > 0.0 and slam <= 0.0 and (coyote > 0.0 or air_jumps > 0 or slam_end > 0.0):
		var air := coyote <= 0.0 and slam_end <= 0.0
		if air:
			air_jumps -= 1
			jump_n += 1
		game.audio.play("jump2" if air else "jump", randf_range(0.95, 1.08), 0.7)
		buffer = 0.0
		coyote = 0.0
		dash_t = 0.0
		swirl_t = 0.0
		if slam_end > 0.0:   # the speedrunner's jump: height becomes speed
			slam_end = 0.0
			var f := want if want.length() > 0.1 else Vector3(-sin(yaw), 0, -cos(yaw))
			velocity = f.normalized() * clampf(8.0 + slam_h * 0.45, 9.0, 20.0)
			add_flow()
			game.audio.play("zip", 0.8)
			game.blood.sparks(global_position, 12, Kit.RED)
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
			if _slam_hit(want):
				return
		else:
			game.track.swarm.kill(global_position, 0.8)  # squashed, but only a slam heals
		land_hit(gain)
		if state != "run":
			return
	if slam > 0.0:
		return  # nothing else interrupts a slam
	_grab_pole()
	if state != "run":
		return
	if not is_on_floor() and chain_cd <= 0.0 and velocity.y < 7.0:
		var c: Dictionary = game.track.nearest_chain(global_position + Vector3(0, 2.0, 0))
		if c.i >= 0 and c.d < 1.5 and c.t < 0.94:
			state = "chain"
			_refill()
			game.audio.play("chain")
			chain_i = c.i
			chain_t = c.t
			chain_v = maxf(7.0, velocity.dot(game.track.chain_dir(game.track.chains[c.i], c.t)))
			rumble(0.3, 0.12)

# A slam arrives. Anything alive in reach throws the racer back up and forgives the fall; bare stone forgives nothing.
func _slam_hit(want: Vector3) -> bool:
	var h := slam_from - global_position.y
	slam = 0.0
	aimed = false
	slash_t = 0.18
	shake_off()
	var gain: float = game.slam_hit(self)
	rumble(0.9, 0.2)
	slam_end = 0.16
	slam_h = h
	if pair("THUNDER"):
		fall_from = global_position.y
	if gain > 0.0:
		did("slam")
	land_hit(gain)
	if state != "run":
		return true
	var f := (want if want.length() > 0.1 else Vector3(-sin(yaw), 0, -cos(yaw))).normalized()
	if n("AFTERSHOCK"):
		var hard := 1.0 + (clampf(h / 12.0, 0.0, 2.2) if pair("THUNDER") else 0.0)
		bounce((9.0 + 2.5 * n("AFTERSHOCK")) * minf(hard, 1.9))
		velocity += f * 12.0 * hard
		return true
	if gain > 0.0:
		bounce(12.0)
		velocity += (f * 5.0) if want.length() > 0.1 else Vector3.ZERO
		return true
	return false

# One more go at the move a lesson is teaching.
func did(move: String) -> void:
	if game.lesson == move:
		used += 1

# --- hanging chains ------------------------------------------------------
func _grab_pole() -> void:
	if is_on_floor() or chain_cd > 0.0 or swirl_t > 0.0:
		return
	for i in game.track.poles.size():
		var q: Dictionary = game.track.poles[i]
		var y := global_position.y + 1.9
		if y < q.top and y > q.low + 0.5 and Vector2(global_position.x - q.x, global_position.z - q.z).length() < 1.25:
			state = "pole"
			pole_i = i
			chain_v = clampf(velocity.y, -9.0, 0.0)
			dash_t = 0.0
			_refill()
			did("pole")
			add_flow(self)
			game.audio.play("chain")
			rumble(0.3, 0.12)
			return

func _on_pole(dt: float, stick: Vector2) -> void:
	var q: Dictionary = game.track.poles[pole_i]
	var fast := 11.0 * (1.0 + 0.25 * n("GREASED GLOVES"))
	chain_v = move_toward(chain_v, -fast, 20.0 * dt)
	velocity = Vector3(0, chain_v, 0)
	var k := 1.0 - exp(-20.0 * dt)
	global_position = Vector3(lerpf(global_position.x, q.x, k), global_position.y + chain_v * dt, lerpf(global_position.z, q.z, k))
	fall_from = global_position.y
	if stick.length() > 0.3:
		var w := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw)
		facing = lerp_angle(facing, atan2(-w.x, -w.z), 10.0 * dt)
	if buffer > 0.0:
		_let_go(stick, true)
	elif global_position.y + 2.0 <= q.low:
		if q.hoop:
			global_position.y = q.low - 2.0
			velocity = Vector3.ZERO
			state = "hang"
			hang_t = 0.0
			game.audio.play("land", 1.4, 0.5)
			rumble(0.5, 0.1)
		else:
			_let_go(Vector2.ZERO, false)

# Hanging from a hoop. Jump lets go at once; a direction has to be pushed afresh, or held a moment, so nobody slides off by accident.
func _on_hang(dt: float, stick: Vector2) -> void:
	var q: Dictionary = game.track.poles[pole_i]
	global_position = global_position.lerp(Vector3(q.x, q.low - 2.0, q.z), 1.0 - exp(-20.0 * dt))
	velocity = Vector3.ZERO
	fall_from = global_position.y
	if stick.length() < 0.3:
		hang_t = maxf(hang_t, 10.0)
	elif hang_t < 10.0:
		hang_t += dt
	if stick.length() > 0.3:
		var w := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw)
		facing = lerp_angle(facing, atan2(-w.x, -w.z), 10.0 * dt)
	if buffer > 0.0:
		_let_go(stick, true)
	elif stick.length() > 0.5 and hang_t > 0.45:
		_let_go(stick, false)

func _let_go(stick: Vector2, jumped_off: bool) -> void:
	var w := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw)
	state = "run"
	chain_cd = 0.45
	buffer = 0.0
	fall_from = global_position.y
	velocity = w * (RUN * 1.35 if jumped_off else RUN) + Vector3(0, JUMP * 0.95 if jumped_off else (3.5 if w.length() > 0.3 else 0.0), 0)
	jumped = jumped_off
	if jumped_off:
		game.audio.play("jump", 1.1, 0.7)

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
	var top := 15.0 * (1.0 + 0.25 * n("GREASED GLOVES"))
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
	velocity = velocity.limit_length(10.5 * (1.0 + 0.15 * n("GREASED GLOVES")) * (2.0 if pair("GHOST TRAIN") else 1.0))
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
	did("strike")
	add_flow(prey)
	next_i = maxi(next_i, game.track.next_from(global_position))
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
	velocity = d * maxf(9.5, top_speed() * 1.25) + Vector3(0, 8.5, 0)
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
					game.blood.sparks(r, 10, Kit.RED)
					rumble(0.3, 0.08)
					if new:
						blood += 1
						gathered += 1
					if i == l.rings.size() - 1:
						_rush(0.25, 2.5)
						if new:
							blood += 3
							gathered += 3
							say("DROP LINE", "+%d BLOOD" % (3 + l.rings.size()), Items.COLORS[2])
						game.audio.play("ring")
	prev_y = y

func _animate(dt: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	anim += sp * dt * 1.5
	anim_t += dt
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
	elif state == "pole" or state == "hang":
		la = [0.35 + sin(anim_t * 3.0) * 0.12, 0.1 - sin(anim_t * 3.0) * 0.12] if state == "hang" else [0.5, 0.3]
		ar = [PI * 0.97, PI * 0.97]
		lean = 0.0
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
	if swirl_t > 0.0:
		rig.rotation.y = facing + swirl_t / SWIRL_TIME * TAU * 2.0
		ar = [1.57, 1.57]
		la = [0.1, 0.1]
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
		arms[i].rotation.z = lerpf(arms[i].rotation.z, (i * 2 - 1) * (1.5 if swirl_t > 0.0 else 0.0), 20.0 * dt)
	rig.rotation.x = lerpf(rig.rotation.x, lean, 14.0 * dt)
	arc.visible = slash_t > 0.0
	arc.rotation.y = lerpf(-0.8, 0.8, slash_t / 0.18)
	fill.scale.y = clampf(blood / TANK_FULL, 0.02, 1.0)
	# Landing marker: dark = safe, amber = will hurt, magenta = will kill (red is kept for blood) at your current health.
	var hit := _floor_below(90.0)
	var dmg := 0 if hit.is_empty() else fall_damage(counted(hit.position.y))
	var kind := 0 if dmg == 0 or is_on_floor() or state in ["chain", "pole", "hang"] else (1 if dmg < health - 0.01 else 2)
	for i in 3:
		marks[i].visible = not hit.is_empty() and i == kind
	if not hit.is_empty():
		var h: float = global_position.y - hit.position.y
		marks[kind].global_position = hit.position + Vector3(0, 0.05, 0)
		marks[kind].scale = Vector3.ONE * clampf(0.9 + h * 0.035, 0.9, 2.0)

func _floor_below(reach: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, reach, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q)
