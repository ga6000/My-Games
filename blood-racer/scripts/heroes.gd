extends RefCounted
# The four racers. Each is a few low-poly rings and boxes with a silhouette you can tell apart from behind at 20 metres.
# Each carries a glass vessel on the back: it fills with the blood you hold.
const Kit := preload("res://scripts/kit.gd")
const LIST := [
	{name = "WIZARD", item = "BLOOD MAGNET"},
	{name = "KNIGHT", item = "IRON KNEES"},
	{name = "RANGER", item = "SPRING TENDON"},
	{name = "SCOUT", item = "GREASED GLOVES"},
]

# Cloth, cloth in shadow and trim for players 1 to 4: black, white, ash and blood.
const SUITS := [["191619", "0d0b0d", "d8d4cc"], ["e6e2da", "b3aea8", "2c292c"], ["8a8586", "5f5b5d", "0d0b0d"], ["a30f24", "5c0714", "f4f1ea"]]

# Returns {legs, arms, fill}. suit = which player's colours.
static func build(rig: Node3D, kind: int, suit: int) -> Dictionary:
	var c := Color(SUITS[suit][0])
	var d := Color(SUITS[suit][1])
	var e := Color(SUITS[suit][2])
	var white := suit == 1
	var skin := Kit.INK
	var m := Kit.mat(true, true, 0.4)
	var t := Kit.new()
	t.tile = Kit.HIDE
	var out := {legs = [], arms = [], fill = null}
	var hand := Kit.new()     # what the right hand holds
	var off := Kit.new()      # and the left
	var leg := [0.2, 0.62, c]
	var arm := [0.19, c]
	var tank := Vector3(0, 1.0, 0.34)
	match kind:
		0:
			# Robe flared like a bell, mantle, beard, and a bent hat with a wide brim.
			t.lathe([[0.22, 0.56, 0.52, 0.08], [0.75, 0.36, 0.32], [1.3, 0.27, 0.22]], 7, c)
			t.lathe([[0.2, 0.58, 0.54, 0.08], [0.32, 0.55, 0.51, 0.08]], 7, e)
			t.lathe([[1.08, 0.5, 0.4], [1.42, 0.2, 0.18]], 7, d)
			t.lathe([[0.78, 0.37, 0.33], [0.88, 0.35, 0.31]], 7, Kit.RED)
			t.lathe([[1.36, 0.22, 0.22], [1.72, 0.25, 0.25]], 6, skin)
			for s in [-1.0, 1.0]:
				t.box(Vector3(s * 0.1, 1.58, -0.24), Vector3(0.08, 0.06, 0.05), Kit.RED)
			t.box(Vector3(0, 1.26, -0.27), Vector3(0.34, 0.5, 0.14), Kit.BONE, 1.0, 0.15)
			t.lathe([[1.66, 0.64, 0.6, -0.02], [1.74, 0.62, 0.58], [1.76, 0.3, 0.29]], 8, c)
			t.lathe([[1.74, 0.32, 0.31], [1.86, 0.3, 0.29]], 8, Kit.RED)
			t.lathe([[1.86, 0.3, 0.29], [2.16, 0.19, 0.19, 0.08], [2.42, 0.09, 0.09, 0.24], [2.52, 0.0, 0.0, 0.46]], 7, c)
			leg = [0.17, 0.3, d]
			arm = [0.25, c]
			hand.box(Vector3(0, -0.5, 0), Vector3(0.07, 1.9, 0.07), e)
			hand.lathe([[0.42, 0.05, 0.05], [0.58, 0.17, 0.17], [0.78, 0.0, 0.0]], 5, Kit.RED)
			for s in [-1.0, 1.0]:
				hand.box(Vector3(s * 0.15, 0.55, 0), Vector3(0.06, 0.34, 0.08), e, 1, 1, Basis(Vector3(0, 0, 1), -s * 0.25))
		1:
			# Plate, a bucket helm with a cross slit, one red plume, a half cape, sword and kite shield.
			t.tile = Kit.STONE_TILE
			t.lathe([[0.66, 0.34, 0.26], [0.86, 0.28, 0.22], [1.2, 0.4, 0.28], [1.42, 0.3, 0.22]], 8, c)
			t.lathe([[0.5, 0.42, 0.33], [0.76, 0.31, 0.25]], 8, d)
			t.lathe([[0.78, 0.33, 0.27], [0.87, 0.32, 0.26]], 8, e)
			for s in [-1.0, 1.0]:
				t.lathe([[-0.16, 0.3, 0.3], [0.04, 0.24, 0.25], [0.15, 0.1, 0.1]], 6, c, Vector3(s * 0.44, 1.4, 0), Basis(Vector3(0, 0, 1), -s * 0.3))
				t.lathe([[-0.18, 0.31, 0.31], [-0.12, 0.3, 0.3]], 6, e, Vector3(s * 0.44, 1.4, 0), Basis(Vector3(0, 0, 1), -s * 0.3))
			t.lathe([[1.42, 0.26, 0.27], [1.62, 0.29, 0.31], [1.95, 0.27, 0.29], [2.04, 0.12, 0.13]], 8, c)
			t.box(Vector3(0, 1.74, -0.3), Vector3(0.4, 0.07, 0.05), e)
			t.box(Vector3(0, 1.68, -0.3), Vector3(0.07, 0.38, 0.05), e)
			t.lathe([[1.92, 0.3, 0.32], [1.97, 0.28, 0.3]], 8, e)
			for i in 5:   # plume
				t.box(Vector3(0, 2.14 + [0.0, 0.1, 0.11, 0.02, -0.16][i], -0.16 + i * 0.15), Vector3(0.1, 0.26, 0.19), Kit.RED, 0.8, 1.0)
			t.box(Vector3(0.12, 0.92, 0.33), Vector3(0.62, 1.05, 0.05), d, 0.75, 1.0, Basis(Vector3(1, 0, 0), -0.13))
			leg = [0.23, 0.68, c]
			arm = [0.2, c]
			hand.box(Vector3(0, -0.02, -0.62), Vector3(0.12, 0.05, 1.15), Kit.PAPER if not white else Color("5a575a"), 1, 1)
			hand.box(Vector3(0, -0.02, -0.04), Vector3(0.42, 0.09, 0.08), Kit.RED)
			hand.box(Vector3(0, -0.02, 0.1), Vector3(0.07, 0.07, 0.24), e)
			var b := Basis(Vector3(0, 1, 0), PI / 2)
			off.box(Vector3(-0.14, 0.02, -0.04), Vector3(0.72, 0.5, 0.09), c, 1.0, 1.0, b)
			off.box(Vector3(-0.14, -0.47, -0.04), Vector3(0.72, 0.5, 0.09), c, 1.0, 0.1, b)
			off.box(Vector3(-0.2, -0.1, -0.04), Vector3(0.14, 0.72, 0.05), Kit.RED, 1, 1, b)
			off.box(Vector3(-0.2, 0.05, -0.04), Vector3(0.56, 0.13, 0.05), Kit.RED, 1, 1, b)
		2:
			# Deep pointed hood, long split cloak, quiver across the back, a tall bow.
			t.lathe([[0.62, 0.3, 0.22], [1.0, 0.25, 0.19], [1.38, 0.3, 0.21]], 6, d)
			t.box(Vector3(0, 0.84, 0), Vector3(0.58, 0.09, 0.44), e)
			for s in [-1.0, 1.0]:
				t.box(Vector3(s * 0.24, 0.82, 0.24), Vector3(0.44, 1.2, 0.07), c, 0.8, 1.0, Basis(Vector3(1, 0, 0), -0.16) * Basis(Vector3(0, 0, 1), s * 0.13))
			t.lathe([[1.12, 0.5, 0.38], [1.46, 0.24, 0.24]], 7, c)
			t.lathe([[1.42, 0.25, 0.26], [1.66, 0.32, 0.32], [1.92, 0.24, 0.26, 0.05], [2.1, 0.07, 0.08, 0.26], [2.08, 0.0, 0.0, 0.44]], 7, c, Vector3.ZERO, Basis(), 0.25)
			t.box(Vector3(0, 1.68, -0.3), Vector3(0.36, 0.38, 0.06), skin, 0.6, 0.8)
			for s in [-1.0, 1.0]:
				t.box(Vector3(s * 0.08, 1.7, -0.34), Vector3(0.07, 0.05, 0.03), Kit.RED)
			t.box(Vector3(0, 1.43, -0.12), Vector3(0.56, 0.12, 0.44), Kit.RED)
			for i in 3:
				t.box(Vector3(0.28 + i * 0.07, 1.66 + (i % 2) * 0.08, 0.34), Vector3(0.05, 0.36, 0.05), e, 1, 1, Basis(Vector3(0, 0, 1), -0.35))
				t.box(Vector3(0.34 + i * 0.07, 1.84 + (i % 2) * 0.08, 0.34), Vector3(0.11, 0.17, 0.04), Kit.RED, 1, 1, Basis(Vector3(0, 0, 1), -0.35))
			tank = Vector3(0.12, 1.05, 0.38)
			leg = [0.18, 0.72, d]
			arm = [0.16, d]
			for i in 6:
				var a := (i - 2.5) * 0.36
				off.box(Vector3(-0.08, sin(a) * 0.72, -cos(a) * 0.5 + 0.3), Vector3(0.07, 0.3, 0.08), e, 1, 1, Basis(Vector3(1, 0, 0), a * 1.1))
			off.box(Vector3(-0.08, 0, 0.1), Vector3(0.025, 1.15, 0.025), Kit.RED)
		3:
			# Small and quick: a masked face, horned cowl, a very long red scarf and two knives.
			t.lathe([[0.6, 0.27, 0.2], [0.92, 0.22, 0.17], [1.3, 0.31, 0.21], [1.4, 0.18, 0.16]], 6, c)
			for i in 3:
				t.box(Vector3(0, 0.84 + i * 0.16, 0), Vector3(0.5 + i * 0.05, 0.05, 0.42), e)
			t.lathe([[1.38, 0.2, 0.22], [1.58, 0.29, 0.29], [1.84, 0.25, 0.26], [1.96, 0.1, 0.1]], 7, c)
			t.box(Vector3(0, 1.68, -0.26), Vector3(0.4, 0.15, 0.1), e)
			for s in [-1.0, 1.0]:
				t.box(Vector3(s * 0.1, 1.68, -0.32), Vector3(0.1, 0.06, 0.03), Kit.RED)
				t.box(Vector3(s * 0.24, 2.02, 0.04), Vector3(0.14, 0.42, 0.14), c, 0.0, 1.0, Basis(Vector3(0, 0, 1), -s * 0.35))
			t.lathe([[1.3, 0.35, 0.33], [1.5, 0.28, 0.28]], 7, Kit.RED)
			for s in [-1.0, 1.0]:
				for i in 4:
					t.box(Vector3(s * (0.13 + i * 0.05), 1.36 - i * 0.14 + 0.05 * sin(i * 2.0 + s), 0.36 + i * 0.25), Vector3(0.18 - i * 0.02, 0.05, 0.28), Kit.RED, 1, 1, Basis(Vector3(1, 0, 0), 0.45))
			tank = Vector3(0, 0.82, 0.3)
			leg = [0.18, 0.66, d]
			arm = [0.16, c]
			for k: Object in [hand, off]:
				k.box(Vector3(0, 0, -0.34), Vector3(0.09, 0.04, 0.55), Kit.PAPER if not white else Color("5a575a"), 1, 1)
				k.box(Vector3(0, 0, -0.06), Vector3(0.2, 0.07, 0.06), Kit.RED)
	# Vessel: two caps and bars round a dark glass.
	for y in [-0.27, 0.27]:
		t.box(tank + Vector3(0, y, 0.02), Vector3(0.36, 0.08, 0.28), e)
	t.box(tank + Vector3(0, 0, -0.06), Vector3(0.28, 0.48, 0.12), Kit.INK)
	Kit.inst(rig, t.mesh(m))
	var f := Kit.new()
	f.box(Vector3(0, 0.23, 0), Vector3(0.27, 0.46, 0.2), Kit.RED)
	out.fill = Kit.inst(rig, f.mesh(Kit.mat(false, false, 0.3)), tank + Vector3(0, -0.23, 0.04))
	for s in [-1.0, 1.0]:
		var k := Kit.new()
		var h: float = leg[1]
		k.lathe([[-h, leg[0] * 0.55, leg[0] * 0.6], [-h * 0.5, leg[0] * 0.5, leg[0] * 0.55], [0.06, leg[0] * 0.66, leg[0] * 0.7]], 5, leg[2])
		k.box(Vector3(0, -h + 0.02, -0.06), Vector3(leg[0] * 1.15, 0.18, leg[0] * 1.9), e, 0.75, 1.0)
		out.legs.append(Kit.inst(rig, k.mesh(m), Vector3(s * 0.16, h + 0.06, 0)))
	for s in [-1.0, 1.0]:
		var k := Kit.new()
		k.lathe([[-0.5, arm[0] * 0.72, arm[0] * 0.75], [-0.24, arm[0] * 0.5, arm[0] * 0.55], [0.06, arm[0] * 0.55, arm[0] * 0.6]], 5, arm[1])
		k.box(Vector3(0, -0.56, 0), Vector3(0.18, 0.18, 0.2), e, 1.0, 0.8)
		var n := Kit.inst(rig, k.mesh(m), Vector3(s * 0.4, 1.32, 0))
		var g: Object = hand if s > 0 else off
		if not g.verts.is_empty():
			Kit.inst(n, g.mesh(m), Vector3(0, -0.56, -0.04))
		out.arms.append(n)
	return out
