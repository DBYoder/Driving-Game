class_name DroneJob
extends RefCounted
## The drone's jobs (docs/DRONE_PLAN.md, "The jobs a drone opens up"; BACKLOG A21): the end
## of a field the plane does badly, against something its spray mustn't reach. That's a
## farmyard (YARD_NEAR, as WorkOrder's), the creek (CREEK_NEAR), or the road with its wires
## along it. Each job is a strip WIDTH across (ten passes of the drone's swath) and LENGTH
## along the field's edge, about 3.8 acres: two tanks, flown in real time. The drone's truck
## is parked off the crop beside it (the grass along the road, the farmyard's edge, the
## field's end), and the pilot stands by it.
##
## The pay's the work order's (WorkOrder.pay: $28 an acre, the product wasted, the fines, a
## crash at CRASH_COST in parts), and its par is the drone's own (par).
##
## With the 40 L drone, the DJI Agras T50 (BACKLOG A24), whole fields (fields_for, pick_field):
## a farmer's half of a quarter-quarter section, about 18 acres, all crop with no tree in it,
## the truck parked off the crop beside it, out of the airpark as far as the plane's jobs go.

const WIDTH := 70.0  ## m: ten passes, the swath apart
const LENGTH := 220.0  ## m along the field's edge
const NEAREST := 300.0  ## m from the airpark's strip (the operator's base)...
const FURTHEST := 1800.0  ## ...to this
const LOOK_OUT := 22.0  ## m past the strip's outside edge: what's there (a yard, the creek)
const ROAD_NEAR := 45.0  ## m from the road's middle, at the strip's outside edge: along the road (and its wires)
const BANK_CLEAR := 6.0  ## m from the creek's bank: the strip stops short of it
const SLIDE := 48.0  ## m: a strip moves in from the field's edge, up to this, to where the crop starts
const TRUCK_OUT := [7.0, 11.0, 15.0, 20.0, 26.0, 32.0]  ## m from the strip's edge to the truck's middle: the nearest off the crop
const FALL := 6.0  ## m/s: the droplets under the rotors, pushed down by them (WorkOrder.FALL's 2.5)
const CRASH_COST := 2500.0  ## $: an arm, a motor, a rotor, a nozzle (the T25's)
const CRASH_COSTS := {"t25": CRASH_COST, "t50": 3800.0, "ag272": 9500.0}  ## $ a crash's parts, by the drone (the T50's and the AG-272's: the T25's scaled by their prices, an estimate)
const TURN := 6.0  ## s: the par's turn at the end of a pass (it stops and goes back the other way)
const STOP := 75.0  ## s: the par's stop at the truck for the T25's tank (down, a fresh battery, the tank filled, up)
const FIELD_FURTHEST := 3200.0  ## m from the airpark: a whole field's this far out at the most
const WHAT := {"yard": "by the farmyard", "creek": "along the creek", "road": "along the road"}


## The `job`th drone job out of the airpark, for drone `model` (SprayDrone.MODELS): {"order":
## its WorkOrder, "truck": where the truck's parked (a Transform3D, facing along the field's
## edge)}, or {} with none.
static func pick(route: RouteData, fields: Fields, airpark: Dictionary, job: int, model := "t25") -> Dictionary:
	var spots := candidates(route, fields, airpark)
	if spots.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(job) + 11
	var spot: Dictionary = spots[(job * 5 + rng.randi() % 3) % spots.size()]
	var farmer: String = WorkOrder.FARMERS[rng.randi() % WorkOrder.FARMERS.size()]
	var o := WorkOrder.new(spot.rect, spot.crop, "%s's %s %s" % [farmer, spot.crop, WHAT[spot.by]])
	o.product = "fungicide" if spot.crop == Fields.CORN or rng.randf() < 0.6 else "insecticide (aphids)"
	o.neighbor = WorkOrder.FARMERS[(WorkOrder.FARMERS.find(farmer) + 1 + rng.randi() % (WorkOrder.FARMERS.size() - 1))
		% WorkOrder.FARMERS.size()]
	flown_by(o, model)
	var truck: Transform3D = spot.truck
	o.strip = Vector2(truck.origin.x, truck.origin.z)
	return {"order": o, "truck": truck}


## Work order `o` flown by drone `model`: its swath, the spray under its rotors, its parts.
static func flown_by(o: WorkOrder, model: String) -> void:
	o.machine = "drone"
	o.drone = model
	o.swath = float(SprayDrone.spec(model).swath)
	o.fall = FALL
	o.crash_cost = CRASH_COSTS.get(model, CRASH_COST)


## The `job`th whole field out of the airpark for drone `model` (the T50, or the AG-272: A25;
## fields_for): {"order", "truck"} as pick's, or {} with none. Titled as the plane's
## ("Grabill's east 20").
static func pick_field(route: RouteData, fields: Fields, airpark: Dictionary, job: int, model := "t50") -> Dictionary:
	var spots := fields_for(route, fields, airpark)
	if spots.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(job) + 13
	var spot: Dictionary = spots[(job * 5 + rng.randi() % 3) % spots.size()]
	var farmer: String = WorkOrder.FARMERS[rng.randi() % WorkOrder.FARMERS.size()]
	var o := WorkOrder.new(spot.rect, spot.crop, "%s's %s 20" % [farmer, spot.half])
	o.product = "fungicide" if spot.crop == Fields.CORN or rng.randf() < 0.6 else "insecticide (aphids)"
	o.neighbor = WorkOrder.FARMERS[(WorkOrder.FARMERS.find(farmer) + 1 + rng.randi() % (WorkOrder.FARMERS.size() - 1))
		% WorkOrder.FARMERS.size()]
	flown_by(o, model)
	var truck: Transform3D = spot.truck
	o.strip = Vector2(truck.origin.x, truck.origin.z)
	return {"order": o, "truck": truck}


## Every whole field a T50 job could be on, nearest the airpark first: {rect, crop, half ("west"
## or "east"), truck, d}. A farmer's half of a field (WorkOrder's), all crop with nothing in
## the way (_clear), and somewhere off the crop beside it for the truck. Worked out once a route.
static func fields_for(route: RouteData, fields: Fields, airpark: Dictionary) -> Array:
	if route.has_meta("drone_fields"):
		return route.get_meta("drone_fields")
	var a: Vector3 = airpark.a
	var b: Vector3 = airpark.b
	var middle := Vector2((a.x + b.x) / 2.0, (a.z + b.z) / 2.0)
	var home := fields.cell_at(middle.x, middle.y)
	var reach := int(ceil(FIELD_FURTHEST / Fields.FIELD_SIZE)) + 1
	var out := []
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cell := home + Vector2i(dx, dz)
			var corner := fields.offset + Vector2(cell) * Fields.FIELD_SIZE
			var center := corner + Vector2.ONE * Fields.FIELD_SIZE / 2.0
			var crop_ := fields.crop_at(center.x, center.y)
			if crop_ != Fields.CORN and crop_ != Fields.SOYBEANS:
				continue
			var d := center.distance_to(middle)
			if d < NEAREST or d > FIELD_FURTHEST:
				continue
			for half: int in 2:
				var r := Rect2(corner.x + half * Fields.FIELD_SIZE / 2.0 + WorkOrder.HEADLAND, corner.y + WorkOrder.HEADLAND,
					Fields.FIELD_SIZE / 2.0 - 2.0 * WorkOrder.HEADLAND, Fields.FIELD_SIZE - 2.0 * WorkOrder.HEADLAND)
				if not _clear(route, r):
					continue
				for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					var truck := _truck(route, fields, r, side, Vector2(absf(side.y), absf(side.x)))
					if truck != Transform3D():
						out.append({"rect": r, "crop": crop_, "half": "west" if half == 0 else "east", "truck": truck, "d": d})
						break
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.d < q.d)
	route.set_meta("drone_fields", out)
	return out


## Every strip a job could be on, nearest the airpark first: {rect, crop, by ("yard", "creek",
## "road"), truck}. Worked out once a route.
static func candidates(route: RouteData, fields: Fields, airpark: Dictionary) -> Array:
	if route.has_meta("drone_jobs"):
		return route.get_meta("drone_jobs")
	var a: Vector3 = airpark.a
	var b: Vector3 = airpark.b
	var middle := Vector2((a.x + b.x) / 2.0, (a.z + b.z) / 2.0)
	var home := fields.cell_at(middle.x, middle.y)
	var land := WorkOrder.lookup(route, fields)
	var reach := int(ceil(FURTHEST / Fields.FIELD_SIZE)) + 1
	var out := []
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cell := home + Vector2i(dx, dz)
			var corner := fields.offset + Vector2(cell) * Fields.FIELD_SIZE
			var center := corner + Vector2.ONE * Fields.FIELD_SIZE / 2.0
			var crop_ := fields.crop_at(center.x, center.y)
			if crop_ != Fields.CORN and crop_ != Fields.SOYBEANS:
				continue
			var d := center.distance_to(middle)
			if d < NEAREST or d > FURTHEST:
				continue
			var inner := Rect2(corner, Vector2.ONE * Fields.FIELD_SIZE).grow(-WorkOrder.HEADLAND)
			for spot: Dictionary in _strips(inner):
				var by := _by(route, land, spot.rect, spot.out, spot.along)
				if by == "":
					continue
				var r := _into_the_crop(route, spot.rect, spot.out)
				if r == Rect2():
					continue
				var truck := _truck(route, fields, r, spot.out, spot.along)
				if truck == Transform3D():
					continue
				out.append({"rect": r, "crop": crop_, "by": by, "truck": truck, "d": d})
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.d < q.d)
	route.set_meta("drone_jobs", out)
	return out


## The strips along each edge of `inner` (a field, inside its headland): at its two ends and
## its middle. Each {rect, out (the way out of the field from it), along (its long way)}.
static func _strips(inner: Rect2) -> Array:
	var out := []
	for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var along := Vector2(absf(side.y), absf(side.x))  # (the edge's way)
		var span := (inner.size * along).length()
		for f: float in [0.0, 0.5, 1.0]:
			var start := (span - LENGTH) * f
			var r := Rect2()
			if along.x > 0.0:  # (the top or bottom edge: the strip runs east-west)
				var y := inner.position.y if side.y < 0.0 else inner.end.y - WIDTH
				r = Rect2(inner.position.x + start, y, LENGTH, WIDTH)
			else:
				var x := inner.position.x if side.x < 0.0 else inner.end.x - WIDTH
				r = Rect2(x, inner.position.y + start, WIDTH, LENGTH)
			out.append({"rect": r, "out": side, "along": along})
	return out


## What's past strip `r`'s outside edge (`out` from the field), along `along`: "creek",
## "yard", "road" or "" (nothing a drone's needed for).
static func _by(route: RouteData, land: Callable, r: Rect2, out: Vector2, along: Vector2) -> String:
	var c := r.get_center()
	var depth := (r.size / 2.0 * out.abs()).length()
	var length := (r.size * along).length()
	var edge := c + out * depth
	var seen := {}
	for i in 7:
		var p := edge + out * LOOK_OUT + along * length * (i / 6.0 - 0.5)
		var what: String = land.call(p)
		if what == "creek" or what == "yard":
			seen[what] = true
	if seen.has("creek"):
		return "creek"
	if seen.has("yard"):
		return "yard"
	for i in 3:
		var p := edge + along * length * (i / 2.0 - 0.5)
		if route.terrain.road_distance_at(p.x, p.y) < ROAD_NEAR:
			return "road"
	return ""


## Nothing in the way on the strip `r`, and all of it crop: on the map, the crop all the way
## across (past the grass along the road, clear of the farmyards and the woods: where
## CornField grows the corn), not into the creek's banks, no building or tree standing in it.
static func _clear(route: RouteData, r: Rect2) -> bool:
	var t := route.terrain
	for i in 23:
		for j in 8:
			var p := r.position + r.size * Vector2(i / 22.0, j / 7.0)
			if is_nan(t.height_at(p.x, p.y)) or CornField.clearance(t, p.x, p.y) < CornField.VERGE or t.bank_smooth(p.x, p.y) < BANK_CLEAR:
				return false
	var grown := r.grow(6.0)
	for b: Dictionary in route.buildings:
		if grown.has_point(Vector2(b.x, b.z)):
			return false
	# The trees near points 40 m apart over it (RouteData.trees_near: 24 m cells, and the ones round them).
	var seen := {}
	for i in ceili(r.size.x / 40.0) + 1:
		for j in ceili(r.size.y / 40.0) + 1:
			var p := r.position + Vector2(minf(i * 40.0, r.size.x), minf(j * 40.0, r.size.y))
			for k: int in route.trees_near(p.x, p.y):
				if seen.has(k):
					continue
				seen[k] = true
				if r.grow(Scenery.crown_radius(route.trees, k) + 3.0).has_point(Vector2(route.trees[k * 5], route.trees[k * 5 + 1])):
					return false
	return true


## Strip `r` moved in from the field's edge (against `out`), 4 m at a time up to SLIDE, to
## where it's all crop with nothing in the way (_clear): where the corn starts past the
## grass along the road or a farmyard's lawn. Rect2() if it never is.
static func _into_the_crop(route: RouteData, r: Rect2, out: Vector2) -> Rect2:
	var s := 0.0
	while s <= SLIDE:
		var moved := Rect2(r.position - out * s, r.size)
		if _clear(route, moved):
			return moved
		s += 4.0
	return Rect2()


## Off the crop at `p`: not corn or beans there, or the grass along the road, a farmyard or
## the woods' edge (CornField.clearance).
static func off_the_crop(route: RouteData, fields: Fields, p: Vector2) -> bool:
	var crop := fields.crop_at(p.x, p.y)
	return (crop != Fields.CORN and crop != Fields.SOYBEANS) or CornField.clearance(route.terrain, p.x, p.y) < CornField.VERGE - 1.5


## Where the truck parks for strip `r`: off the crop past its outside edge (`out`), or past
## one of its ends, the nearest it can (TRUCK_OUT), on firm level ground clear of the road,
## the creek and the buildings. Facing along the edge it's by. Transform3D() if there's
## nowhere.
static func _truck(route: RouteData, fields: Fields, r: Rect2, out: Vector2, along: Vector2) -> Transform3D:
	var c := r.get_center()
	var half := r.size / 2.0
	var tries := []
	for d: float in TRUCK_OUT:
		tries.append([c + out * ((half * out.abs()).length() + d), along])
		tries.append([c - along * ((half * along).length() + d), out])
		tries.append([c + along * ((half * along).length() + d), out])
	for t: Array in tries:
		var p: Vector2 = t[0]
		var way: Vector2 = t[1]
		var h := route.terrain.height_at(p.x, p.y)
		if is_nan(h) or route.terrain.road_distance_at(p.x, p.y) < 9.0 or route.terrain.bank_smooth(p.x, p.y) < 8.0:
			continue
		if route.terrain.yard_distance_smooth(p.x, p.y) < 10.0 or not off_the_crop(route, fields, p):
			continue
		# Its pad (DroneTruck.PAD) beside the trailer on the field's side: off the crop too.
		var facing_ := Basis.looking_at(Vector3(way.x, 0.0, way.y), Vector3.UP)
		var side := 1.0 if Vector2(facing_.x.x, facing_.x.z).dot(c - p) >= 0.0 else -1.0
		var pad3 := facing_ * Vector3(DroneTruck.PAD.x * side, 0.0, DroneTruck.PAD.z)
		var pad := p + Vector2(pad3.x, pad3.z)
		var h_pad := route.terrain.height_at(pad.x, pad.y)
		if is_nan(h_pad) or absf(h_pad - h) > 0.3 or not off_the_crop(route, fields, pad) or r.grow(2.0).has_point(pad):
			continue
		var level := true
		for o: Vector2 in [way * 4.0, -way * 4.0, Vector2(way.y, way.x) * 2.0, -Vector2(way.y, way.x) * 2.0]:
			var h2 := route.terrain.height_at(p.x + o.x, p.y + o.y)
			if is_nan(h2) or absf(h2 - h) > 0.8:
				level = false
		if not level:
			continue
		var facing := Vector3(way.x, 0.0, way.y)
		return Transform3D(Basis.looking_at(facing, Vector3.UP), Vector3(p.x, h, p.y))
	return Transform3D()


## A drone job's par (s; spot work's is ThistleJob's, seeding's CloverJob's): the passes, a swath apart, at M+'s speed with a stop and turn at
## the end of each; and for each tank it takes, out to the field from the truck and back, and
## the stop at the truck.
static func par(o: WorkOrder) -> float:
	if not o.spots.is_empty():
		return ThistleJob.par(o)  # (spot work: patch by patch)
	if o.seeding:
		return CloverJob.par(o)  # (seeding: a pasture, maybe partly seeded already)
	var across := minf(o.rect.size.x, o.rect.size.y)
	var along := maxf(o.rect.size.x, o.rect.size.y)
	var passes := ceilf(across / o.swath)
	var tanks := ceilf(o.rect.get_area() / SprayDrone.tank_area_of(o.drone))
	var out := 0.0 if o.strip == Vector2.INF else o.rect.get_center().distance_to(o.strip)
	return passes * (along / SprayDrone.MPLUS_SPEED + TURN) + tanks * 2.0 * out / SprayDrone.MPLUS_SPEED + (tanks - 1.0) * stop(o.drone)


## s: the par's stop at the truck for drone `model`'s tank (down, a fresh battery, its tank
## filled, up): the T25's STOP, longer by its bigger tank's filling.
static func stop(model: String) -> float:
	return STOP + float(SprayDrone.spec(model).fill) - SprayDrone.FILL
