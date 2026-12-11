class_name DroneRoute
extends RefCounted
## The controller's Route and A-B operations (docs/DRONE_PLAN.md step 4, BACKLOG A23), as
## DJI's Agras app has them. A job's own: its field and its truck.
##
## - **Route:** the field's planned on the controller's map (its edge, the passes a swath
##   apart along it: DroneBot.plan, past what's sprayed already), and the drone flies all of
##   it by itself, its nose along the passes.
## - **A-B:** hover at one end of a pass and mark A, fly down it to the other end (spraying
##   it, if it's to be sprayed) and mark B; it flies the passes parallel to that line, a swath
##   apart, toward the field, its nose from A to B the whole way (DJI's), till the next would
##   miss the field.
##
## Either way it comes back to the truck by itself when the tank's empty or the battery's
## low, and lands; go (T or B) once the truck's done sends it back to where it stopped (its
## breakpoint) and on. Go while it flies, or a touch of a stick, stops it: it hovers there,
## the breakpoint kept, and it's yours to fly till go again (DronePilot).

const AB_MIN := 10.0  ## m from A to B, at the least
const STILL := 1.0  ## m/s: hovering, to mark a point
const MOST := 400  ## passes, at the most

var bot := DroneBot.new()  ## flies it (the same pilot as the QA walk's)
var order: WorkOrder
var pad := Vector3.ZERO  ## the truck's pad (DroneTruck.pad)
var kind := ""  ## what's planned: "Route", "A-B" or "" (nothing yet)
var running := false
var a := Vector2.INF  ## A-B's points (x/z; INF: not marked)
var b := Vector2.INF
var side := 1  ## A-B: the passes to the right of A→B (1) or the left (-1)


func _init(order_: WorkOrder = null, pad_ := Vector3.ZERO) -> void:
	order = order_
	pad = pad_


## The go button in `mode` (the drone's: "Route" or "A-B"): plan it and fly it, mark A or B,
## or go on from where it stopped. Returns what the controller says ("" nothing to say).
func go(drone: SprayDrone, mode: String) -> String:
	if order == null:
		return ""
	if running:
		pause(drone)
		return "Stopped: it hovers there, its breakpoint kept"
	if mode == "A-B" and kind != "A-B":
		var p := Vector2(drone.global_position.x, drone.global_position.z)
		var hovering := not drone.on_ground and drone.speed() < STILL
		if a == Vector2.INF:
			if not hovering:
				return "Hover at one end of a pass to mark A"
			a = p
			return "A marked: fly down the pass (spraying it) and hover at its other end"
		if b == Vector2.INF:
			if not hovering:
				return "Hover at the pass's other end to mark B"
			if p.distance_to(a) < AB_MIN:
				return "B's too near A: fly on down the pass"
			b = p
			side = _toward_field()
			return "B marked: go (T or B) to fly the passes, %s of it" % ("right" if side > 0 else "left")
		_plan_ab()
		if bot.passes.is_empty():
			a = Vector2.INF
			b = Vector2.INF
			return "Those passes miss the field: mark A again"
	elif mode == "Route" and kind != "Route":
		bot.plan(order, pad)
		kind = "Route"
	elif mode == "A-B" and finished():  # (that line's flown: a new one)
		kind = ""
		a = Vector2.INF
		b = Vector2.INF
		return go(drone, mode)
	if finished():
		return "It's all flown" if bot.state == "done" else ""
	running = true
	if drone.on_ground:
		bot.state = "up"
	elif bot.state in ["up", "down", "wait", "done"]:
		bot.state = "to_pass" if bot.at_pass < bot.passes.size() else "home"
	return ""


## Stopped where it is (a stick touched, the go button, the mode changed, a crash): if it was
## spraying a pass, that's its breakpoint.
func pause(drone: SprayDrone) -> void:
	if not running:
		return
	running = false
	if bot.state == "pass":
		bot.resume = Vector2(drone.global_position.x, drone.global_position.z)
		bot.state = "to_pass"
	drone.spray = false


## Flying it: the bot on the sticks. Landed at the truck for a refill, or with it all flown,
## it waits for go.
func update(drone: SprayDrone, delta: float) -> void:
	bot.update(drone, delta)
	if bot.state in ["wait", "done"]:
		running = false


## Every pass of it flown (and landed, or on the way back).
func finished() -> bool:
	return kind != "" and (bot.state == "done" or bot.at_pass >= bot.passes.size())


## What the controller's screen says of it, in `mode` ("" not a Route or A-B mode).
func status(drone: SprayDrone, mode: String) -> String:
	if not mode in ["Route", "A-B"] or order == null:
		return ""
	if mode == "A-B" and kind != "A-B":
		if a == Vector2.INF:
			return "A-B: hover at one end of a pass, then go (T or B) to mark A"
		if b == Vector2.INF:
			return "A-B: fly down the pass, hover at its other end, then go (T or B) to mark B"
		return "A-B: go (T or B) to fly the passes, %s of A-B" % ("right" if side > 0 else "left")
	if mode == "Route" and kind != "Route":
		return "Route: the field's planned on the map. Go (T or B) to fly it"
	var what := "the route" if kind == "Route" else "A-B"
	var named := "The route" if kind == "Route" else "A-B"
	var n := bot.passes.size()
	var at := mini(bot.at_pass + 1, n)
	if bot.state == "done" or (finished() and not running):
		return "%s's flown" % named
	if running:
		if bot.state in ["home", "down"]:
			return "Flying %s: back to the truck%s" % [what, "" if bot.at_pass < n else ", all flown"]
		return "Flying %s: pass %d of %d (a stick or go stops it)" % [what, at, n]
	if drone.on_ground:
		return "%s: pass %d of %d next. Go (T or B) to fly on" % [named, at, n]
	return "Stopped at its breakpoint: go (T or B) to fly back to it and on"


## A-B's side: the one the field's on (DJI's default, right, if it's square on the line).
func _toward_field() -> int:
	var along := (b - a).normalized()
	var right := Vector2(-along.y, along.x)
	var lean := (order.rect.get_center() - (a + b) / 2.0).dot(right)
	return -1 if lean < -0.5 else 1


## A-B's passes: from B (where it hovers) a swath across and back toward A, and so on, each
## the length of A-B, till the next would miss the field.
func _plan_ab() -> void:
	var along := (b - a).normalized()
	var across := Vector2(-along.y, along.x) * side * order.swath
	bot.pad = Vector2(pad.x, pad.z)
	bot.passes.clear()
	for k in range(1, MOST + 1):
		var off := across * k
		var line := [b + off, a + off] if k % 2 == 1 else [a + off, b + off]
		if not _touches(line):
			break
		bot.passes.append(line)
	bot.at_pass = 0
	bot.resume = Vector2.INF
	bot.nose = atan2(-along.x, -along.y)  # (A to B, the whole way)
	bot.state = "to_pass"
	kind = "A-B"


## Does pass `line` cross the field?
func _touches(line: Array) -> bool:
	for i in 13:
		if order.rect.has_point((line[0] as Vector2).lerp(line[1], i / 12.0)):
			return true
	return false
