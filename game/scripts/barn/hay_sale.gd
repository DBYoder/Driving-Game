class_name HaySale
extends RefCounted
## Thursday's 11 AM hay & bedding sale (docs/COLLECTION_PLAN.md §4.2, item 18): large round
## bales, sold by the bale, in a smaller ring with the same bidding as the cattle (Auction).
## The lots are whatever's been brought in: alfalfa-grass, grass hay, and cornstalks in the
## winter; more of them in the fall, after the haying, fewer by spring. Each sells to the
## hay buyers in the seats and the crowd, and you (HaySaleScreen). Your own hay can go
## through it too, on the end (Farm.consign_hay()).

const LOTS := [12, 11, 9, 8, 7, 6, 8, 10, 12, 14, 14, 13]  ## about how many lots, by month
const BUYERS := [118, 207, 64]  ## the hay buyers' numbers (one's the crowd's)
const RAINED := 0.25  ## a rained-on lot's this much further down its range
const COMMISSION := 0.06  ## of what your hay brings, the barn's (a guess: hay sales take 5 to 7%)
const NO_SALE_FEE := 1.0  ## $ a bale the barn charges on your hay that doesn't sell

var date := ""
var day := 0  ## of the year
var lots: Array[Lot] = []
var seed_value := 0
var level := 1.0  ## hay against its usual this week (CattleMarket.hay_level: on your farm, the drought's)


## The hay sale on `when` (its lots are the same whenever you look).
static func make(when: String, seed_: int) -> HaySale:
	var sale := HaySale.new()
	sale.date = when
	sale.day = CattleMarket.day_of_year(when)
	sale.seed_value = seed_
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var month := int(when.substr(5, 2)) - 1
	var winter := month >= 9 or month <= 2
	for i in maxi(LOTS[month] + rng.randi_range(-2, 2), 3):
		var roll := rng.randf()
		var stalks := 0.15 if winter else 0.03
		var lot := Lot.new()
		lot.number = i + 1
		lot.kind = CattleMarket.HAY
		lot.head = 4 + int(rng.randf() ** 2 * 36.0)
		lot.weight = 1150.0
		lot.quality = clampf((rng.randf() + rng.randf()) * 0.5 + rng.randfn(0.0, 0.08), 0.0, 1.0)
		lot.hay = Hay.of("stalks" if roll < stalks else ("alfalfa" if roll < stalks + 0.45 else "grass"), lot.head, lot.quality, 0.0)
		if lot.hay.kind != "stalks":
			lot.hay.cutting = 1 + rng.randi() % 3
			lot.hay.rained = rng.randf() < 0.12
			if lot.hay.rained:
				lot.quality = maxf(lot.quality - RAINED, 0.0)
				lot.hay.quality = lot.quality
		sale.lots.append(lot)
	return sale


## What lot `i`'s worth this week, $ a bale.
func worth(i: int) -> float:
	return CattleMarket.hay_price(lots[i].hay.kind, day, lots[i].quality) * level


## The hay buyers in the seats for lot `i`, and the crowd: how high each'll go on it.
func bidders(i: int) -> Array[Bidder]:
	var rng := RandomNumberGenerator.new()
	rng.seed = SaleRingScreen.lot_seed(seed_value, i)
	var out: Array[Bidder] = []
	var w := worth(i)
	for n: int in BUYERS:
		var b := Bidder.new()
		b.number = n
		b.limit = w * (rng.randf_range(0.9, 1.02) if n == BUYERS[-1] else rng.randf_range(0.8, 1.08))
		out.append(b)
	return out


## The auction's own seed, for lot `i`.
func auction_seed(i: int) -> int:
	return SaleRingScreen.lot_seed(seed_value + 1, i)
