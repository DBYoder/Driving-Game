class_name Lot
extends RefCounted
## A lot through the sale ring: so many head of one kind, about one weight.

const BREEDS := ["Angus", "Simm-Angus", "black white-face", "Hereford", "Charolais-cross", "red Angus"]
const SEX_WORDS := {"steer": ["steer", "steers"], "heifer": ["heifer", "heifers"], "bull": ["bull", "bulls"]}
## How they look from the seats, by quality: [up to, the words].
const LOOKS := [[0.15, "plain: thin, a few rough ones"], [0.4, "fair"], [0.65, "good"], [0.88, "thick and even"], [1.0, "fancy"]]

var number := 1  ## the lot number
var kind := CattleMarket.FEEDER
var sex := "steer"  ## a feeder's
var breed := "Angus"
var holstein := false
var head := 1
var weight := 550.0  ## the average, lb
var quality := 0.5  ## where they fall in the week's range (CattleMarket), which the buyers can only judge by eye


## A lot like the ones that come through on a Thursday.
static func random(rng: RandomNumberGenerator, number := 1) -> Lot:
	var roll := rng.randf()
	return of_kind(CattleMarket.FEEDER if roll < 0.55 else (CattleMarket.FAT if roll < 0.7 else (
		CattleMarket.COW if roll < 0.85 else (CattleMarket.BULL if roll < 0.92 else CattleMarket.BRED))), rng, number)


## A lot of one kind (CattleMarket.KINDS), like the ones that come through on a Thursday.
static func of_kind(kind_: String, rng: RandomNumberGenerator, number := 1) -> Lot:
	var lot := Lot.new()
	lot.number = number
	lot.kind = kind_
	lot.breed = BREEDS[rng.randi() % BREEDS.size()]
	# Most lots are about the middle: the average of two rolls.
	lot.quality = clampf((rng.randf() + rng.randf()) * 0.5 + rng.randfn(0.0, 0.05), 0.0, 1.0)
	match lot.kind:
		CattleMarket.FEEDER:
			lot.sex = ["steer", "steer", "heifer", "heifer", "bull"][rng.randi() % 5]
			lot.weight = snappedf(rng.randf_range(300.0, 950.0), 5.0)
			lot.head = 1 + int(rng.randf() ** 2 * 40.0)
		CattleMarket.FAT:
			lot.sex = "steer" if rng.randf() < 0.6 else "heifer"
			lot.holstein = rng.randf() < 0.1
			if lot.holstein:
				lot.breed = "Holstein"
			lot.weight = snappedf(rng.randf_range(1250.0, 1750.0), 5.0)
			lot.head = 1 + int(rng.randf() ** 2 * 20.0)
		CattleMarket.COW:
			lot.weight = snappedf(rng.randf_range(950.0, 1700.0), 5.0)
			lot.head = 1 + int(rng.randf() ** 3 * 6.0)
		CattleMarket.BULL:
			lot.weight = snappedf(rng.randf_range(1300.0, 2200.0), 5.0)
			lot.head = 1
		CattleMarket.BRED:
			lot.weight = snappedf(rng.randf_range(1100.0, 1500.0), 5.0)
			lot.head = 1 + int(rng.randf() ** 2 * 8.0)
	return lot


## "12 Angus steers, 560#" / "1 Hereford cow, 1,340#" / "3 bred cows, 1,210#"
func describe() -> String:
	var what := ""
	match kind:
		CattleMarket.FEEDER:
			what = "%s %s" % [breed, SEX_WORDS[sex][int(head > 1)]]
		CattleMarket.FAT:
			what = "fat %s %s" % [breed, SEX_WORDS[sex][int(head > 1)]]
		CattleMarket.COW:
			what = "%s %s" % [breed, "cows" if head > 1 else "cow"]
		CattleMarket.BULL:
			what = "%s %s" % [breed, "bulls" if head > 1 else "bull"]
		CattleMarket.BRED:
			what = "bred %s %s" % [breed, "cows" if head > 1 else "cow"]
	return "%d %s, %s#" % [head, what, Hud._fmt(int(weight))]


## How they look from the seats: what you've got to judge them by.
func looks() -> String:
	for band: Array in LOOKS:
		if quality < band[0]:
			return band[1]
	return LOOKS[-1][1]


## What you'd guess their quality is from how they look: the middle of what looks like that.
func guess() -> float:
	var low := 0.0
	for band: Array in LOOKS:
		if quality < band[0] or band == LOOKS[-1]:
			return (low + band[0]) * 0.5
		low = band[0]
	return 0.5


## The whole lot's weight in hundredweight (what a $/cwt price is times).
func cwt() -> float:
	return head * weight / 100.0


## What a price comes to for the whole lot.
func total(price: float) -> float:
	return price * head if CattleMarket.per_head(kind) else price * cwt()
