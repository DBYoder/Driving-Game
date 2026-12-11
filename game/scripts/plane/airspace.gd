class_name Airspace
extends RefCounted
## What the crop duster can fly into that isn't a physics body (docs/BACKLOG.md A13): the power
## lines' wires, sagging between the poles (PowerLines), and the trees' crowns (RouteData.trees,
## as the scenery draws them: their trunks are solid already). And flying under a span of
## wires, which the job pays for (Flight).
##
## The plane, for this: BELOW its center down to the wheels and ABOVE it to the wire cutter's
## top; banked, its wingtips reach higher and lower. A crown is a ball (squashed or stretched
## to the tree) from CROWN_FROM of the tree's height to its top, CROWN_SOLID of the way out:
## past that, leaves to brush through.

signal flew_under(span: int)

const BELOW := 1.4  ## m (the wheels: CropDuster.GEAR_HEIGHT)
const ABOVE := 1.7  ## m
const CROWN_FROM := 0.3
const CROWN_SOLID := 0.8
const JUMP := 30.0  ## m in a tick: put somewhere (back on the strip), not flown

var route: RouteData
var wires: PowerLines  ## (none: no wires to hit)


func _init(route_: RouteData = null, wires_: PowerLines = null) -> void:
	route = route_
	wires = wires_


## Flying from `from` to `to` (the plane's center), its right wing along `right`: what it
## flew into ("" nothing). Flying (`flying`: not rolling on its wheels) under a span on the
## way, flew_under. Something else flying (a drone: SprayDrone) gives its own `span` across
## and how far it reaches `below` and `above` its center.
func check(from: Vector3, to: Vector3, right: Vector3, flying := true, span := CropDuster.WINGSPAN, below := BELOW,
		above := ABOVE) -> String:
	if from.distance_to(to) > JUMP:
		return ""
	var reach := absf(right.normalized().y) * span / 2.0
	if wires != null:
		for i: int in wires.spans_near(to.x, to.z):
			var c := wires.crossing(i, from, to)
			if c.x < 0.0:
				continue
			var y := lerpf(from.y, to.y, c.y)
			var w := wires.wires_at(i, c.x)
			if y + maxf(above, reach) < w.x:
				if flying:
					flew_under.emit(i)
			elif y - maxf(below, reach) <= w.y:
				return "Flew into the wires"
	if route != null and _in_a_crown([to, to + right * span / 2.0, to - right * span / 2.0]):
		return "Flew into a tree"
	return ""


## Is any of `points` in a tree's crown?
func in_a_crown(points: Array) -> bool:
	return route != null and _in_a_crown(points)


func _in_a_crown(points: Array) -> bool:
	var trees := route.trees
	var at: Vector3 = points[0]
	for k: int in route.trees_near(at.x, at.z):
		var x := trees[k * 5]
		var z := trees[k * 5 + 1]
		var height := trees[k * 5 + 2]
		var ground := route.terrain.height_at(x, z)
		if is_nan(ground):
			continue
		var across := Scenery.crown_radius(trees, k) * CROWN_SOLID
		var up := height * (1.0 - CROWN_FROM) / 2.0
		var middle := Vector3(x, ground - 0.3 + height - up, z)
		for p: Vector3 in points:
			var d := p - middle
			if (d.x * d.x + d.z * d.z) / (across * across) + d.y * d.y / (up * up) < 1.0:
				return true
	return false
