extends "res://tests/test_case.gd"
## Red clover frost seeded in the pastures (docs/BACKLOG.md A22): frost seeding time, the stand
## coming up and thinning, the grass it adds, 2,4-D on it, the farm seeding it hired and its
## news, the Pastures screen at frost seeding time, and the save.

const DIR := "user://test_clover"

var market := CattleMarket.new()


## A pasture with no cattle on it.
func _pasture() -> Pasture:
	var p := Pasture.new("North pasture", 40.0)
	p.grass = 1500.0
	p.thistles = 0.0
	return p


func test_frost_seeding_time() -> void:
	check(not Pasture.frost_seeding(CattleMarket.day_of_year("2027-01-28")), "not in January")
	check(Pasture.frost_seeding(CattleMarket.day_of_year("2027-02-04")), "February")
	check(Pasture.frost_seeding(CattleMarket.day_of_year("2027-03-18")), "the middle of March")
	check(not Pasture.frost_seeding(CattleMarket.day_of_year("2027-03-25")), "not once the ground's thawed for good")
	check(not Pasture.frost_seeding(CattleMarket.day_of_year("2027-09-02")), "not in the fall")
	check_near(_pasture().seed_cost(true), 40.0 * (6.0 * 3.55 + 13.60), 0.01, "hired: the seed and the plane")
	check_near(_pasture().seed_cost(false), 40.0 * 6.0 * 3.55, 0.01, "your own: the seed")


func test_the_stand() -> void:
	var p := _pasture()
	var day := CattleMarket.day_of_year("2027-02-11")
	check_near(p.frost_seed("2027-02-11"), Pasture.TAKE, 0.0001, "what takes of it")
	check(p.seeded_on == "2027-02-11" and p.clover_days == 0, "seeded, and when")
	check(p.clover_now() == 0.0 and Pasture.clover_text(p) == "seeded, coming up", "nothing up yet")
	var by := {}  # (the clover there each week, by the date)
	for w in 130:
		p.graze(day + w * 7)
		by[w] = p.clover_now()
	check(by[4] == 0.0, "nothing up in March (%.2f)" % by[4])
	check(by[10] > 0.0 and by[10] < Pasture.TAKE, "coming up in April and May (%.2f)" % by[10])
	check_near(by[22], Pasture.TAKE, 0.001, "a stand by July")
	check_near(by[70], Pasture.TAKE, 0.001, "still good the next summer")
	check(by[95] > 0.0 and by[95] < Pasture.TAKE * 0.8, "thinning by the spring after (%.2f)" % by[95])
	check(by[118] == 0.0 and p.clover_days == -1 and p.clover == 0.0, "gone by the third summer")
	check(Pasture.clover_text(p) == "none", Pasture.clover_text(p))


func test_seeded_twice() -> void:
	var p := _pasture()
	check_near(p.frost_seed("2027-02-11", 0.5), 0.5 * Pasture.TAKE, 0.0001, "half of it")
	check(p.seeding_now() and not p.seeded_all() and is_equal_approx(p.seed_left(), 0.5), "half left to seed")
	p.graze(CattleMarket.day_of_year("2027-02-11"))
	check_near(p.frost_seed("2027-02-18", 0.5), 0.5 * Pasture.TAKE, 0.0001, "the other half a week later: the first's still there, not up yet")
	check_near(p.clover, Pasture.TAKE, 0.0001, "both halves: all of it")
	check(p.seeded_all() and p.seed_left() == 0.0 and p.seeded_on == "2027-02-18", "all seeded, the latest")
	check_near(p.frost_seed("2027-02-25", 0.5), 0.0, 0.0001, "nothing more to seed")
	# The winter after next: a new seeding over what's left of the old stand.
	var day := CattleMarket.day_of_year("2027-02-18")
	for w in 100:
		p.graze(day + w * 7)
	var old := p.clover_now()
	check(old > 0.0 and not p.seeding_now() and p.seed_left() == 1.0, "a thinning stand (%.2f), and a new winter's seeding to do" % old)
	check_near(p.frost_seed("2029-02-15", 0.5), 0.5 * Pasture.TAKE * (1.0 - old), 0.0001, "what it added")
	check_near(p.clover, old + 0.5 * Pasture.TAKE * (1.0 - old), 0.0001, "half of it seeded again, into the old stand")
	check(p.seeded_share == 0.5 and p.clover_days == 0, "a new winter's: half, just seeded")


func test_more_grass() -> void:
	var plain := _pasture()
	var seeded := _pasture()
	var day := CattleMarket.day_of_year("2027-02-11")
	seeded.frost_seed("2027-02-11")
	var a := 0.0
	var b := 0.0
	for w in 52:  # (the next year: a stand all of it)
		plain.graze(day + w * 7)
		seeded.graze(day + w * 7)
	for w in 52:
		plain.graze(day + (52 + w) * 7)
		seeded.graze(day + (52 + w) * 7)
		a += plain.last_grown
		b += seeded.last_grown
	check_near(b / a, 1.0 + Pasture.CLOVER_GAIN * Pasture.TAKE, 0.01, "a stand grows more: %d lb an acre against %d" % [roundi(b), roundi(a)])
	check(b - a > 1400.0 and b - a < 2400.0, "about a ton of dry matter an acre more (%d lb)" % roundi(b - a))


func test_2_4_d_on_it() -> void:
	var day := CattleMarket.day_of_year("2027-02-11")
	var may := CattleMarket.day_of_year("2027-05-06")
	var p := _pasture()
	p.frost_seed("2027-02-11")
	for w in 22:
		p.graze(day + w * 7)
	p.thistles = 0.2
	var before := p.clover_now()
	p.spray(may, "2027-07-15")
	check_near(p.clover_now(), before * (1.0 - Pasture.CLOVER_HURT), 0.0001, "broadcast: most of the clover dies")
	var q := _pasture()
	q.frost_seed("2027-02-11")
	for w in 22:
		q.graze(day + w * 7)
	q.thistles = 0.2
	q.spray(may, "2027-07-15", -1.0, 0.1)
	check_near(q.clover_now(), before * (1.0 - Pasture.CLOVER_HURT * 0.1), 0.0001, "spot sprayed: just where it lands")


func test_the_farm_seeds_it() -> void:
	var farm := Farm.start("2027-02-11", market, 7)
	var north := farm.pastures()[0] as Pasture
	var cash := farm.cash
	check_near(farm.seed_pasture(north), Pasture.TAKE, 0.0001, "frost seeded")
	check_near(cash - farm.cash, north.seed_cost(true), 0.01, "the seed and the plane paid for")
	cash = farm.cash
	check(farm.seed_pasture(north) == 0.0 and farm.cash == cash, "not twice a week")
	var april := Farm.start("2027-04-22", market, 7)
	cash = april.cash
	check(april.seed_pasture(april.pastures()[1] as Pasture) == 0.0 and april.cash == cash, "not in April")


func test_the_news() -> void:
	var farm := Farm.start("2027-01-28", market, 7)
	farm.to_sale = false
	farm.week()
	check(farm.notes.any(func(n: String): return n.begins_with("It's frost seeding time: red clover broadcast on North pasture and Creek pasture now")),
		"frost seeding time (%s)" % [farm.notes])
	farm.week()
	check(not farm.notes.any(func(n: String): return n.contains("frost seeding")), "said once")
	var next := Farm.start("2027-01-28", market, 7)
	(next.pastures()[0] as Pasture).frost_seed("2026-02-12")
	(next.pastures()[0] as Pasture).clover_days = 350
	next.to_sale = false
	next.week()
	check(next.notes.any(func(n: String): return n.begins_with("It's frost seeding time: red clover broadcast on Creek pasture now")),
		"a pasture with a stand left out (%s)" % [next.notes])


func test_the_pastures_screen() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var records := DIR.path_join("records.cfg")
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(records)
	var game := menus.farm_game
	game.farm_title.open(Menus._line(game.farm_title, "farm"))
	game.farm_title.accept()
	var farm := game.farm
	farm.set_date("2027-02-11")
	var north := farm.pastures()[0] as Pasture
	var screen := game.pastures_menu
	game.open_pastures(Menus._line(screen, "spray0"))
	check(screen._subtitle.text.ends_with("Frost seeding time: clover broadcast now works in with the freezing and thawing"), screen._subtitle.text)
	check(screen.items[1].text == "Hire North pasture frost seeded with clover: %s" % SaleRingScreen._money(north.seed_cost(true)), screen.items[1].text)
	check(screen.items[0].value == "hired, flown on (or a drone of your own)", screen.items[0].value)
	var texts := QaMenus._texts(screen)
	check(texts.has("Clover") and texts.has("none"), "the card: each pasture's clover")
	check(texts.any(func(t: String): return t.contains("Red clover frost seeded in February or March") and t.contains("$21.30 an acre of seed")),
		"how it's done, and the prices")
	var tall := screen._panel.get_combined_minimum_size().y
	check(tall <= 720.0, "fits 720 high (%d)" % tall)
	var cash := farm.cash
	screen.accept()
	check(screen._subtitle.text == "North pasture frost seeded with red clover, for %s: it'll come up in April, and be a stand by July." % SaleRingScreen._money(
		north.seed_cost(true)), screen._subtitle.text)
	check_near(cash - farm.cash, north.seed_cost(true), 0.01, "paid for")
	check(screen.items[1].text == "North pasture: all frost seeded this winter" and QaMenus._texts(screen).has("seeded, coming up"), "seeded, and coming up")
	cash = farm.cash
	screen.accept()
	check(farm.cash == cash and screen._subtitle.text == "North pasture's all frost seeded this winter.", "not again")
	# How: no drone, then a drone with no spreader.
	screen.open(Menus._line(screen, "how"))
	screen.accept()
	check(screen.items[0].value.begins_with("hired") and screen._subtitle.text.begins_with("A drone of your own"), screen._subtitle.text)
	Drones.add(records, "t25")
	game.open_pastures(Menus._line(screen, "how"))
	check(screen.items[0].value == "hired, flown on (or your drone, with its spreader)", screen.items[0].value)
	screen.accept()
	check(screen.items[0].value.begins_with("hired") and screen._subtitle.text.begins_with("Your drone's spreading system"), screen._subtitle.text)
	farm.set_date("2027-04-22")
	game.open_pastures(Menus._line(screen, "how"))
	screen.accept()
	check(screen.items[0].value == "your drone, patch by patch: just the 2,4-D", "in April, the drone sprays: %s" % screen.items[0].value)
	menus.free()
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)


func test_saved() -> void:
	var farm := Farm.start("2027-02-11", market, 7)
	var north := farm.pastures()[0] as Pasture
	farm.seed_pasture(north)
	north.clover_days = 120
	var back := FarmSave.unpack(bytes_to_var(var_to_bytes(FarmSave.pack(farm))), CattleMarket.new())
	var b := back.pastures()[0] as Pasture
	check_near(b.clover, north.clover, 0.00001, "the clover")
	check(b.clover_days == 120 and b.seeded_on == "2027-02-11", "how old it is, and when it was seeded")
	var old := FarmSave.pack(farm)
	for pen: Dictionary in old.pens:
		for key: String in ["clover", "clover_days", "seeded_on"]:
			(pen.vars as Dictionary).erase(key)
	var from_old := FarmSave.unpack(old, CattleMarket.new())
	check(from_old != null and (from_old.pastures()[0] as Pasture).clover_now() == 0.0 and (from_old.pastures()[0] as Pasture).clover_days == -1,
		"a farm saved before it: none")
