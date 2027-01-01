extends Node
# Sound effects and the two-layer music loop. Volumes come from the options screen.
var store: RefCounted
var clips := {}
var voices: Array[AudioStreamPlayer] = []
var next := 0
var beat := AudioStreamPlayer.new()
var rush := AudioStreamPlayer.new()
var heat := 0.0        # 0..1: how loud the second music layer is
var want_heat := 0.0
var depth := 0         # semitones the music has sunk: lower in every level
var last := {}
const SCALE := [0, 2, 4, 7, 9]
const NAMES := ["jump", "jump2", "dash", "swing", "zip", "hit", "note", "ring", "slam", "land", "squish", "blood", "bump", "boing", "hurt", "die", "item0", "item1", "item2", "pair", "undying", "finish", "tick", "go", "no", "chain", "swirl", "star"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		clips[n] = load("res://sounds/%s.wav" % n)
	for i in 14:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	for q: Array in [[beat, "music_beat"], [rush, "music_rush"]]:
		var s: AudioStreamWAV = load("res://sounds/%s.wav" % q[1])
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = roundi(s.get_length() * s.mix_rate)
		q[0].stream = s
		add_child(q[0])
	apply()
	beat.play()
	rush.play()

func apply() -> void:
	var m: float = store.get_i("master") / 10.0
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(m * m, 0.00001)))

func play(n: String, pitch := 1.0, vol := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - last.get(n, -1000) < 35:  # a hundred squirmers dying at once is one sound
		return
	last[n] = now
	var e: float = store.get_i("effects") / 10.0
	if e <= 0.0:
		return
	var v := voices[next]
	next = (next + 1) % voices.size()
	v.stream = clips[n]
	v.pitch_scale = pitch
	v.volume_db = linear_to_db(e * e * vol)
	v.play()

# Climbs a five-note scale, so a streak plays a rising tune.
func step(n: String, i: int, vol := 1.0) -> void:
	i = mini(i, 14)
	play(n, pow(2.0, (SCALE[i % 5] + 12 * (i / 5)) / 12.0), vol)

func _process(dt: float) -> void:
	heat = move_toward(heat, want_heat, dt * 0.7)
	var slow := lerpf(beat.pitch_scale, pow(2.0, -depth / 12.0), minf(dt * 2.0, 1.0))
	beat.pitch_scale = slow
	rush.pitch_scale = slow
	var m: float = store.get_i("music") / 10.0
	beat.volume_db = linear_to_db(maxf(m * m * 0.55, 0.00001))
	rush.volume_db = linear_to_db(maxf(m * m * 0.6 * heat, 0.00001))
