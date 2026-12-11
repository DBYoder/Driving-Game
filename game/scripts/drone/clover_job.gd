class_name CloverJob
extends RefCounted
## Your own pasture frost seeded with red clover by your drone and its spreading system
## (docs/BACKLOG.md A22, Drones.PARTS): all 40 acres, a swath at a time, from the truck parked
## in it (ThistleJob.truck), in late winter on the frozen ground. It's real time, about an hour
## for all of it with the trips back for a battery or the hopper filled, so it can be flown in
## pieces: what's seeded is kept (Pasture.seeded_mask), and the next flight that winter starts
## with it seeded. The farm pays for the seed it spreads (Pasture.SEED_LB an acre at
## SEED_PRICE) and a crash's parts. Seed's no pollution, so what lands off the pasture is just
## wasted.

const SEED_FALL := 4.0  ## m/s the seed falls (it's heavy beside the spray: it hardly drifts)
const LOAD_AREA := SprayDrone.LOAD_SEED_KG / 0.45359 / Pasture.SEED_LB * WorkOrder.ACRE  ## m² a hopper of seed does (about 9 acres)
const BATTERY_TIME := SprayDrone.HOVER_FULL * (1.0 - SprayDrone.LOW)  ## s of flying a battery's good for, about


## Pasture `i`'s job, for the farm's `pasture` (what's seeded of it this winter already):
## {"order": its WorkOrder, the whole pasture; "truck": where the truck's parked}, or {} if
## there's nowhere to park.
static func make(route: RouteData, fields: Fields, pasture: Pasture, i: int) -> Dictionary:
	var r := ThistleJob.field(fields, i)
	var at := ThistleJob.truck(route, r)
	if at == Transform3D():
		return {}
	var o := WorkOrder.new(r, Fields.PASTURE, "%s's clover" % pasture.name)
	o.product = "red clover seed, broadcast"
	o.machine = "drone"
	o.swath = SprayDrone.SWATH
	o.fall = SEED_FALL
	o.crash_cost = DroneJob.CRASH_COST
	o.own = true
	o.seeding = true
	o.strip = Vector2(at.origin.x, at.origin.z)
	o.neighbor = WorkOrder.FARMERS[(i * 5 + 3) % WorkOrder.FARMERS.size()]
	o.land = func(_p: Vector2) -> String: return ""  # (seed's no pollution: nothing to complain of)
	if pasture.seeding_now() and pasture.seeded_mask.size() == o.cols * o.rows:
		for k in pasture.seeded_mask.size():
			if pasture.seeded_mask[k] > 0:  # (seeded on an earlier flight: over it again is seed wasted)
				o.sprayed[k] = 0.0
				o.coats[k] = 1
				o.wet += 1
				o.painted.append(k)
	o.start_wet = o.wet
	return {"order": o, "truck": at}


## A seeding job's par (s): the passes left to fly (a swath apart, the length of the pasture,
## at M+'s speed with a turn at the end of each), and a trip back to the truck and out again for
## each hopper of seed or battery it takes, with the stop there.
static func par(o: WorkOrder) -> float:
	var left := 1.0 - float(o.start_wet) / float(maxi(o.want, 1))
	var across := minf(o.rect.size.x, o.rect.size.y)
	var along := maxf(o.rect.size.x, o.rect.size.y)
	var flying := ceilf(across / o.swath) * (along / SprayDrone.MPLUS_SPEED + DroneJob.TURN) * left
	var trips := maxf(ceilf(o.rect.get_area() * left / LOAD_AREA), ceilf(flying / BATTERY_TIME))
	var out := o.rect.get_center().distance_to(o.strip)
	return flying + trips * 2.0 * out / SprayDrone.MPLUS_SPEED + maxf(trips - 1.0, 0.0) * DroneJob.STOP


## The share of the pasture `o` seeded on this flight (not what was seeded already).
static func seeded(o: WorkOrder) -> float:
	return float(o.wet - o.start_wet) / float(maxi(o.want, 1))


## What's seeded of it this winter, all told (o's squares).
static func mask(o: WorkOrder) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(o.cols * o.rows)
	for k in out.size():
		out[k] = 1 if o.sprayed[k] >= 0.0 else 0
	return out


## About what the seed for the rest of `pasture` costs.
static func estimate(pasture: Pasture) -> float:
	return pasture.seed_cost(false) * pasture.seed_left()


## What the farm pays for `o`, flown: the seed spread (Pasture.SEED_LB an acre at SEED_PRICE),
## and a crash's parts.
static func cost(o: WorkOrder) -> float:
	var acres := o.sprayed_total() * SprayDrone.HOPPER_AREA / WorkOrder.ACRE
	return acres * Pasture.SEED_LB * Pasture.SEED_PRICE + o.crashes * o.crash_cost
