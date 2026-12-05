extends "res://tests/test_case.gd"
## The sale barn's market (CattleMarket): prices from the barn's own reports, the price
## slide, steers against heifers and bulls, and the seasons.

const DAYS := [15, 46, 74, 105, 135, 166, 196, 227, 258, 288, 319, 349]  ## the middle of each month

var market := CattleMarket.new()


## A report's middle head's price (its rows' head spread over their ranges, as the market does).
static func _median(rows: Array) -> float:
	var prices := PackedFloat32Array()
	for row: Array in rows:
		for i in int(row[0]):
			prices.append(lerpf(row[1], row[2], (i + 0.5) / row[0]))
	prices.sort()
	return prices[prices.size() / 2]


func test_the_reports_come_back() -> void:
	for r: Dictionary in MarketData.REPORTS:
		var day := CattleMarket.day_of_year(r.date)
		for kind: String in [CattleMarket.FAT, CattleMarket.COW, CattleMarket.BULL]:
			var want := _median(r[kind])
			var got := market.price(kind, day, 0.5)
			check(absf(got / want - 1.0) < 0.08, "%s, %s: the middle %s bring $%.2f (the report: $%.2f)" % [r.date, kind, kind, got, want])
		var holstein := market.price(CattleMarket.FAT, day, 0.5, 1500.0, "steer", true)
		check(absf(holstein / _median(r.fat_holstein) - 1.0) < 0.1, "%s: Holstein fats $%.2f (the report: $%.2f)" % [r.date, holstein, _median(r.fat_holstein)])
		var bred := market.price(CattleMarket.BRED, day, 0.5)
		check(bred > r.bred[0] and bred < r.bred[1], "%s: bred cows $%.0f a head, in the report's $%.0f–%.0f" % [r.date, bred, r.bred[0], r.bred[1]])
		for sex: String in ["steer", "heifer"]:
			for row: Array in r.feeders[sex]:
				var p := market.price(CattleMarket.FEEDER, day, 0.5, row[0] + 50.0, sex)
				check(p > row[1] * 0.85 and p < row[2] * 1.15,
					"%s: %d–%d# %ss bring $%.2f, about the report's $%.2f–%.2f" % [r.date, row[0], row[0] + 100, sex, p, row[1], row[2]])


func test_the_ranges() -> void:
	for r: Dictionary in MarketData.REPORTS:
		var day := CattleMarket.day_of_year(r.date)
		for kind: String in [CattleMarket.FAT, CattleMarket.COW, CattleMarket.BULL]:
			# (The reports are pooled, so the worst and the best are both reports', not each one's.)
			var bottom: Array = r[kind].reduce(func(a, row): return row if row[1] < a[1] else a)
			var top: Array = r[kind].reduce(func(a, row): return row if row[2] > a[2] else a)
			var worst := market.price(kind, day, 0.0)
			var best := market.price(kind, day, 1.0)
			check(worst <= bottom[2] and best >= top[1], "%s, %s: the worst ($%.2f) and the best ($%.2f) in the report's bottom ($%.2f–%.2f) and top rows ($%.2f–%.2f)"
				% [r.date, kind, worst, best, bottom[1], bottom[2], top[1], top[2]])
	for kind: String in CattleMarket.KINDS:
		for sex: String in CattleMarket.SEXES:
			var last := 0.0
			for q in 11:
				var p := market.price(kind, 160, q / 10.0, 600.0, sex)
				check(p >= last, "%s (%s): the better, the dearer" % [kind, sex])
				last = p


func test_the_price_slide() -> void:
	for sex: String in CattleMarket.SEXES:
		for day: int in [74, 288, 337]:
			var last := INF
			for w in range(250, 1000, 50):
				var p := market.price(CattleMarket.FEEDER, day, 0.5, w, sex)
				check(p < last * 1.005, "day %d: %d# %ss bring no more a pound than lighter ones ($%.2f)" % [day, w, sex, p])
				last = p
			var light := market.price(CattleMarket.FEEDER, day, 0.5, 350.0, sex)
			var heavy := market.price(CattleMarket.FEEDER, day, 0.5, 850.0, sex)
			check(light > heavy * 1.3, "day %d, %ss: a 350# calf brings far more a pound than an 850# yearling ($%.2f, $%.2f)" % [day, sex, light, heavy])
			check(light * 3.5 < heavy * 8.5, "but less a head")
			for q: float in [0.0, 0.5, 1.0]:
				var last_head := 0.0
				for w in range(250, 1000, 10):
					var head := market.value(CattleMarket.FEEDER, day, q, w, sex)
					check(head > last_head, "day %d: a %d# %s brings more a head than a lighter one ($%.0f)" % [day, w, sex, head])
					last_head = head


func test_steers_heifers_and_bulls() -> void:
	for w in range(250, 1000, 50):
		var steer := market.price(CattleMarket.FEEDER, 337, 0.5, w, "steer")
		var heifer := market.price(CattleMarket.FEEDER, 337, 0.5, w, "heifer")
		var bull := market.price(CattleMarket.FEEDER, 337, 0.5, w, "bull")
		check(heifer < steer, "%d#: heifers bring less than steers ($%.2f, $%.2f)" % [w, heifer, steer])
		check(bull <= steer and (w < 700 or bull < steer * 0.95), "%d#: bulls no more than steers, less once they're heavy" % w)
	var beef := market.price(CattleMarket.FAT, 337, 0.5, 1500.0)
	var holstein := market.price(CattleMarket.FAT, 337, 0.5, 1500.0, "steer", true)
	check(holstein < beef * 0.95, "Holstein fats bring less than beef ($%.2f, $%.2f)" % [holstein, beef])


func test_the_seasons() -> void:
	for id: String in MarketData.SEASONS:
		var mean := 0.0
		var band := 0.15 if id == "hay" else 0.08  # (hay swings further: cheap at haying, dear by spring)
		for day in range(1, 366):
			var s := CattleMarket._season(id, day)
			check(s > 1.0 - band and s < 1.0 + band, "%s: day %d within %d%% of the year's average" % [id, day, roundi(band * 100.0)])
			mean += s / 365.0
		check_near(mean, 1.0, 0.003, "%s averages out over the year" % id)
	var calf := func(day: int) -> float: return market.price(CattleMarket.FEEDER, day, 0.5, 450.0)
	check(DAYS.all(func(d): return calf.call(d) >= calf.call(319)) and calf.call(74) > calf.call(319) * 1.08,
		"calves are cheapest in the fall run, and dearest in early spring")
	var cow := func(day: int) -> float: return market.price(CattleMarket.COW, day, 0.5)
	check(cow.call(135) > cow.call(334) * 1.1, "cull cows are dearer in spring than after weaning")
	var yearling := func(day: int) -> float: return market.price(CattleMarket.FEEDER, day, 0.5, 800.0)
	check(yearling.call(227) > yearling.call(15), "yearlings are dearer off grass in August than in January")
	var day_after := CattleMarket.season(CattleMarket.FEEDER, 1, 450.0)
	check_near(CattleMarket.season(CattleMarket.FEEDER, 366, 450.0), day_after, 0.01, "no jump at New Year")


func test_what_they_bring() -> void:
	check_near(market.value(CattleMarket.FEEDER, 337, 0.5, 550.0), market.price(CattleMarket.FEEDER, 337, 0.5, 550.0) * 5.5,
		0.01, "a feeder's price is a hundredweight's")
	check_near(market.value(CattleMarket.BRED, 337, 0.5, 1300.0), market.price(CattleMarket.BRED, 337, 0.5), 0.01,
		"a bred cow's is a head's")
	check(CattleMarket.per_head(CattleMarket.BRED) and not CattleMarket.per_head(CattleMarket.COW), "only bred cows and pairs sell by the head")
	var fat := market.value(CattleMarket.FAT, 337, 0.5, 1450.0)
	check(fat > 2800.0 and fat < 3400.0, "a 1,450# fat steer brings about $3,100 ($%.0f)" % fat)
	var up := CattleMarket.new()
	up.level = 1.1
	check_near(up.price(CattleMarket.COW, 100, 0.5) / market.price(CattleMarket.COW, 100, 0.5), 1.1, 0.0001, "the whole market moves with its level")


func test_the_day_of_the_year() -> void:
	check(CattleMarket.day_of_year("2026-01-01") == 1 and CattleMarket.day_of_year("2026-12-03") == 337
		and CattleMarket.day_of_year("2028-12-31") == 366, "January 1 is day 1; Dec 3, 2026 is 337; a leap year has 366")
