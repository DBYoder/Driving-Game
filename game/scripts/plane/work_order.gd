class_name WorkOrder
extends RefCounted
## One field's work order for the crop duster (docs/BACKLOG.md A10, part 3): half of a
## quarter-quarter section (20 acres) of corn or soybeans near the airpark, to spray with a
## fungicide. Flight feeds it the spray as it's flown (spray()); it keeps which of the field's
## 4 m squares are wet, what was sprayed twice, and what drifted off it, and works out the pay.
##
## - **The swath:** 18 m wide under the boom (a real Pawnee's is about 15).
## - **Drift:** the droplets settle at FALL m/s while the day's wind (Wind) carries them, so
##   they land wind × height / FALL downwind: 4 m from 3 m up in a 7 mph breeze, 19 m from 15.
##   Above TOP it all blows away.
## - **Drift onto what it shouldn't** (BACKLOG A12): what lands off the field on a creek, a
##   farmyard or a pasture (`land`) is kept, and past COMPLAINT of a hopper on one, there's a
##   complaint and a fine (FINES).
## - **Done** at DONE_AT of the field wet: land on the strip to be paid.
## - **The pay:** the acres at RATE, less the product wasted (sprayed twice or off the field,
##   at LOAD_COST a hopper), the fines and CRASH_COST a crash; and UNDER_BONUS for each span of
##   wires flown under (BACKLOG A13: Airspace).
## - **The cattle** (BACKLOG A15): a low pass over a pasture spooks its cattle into a trot
##   (Livestock.scare); past BUZZED head spooked on the job, their owners complain (FINES).
## - **Spot work** (BACKLOG A22: your pasture's thistles, ThistleJob): only the squares in its
##   patches (`targets`) are to be sprayed; what lands on the rest of the field is wasted
##   (`beside`), and the coverage is of the patches. Your own (`own`): no fee and no time pay,
##   and your own cattle don't complain.
## - **The time** (BACKLOG A17): a job done in its par() (worked out from the field's size and
##   how far it is from the strip: a tidy job) pays TIME_BONUS more, less and less to nothing
##   at twice the par, so a careful pilot still earns some.

const CELL := 4.0  ## m: the coverage's squares
const SWATH := 18.0  ## m across, under the stock boom (the par's)
const TOP := 15.0  ## m up: sprayed from higher, it all drifts away
const FALL := 2.5  ## m/s: how fast the droplets settle
const AGAIN_AFTER := 2.0  ## s: a square sprayed again after this was sprayed twice
const DONE_AT := 0.95  ## of the field wet: the job's done
const RATE := 28.0  ## $ an acre, flown
const LOAD_COST := 300.0  ## $ of product in a full hopper
const CRASH_COST := 1500.0  ## $ a crash
const ACRE := 4046.86  ## m²
const HEADLAND := 8.0  ## m in from the cell's edge: the field's edge (a fence row, a lane)
const NEAREST := 500.0  ## m from the strip's middle: the jobs are this far out...
const FURTHEST := 2600.0  ## ...to this
const ROOM := 300.0  ## m of map past each end of the field, to turn round in
const CREEK_NEAR := 4.0  ## m from a creek's water: in it, as far as the neighbors go
const YARD_NEAR := 25.0  ## m from a building: in a farmyard (a house, its garden, the barns)
const COMPLAINT := 0.02  ## of a hopper onto one of them: a complaint
const FINES := {"creek": 1000.0, "yard": 500.0, "pasture": 250.0, "cattle": 250.0}  ## $ a complaint
const BUZZED := 12  ## head of cattle spooked on a job (counting a cow each time): a complaint
const WARN_FOR := 1.5  ## s: the HUD's "Drifting onto..." after it's last happened
const UNDER_BONUS := 50.0  ## $ a span of wires flown under (each once)
const TIME_BONUS := 100.0  ## $ for a job done in its par time (none at twice it)
const PAR_CRUISE := 44.0  ## m/s: the par's speed, flying (FlightBot.CRUISE)
const PAR_TURN := 30.0  ## s: the par's turn at the end of a pass, round onto the next (a teardrop)
const PAR_CIRCUIT := 100.0  ## s: the par's takeoff and landing, each load
## Made-up farmers whose fields these are.
const FARMERS := ["Ammerdahl", "Brucklin", "Feldmeier", "Grabill", "Hoverstock", "Kesselring", "Plattner",
	"Rensberg", "Stutzheim", "Wendling", "Oberlin", "Zehrfeld"]

var title := ""  ## "Kesselring's east 20"
var crop := ""  ## Fields.CORN or Fields.SOYBEANS
var product := "fungicide"
var rect := Rect2()  ## the field, world x/z
var top := 0.3  ## m: the crop's top over the ground (corn's canopy: it's tall)
var wind := Vector2(1.0, -2.8)  ## m/s on the ground's x/z, the way it blows (Wind: the day's)
var neighbor := "Neighbor"  ## the neighbors round the field (a made-up name)
var land := Callable()  ## (Vector2) -> String: what's off the field at a point ("creek", "yard", "pasture" or ""): lookup()
var onto := {}  ## of a hopper, drifted onto what it shouldn't: "creek" / "yard" / "pasture" → amount
var onto_last := ""  ## what it last drifted onto...
var onto_at := -INF  ## ...and when (s)
var cols := 0
var rows := 0
var sprayed := PackedFloat32Array()  ## when each square's last pass started (s; -1: never)
var coats := PackedByteArray()  ## how many passes each square's had (to 255)
var wet := 0  ## squares wet
var on_field := 0.0  ## of a hopper: onto dry squares of the field (doing the job)
var twice := 0.0  ## of a hopper: onto squares already wet (wasted)
var off_field := 0.0  ## of a hopper: drifted off the field, or blew away (wasted, and the neighbors')
var crashes := 0
var under := {}  ## the spans of wires flown under (PowerLines' pole index → true)
var buzzed := 0  ## head of cattle spooked by low passes (a cow spooked twice is two)
var elapsed := 0.0  ## s on the job
var swath := SWATH  ## m across, under the boom it's flown with (DusterKit: the wider one)
var strip := Vector2.INF  ## where it's flown from: the strip's middle, or the drone's truck (x/z; INF: next to the field)
var machine := "plane"  ## what flies it: "plane", or "drone" (DroneJob: its own par)
var drone := "t25"  ## a drone's job: which (SprayDrone.MODELS: its tank and swath in the par)
var fall := FALL  ## m/s the droplets settle (under a drone's rotors, faster: DroneJob.FALL)
var crash_cost := CRASH_COST  ## $ a crash (a drone's: its parts)
var own := false  ## your own farm's (ThistleJob): no fee or time pay, and your own cattle don't complain
var spots := []  ## spot work: its patches, [center (x/z), radius m] each (empty: the whole field)
var targets := PackedByteArray()  ## spot work: 1 for each square in a patch (empty: all of them)
var want := 0  ## squares to spray (all of them, or the patches')
var beside := 0.0  ## of a hopper: onto the field off its patches (spot work: wasted)
var painted := PackedInt32Array()  ## the squares sprayed, in the order they first were (for the map)
var seeding := false  ## seed spread, not sprayed (CloverJob: your pasture's clover, frost seeded)
var start_wet := 0  ## squares wet before it was flown (seeded on an earlier flight)
var changed := false  ## (set by spray(): the field's tint wants redrawing)


## A job on `field` (world x/z) growing `crop_`.
func _init(field := Rect2(), crop_ := Fields.SOYBEANS, title_ := "") -> void:
	rect = field
	crop = crop_
	title = title_
	top = CornCanopy.HEIGHT if crop == Fields.CORN else 0.3
	cols = maxi(int(ceil(rect.size.x / CELL)), 1)
	rows = maxi(int(ceil(rect.size.y / CELL)), 1)
	sprayed.resize(cols * rows)
	sprayed.fill(-1.0)
	coats.resize(cols * rows)
	want = cols * rows


## Spot work: just the squares `mask` has 1 for (cols × rows) are to be sprayed.
func set_targets(mask: PackedByteArray) -> void:
	targets = mask
	want = 0
	for v in mask:
		want += 1 if v > 0 else 0


## Whether square `k` is to be sprayed.
func is_target(k: int) -> bool:
	return targets.is_empty() or targets[k] > 0


## The `job`th work order out of the airpark (Landmarks.airpark): a field of corn or soybeans
## NEAREST..FURTHEST from the strip, on the map with ROOM to turn at its ends, clear of the
## road, the buildings and the trees. Null if there's none.
static func pick(route: RouteData, fields: Fields, airpark: Dictionary, job: int) -> WorkOrder:
	var spots := candidates(route, fields, airpark)
	if spots.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(job) + 7
	var spot: Array = spots[(job * 7 + rng.randi() % 5) % spots.size()]
	var farmer: String = FARMERS[rng.randi() % FARMERS.size()]
	var o := WorkOrder.new(spot[0], spot[1], "%s's %s 20" % [farmer, spot[2]])
	o.product = "fungicide" if spot[1] == Fields.CORN or rng.randf() < 0.6 else "insecticide (aphids)"
	o.neighbor = FARMERS[(FARMERS.find(farmer) + 1 + rng.randi() % (FARMERS.size() - 1)) % FARMERS.size()]
	var a: Vector3 = airpark.a
	var b: Vector3 = airpark.b
	o.strip = Vector2((a.x + b.x) / 2.0, (a.z + b.z) / 2.0)
	return o


## Every field a job could be on: [Rect2, crop, "east" / "west"], nearest the strip first.
static func candidates(route: RouteData, fields: Fields, airpark: Dictionary) -> Array:
	var a: Vector3 = airpark.a
	var b: Vector3 = airpark.b
	var middle := Vector2((a.x + b.x) / 2.0, (a.z + b.z) / 2.0)
	var home := fields.cell_at(middle.x, middle.y)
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
			for half: int in 2:
				var x0 := corner.x + half * Fields.FIELD_SIZE / 2.0
				var r := Rect2(x0 + HEADLAND, corner.y + HEADLAND, Fields.FIELD_SIZE / 2.0 - 2.0 * HEADLAND,
					Fields.FIELD_SIZE - 2.0 * HEADLAND)
				if _clear(route, r):
					out.append([r, crop_, "west" if half == 0 else "east", d])
	out.sort_custom(func(p: Array, q: Array) -> bool: return p[3] < q[3])
	return out


## On the map with room to turn at its ends, off the road, and nothing standing in it.
static func _clear(route: RouteData, r: Rect2) -> bool:
	var grown := r.grow_individual(60.0, ROOM, 60.0, ROOM)
	for i in 5:
		for j in 9:
			var p := grown.position + grown.size * Vector2(i / 4.0, j / 8.0)
			if is_nan(route.terrain.height_at(p.x, p.y)):
				return false
	for i in 6:
		for j in 11:
			var p := r.position + r.size * Vector2(i / 5.0, j / 10.0)
			if route.terrain.road_distance_at(p.x, p.y) < 40.0:
				return false
	for b: Dictionary in route.buildings:
		if r.grow(10.0).has_point(Vector2(b.x, b.z)):
			return false
	for i in route.trees.size() / 5:
		if r.has_point(Vector2(route.trees[i * 5], route.trees[i * 5 + 1])):
			return false
	return true


## Spray onto it: the boom at `pos` (the plane's), across `right`, `height` m over the ground,
## `amount` of a hopper, at `t` s. Each of the swath's points lands `drift()` downwind.
func spray(pos: Vector3, right: Vector3, height: float, amount: float, t: float) -> void:
	if amount <= 0.0:
		return
	height -= top
	if height > TOP:
		off_field += amount
		return
	var across := Vector2(right.x, right.z).normalized()
	var center := Vector2(pos.x, pos.z) + drift(height)
	var n := int(swath / (CELL * 0.5)) + 1
	var share := amount / n
	for i in n:
		var p := center + across * (-swath / 2.0 + swath * i / (n - 1))
		var k := cell(p)
		if k < 0:
			off_field += share
			var what: String = land.call(p) if land.is_valid() else ""
			if what != "":
				onto[what] = onto.get(what, 0.0) + share
				onto_last = what
				onto_at = t
			continue
		if not targets.is_empty() and targets[k] == 0:
			beside += share
			continue
		if sprayed[k] < 0.0 or t - sprayed[k] > AGAIN_AFTER:  # (a pass over it starts)
			if sprayed[k] < 0.0:
				wet += 1
				painted.append(k)
				changed = true
			sprayed[k] = t
			coats[k] = mini(coats[k] + 1, 255)
		if coats[k] == 1:
			on_field += share
		else:
			twice += share


## Where the spray from `height` m over the crop lands, downwind (m on x/z).
func drift(height: float) -> Vector2:
	return wind * maxf(height, 0.0) / fall


## The square at `p` (world x/z), or -1 off the field.
func cell(p: Vector2) -> int:
	if not rect.has_point(p):
		return -1
	var c := mini(int((p.x - rect.position.x) / CELL), cols - 1)
	var r := mini(int((p.y - rect.position.y) / CELL), rows - 1)
	return r * cols + c


## How much of the field (or of its patches) is wet (0..1).
func coverage() -> float:
	return float(wet) / float(maxi(want, 1))


func done() -> bool:
	return coverage() >= DONE_AT


## Of what's been sprayed, how much drifted off the field (0..1).
func drift_share() -> float:
	return off_field / sprayed_total() if sprayed_total() > 0.0 else 0.0


## Of what's been sprayed, how much went on twice (0..1).
func twice_share() -> float:
	return twice / sprayed_total() if sprayed_total() > 0.0 else 0.0


## Of what's been sprayed, how much landed on the field off its patches (spot work; 0..1).
func beside_share() -> float:
	return beside / sprayed_total() if sprayed_total() > 0.0 else 0.0


## Hoppers sprayed in all.
func sprayed_total() -> float:
	return on_field + twice + off_field + beside


## The acres to spray: the field's, or its patches'.
func acres() -> float:
	return rect.get_area() / ACRE if targets.is_empty() else want * CELL * CELL / ACRE


## The neighbors' complaints: [what it drifted onto (or "cattle"), what they said, the fine
## $], a creek first, the cattle last.
func complaints() -> Array:
	var out := []
	for what: String in ["creek", "yard", "pasture"]:
		if onto.get(what, 0.0) >= COMPLAINT:
			var said: String = {"creek": "Some got into the creek",
				"yard": "The %ss' yard got some" % neighbor,
				"pasture": "The %ss' pasture got some, cattle and all" % neighbor}[what]
			out.append([what, said, FINES[what]])
	if buzzed >= BUZZED and not own:
		out.append(["cattle", "The %ss' cattle got spooked" % neighbor, FINES["cattle"]])
	return out


## "Drifting into the creek!" while it's drifting onto what it shouldn't (at `t` s), or "".
func drifting_onto(t: float) -> String:
	if t - onto_at > WARN_FOR:
		return ""
	return {"creek": "Drifting into the creek!", "yard": "Drifting onto a farmyard!",
		"pasture": "Drifting onto a pasture!"}.get(onto_last, "")


## The job's par (s): the passes up and down the field, a swath apart, with a turn at the end
## of each; the loads it takes (a hopper sprays SWATH × PAR_CRUISE × SPRAY_SECONDS m²), each
## out to the field and back with a takeoff and a landing, and the reloads between.
func par() -> float:
	if machine == "drone":
		return DroneJob.par(self)
	var across := minf(rect.size.x, rect.size.y)
	var along := maxf(rect.size.x, rect.size.y)
	var passes := ceilf(across / SWATH)
	var loads := ceilf(rect.get_area() / (SWATH * PAR_CRUISE * CropDuster.SPRAY_SECONDS))
	var out := 0.0 if strip == Vector2.INF else rect.get_center().distance_to(strip)
	return passes * (along / PAR_CRUISE + PAR_TURN) + loads * (2.0 * out / PAR_CRUISE + PAR_CIRCUIT) \
		+ (loads - 1.0) * Flight.RELOAD_SECONDS


## The pay for the time: TIME_BONUS done in the par, down to none at twice it ($; none till
## it's done).
func time_pay() -> float:
	if not done():
		return 0.0
	var p := par()
	return roundf(TIME_BONUS * clampf((2.0 * p - elapsed) / p, 0.0, 1.0))


## "6:40" for `seconds`.
static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## The pay: {fee, wasted, fines, crashes, bonus, time, total} in $.
func pay() -> Dictionary:
	var fee := 0.0 if own else acres() * RATE * (1.0 if done() else coverage())
	var wasted := (twice + off_field + beside) * LOAD_COST
	var fines := 0.0
	for c: Array in complaints():
		fines += c[2]
	var wrecks := crashes * crash_cost
	var bonus := under.size() * UNDER_BONUS
	var time := 0.0 if own else time_pay()
	return {"fee": fee, "wasted": wasted, "fines": fines, "crashes": wrecks, "bonus": bonus, "time": time,
		"total": fee - wasted - fines - wrecks + bonus + time}


## What's off the field at a point (`land`), on `route` with its `fields`: the creek's water
## (and CREEK_NEAR of it), a farmyard (YARD_NEAR of a building), a pasture, or "".
static func lookup(route: RouteData, fields: Fields) -> Callable:
	return func(p: Vector2) -> String:
		if route.terrain.bank_smooth(p.x, p.y) < CREEK_NEAR:
			return "creek"
		if route.terrain.yard_distance_smooth(p.x, p.y) < YARD_NEAR:
			return "yard"
		if fields.crop_at(p.x, p.y) == Fields.PASTURE:
			return "pasture"
		return ""


## Which way it is from `from` and how far: "1.4 km south-east".
func bearing_from(from: Vector3) -> String:
	var to := rect.get_center() - Vector2(from.x, from.z)
	if rect.has_point(Vector2(from.x, from.z)):
		return "here"
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var angle := fposmod(atan2(to.x, -to.y), TAU)  # (clockwise from north, -z)
	var way: String = names[int(round(angle / (TAU / 8.0))) % 8]
	var d := to.length()
	return ("%d m %s" % [int(round(d / 10.0)) * 10, way]) if d < 1000.0 else ("%.1f km %s" % [d / 1000.0, way])
