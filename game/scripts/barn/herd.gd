class_name Herd
extends RefCounted
## Cow-calf (docs/COLLECTION_PLAN.md §4.4, item 25): a cow herd's year on your farm.
##
## - **Bred cows calve February to April.** Each one's due date comes with her (bought: the
##   next spring's). Her calf's born into her pen and nurses: it gains on her milk (more on
##   spring grass), with no feed bill of its own, and she eats more while she's milking.
##   Some calves are lost at birth, more in a cold week (the straw saves some).
## - **The bull's in with the cows over the summer.** On the first Thursday in July, the cows
##   that have calved and the heifers big enough (HEIFER_WEIGHT) in a pen with them are
##   exposed, and his lease is paid for each.
## - **Weaning and the preg check, the first Thursday in October.** The calves come off their
##   mothers (into an empty pen, if there is one) and get their shots if you give them. Most
##   cows are bred back (fewer as they get old); an open cow's a market cow now. A heifer
##   that took's a bred heifer: kept back, she's your herd's next cow. Everyone's a year older.
## - **Pairs** (a cow with her calf at side) sell together, a head, for what she'd bring bred
##   and what her calf's worth.

const CALVING := ["02-01", 75]  ## the first due date (month-day) and how many days they spread over
const CALF_WEIGHT := 80.0  ## lb at birth (a heifer calf's a little lighter)
const CALF_LOSS := 0.03  ## at birth...
const COLD_LOSS := 0.06  ## ...and more in a week under COLD_CALVING °F...
const COLD_CALVING := 15.0
const STRAW_SAVES := 0.5  ## ...of which the extra straw saves this much
const NURSE_GAIN := 1.9  ## lb a day a calf puts on nursing (Growth's month's grass helps: SPRING_GAIN)...
const SPRING_GAIN := 0.4  ## ...more, a day, on spring and early summer grass
const MILKING := 1.3  ## a cow milking eats this much more...
const MILK := 0.8  ## ...and puts on this many lb a day less (she loses on hay)
const COW_GAIN := 0.5  ## a grown cow puts on this much of what Growth says...
const COW_MOST := 1.0  ## ...no more than this a day...
const MATURE := 1500.0  ## ...and none past this
const BULL_LEASE := 45.0  ## $ for each cow or heifer the bull's turned in with
const HEIFER_WEIGHT := 650.0  ## lb: a heifer this big, in with the cows, is bred too
const BREED_BACK := 0.92  ## of the cows exposed, bred back...
const HEIFER_SETTLE := 0.85  ## ...of the heifers...
const OLD := 10.0  ## ...and of cows this old (years)...
const OLD_BREED := 0.75  ## ...this many
const AGE := Vector2i(3, 8)  ## a bred cow bought's this old (years)
const WEANED_AT := "10"  ## the month: weaning and the preg check on its first Thursday
const EXPOSED_AT := "07"  ## the month the bull's with them, counted on its first Thursday


## A cow's next due date from `date`: in the calving season, spread off `rng` (once this
## year's is under way, from a week on; once it's over, the next spring's).
static func due_from(date: String, rng: RandomNumberGenerator) -> String:
	var year := int(date.substr(0, 4))
	var start := "%d-%s" % [year, CALVING[0]]
	var end := Farm.shift(start, CALVING[1])
	if date > Farm.shift(end, -7):
		start = "%d-%s" % [year + 1, CALVING[0]]
		end = Farm.shift(start, CALVING[1])
	elif date >= start:
		start = Farm.shift(date, 7)
	return Farm.shift(start, rng.randi_range(0, days_between(start, end)))


static func days_between(a: String, b: String) -> int:
	return roundi((Time.get_unix_time_from_datetime_string(b + "T12:00:00") - Time.get_unix_time_from_datetime_string(a + "T12:00:00")) / 86400.0)


## Whether `date` (a Thursday) is the first in month `month` ("07").
static func first_thursday(date: String, month: String) -> bool:
	return date.substr(5, 2) == month and int(date.substr(8, 2)) <= 7


## A cow (BRED or COW, of the herd: she has an age) or not.
static func cow(a: Bovine) -> bool:
	return (a.kind == CattleMarket.BRED or a.kind == CattleMarket.COW) and a.age > 0.0


## `farm`'s herd through the week to `date` (the Thursday just come): calving, the bull, and
## weaning. Returns the news.
static func week(farm: Farm, w: Dictionary) -> Array[String]:
	var news: Array[String] = []
	for pen: Pen in farm.pens.duplicate():
		news.append_array(_calve(farm, pen, w))
	if first_thursday(farm.date, EXPOSED_AT):
		news.append_array(_bull(farm))
	if first_thursday(farm.date, WEANED_AT):
		news.append_array(_wean(farm))
	return news


## The cows in `pen` due by `farm.date` calve.
static func _calve(farm: Farm, pen: Pen, w: Dictionary) -> Array[String]:
	var born := 0
	var lost := 0
	var cold: bool = w.get("temp", 40.0) < COLD_CALVING
	var loss := CALF_LOSS + (COLD_LOSS * (1.0 - (STRAW_SAVES if farm.bedding and not pen is Pasture else 0.0)) if cold else 0.0)
	for a: Bovine in pen.cattle.duplicate():
		if a.kind != CattleMarket.BRED or a.due == "" or a.due > farm.date:
			continue
		a.due = ""
		if farm.rng.randf() < loss:
			lost += 1
			continue
		var calf := Bovine.new()
		calf.sex = "steer" if farm.rng.randf() < 0.5 else "heifer"  # (a bull calf's cut young: a steer)
		calf.breed = a.breed
		calf.weight = snappedf(CALF_WEIGHT * (0.95 if calf.sex == "heifer" else 1.0) * farm.rng.randf_range(0.9, 1.1), 1.0)
		calf.quality = clampf(a.quality + farm.rng.randfn(0.0, 0.1), 0.0, 1.0)
		calf.potential = clampf(farm.rng.randfn(1.0, 0.08), 0.75, 1.25)
		calf.marbling = Grading.marbling(a.breed) + farm.rng.randfn(0.0, Grading.KNACK)
		calf.vacc = 0
		calf.weaned = false
		calf.origin = farm.seed_value  # (all off your farm)
		calf.nursing = true
		calf.flesh = Growth.FLESH_START
		farm.next_tag += 1
		if a.tag == 0:
			a.tag = farm.next_tag
			farm.next_tag += 1
		calf.dam = a.tag
		a.suckling = true
		pen.cattle.append(calf)
		born += 1
	if born + lost == 0:
		return []
	farm.died += lost
	var lost_text := "%d lost%s" % [lost, " in the cold" if cold else ""]
	if born == 0:
		return ["Calving in %s: %s." % [pen.name, "a calf lost" + (" in the cold" if cold else "") if lost == 1 else lost_text]]
	return ["Calving in %s: %s%s." % [pen.name, "a calf" if born == 1 else "%d calves" % born, " (%s)" % lost_text if lost > 0 else ""]]


## The bull's turned in: the cows that have calved, and the heifers big enough in with them.
static func _bull(farm: Farm) -> Array[String]:
	var exposed := 0
	for pen: Pen in farm.pens:
		if not pen.cattle.any(func(a: Bovine): return cow(a) and a.kind == CattleMarket.BRED and a.due == ""):
			continue
		for a: Bovine in pen.cattle:
			var open_cow := cow(a) and a.kind == CattleMarket.BRED and a.due == ""
			var heifer := a.kind == CattleMarket.FEEDER and a.sex == "heifer" and not a.nursing and a.weight >= HEIFER_WEIGHT
			if open_cow or heifer:
				a.exposed = true
				a.fed += BULL_LEASE
				farm.cash -= BULL_LEASE
				exposed += 1
	if exposed == 0:
		return []
	return ["The bull's in with the cows: %d exposed, his lease %s." % [exposed, SaleRingScreen._money(exposed * BULL_LEASE)]]


## Weaning and the preg check.
static func _wean(farm: Farm) -> Array[String]:
	var news: Array[String] = []
	var weaned: Array[Bovine] = []
	var bred := 0
	var open := 0
	var heifers := 0
	var old := 0
	for pen: Pen in farm.pens:
		var calves: Array[Bovine] = []
		for a: Bovine in pen.cattle:
			if a.nursing:
				a.nursing = false
				a.weaned = true
				a.dam = 0
				if farm.process:
					a.vacc = 2
					a.fed += Health.PROCESS
					farm.cash -= Health.PROCESS
				calves.append(a)
			elif cow(a):
				a.suckling = false
				a.age += 1.0
				if a.age > OLD:
					old += 1
			if a.exposed:
				a.exposed = false
				var chance := HEIFER_SETTLE if a.kind == CattleMarket.FEEDER else (OLD_BREED if a.age > OLD else BREED_BACK)
				if farm.rng.randf() < chance:
					if a.kind == CattleMarket.FEEDER:
						heifers += 1
						a.age = 1.5
					a.kind = CattleMarket.BRED
					a.due = due_from(farm.date, farm.rng)
					bred += 1
				elif a.kind != CattleMarket.FEEDER:
					a.kind = CattleMarket.COW
					open += 1
		var empty: Array[Pen] = farm.drylots().filter(func(p: Pen): return p.cattle.is_empty() and p != pen)
		if not calves.is_empty() and not empty.is_empty() and pen.cattle.size() > calves.size():
			for c: Bovine in calves:
				pen.cattle.erase(c)
				empty[0].cattle.append(c)
		weaned.append_array(calves)
	if not weaned.is_empty():
		var total := 0.0
		for c: Bovine in weaned:
			total += c.weight
		news.append("Weaning: %d calves off the cows, %s# on average%s." % [weaned.size(), Hud._fmt(int(total / weaned.size())),
			", and their shots" if farm.process else ""])
	if bred + open > 0:
		news.append("The preg check: %d bred%s, due from February%s." % [bred, " (%d of them heifers)" % heifers if heifers > 0 else "",
			"; %d open, market cows now" % open if open > 0 else ""])
	if old > 0:
		news.append("%d of your cows are past %d: they breed back less. Sell them as market cows while they're worth it." % [old, int(OLD)])
	return news
