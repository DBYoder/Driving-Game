class_name FlightBot
extends RefCounted
## Flies the crop duster once round a circuit off the airpark's strip and lands (the QA walk's
## pilot, and the tests'): full power down the strip, eased off at flying speed; climbs out
## straight ahead, turns onto the crosswind leg and back alongside (spraying the hopper out on the
## way, so it lands light), round onto the final approach and down a glide slope to land back
## the other way, a flare, and the brakes to a stop. (One way and back, not a closed circuit:
## the map's edge is close past the strip's start end at the airpark.) Its controls are plain
## feedback: the bank to the heading it wants, the stick to the height, the throttle to the
## airspeed.

const CIRCUIT_HEIGHT := 100.0  ## m over the strip
const OUT := 600.0  ## m past the strip's far end, the first turn
const FAR := 1500.0  ## m past it, the last
const SIDE := 700.0  ## m out to the right, the leg alongside
const TURN_IN := 300.0  ## m short of the centerline, the turn onto final (a 36° bank's radius at 100 mph)
const NEAR := 150.0  ## m: a turn's corner's close enough
const CRUISE := 44.0  ## m/s round the circuit
const ROTATE := 27.0  ## m/s: eased back on the strip
const GLIDE := deg_to_rad(4.0)  ## the final approach's slope
const AIM := 60.0  ## m in from the strip's far end: where it's aiming to touch down (landing back)
const FLARE := 4.0  ## m up: the flare
const MAX_BANK := 0.6  ## of the stick (36°)

var a: Vector3  ## the strip's end it starts from (on the ground)
var b: Vector3  ## its far end
var phase := "takeoff"  ## takeoff, climb, circuit, final, flare, rollout, stopped
var leg := 0  ## the circuit's corner it's flying to
var corners: Array[Vector3] = []
var top_height := 0.0  ## m: the most it's been over the ground
var seen: Array[String] = ["takeoff"]  ## the phases flown, in order
var _dir := Vector3.FORWARD  ## down the strip, the way it takes off (flat)
var _line_from := Vector3.ZERO  ## fly_line's
var _line_to := Vector3.ZERO
var _line_over := 5.0


## Off the strip from `start` toward `far`, and back down onto it the other way.
func _init(start: Vector3, far: Vector3) -> void:
	a = start
	b = far
	_dir = Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	var right := Vector3(-_dir.z, 0.0, _dir.x)
	var y := maxf(a.y, b.y) + CIRCUIT_HEIGHT
	var end := Vector3(b.x, y, b.z)
	corners = [
		end + _dir * OUT,
		end + _dir * OUT + right * SIDE,
		end + _dir * FAR + right * SIDE,
		end + _dir * FAR + right * TURN_IN,
	]


## Fly straight from `from` to `to` (x/z) `over` m over the ground: a pass over a field (the QA
## walk's spraying; phase "line" till it's past `to`, then "lined").
func fly_line(from: Vector3, to: Vector3, over: float) -> void:
	_line_from = Vector3(from.x, 0.0, from.z)
	_line_to = Vector3(to.x, 0.0, to.z)
	_line_over = over
	_next("line")


func update(plane: CropDuster, _delta: float) -> void:
	var p := plane.global_position
	var h := plane.height()
	if is_finite(h):
		top_height = maxf(top_height, h)
	match phase:
		"takeoff":
			_throttle(plane, 1.0)
			plane.roll_in = clampf(_off_line(p, _dir) * 0.05 + _heading_error(plane, _dir) * 2.0, -1.0, 1.0)
			plane.pitch_in = 0.6 if plane.airspeed() > ROTATE else 0.0
			if not plane.on_ground and h > 3.0:
				_next("climb")
		"climb":
			_throttle(plane, 1.0)
			_steer(plane, _dir)
			plane.pitch_in = 0.3
			if h > 40.0:
				_next("circuit")
		"circuit":
			var corner := corners[leg]
			_steer(plane, _toward(p, corner))
			_hold_height(plane, corner.y)
			_hold_speed(plane, CRUISE)
			plane.spray = leg >= 1 and plane.hopper > 0.0
			if Vector2(corner.x - p.x, corner.z - p.z).length() < NEAR:
				leg += 1
				if leg >= corners.size():
					plane.spray = false
					_next("final")
		"final":
			var back := -_dir
			var aim := b + back * AIM
			var to_go := maxf((aim - p).dot(back), 0.0)
			var line := back - _left_of(back) * clampf(_off_line(p, back) * 0.004, -0.5, 0.5)  # (onto the centerline)
			_steer(plane, line.normalized())
			_hold_height(plane, aim.y + CropDuster.GEAR_HEIGHT + to_go * tan(GLIDE))
			_hold_speed(plane, approach_speed(plane))
			if h < FLARE:
				_next("flare")
		"flare":
			_throttle(plane, 0.0)
			plane.roll_in = clampf(_heading_error(plane, -_dir) * 2.0, -0.3, 0.3)
			plane.pitch_in = clampf(0.1 + (-0.8 - plane.velocity.y) * 0.25, -0.2, 0.6)  # (sinking at a gentle 0.8 m/s)
			if plane.on_ground:
				_next("rollout")
		"rollout":
			_throttle(plane, 0.0)
			plane.pitch_in = 0.0
			plane.roll_in = clampf(_off_line(p, -_dir) * 0.08 + _heading_error(plane, -_dir) * 2.0, -1.0, 1.0)
			if plane.speed() < 0.3:
				_next("stopped")
		"stopped":
			_throttle(plane, 0.0)
			plane.roll_in = 0.0
		"line", "lined":
			var along := _toward(_line_from, _line_to)
			var off := (Vector3(p.x, 0.0, p.z) - _line_from).dot(_left_of(along))
			var want := (along - _left_of(along) * clampf(off * 0.012, -0.5, 0.5)).normalized()
			plane.roll_in = clampf(_heading_error(plane, want) * 4.0, -MAX_BANK, MAX_BANK)  # (tighter than _steer: on the line)
			var ground := p.y - plane.gear_height() - h
			var ahead: float = plane.ground_height.call(p + along * 40.0) if plane.ground_height.is_valid() else NAN
			if is_finite(ahead):
				ground = maxf(ground, ahead)
			_hold_height(plane, ground + plane.gear_height() + _line_over)
			_hold_speed(plane, CRUISE)
			if phase == "line" and (Vector3(p.x, 0.0, p.z) - _line_to).dot(along) > 0.0:
				_next("lined")


## The approach's airspeed: a third over the stall, at the weight it's carrying.
static func approach_speed(plane: CropDuster) -> float:
	var stall := sqrt(2.0 * plane.mass() * CropDuster.G
		/ (CropDuster.RHO * CropDuster.WING_AREA * CropDuster.lift_coefficient(CropDuster.STALL_ALPHA)))
	return stall * 1.3


func _next(p: String) -> void:
	phase = p
	seen.append(p)


## m left (+) or right (-) of the strip's centerline, going `along` it.
func _off_line(p: Vector3, along: Vector3) -> float:
	return (p - a).dot(_left_of(along))


static func _left_of(d: Vector3) -> Vector3:
	return Vector3(d.z, 0.0, -d.x)


func _toward(from: Vector3, to: Vector3) -> Vector3:
	var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return d.normalized() if d.length() > 0.1 else _dir


## How far right (+, rad) `want` is of the way it's going (its nose, slow).
func _heading_error(plane: CropDuster, want: Vector3) -> float:
	var going := plane.velocity if plane.speed() > 5.0 and not plane.on_ground else -plane.global_basis.z
	going = Vector3(going.x, 0.0, going.z)
	if going.length() < 0.01:
		return 0.0
	return going.normalized().signed_angle_to(want, Vector3.DOWN)


func _steer(plane: CropDuster, want: Vector3) -> void:
	plane.roll_in = clampf(_heading_error(plane, want) * 1.6, -MAX_BANK, MAX_BANK)


func _hold_height(plane: CropDuster, y: float) -> void:
	plane.pitch_in = clampf((y - plane.global_position.y) * 0.02 - plane.velocity.y * 0.08, -0.35, 0.45)


func _hold_speed(plane: CropDuster, v: float) -> void:
	_throttle(plane, clampf(0.55 + (v - plane.airspeed()) * 0.12 + plane.velocity.y * 0.06, 0.0, 1.0))


## Works the throttle (it moves at its own rate) toward `target`.
func _throttle(plane: CropDuster, target: float) -> void:
	plane.throttle_in = clampf((target - plane.throttle) * 8.0, -1.0, 1.0)
