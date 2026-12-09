extends "res://tests/test_case.gd"
## The weather on your farm (docs/COLLECTION_PLAN.md §4.4, item 20): an Iowa year week by
## week, its spells, droughts and wet years; the cold, the heat and the mud on the cattle; the
## straw; the grass and the hay ground with the rain; the cold snap on calves just home; the
## hay forecast; the news and the screens.

var market := CattleMarket.new()


func _weather(seed_value: int) -> FarmWeather:
	var w := FarmWeather.new()
	w.seed_value = seed_value
	return w


func test_the_same_whenever_you_look() -> void:
	var a := _weather(7)
	var b := _weather(7)
	check(a.week("2027-03-11") == b.week("2027-03-11") and a.week("2026-12-10") == b.week("2026-12-10"), "the same weather")
	check(a.week("2027-03-11") != _weather(8).week("2027-03-11"), "another farm's is its own")
	check(FarmWeather.index("2027-01-01") == 0 and FarmWeather.index("2027-12-31") == 52, "53 weeks to a year")


func test_an_iowa_year() -> void:
	var temps := []
	var spread := []
	for m in 12:
		temps.append(0.0)
		spread.append(0.0)
	var counts := []
	counts.resize(12)
	counts.fill(0)
	var rain := 0.0
	var droughts := 0
	var snaps := [0, 0]  # winter, summer
	var follow := 0.0
	var years := 60
	for y in years:
		var weeks := _weather(3).make_year(2000 + y)
		droughts += 1 if weeks[0].year == "drought" else 0
		for w in 52:
			var it: Dictionary = weeks[w]
			var m := FarmWeather.month(w * 7 + 4)
			temps[m] += it.temp - it.normal
			spread[m] += pow(it.temp - it.normal, 2.0)
			counts[m] += 1
			rain += it.rain / years
			if FarmWeather.snap(it):
				if m in [11, 0, 1] or m in [5, 6, 7]:
					snaps[0 if m in [11, 0, 1] else 1] += 1
			if w > 0:
				follow += (it.temp - it.normal) * (weeks[w - 1].temp - weeks[w - 1].normal)
	for m in 12:
		check(absf(temps[m] / counts[m]) < 2.5, "month %d: about the usual on average (%.1f°F off)" % [m + 1, temps[m] / counts[m]])
	check(sqrt(spread[0] / counts[0]) > 6.0 and sqrt(spread[6] / counts[6]) < 6.0, "January strays further than July (%.1f, %.1f°F)" % [
		sqrt(spread[0] / counts[0]), sqrt(spread[6] / counts[6])])
	check(rain > 30.0 and rain < 40.0, "about 36 inches of rain a year (%.1f)" % rain)
	check(droughts >= 3 and droughts <= 15, "a drought about one year in eight (%d in %d)" % [droughts, years])
	check(snaps[0] > snaps[1] * 4, "cold snaps in the winter (%d), seldom in the summer (%d)" % snaps)
	check(follow > 0.0, "a cold week's often followed by another: spells")


func test_drought_and_wet_years() -> void:
	var dry := 0.0
	var wet := 0.0
	var normal := 0.0
	var n := [0, 0, 0]
	for y in 80:
		var weeks := _weather(5).make_year(2000 + y)
		var july: Dictionary = weeks[28]
		match String(july.year):
			"drought":
				dry += FarmWeather.grass(july)
				n[0] += 1
			"wet":
				wet += float(weeks[24].soil)
				n[1] += 1
			_:
				normal += FarmWeather.grass(july)
				n[2] += 1
	check(n[0] > 0 and n[1] > 0, "some of each (%s)" % str(n))
	check(dry / n[0] < 0.75 * normal / n[2], "a drought summer's grass burns up (%.2f, a usual year's %.2f)" % [dry / n[0], normal / n[2]])
	check(wet / n[1] > 1.15, "a wet year's June: the ground's soaked (%.2f)" % (wet / n[1]))


func test_the_cold_and_the_heat() -> void:
	var day := 15.0
	var usual := Growth.day_gain(600.0, "steer", "grower", day)
	check_near(Growth.day_gain(600.0, "steer", "grower", day, 1.0, false, 1.0, 1.0, Growth.temperature(day)), usual, 0.0001, "the usual")
	check(Growth.day_gain(600.0, "steer", "grower", day, 1.0, false, 1.0, 1.0, -5.0) < usual - 0.15, "a cold snap: upkeep's up, gain's down")
	check(Growth.appetite(70.0) == 1.0 and Growth.appetite(85.0) < 0.85 and Growth.appetite(110.0) == 1.0 - Growth.HEAT_MOST, "off their feed in the heat")
	var july := 200.0
	check(Growth.day_gain(600.0, "steer", "grass", july, 1.0, false, 1.0, 1.0, 88.0) < Growth.day_gain(600.0, "steer", "grass", july, 1.0, false, 1.0, 1.0, 72.0) - 0.3,
		"a hot week on grass: they gain less")


## Three farms with the same pen and a week of `w`: no straw, straw, and an average week.
func _week_of(w: Dictionary) -> Array:
	var out := []
	for i in 3:
		var farm := Farm.start("2026-12-10", market, 7)
		farm.bedding = i == 1
		if i < 2:
			farm.weather.set_week(farm.date, w)
		else:
			farm.weather.set_week(farm.date, {"temp": Growth.temperature(farm.day), "rain": 0.2, "snow": 0.0})
		for a: Bovine in farm.pens[0].cattle:
			a.sick_risk = 0.0
		farm.to_sale = false
		farm.week()
		out.append(farm)
	return out


func test_mud_and_straw() -> void:
	var farms := _week_of({"temp": 40.0, "rain": 2.0, "snow": 0.0})
	var gains := farms.map(func(f: Farm): return f.pens[0].last_gain)
	check(gains[0] < gains[2] * (1.0 - Farm.MUD_DOCK * 0.8), "mud in the pens: less gain (%.2f, %.2f in an average week)" % [gains[0], gains[2]])
	check(gains[1] > gains[0] and gains[1] < gains[2], "bedded, less of it lost (%.2f)" % gains[1])
	check_near(farms[1].pens[0].last_straw, Farm.BEDDING * 7.0 * farms[1].pens[0].cattle.size(), 0.01, "the straw: $%.0f" % farms[1].pens[0].last_straw)
	check(farms[0].pens[0].last_straw == 0.0 and farms[2].pens[0].last_straw == 0.0, "none without it, or in an average week")
	check(farms[1].notes.any(func(n: String): return n.begins_with("Mud in the pens (2.0 in of rain): they gained less, even bedded.")), "%s" % [farms[1].notes])
	check(farms[1].notes.any(func(n: String): return n.contains("(the straw, $")), "and it's in the bill")


func test_a_cold_snap() -> void:
	var farms := _week_of({"temp": 2.0, "rain": 0.3, "snow": 3.0})
	var gains := farms.map(func(f: Farm): return f.pens[0].last_gain)
	check(gains[0] < gains[2] - 0.1, "a cold snap: less gain (%.2f, %.2f)" % [gains[0], gains[2]])
	check(gains[1] > gains[0], "bedded, less lost (%.2f)" % gains[1])
	check(farms[0].notes.any(func(n: String): return n.begins_with("A cold snap: 2°F on average, ")), "%s" % [farms[0].notes])


func test_hard_on_calves_just_home() -> void:
	var lot := Lot.new()
	lot.kind = CattleMarket.FEEDER
	lot.sex = "steer"
	lot.weight = 420.0
	lot.vacc = 0
	lot.weaned = false
	lot.sources = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var sick := []
	for w: Dictionary in [{}, {"temp": 0.0, "normal": 24.0, "rain": 0.1, "snow": 1.0}]:
		var pen := Pen.new()
		for i in 2000:
			pen.cattle.append(Bovine.from_lot(lot, 300.0, rng))
		sick.append(Health.week(pen, 20, rng, w).sick)
	check(sick[1] > sick[0] * 1.3, "in a cold snap, more shipping fever (%d, %d)" % [sick[1], sick[0]])


func test_foot_rot_in_the_mud() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var lot := Lot.new()
	lot.kind = CattleMarket.FEEDER
	lot.sex = "steer"
	lot.weight = 700.0
	var counts := []
	for w: Dictionary in [{"temp": 50.0, "normal": 52.0, "rain": 0.3, "soil": 1.0}, {"temp": 50.0, "normal": 52.0, "rain": 1.8, "soil": 1.4}]:
		var pen := Pen.new()
		for i in 2000:
			var a := Bovine.from_lot(lot, 300.0, rng)
			a.sick_risk = 0.0
			pen.cattle.append(a)
		counts.append(Health.week(pen, CattleMarket.day_of_year("2027-10-14"), rng, w).ailments.get("foot rot", 0))
	check(counts[0] == 0 and counts[1] > 40, "in October, foot rot only in the mud (%d, %d)" % counts)


func test_the_grass_with_the_rain() -> void:
	var june := CattleMarket.day_of_year("2027-06-10")
	var grown := []
	for soil: float in [1.0, 0.4, 1.4]:
		var p := Pasture.new("North pasture", 40.0)
		p.grass = 2000.0
		p.graze(june, {"temp": 70.0, "normal": 70.0, "rain": 1.0, "snow": 0.0, "soil": soil})
		grown.append(p.last_grown)
	check(grown[1] < grown[0] * 0.6 and grown[2] > grown[0], "dry ground, less grass; wet, more (%s)" % str(grown))
	var hot := Pasture.new("North pasture", 40.0)
	hot.graze(june, {"temp": 88.0, "normal": 72.0, "rain": 1.0, "snow": 0.0, "soil": 1.0})
	check(hot.last_grown < grown[0] * 0.7, "and it slumps in the heat (%.0f)" % hot.last_grown)
	var field := HayField.new()
	var dry := HayField.new()
	field.grow(june)
	dry.grow(june, FarmWeather.grass({"temp": 75.0, "soil": 0.4}))
	check(dry.standing < field.standing * 0.8, "the hay ground too (%.0f, %.0f)" % [dry.standing, field.standing])


func test_the_hay_forecast() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var dry := 0.0
	var wet := 0.0
	for i in 200:
		dry += HayField.forecast(170, rng, 0.2) / 200.0
		wet += HayField.forecast(170, rng, 2.5) / 200.0
	check(dry < 0.15 and wet > 0.5, "a dry week's forecast dry (%.2f), a wet one's showers likely (%.2f)" % [dry, wet])
	var farm := Farm.start("2027-06-10", market, 7)
	farm.weather.set_week("2027-06-17", {"rain": 3.0})
	farm.to_sale = false
	farm.week()
	var ahead := 0.0
	for i in 20:
		ahead += farm.forecast() / 20.0
	check(ahead > 0.45 and farm.rain_chance >= 0.05, "the farm's forecast is the coming week's rain (%.2f)" % ahead)


func test_the_news() -> void:
	var farm := Farm.start("2027-07-15", market, 7)
	farm.weather.set_week(farm.date, {"temp": 86.0, "rain": 0.1, "snow": 0.0, "soil": 0.5})
	farm.to_sale = false
	farm.week()
	check(farm.notes.any(func(n: String): return n == "Hot: 86°F on average. They're off their feed."), "%s" % [farm.notes])
	check(farm.notes.any(func(n: String): return n.begins_with("Dry: the grass and the hay are slowing (the ground's at 50%")), "%s" % [farm.notes])
	var w := {"temp": 18.0, "normal": 33.0, "rain": 0.4, "snow": 4.0, "soil": 1.0}
	check(FarmWeather.describe(w) == "18°F, a cold snap, 4 in of snow", FarmWeather.describe(w))
	check(FarmWeather.describe({"temp": 72.4, "normal": 72.0, "rain": 1.43, "snow": 0.0}) == "72°F, 1.4 in of rain", "a wet week")
	check(FarmWeather.describe({"temp": 86.0, "normal": 74.0, "rain": 0.02, "snow": 0.0}) == "86°F, hot, dry", "a hot one")
	check(FarmWeather.describe_ground({"soil": 0.55}) == "The ground's dry: 55% of its usual moisture." and FarmWeather.describe_ground({"soil": 1.0}) == "",
		"the ground")


func test_on_the_screens() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "farm"))
	menus.farm_game.farm_title.accept()
	var farm := menus.farm_game.farm
	check(QaMenus._texts(menus.farm_game.farm_menu).any(func(t: String): return t.begins_with("This week:  %s." % FarmWeather.describe(farm.weather.week(farm.date)))),
		"the farm screen: this week's weather")
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "rations"))
	menus.farm_game.farm_menu.accept()
	var care := menus.farm_game.rations_menu
	check(care._subtitle.text.contains("This week: %s" % FarmWeather.describe(farm.weather.week(farm.date))), care._subtitle.text)
	var line := Menus._line(care, "bedding")
	check(care.items[line].value == "Extra straw, $0.20 a head a day" and farm.bedding, "straw in the cold and the mud")
	care.open(line)
	care.change(1)
	check(not farm.bedding and care.items[line].value == "No straw", "▶: none")
	care.change(-1)
	check(farm.bedding, "◀: back on")
	menus.free()
