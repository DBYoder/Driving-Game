class_name Haul
extends RefCounted
## Hauling your own cattle to the sale (docs/BACKLOG.md A8): your pickup and stock trailer
## instead of the hired trucker, one load of what you're selling. How you drive is how they
## get there. Hard braking, fast corners and big bumps throw them around the trailer, and
## what hits the trailer hits them: that's stress. Stressed cattle shrink (they come off
## lighter, and weight is money) and bruise (buyers mark them down). Driven gently, they
## come off fresher than the trucker's (he's other stops to make) and you've saved his fee.
##
## feel() takes the trailer's acceleration each tick and knock() what it hits; at the yard,
## the farm takes the haul (Farm.haul_done()) and its lots in the trailer go through the ring
## lighter and plainer for it (Farm.consign()).

const LOAD_LB := 14000.0  ## what the trailer takes, lb: one load (a 24-foot gooseneck)
const G := 9.8
const COMFORT := 2.5  ## m/s²: braking and turning gentler than this, they ride fine...
const RATE := 0.33  ## ...harder, this much stress a second for each (g past it)²
const BUMP := 3.0  ## m/s² up or down, from the road (more than a rough crossing): the same, past this
const KNOCK := 0.04  ## stress for each point of damage the rig takes (Car.hit)
const WRECK := 1.5  ## the stress of a wreck: the trailer on its side, or the rig towed
const MOST := 2.0  ## (stress tops out here)
const SHRINK := 0.03  ## share of their weight lost for each 1 of stress...
const FRESH := 0.005  ## ...less this: hauled gently, they come off fresher than the trucker's
const BRUISE := 0.12  ## how far down the week's range buyers put them, for each 1 of stress past GENTLE
## What the stress makes of the ride: [under, the word].
const RIDES := [[0.1, "gentle"], [0.4, "fair"], [1.0, "rough"], [INF, "hard"]]
const GENTLE := 0.1

var stress := 0.0
var knocks := 0.0  ## damage the rig took (Car.hit)
var wrecked := false  ## the haul ended in a wreck: the trucker came for them after all
var jostle := 0.0  ## 0..1, how hard they're being thrown around right now (for the gauge)


## A tick of `delta` s at `accel` (m/s², the trailer's own frame: x across, y up, z along).
func feel(accel: Vector3, delta: float) -> void:
	var flat := Vector2(accel.x, accel.z).length()
	var over := maxf(flat - COMFORT, 0.0) / G
	var jolt := maxf(absf(accel.y) - BUMP, 0.0) / G
	add(RATE * (over * over + jolt * jolt) * delta)
	var now := clampf(maxf(flat / (COMFORT * 2.0), absf(accel.y) / (BUMP * 2.0)), 0.0, 1.0)
	jostle = lerpf(jostle, now, 1.0 - exp(-delta * 6.0))


## The rig hit something for `damage` (Car.hit).
func knock(damage: float) -> void:
	knocks += damage
	add(KNOCK * damage)
	jostle = 1.0


## The haul ended in a wreck (rolled, or towed): the trucker came for them after all.
func wreck() -> void:
	wrecked = true
	stress = maxf(stress, WRECK)


func add(amount: float) -> void:
	stress = minf(stress + amount, MOST)


## The ride, in a word ("gentle"...).
func ride() -> String:
	return ride_for(stress)


static func ride_for(stress_: float) -> String:
	for r: Array in RIDES:
		if stress_ < r[0]:
			return r[1]
	return RIDES[-1][1]


## The share of their weight they lose to a haul as hard as `stress_` (under zero: they came
## off fresher than the trucker's would).
static func shrink_for(stress_: float) -> float:
	return SHRINK * stress_ - FRESH


## How far down the week's range buyers put them, for a haul as hard as `stress_`.
static func bruise_for(stress_: float) -> float:
	return BRUISE * maxf(stress_ - GENTLE, 0.0)


## The lots that go in one load, in the order of sale: each whole lot while there's room (a
## cow's calves with her). The rest go with the trucker.
static func load_of(lots: Array[Lot]) -> Array[Lot]:
	var out: Array[Lot] = []
	var room := LOAD_LB
	for lot: Lot in lots:
		var lb := weight_of(lot)
		if lb <= room:
			out.append(lot)
			room -= lb
	return out


## `lot`'s weight on the trailer, lb (its cattle's, and the calves at side).
static func weight_of(lot: Lot) -> float:
	var lb := lot.weight * lot.head
	for c: Bovine in lot.calves:
		lb += c.weight
	return lb


## `lot`, hauled in on a haul as hard as `stress_`: lighter, and plainer to the buyers.
static func apply(lot: Lot, stress_: float) -> void:
	lot.shrink = shrink_for(stress_)
	lot.weight *= 1.0 - lot.shrink
	lot.quality = clampf(lot.quality - bruise_for(stress_), 0.0, 1.0)
