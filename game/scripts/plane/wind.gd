class_name Wind
extends RefCounted
## The day's wind for the crop duster (docs/BACKLOG.md A12): which way it blows and how hard,
## from the day's date, so it's the same for everyone that day. An Iowa summer's: mostly out
## of the south and south-west, now and then the north-west behind a front; calm to MOST mph.
## As a vector on the ground's x/z in m/s, the way the air's moving (north is -z).

const MPH := 0.44704  ## m/s
const MOST := 12.0  ## mph: the breeziest day there's a job flown
const CALM := 1.0  ## mph: under this, no wind to speak of
const POINTS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const OUT_OF := [8, 5, 7, 12, 28, 20, 9, 11]  ## how often it's out of each of POINTS (of 100)
const CALM_DAYS := 0.1  ## of the days: under 2 mph


## The wind on `day` ("2026-07-15").
static func for_day(day: String) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("wind " + day)
	var pick := rng.randi() % 100
	var i := 0
	while pick >= OUT_OF[i]:
		pick -= OUT_OF[i]
		i += 1
	var from := i * 45.0 + rng.randf_range(-20.0, 20.0)
	var mph := rng.randf_range(0.0, 2.0) if rng.randf() < CALM_DAYS else rng.randf_range(2.0, MOST)
	return blowing(from, mph)


## A wind out of `from` (degrees, the compass's: 0 north, 90 east) at `mph`.
static func blowing(from: float, mph: float) -> Vector2:
	var a := deg_to_rad(from)
	return Vector2(-sin(a), cos(a)) * mph * MPH


## Where `w`'s out of (degrees, the compass's).
static func out_of(w: Vector2) -> float:
	return fposmod(rad_to_deg(atan2(-w.x, w.y)), 360.0)


static func mph(w: Vector2) -> float:
	return w.length() / MPH


## "SW 8 mph", or "calm".
static func describe(w: Vector2) -> String:
	if mph(w) < CALM:
		return "calm"
	return "%s %d mph" % [POINTS[roundi(out_of(w) / 45.0) % 8], roundi(mph(w))]
