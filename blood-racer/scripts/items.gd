extends RefCounted
# Every item, what it does, and the pairings. Items stack: two of the same do twice as much.
# Effects are read with `player.n("ITEM")` and `player.pair("PAIRING")` where they apply.
const COMMON := 0
const UNCOMMON := 1
const LEGEND := 2
const COLORS := [Color("efeae0"), Color("efeae0"), Color("ff1f35")]
const PAIR_COLOR := Color("ff1f35")
const PRICE := [6, 12, 20]

const LIST := {
	"SWIFT MARROW": [0, "+10% run speed"],
	"SPRING TENDON": [0, "+12% jump height"],
	"IRON KNEES": [0, "fall 5 m further free"],
	"GREASED GLOVES": [0, "+25% speed on chains"],
	"BLOOD MAGNET": [0, "+3 m blood pull"],
	"LEECH TOOTH": [0, "kills heal half again as much"],
	"LONG HOOK": [0, "+4 m strike reach"],
	"BIG HEART": [0, "one more heart"],
	"DOUBLE JUMP": [1, "one more jump in the air"],
	"SECOND DASH": [1, "one more dash in the air, each worth 10 m"],
	"WIDE SLAM": [1, "+2.5 m slam"],
	"BLOOD RUSH": [1, "+15% speed for 3 s after a kill"],
	"RICOCHET": [1, "a strike jumps to one more target"],
	"BAT WINGS": [1, "hold jump to glide"],
	"AFTERSHOCK": [1, "a slam throws you up and onward"],
	"COMET": [2, "a long fall turns into running speed"],
	"GHOST SKIN": [2, "dash through anything, and further"],
	"SECOND HEART": [2, "once a stage, a death costs nothing"],
}

# Owning both halves switches the pairing on. They are found by playing, then listed in the menu.
const PAIRS := {
	"PINBALL": ["LONG HOOK", "RICOCHET", "one strike hits everything in reach"],
	"DRILL": ["GHOST SKIN", "WIDE SLAM", "a slam breaks through floors"],
	"VAMPIRE": ["LEECH TOOTH", "BAT WINGS", "gliding burns blood to climb"],
	"THUNDER": ["AFTERSHOCK", "COMET", "the longer the slam, the harder the throw"],
	"PERPETUAL": ["SECOND DASH", "BLOOD RUSH", "every kill and strike hands back your dashes"],
	"CANNONBALL": ["IRON KNEES", "COMET", "no fall hurts, and every one speeds you up"],
	"GHOST TRAIN": ["GREASED GLOVES", "SECOND DASH", "chains fling you off at double speed"],
	"BLOOD ROCKET": ["BLOOD MAGNET", "BLOOD RUSH", "every drop you grab pushes you faster"],
	"MOON BOOTS": ["SPRING TENDON", "BAT WINGS", "each air jump is higher than the last"],
	"HEART ENGINE": ["BIG HEART", "SECOND HEART", "+8% speed for every full heart"],
}

# Some items do nothing until their move has been learnt, so they are not offered before then.
const NEEDS := {"LONG HOOK": "strike", "RICOCHET": "strike", "SECOND DASH": "dash", "GHOST SKIN": "dash", "WIDE SLAM": "slam", "AFTERSHOCK": "slam"}

static func tier(item: String) -> int:
	return LIST[item][0] if LIST.has(item) else UNCOMMON

# The pairings an item would complete for someone holding `have`.
static func completes(item: String, have: Dictionary) -> String:
	if have.has(item):
		return ""
	for p in PAIRS:
		var q: Array = PAIRS[p]
		if (q[0] == item and have.has(q[1])) or (q[1] == item and have.has(q[0])):
			return p
	return ""

# One item at random. odds = chance of common, uncommon (the rest is legendary). One roll in ten leans towards a pairing.
static func roll(have: Dictionary, odds: Array, can: Callable, not_in: Array = []) -> String:
	var r := randf()
	var t := COMMON if r < odds[0] else (UNCOMMON if r < odds[0] + odds[1] else LEGEND)
	var lean := randf() < 0.1
	if lean:
		var good := LIST.keys().filter(func(i): return not i in not_in and tier(i) <= t and can.call(NEEDS.get(i, "")) and completes(i, have) != "")
		if not good.is_empty():
			return good.pick_random()
	var pool := LIST.keys().filter(func(i): return tier(i) == t and can.call(NEEDS.get(i, "")) and not i in not_in and not (i == "GHOST SKIN" and have.has(i)) and not (i == "SECOND HEART" and have.has(i)))
	return pool.pick_random() if not pool.is_empty() else "SWIFT MARROW"
