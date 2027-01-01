extends RefCounted
# Settings, best times and found pairings, kept between runs.
var path := "user://blood_racer.cfg"
var cfg := ConfigFile.new()
const DEFAULTS := {"master": 8, "music": 6, "effects": 8, "turn1": 10, "turn2": 10, "turn3": 10, "turn4": 10, "mouse": 10, "invert": 0, "assist": 1, "rumble": 1, "pixel": 0, "cap": 0, "full": 1, "fps": 0, "all": 0}

func _init(p := "") -> void:
	if p != "":
		path = p
	cfg.load(path)

func get_i(k: String) -> int:
	return int(cfg.get_value("settings", k, DEFAULTS[k]))

func set_i(k: String, v: int) -> void:
	cfg.set_value("settings", k, v)

func best(map: String) -> float:
	return float(cfg.get_value("best", map, 0.0))

# Returns true for a new best.
func finish(map: String, t: float) -> bool:
	var b := best(map)
	if b > 0.0 and b <= t:
		return false
	cfg.set_value("best", map, t)
	save()
	return true

func stars(map: String) -> int:
	return int(cfg.get_value("stars", map, 0))

func most(map: String) -> int:
	return int(cfg.get_value("blood", map, 0))

func score(map: String, blood: int, n: int) -> void:
	cfg.set_value("blood", map, maxi(blood, most(map)))
	cfg.set_value("stars", map, maxi(n, stars(map)))
	save()

func learned(move: String) -> bool:
	return bool(cfg.get_value("moves", move, false))

func learn(move: String) -> void:
	cfg.set_value("moves", move, true)
	save()

func seen(what: String) -> bool:
	return bool(cfg.get_value("story", what, false))

func see(what: String) -> void:
	cfg.set_value("story", what, true)
	save()

func found(p: String) -> bool:
	return bool(cfg.get_value("pairings", p, false))

func find(p: String) -> void:
	cfg.set_value("pairings", p, true)
	save()

func save() -> void:
	cfg.save(path)
