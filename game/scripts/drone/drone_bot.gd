class_name DroneBot
extends RefCounted
## Flies a drone job by itself, as a careful pilot would by hand, with the same sticks a
## player has (the QA walk, QaDrone). Up off the pad, then the strip's passes a swath apart in
## M+ with the spray on, its nose along the passes the whole time (forward down one, backward
## up the next, as a spray drone flies a field without turning round). Back
## to the pad when the tank's empty or the battery's low: down, then a wait while the truck
## swaps the battery and fills the tank, then back to where it stopped. With the strip done,
## it lands back on the pad.

const BRAKE := 2.0  ## m/s²: how hard it plans to slow into a point (under what it can)
const THERE := 0.6  ## m: at a point
const SPARE := 0.05  ## of the battery past LOW: come home with this to spare

var passes: Array = []  ## [from, to] (x/z), each pass over the field, in the order they're flown
var at_pass := 0
var resume := Vector2.INF  ## where on this pass to spray from again (after a refill)
var state := "up"  ## "up", "to_pass", "pass", "home", "down", "wait" or "done"
var refills := 0
var pad := Vector2.ZERO  ## the truck's pad (x/z)
var nose := 0.0  ## the heading it holds (SprayDrone.heading): along the passes


## The passes for `order`, flown from `pad_` (DroneTruck.pad): along the strip, a swath apart,
## the one nearest the truck first, each back the other way (spot work: _plan_spots()).
func plan(order: WorkOrder, pad_: Vector3) -> void:
	pad = Vector2(pad_.x, pad_.z)
	passes.clear()
	at_pass = 0
	resume = Vector2.INF
	state = "up"
	if not order.spots.is_empty():
		_plan_spots(order)
		return
	var r := order.rect
	var long_x := r.size.x >= r.size.y
	var across := r.size.y if long_x else r.size.x
	var n := ceili(across / order.swath)
	var lines := []
	for i in n:
		var off := minf((i + 0.5) * order.swath, across - order.swath * 0.45)
		if long_x:
			lines.append([Vector2(r.position.x + 1.5, r.position.y + off), Vector2(r.end.x - 1.5, r.position.y + off)])
		else:
			lines.append([Vector2(r.position.x + off, r.position.y + 1.5), Vector2(r.position.x + off, r.end.y - 1.5)])
	if order.wet > 0:  # (some of it done already: seeding flown again, CloverJob, or a route after flying by hand)
		lines = lines.filter(func(line: Array) -> bool: return _left(order, line) > 0.2)
		if lines.is_empty():
			passes = []
			return
	var near := func(line: Array) -> float: return minf((line[0] as Vector2).distance_to(pad), (line[1] as Vector2).distance_to(pad))
	if near.call(lines[-1]) < near.call(lines[0]):
		lines.reverse()
	passes = lines
	if (passes[0][1] as Vector2).distance_to(pad) < (passes[0][0] as Vector2).distance_to(pad):
		passes[0] = [passes[0][1], passes[0][0]]
	# Each pass starts where the last ended (a turn across, not back along it).
	for i in range(1, passes.size()):
		var prev_end: Vector2 = passes[i - 1][1]
		if (passes[i][1] as Vector2).distance_to(prev_end) < (passes[i][0] as Vector2).distance_to(prev_end):
			passes[i] = [passes[i][1], passes[i][0]]
	var along: Vector2 = passes[0][1] - passes[0][0]
	nose = atan2(-along.x, -along.y)


## Of pass `line`'s squares (along its middle), the share not wet yet.
static func _left(order: WorkOrder, line: Array) -> float:
	var a: Vector2 = line[0]
	var b: Vector2 = line[1]
	var n := maxi(int(a.distance_to(b) / WorkOrder.CELL), 1)
	var dry := 0
	var on := 0
	for k in n + 1:
		var at := order.cell(a.lerp(b, float(k) / n))
		if at >= 0:
			on += 1
			dry += 1 if order.sprayed[at] < 0.0 else 0
	return float(dry) / float(maxi(on, 1))


## Spot work (ThistleJob): each patch in the tour's order, its passes across it east and west,
## a swath apart, each a chord of it.
func _plan_spots(order: WorkOrder) -> void:
	var lines := []
	for s: Array in ThistleJob.tour(order.spots, pad):
		var c: Vector2 = s[0]
		var rr: float = s[1]
		var n := ceili(2.0 * rr / order.swath)
		for k in n:
			var off := -rr + (k + 0.5) * 2.0 * rr / n
			var half := sqrt(maxf(rr * rr - off * off, 1.0))
			lines.append([Vector2(c.x - half, c.y + off), Vector2(c.x + half, c.y + off)])
	passes = lines
	for i in passes.size():
		var prev: Vector2 = pad if i == 0 else passes[i - 1][1]
		if (passes[i][1] as Vector2).distance_to(prev) < (passes[i][0] as Vector2).distance_to(prev):
			passes[i] = [passes[i][1], passes[i][0]]
	nose = atan2(-1.0, 0.0)  # (along x)


func update(drone: SprayDrone, _delta: float) -> void:
	var p := Vector2(drone.global_position.x, drone.global_position.z)
	drone.climb_in = 0.0
	drone.yaw_in = clampf(wrapf(drone.heading - nose, -PI, PI) * 2.0, -1.0, 1.0)  # (the right of the stick turns it right)
	drone.spray = false
	var target := p
	match state:
		"up":
			drone.climb_in = 1.0 if drone.on_ground else 0.0  # (off the pad, M+ takes it up to HOLD)
			if not drone.on_ground and drone.height() > SprayDrone.HOLD - 0.4:
				state = "to_pass" if at_pass < passes.size() else "home"
		"to_pass":
			target = resume if resume != Vector2.INF else passes[at_pass][0]
			if p.distance_to(target) < THERE and drone.speed() < 0.8:
				state = "pass"
		"pass":
			target = passes[at_pass][1]
			drone.spray = true
			if drone.tank <= 0.0 or drone.battery < SprayDrone.LOW + SPARE:
				resume = p
				state = "home"
			elif p.distance_to(target) < THERE:
				at_pass += 1
				resume = Vector2.INF
				state = "to_pass" if at_pass < passes.size() else "home"
		"home":
			target = pad
			if p.distance_to(pad) < THERE and drone.speed() < 0.5:
				state = "down"
		"down":
			target = pad
			drone.climb_in = -1.0
			if drone.on_ground:
				drone.climb_in = 0.0
				state = "wait" if at_pass < passes.size() else "done"
		"wait":
			if drone.tank >= 1.0 and drone.battery >= 1.0:
				refills += 1
				state = "up"
		"done":
			pass
	_steer(drone, p, target)


## The right stick, toward `target`: at M+'s speed, slowing into it.
func _steer(drone: SprayDrone, p: Vector2, target: Vector2) -> void:
	var to := target - p
	var d := to.length()
	var v := Vector2.ZERO
	if d > 0.05 and not drone.on_ground:
		v = to / d * minf(SprayDrone.MPLUS_SPEED, sqrt(2.0 * BRAKE * d))
	var f := Vector2(drone.forward().x, drone.forward().z)
	var r := Vector2(drone.right().x, drone.right().z)
	drone.forward_in = clampf(v.dot(f) / SprayDrone.MPLUS_SPEED, -1.0, 1.0)
	drone.side_in = clampf(v.dot(r) / SprayDrone.MPLUS_SPEED, -1.0, 1.0)
