class_name Autopilot
extends RefCounted
## Drives the northbound lane at a target speed: steers toward a point down the road
## (pure pursuit) and works the pedals to hold speed. With traffic, it follows slow
## vehicles and overtakes them where the line is dashed and the oncoming lane is clear.
## With deer crossing ahead it leans on the horn (they bolt) and doesn't speed up, and it
## brakes for one in its lane (they don't time their run to miss you: Deer). On a wet or snowy road it leaves more room, and it slows
## down for black ice it can see coming.
## Used by the QA drives
## and for demos.

const LANE_OFFSET := 1.83
## A pass wants the oncoming lane empty for as far as the oncoming traffic comes while it's
## getting by (_pass_clearance): it was a fixed 450 m and twice the line's length, which the
## traffic's thicker now (Traffic.ONCOMING_SECONDS) seldom left, so it sat behind tractors.
const PASS_ONCOMING := 31.0  ## m/s: the fastest the oncoming traffic comes (Traffic.KINDS, drifting)
const PASS_ACCEL_SHARE := 0.6  ## of what the car's engine nets on the flat (traction, the lane change)
const PASS_ROOM := 15.0  ## m clear of the line's front before it pulls back in
const PASS_MARGIN := 120.0  ## m to spare on top
const FOLLOW_GAP := 25.0
## It slows for something slow ahead in its lane no later than it could slow to its speed at
## this, and looks far enough ahead to (at 110 mph's target it came up on a tractor 150 m off,
## all it looked, with no room to pass, and couldn't stop: the traffic's thicker now).
const FOLLOW_DECEL := 3.5
const ICE_SPEED := 22.0  ## m/s (50 mph) over black ice
const ICE_LOOK_SECONDS := 4.0
const STUCK_SECONDS := 4.0  ## flooring it and going nowhere this long: back out
const BACK_OUT_SECONDS := 2.0
const END_GAP := 12.0  ## m short of the barricade at the end of the road it stops
const END_BRAKING := 4.0  ## m/s² it slows at for it
const DEER_HONK_SECONDS := 2.2  ## a deer on the road or nearly, this close ahead: the horn
const DEER_BRAKE_SECONDS := 1.6  ## one in its lane this close ahead: the brakes

var target_speed := 31.3  ## m/s, 70 mph
var cruise_lane := LANE_OFFSET  ## meters right of the centerline it holds when not passing
var traffic: Traffic  ## optional
var deer: Deer  ## optional
var mind_deer := true  ## honk and brake for them (QA turns it off to hit one on purpose)
var passing := false
var lane := LANE_OFFSET  ## where it's steering: the northbound lane, or the other one to pass
var _passing_vehicle: Traffic.Vehicle
var unstuck_count := 0  ## times it had to back out of something (QA reports it)
var _stuck := 0.0
var _backing := 0.0


func update(car: Car, delta: float) -> void:
	var speed := car.forward_speed()
	var wanted := target_speed
	var deer_gap := deer.danger_ahead(car.station, maxf(speed * 4.0, 80.0)) if deer != null else INF
	var deer_ahead := deer_gap < INF
	if traffic:
		wanted = minf(wanted, _plan_traffic(car, deer_ahead))
	if deer_ahead:
		wanted = minf(wanted, maxf(speed, 0.0) + 0.2)  # no speeding up into them
	car.horn = mind_deer and deer_gap < maxf(speed, 10.0) * DEER_HONK_SECONDS
	if mind_deer and deer != null and deer.in_path_ahead(car.station, car.lateral, maxf(speed, 10.0) * DEER_BRAKE_SECONDS,
			car.stats.body_size.x / 2.0 + 1.5):
		wanted = 0.0
	if _ice_ahead(car, maxf(speed * ICE_LOOK_SECONDS, 60.0)):
		wanted = minf(wanted, ICE_SPEED)
	# The road's closed where it ends (past the finish): stop short of the barricade.
	var to_end := car.route.road_end - END_GAP - car.station
	wanted = minf(wanted, sqrt(2.0 * END_BRAKING * maxf(to_end, 0.0)))
	# Across to the other lane and back, gently when slow (the car has to keep up).
	lane = move_toward(lane, -LANE_OFFSET if passing else cruise_lane, clampf(speed * 0.12, 1.0, 3.0) * delta)

	var look := clampf(speed * 0.9, 12.0, 40.0)
	var s := car.station + look
	# (Through the 4-way the lanes shift out for the turn lanes: so does the line it holds.)
	var lateral := lane + signf(lane) * (car.route.lane_offset(s) - RouteData.LANE)
	var target := car.route.position_at(s) + car.route.right_at(s) * lateral
	var local := car.global_transform.affine_inverse() * target
	car.steer = steer_toward(local, car.stats.steer_limit(speed))

	# Facing the wrong way (after a spin): slow down to make the U-turn, or the steering
	# lock shrinks with speed and the car runs off across the fields.
	var off_angle := absf(atan2(local.x, -local.z))
	wanted = lerpf(wanted, 8.0, clampf((off_angle - 0.5) / 0.7, 0.0, 1.0))
	var error := wanted - speed
	car.throttle = clampf(error * 0.4, 0.0, 1.0)
	car.brake = clampf(-error * 0.25, 0.0, 1.0)
	car.handbrake = false
	# Pinned against something (a wreck across the road): back out, wheel turned away.
	_stuck = _stuck + delta if car.throttle > 0.8 and absf(speed) < 0.5 else 0.0
	if _stuck > STUCK_SECONDS:
		_stuck = 0.0
		_backing = BACK_OUT_SECONDS
		unstuck_count += 1
		passing = false
		_passing_vehicle = null
	if _backing > 0.0:
		_backing -= delta
		car.throttle = 0.0
		car.brake = 1.0  # held at a standstill: reverse
		car.steer = -car.steer


## Decide whether to follow, start passing or finish passing. Returns the speed to hold.
## A line of slow vehicles (a car stuck behind a buggy) is passed as one: the oncoming
## lane has to be clear for all of it, and the pass isn't over until the whole line is.
func _plan_traffic(car: Car, deer_ahead: bool) -> float:
	var stopping := _stopping_distance(car)
	if passing:
		var last := _passing_vehicle
		var done: bool = last == null or not traffic.vehicles.has(last) \
			or car.station > last.station + Traffic.KINDS[last.kind].length / 2.0 + 15.0
		if done:
			# Something else slow too close ahead to pull in and stop behind: carry on past it.
			var next := traffic.leader(car.station, 1.0, stopping, false)
			if next and next.speed < target_speed - 2.0 and traffic.oncoming_clear(car.station, 150.0 + stopping):
				_passing_vehicle = _end_of_line(next, stopping)
				return target_speed
			passing = false
			_passing_vehicle = null
		elif not traffic.oncoming_clear(car.station, 150.0):
			passing = false  # abort: tuck back in behind
		return minf(target_speed, _pulling_out(car))
	var speed := maxf(car.forward_speed(), 0.0)
	var lead := traffic.leader(car.station, 1.0, maxf(150.0, speed * speed / (2.0 * FOLLOW_DECEL * car.grip_scale) + FOLLOW_GAP + 40.0), false)
	if lead == null or lead.speed > target_speed - 2.0:
		return target_speed
	var gap: float = lead.station - car.station - Traffic.KINDS[lead.kind].length / 2.0
	var last := _end_of_line(lead, stopping)
	var line_length: float = last.station - lead.station + Traffic.KINDS[last.kind].length
	var may_pass := not car.route.no_passing(car.station, 1.0) \
		and not car.route.no_passing(car.station + 150.0 + line_length, 1.0)
	var icy := _ice_ahead(car, 150.0 + line_length)  # no passing on black ice
	# (Slowed behind them, it's longer getting by: a Windstar from 38 mph had an oncoming car
	# 150 m off before it was past a car and a tractor, and cut back in onto the tractor.)
	var clearance := _pass_clearance(car, gap, line_length, last.speed)
	if gap < 90.0 and may_pass and not deer_ahead and not icy and traffic.oncoming_clear(car.station, clearance):
		passing = true
		_passing_vehicle = last
		return target_speed
	# Can't pass yet: follow, further back and slowing earlier the less grip there is.
	var grip := car.grip_scale
	var room := maxf(gap - FOLLOW_GAP / grip, 0.0)
	return minf(target_speed, minf(lead.speed + room * 0.3 * grip, sqrt(lead.speed * lead.speed + 2.0 * FOLLOW_DECEL * grip * room)))


## Black ice on the road within `ahead` meters (or under the car)?
func _ice_ahead(car: Car, ahead: float) -> bool:
	for i in range(0, car.ice.size(), 2):
		if car.ice[i + 1] >= car.station and car.ice[i] <= car.station + ahead:
			return true
	return false


## Meters to stop from the speed it's going, gently, on this road's grip (plus room).
## While it's still pulling out from behind what's ahead in its lane (not yet clear of its
## side), as fast as it may go without running up its back (8 m behind it): slowed close behind a tractor
## at 110 mph's target, it floored it as it started the lane change, which takes a couple of
## seconds at 30 mph, and hit the tractor before it was out. INF once it's out (or nothing's there).
func _pulling_out(car: Car) -> float:
	var ahead := traffic.leader(car.station, 1.0, 60.0, false)
	if ahead == null:
		return INF
	var spec: Dictionary = Traffic.KINDS[ahead.kind]
	if absf(car.lateral - ahead.offset) > (car.stats.body_size.x + float(spec.width)) / 2.0 + 0.4:
		return INF  # out from behind it
	var gap: float = ahead.station - car.station - (float(spec.length) + car.stats.body_size.z) / 2.0
	return ahead.speed + maxf(gap - 8.0, 0.0) * 0.5


## Meters of empty oncoming lane to get by a line `line_length` long, `gap` ahead, its last
## going `line_speed`: the time to get past it at its target speed (and up to that speed from
## the one it's at, as fast as its engine pulls: slowed behind them, a Windstar from 38 mph had
## an oncoming car 150 m off before it was past a car and a tractor, and cut back in onto the
## tractor), the oncoming traffic closing all that time, and PASS_MARGIN.
func _pass_clearance(car: Car, gap: float, line_length: float, line_speed: float) -> float:
	var speed := maxf(car.forward_speed(), 0.0)
	var by := gap + line_length + PASS_ROOM  # (meters to gain on the line)
	var ahead0 := speed - line_speed  # (gaining this fast now, a m/s faster each 1/PASS_ACCEL s)
	var mid := (speed + target_speed) / 2.0
	var s := car.stats
	var accel := maxf((s.drive_force(mid) - s.drag * mid * mid - s.rolling_resistance * s.mass * Car.GRAVITY) / s.mass * PASS_ACCEL_SHARE, 0.3)
	var t1 := maxf(target_speed - speed, 0.0) / accel  # (till it's at its speed)
	var g1 := ahead0 * t1 + 0.5 * accel * t1 * t1  # (gained by then)
	var seconds: float
	if g1 >= by:  # by while it's still speeding up
		seconds = (-ahead0 + sqrt(maxf(ahead0 * ahead0 + 2.0 * accel * by, 0.0))) / accel
	else:
		seconds = t1 + (by - g1) / maxf(target_speed - line_speed, 2.0)
	return seconds * (target_speed + PASS_ONCOMING) + PASS_MARGIN


func _stopping_distance(car: Car) -> float:
	var v := maxf(car.forward_speed(), 0.0)
	return maxf(60.0, v * v / (2.0 * 4.0 * car.grip_scale) + 20.0)


## The last of a line of slow vehicles that starts with `first`: each one less than
## `room` (the stopping distance) beyond the last, so there's no pulling in between them.
func _end_of_line(first: Traffic.Vehicle, room: float) -> Traffic.Vehicle:
	var last := first
	for i in 8:
		var next := traffic.leader(last.station, 1.0, Traffic.KINDS[last.kind].length / 2.0 + room, false)
		if next == null or next.speed > target_speed - 2.0:
			break
		last = next
	return last


## Steering input (-1 left .. 1 right) that points the front wheels at a target given
## in the car's local space (-Z forward, +X right).
static func steer_toward(local_target: Vector3, steer_limit: float) -> float:
	var angle := atan2(local_target.x, -local_target.z)
	return clampf(angle * 2.0 / maxf(steer_limit, 0.01), -1.0, 1.0)
