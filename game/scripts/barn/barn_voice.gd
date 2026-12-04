class_name BarnVoice
extends AudioStreamPlayer
## A voice made in code, for the auctioneer's chant and the ringmen's "Yep!" (docs/
## COLLECTION_PLAN.md §4.3, item 7). No recordings: a buzzing voice box through three
## resonances that glide from vowel to vowel (the formants that make an "ah" an "ah"), a
## hiss for the s's and the f's, and a catch for the t's and the k's. It isn't words you could
## write down, but it has the rhythm and the run of a chant.
##
## say() a word, with how long it takes (Chant.word_time()); synth() makes the sound (the
## tests call it straight).

const MIX_RATE := 22050.0
const VOLUME_DB := -4.0
## Vowels' first three formants, Hz (an average man's).
const VOWELS := {"a": Vector3(730, 1090, 2440), "e": Vector3(530, 1840, 2480), "i": Vector3(390, 1990, 2550),
	"o": Vector3(570, 840, 2410), "u": Vector3(440, 1020, 2240), "y": Vector3(390, 1990, 2550)}
const VOICED := Vector3(300, 1300, 2500)  ## m, n, l, r, w, v: voiced, and quieter
const HISS := Vector3(2600, 4300, 6200)  ## s, z, c, f, x, h, j
const STOPS := "tdkgpbq"
const GLIDE := 0.025  ## s the formants take to move to the next sound
const BLOCK := 32  ## samples between the filters' updates

var pitch := 125.0  ## Hz
## Sounds to make, in turn: [formants (Vector3), seconds, voice (0–1), hiss (0–1), pitch lift].
var _sounds: Array = []
var _left := 0.0  ## s left of the sound being made
var _target := [VOWELS["a"], 0.0, 0.0, 1.0]  ## what it's moving toward: formants, voice, hiss, lift
var _f := VOWELS["a"]
var _voice := 0.0
var _hiss := 0.0
var _lift := 1.0
var _phase := 0.0
var _src := 0.0  ## the voice box's buzz, lowpassed
var _coef := []  ## per formant: [b0, a1, a2]
var _state := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]  ## per formant: y1, y2
var _rng := RandomNumberGenerator.new()
var _playback: AudioStreamGeneratorPlayback


func _ready() -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = 0.1
	stream = generator
	volume_db = VOLUME_DB
	bus = "Effects"
	_coef = [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	play()
	_playback = get_stream_playback()


func _process(_delta: float) -> void:
	if _playback == null or not playing:
		return
	var n := _playback.get_frames_available()
	if n > 0:
		_playback.push_buffer(synth(n))


## Says a word in `seconds`, its voice lifted by `lift` (1: his note; more: higher).
func say(word: String, seconds: float, lift := 1.0) -> void:
	var parts := []  # [formants, weight, voice, hiss]
	var w := word.to_lower()
	for i in w.length():
		var c := w[i]
		if c in VOWELS:
			parts.append([VOWELS[c], 2.0, 1.0, 0.0])
		elif c in "mnlrwv":
			parts.append([VOICED, 0.8, 0.45, 0.0])
		elif c in "szcfxhj":
			parts.append([HISS, 0.9 if c != "h" else 0.5, 0.0, 0.5 if c != "h" else 0.25])
		elif c in STOPS:
			parts.append([_f, 0.45, 0.0, 0.0])  # (the catch)
			parts.append([HISS, 0.2, 0.0, 0.6])  # (and the burst)
	if parts.is_empty():
		return
	var weight := 0.0
	for p: Array in parts:
		weight += p[1]
	var time := maxf(seconds - Chant.GAP, 0.05)
	for p: Array in parts:
		_sounds.append([p[0], time * p[1] / weight, p[2], p[3], lift])
	_sounds.append([_f, Chant.GAP, 0.0, 0.0, lift])


## Whether it's saying anything.
func busy() -> bool:
	return not _sounds.is_empty() or _left > 0.0


## Stops talking.
func hush() -> void:
	_sounds.clear()
	_left = 0.0
	_target = [_f, 0.0, 0.0, 1.0]


## The next `frames` of sound.
func synth(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	if _sounds.is_empty() and _left <= 0.0 and _voice < 0.0005 and _hiss < 0.0005:
		return out  # (quiet)
	if _coef.is_empty():
		_coef = [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	var dt := 1.0 / MIX_RATE
	var glide := 1.0 - exp(-dt * BLOCK / GLIDE)
	var gains := [1.0, 0.55, 0.3]
	for i in frames:
		if i % BLOCK == 0:
			while _left <= 0.0 and not _sounds.is_empty():
				var s: Array = _sounds.pop_front()
				_left += s[1]
				_target = [s[0], s[2], s[3], s[4]]
			if _left <= 0.0:
				_target = [_f, 0.0, 0.0, 1.0]
			_f = _f.lerp(_target[0], glide)
			_lift = lerpf(_lift, _target[3], glide)
			for k in 3:
				_coef[k] = _resonator(_f[k], 60.0 + 40.0 * k)
		_left -= dt
		_voice = lerpf(_voice, _target[1], 0.004)
		_hiss = lerpf(_hiss, _target[2], 0.01)
		if _voice < 0.0005 and _hiss < 0.0005 and _left <= 0.0:
			out[i] = Vector2.ZERO
			continue
		# The voice box: a buzz at his note, with a little waver.
		var hz := pitch * _lift * (1.0 + 0.012 * sin(_phase * 0.05))
		_phase = fmod(_phase + hz * dt, 1000.0)
		var saw := 2.0 * fmod(_phase, 1.0) - 1.0
		_src += (saw - _src) * 0.35
		var x := _src * _voice + _rng.randf_range(-1.0, 1.0) * _hiss
		var y := 0.0
		for k in 3:
			var c: Array = _coef[k]
			var v: float = c[0] * x + c[1] * _state[k * 2] - c[2] * _state[k * 2 + 1]
			_state[k * 2 + 1] = _state[k * 2]
			_state[k * 2] = v
			y += v * gains[k]
		var s := tanh(y * 1.6)
		out[i] = Vector2(s, s)
	return out


## A two-pole resonance at `hz`, `width` Hz wide: [b0, a1, a2].
static func _resonator(hz: float, width: float) -> Array:
	var r := exp(-PI * width / MIX_RATE)
	return [(1.0 - r) * 2.0, 2.0 * r * cos(TAU * minf(hz, MIX_RATE * 0.45) / MIX_RATE), r * r]
