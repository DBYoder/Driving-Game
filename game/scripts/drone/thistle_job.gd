class_name ThistleJob
extends RefCounted
## Your own pasture's thistles, spot-sprayed with your own drone (docs/BACKLOG.md A22). The
## farm's two rented pastures are real 40-acre fields on Highway 22's map (CELLS): one north of
## the farm, and one the creek runs through. The thistles grow in patches over it (patches():
## as many and as big as the pasture's share in them, the same spots each time, more as they
## spread); the job's work order is those patches (WorkOrder's `targets`: spray off them is
## product wasted), and the truck's parked in the pasture by the edge nearest the road.
##
## What's sprayed kills its share of the thistles (Pasture.kill by the season, times the share
## of the patches wet: Farm.drone_spray); the farm pays for the 2,4-D sprayed (cost(): at
## Pasture.PRODUCT an acre's worth), a crash's parts and any fine, and nothing for the job.

## The pastures' fields (Fields' cells), as Farm.PASTURES: the north pasture, and the creek's.
const CELLS: Array[Vector2i] = [Vector2i(6, -3), Vector2i(4, 1)]
const GATE := 20.0  ## m in from the field's edge nearest the road: where the truck's parked
const CLEAR := 40.0  ## m round the truck with no thistles (where it's driven in and out)
const PATCH_AREA := 900.0  ## m²: about a patch's (as many as fit the share)...
const PATCHES := [2, 24]  ## ...this many at the least and the most...
const RADIUS := [6.0, 22.0]  ## ...each this big (m: its radius)
const MOST := 0.25  ## of the pasture in patches at the most (past it they're everywhere: a job to hire done)
const BANK_CLEAR := 6.0  ## m from the creek's water to a patch's edge
const SPACE := 6.0  ## m between patches, at the least


## Pasture `i`'s field (Farm.PASTURES), inside its headland, on `fields`' grid (x/z).
static func field(fields: Fields, i: int) -> Rect2:
	var corner := fields.offset + Vector2(CELLS[i]) * Fields.FIELD_SIZE
	return Rect2(corner, Vector2.ONE * Fields.FIELD_SIZE).grow(-WorkOrder.HEADLAND)


## Whether the farm's pastures are on `route`'s map (Highway 22's).
static func available(route: RouteData, fields: Fields) -> bool:
	for i in CELLS.size():
		var c := field(fields, i).get_center()
		if is_nan(route.terrain.height_at(c.x, c.y)) or fields.crop_at(c.x, c.y) != Fields.PASTURE:
			return false
	return true


## Pasture `i`'s job, for the farm's `pasture` (its share in thistles, the season): {"order": its
## WorkOrder, the patches its targets; "truck": where the truck's parked (a Transform3D, facing
## along the edge)}, or {} if there's nowhere to park.
static func make(route: RouteData, fields: Fields, pasture: Pasture, i: int) -> Dictionary:
	var r := field(fields, i)
	var at := truck(route, r)
	if at == Transform3D():
		return {}
	var o := WorkOrder.new(r, Fields.PASTURE, "%s's thistles" % pasture.name)
	o.product = "2,4-D, patch by patch"
	o.machine = "drone"
	o.swath = SprayDrone.SWATH
	o.fall = DroneJob.FALL
	o.crash_cost = DroneJob.CRASH_COST
	o.own = true
	o.strip = Vector2(at.origin.x, at.origin.z)
	o.neighbor = WorkOrder.FARMERS[(i * 5 + 3) % WorkOrder.FARMERS.size()]
	o.spots = patches(route, r, pasture.thistles, i, o.strip)
	var mask := PackedByteArray()
	mask.resize(o.cols * o.rows)
	for k in mask.size():
		var p := r.position + (Vector2(k % o.cols, k / o.cols) + Vector2(0.5, 0.5)) * WorkOrder.CELL
		for s: Array in o.spots:
			if p.distance_to(s[0]) <= float(s[1]):
				mask[k] = 1
				break
	o.set_targets(mask)
	var land := WorkOrder.lookup(route, fields)
	var yours := Rect2(r).grow(WorkOrder.HEADLAND)
	o.land = func(p: Vector2) -> String:  # (your own pasture's grass isn't a neighbor's: just its creek is)
		var what: String = land.call(p)
		return "" if yours.has_point(p) and what != "creek" else what
	return {"order": o, "truck": at}


## Where the truck parks in pasture `r`: GATE in from the edge nearest the road, along it, on
## level ground away from the creek. Facing along that edge. Transform3D() if there's nowhere.
static func truck(route: RouteData, r: Rect2) -> Transform3D:
	var t := route.terrain
	var sides := []
	for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var edge := r.get_center() + side * (r.size / 2.0 * side.abs()).length()
		sides.append([t.road_distance_at(edge.x, edge.y), side])
	sides.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for s: Array in sides:
		var side: Vector2 = s[1]
		var along := Vector2(absf(side.y), absf(side.x))
		var half := (r.size / 2.0 * side.abs()).length()
		for f: float in [0.5, 0.35, 0.65, 0.2, 0.8]:
			var p := r.get_center() + side * (half - GATE) + along * (r.size * along).length() * (f - 0.5)
			var h := t.height_at(p.x, p.y)
			if is_nan(h) or t.bank_smooth(p.x, p.y) < 15.0 or t.yard_distance_smooth(p.x, p.y) < 10.0:
				continue
			var level := true
			for o: Vector2 in [along * 5.0, -along * 5.0, side * 4.0, -side * 4.0]:
				var h2 := t.height_at(p.x + o.x, p.y + o.y)
				if is_nan(h2) or absf(h2 - h) > 0.8:
					level = false
			if level and _no_tree(route, p, 6.0):
				return Transform3D(Basis.looking_at(Vector3(along.x, 0.0, along.y), Vector3.UP), Vector3(p.x, h, p.y))
	return Transform3D()


## The thistle patches in pasture `r` (its `i`), with `share` of it in them: [center (x/z), radius]
## each, CLEAR of the truck at `avoid`, out of the creek and the trees. The same spots each
## time (seeded by the pasture), more and bigger as they spread.
static func patches(route: RouteData, r: Rect2, share: float, i: int, avoid: Vector2) -> Array:
	var area := clampf(share, 0.0, MOST) * r.get_area()
	var n: int = clampi(roundi(area / PATCH_AREA), PATCHES[0], PATCHES[1])
	var size: float = clampf(sqrt(area / n / PI), RADIUS[0], RADIUS[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + i * 104729
	var out := []
	for tries in n * 40:
		if out.size() >= n:
			break
		var c := r.position + Vector2(rng.randf(), rng.randf()) * r.size
		var rr := size * rng.randf_range(0.75, 1.25)
		if not r.grow(-rr).has_point(c) or c.distance_to(avoid) < CLEAR + rr:
			continue
		if not _dry(route, c, rr) or not _no_tree(route, c, rr + 2.0):
			continue
		var apart := true
		for s: Array in out:
			if c.distance_to(s[0]) < rr + float(s[1]) + SPACE:
				apart = false
				break
		if apart:
			out.append([c, rr])
	return out


## BANK_CLEAR from the creek's water all over the patch at `c`, `rr` across (bank_smooth's
## only meters out to TerrainTiles' BANK_FAR: so its middle, and round it, and round its edge).
static func _dry(route: RouteData, c: Vector2, rr: float) -> bool:
	if route.terrain.bank_smooth(c.x, c.y) < BANK_CLEAR:
		return false
	for k in 8:
		var way := Vector2.from_angle(k * TAU / 8.0)
		for out: float in [rr * 0.5, rr + BANK_CLEAR * 0.5]:
			var p := c + way * out
			if route.terrain.bank_smooth(p.x, p.y) < BANK_CLEAR * 0.5:
				return false
	return true


## No tree's crown within `reach` m of `p`.
static func _no_tree(route: RouteData, p: Vector2, reach: float) -> bool:
	for k: int in route.trees_near(p.x, p.y):
		var at := Vector2(route.trees[k * 5], route.trees[k * 5 + 1])
		if at.distance_to(p) < reach + Scenery.crown_radius(route.trees, k):
			return false
	return true


## The patches `spots` in the order they're flown from `from` (x/z): the nearest first, then
## each the nearest to the last.
static func tour(spots: Array, from: Vector2) -> Array:
	var left := spots.duplicate()
	var out := []
	var at := from
	while not left.is_empty():
		var best := 0
		for k in left.size():
			if at.distance_to(left[k][0]) < at.distance_to(left[best][0]):
				best = k
		at = left[best][0]
		out.append(left[best])
		left.remove_at(best)
	return out


## A spot job's par (s): each patch's passes (a swath apart, across it) at M+'s speed with a
## stop and turn at the end of each, from patch to patch round the tour and back, and for each
## tank after the first, back to the truck and out again, with the stop there.
static func par(o: WorkOrder) -> float:
	var flown := 0.0
	var turns := 0
	var at := o.strip
	for s: Array in tour(o.spots, o.strip):
		var c: Vector2 = s[0]
		var rr: float = s[1]
		var n := ceili(2.0 * rr / o.swath)
		for k in n:
			var off := -rr + (k + 0.5) * 2.0 * rr / n
			flown += 2.0 * sqrt(maxf(rr * rr - off * off, 1.0))
		turns += n
		flown += at.distance_to(c)
		at = c
	flown += at.distance_to(o.strip)
	var tanks := ceilf(o.want * WorkOrder.CELL * WorkOrder.CELL / SprayDrone.TANK_AREA)
	var out := o.rect.get_center().distance_to(o.strip)
	return flown / SprayDrone.MPLUS_SPEED + turns * DroneJob.TURN + (tanks - 1.0) * (2.0 * out / SprayDrone.MPLUS_SPEED + DroneJob.STOP)


## About what the 2,4-D for `pasture`'s patches costs, sprayed with the drone (its share in
## thistles, to MOST, at Pasture.PRODUCT an acre).
static func estimate(pasture: Pasture) -> float:
	return pasture.acres * clampf(pasture.thistles, 0.0, MOST) * Pasture.PRODUCT


## What the farm pays for `o`, flown: the 2,4-D sprayed (Pasture.PRODUCT an acre's worth of
## the drone's rate), a crash's parts, and any fine.
static func cost(o: WorkOrder) -> float:
	var acres := o.sprayed_total() * SprayDrone.HOPPER_AREA / WorkOrder.ACRE
	var fines := 0.0
	for c: Array in o.complaints():
		fines += c[2]
	return acres * Pasture.PRODUCT + o.crashes * o.crash_cost + fines
