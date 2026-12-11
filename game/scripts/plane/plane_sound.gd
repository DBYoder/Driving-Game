class_name PlaneSound
extends AudioStreamPlayer
## The crop duster's engine (Flight): a flat six's firing note, three firings a turn of the prop,
## from idle to takeoff power (the throttle, and the prop windmilling it faster in a dive), the
## prop's beat under it, and the wind rising with the airspeed. Synthesized from a wavetable like
## the cars' (EngineSound): no audio files.

const MIX_RATE := 22050.0
const TABLE_SIZE := 512
const IDLE_RPM := 900.0
const FULL_RPM := 2600.0
const MAX_RPM := 2900.0  ## (a dive, overspeeding)
const VOLUME_DB := -5.0

var plane: CropDuster
var on := false  ## Flight's: running while it's flying
var _rpm := IDLE_RPM
var _phase := 0.0
var _beat := 0.0
var _wind := 0.0
var _wind_low := 0.0
var _level := 0.0
var _table := PackedFloat32Array()
var _playback: AudioStreamGeneratorPlayback


func _ready() -> void:
	stream = Sfx.generator(MIX_RATE, 0.1)
	volume_db = VOLUME_DB
	bus = "Effects"
	_table.resize(TABLE_SIZE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var peak := 0.0
	var harmonics := []
	for k in range(1, 13):
		harmonics.append([k, rng.randf() * TAU, (1.4 if k % 2 == 1 else 1.0) / pow(k, 0.85)])
	for i in TABLE_SIZE:
		var x := TAU * i / TABLE_SIZE
		var s := 0.0
		for h: Array in harmonics:
			s += sin(x * h[0] + h[1]) * h[2]
		_table[i] = s
		peak = maxf(peak, absf(s))
	for i in TABLE_SIZE:
		_table[i] /= peak
	play()
	_playback = get_stream_playback()


## The engine's speed (rpm) for the throttle and the airspeed.
static func rpm_for(throttle: float, speed: float) -> float:
	return minf(lerpf(IDLE_RPM, FULL_RPM, throttle) + maxf(speed - 40.0, 0.0) * 12.0, MAX_RPM)


func _process(delta: float) -> void:
	if not playing:
		play()
		_playback = get_stream_playback()
	var running := on and plane != null and plane.wrecked == ""
	var want := rpm_for(plane.throttle * plane.power(), plane.airspeed()) if running else 0.0  # (coughing after a bird strike)
	_rpm = lerpf(_rpm, want, 1.0 - exp(-delta * 3.0))
	_level = lerpf(_level, (0.35 + 0.45 * plane.throttle) if running else 0.0, 1.0 - exp(-delta * 4.0))
	var wind_want := clampf(plane.airspeed() / 60.0, 0.0, 1.0) if on and plane != null else 0.0
	_wind = lerpf(_wind, wind_want, 1.0 - exp(-delta * 3.0))
	var n := _playback.get_frames_available()
	if n > 0:
		_playback.push_buffer(synth(n))


## The next `n` stereo frames.
func synth(n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	var fire := _rpm / 60.0 * 3.0  ## Hz
	var step := fire / MIX_RATE * TABLE_SIZE
	var beat_step := TAU * _rpm / 60.0 * 2.0 / MIX_RATE  ## (the two blades going by)
	var phase := _phase
	var beat := _beat
	for i in n:
		phase += step
		if phase >= TABLE_SIZE:
			phase -= TABLE_SIZE
		beat = fmod(beat + beat_step, TAU)
		var k := int(phase)
		var f := phase - k
		var tone := _table[k] + (_table[(k + 1) % TABLE_SIZE] - _table[k]) * f
		var white := randf() * 2.0 - 1.0
		_wind_low += (white - _wind_low) * 0.05
		var s := tone * _level * (0.8 + 0.2 * sin(beat)) + _wind_low * 0.9 * _wind
		out[i] = Vector2(s, s)
	_phase = phase
	_beat = beat
	return out
