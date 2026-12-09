extends "res://tests/test_case.gd"
## Your money (docs/COLLECTION_PLAN.md §4.4, item 21): the operating loan and its line, the
## week's interest, the yearly review with the banker, going over the line and the banker
## calling, the barn's fees and the trucking, the notebook counting them, and the screens.

var market := CattleMarket.new()


func test_the_line() -> void:
	check(Bank.line_for(50000.0) == 150000.0, "three times what you're worth")
	check(Bank.line_for(51234.0) == 150000.0 and Bank.line_for(52000.0) == 155000.0, "in steps of $5,000")
	check(Bank.line_for(0.0) == 0.0 and Bank.line_for(-10000.0) == 0.0, "nothing on nothing")
	check(Bank.line_for(1000000.0) == Bank.MOST, "up to $%d" % Bank.MOST)
	var bank := Bank.opened(Farm.CASH)
	check(bank.line == 150000.0 and bank.worth_then == Farm.CASH and bank.reviewed == "", "opened on your own money")


func test_interest() -> void:
	var bank := Bank.opened(40000.0)  # (a $120,000 line)
	check(bank.charge(10000.0) == 0.0, "none in the bank's favor, with money of your own")
	check(is_equal_approx(bank.charge(-50000.0), 50000.0 * Bank.RATE * 7.0 / 365.0), "on the loan: $%.2f a week" % bank.last_interest)
	var over := bank.charge(-130000.0)
	check(is_equal_approx(over, (130000.0 * Bank.RATE + 10000.0 * Bank.PENALTY) * 7.0 / 365.0) and bank.over(-130000.0) == 10000.0,
		"and more on what's over the line")
	check(is_equal_approx(bank.interest, 50000.0 * Bank.RATE * 7.0 / 365.0 + over), "kept for the year: $%.2f" % bank.interest)
	check(Bank.loan(-5.0) == 5.0 and Bank.loan(5.0) == 0.0, "the loan's what's under zero")


func test_the_review_dates() -> void:
	check(Bank.review_on("2027-02-04") and not Bank.review_on("2027-02-11") and not Bank.review_on("2027-01-28"),
		"the first Thursday in February")
	check(Bank.next_review("2026-12-10") == "2027-02-04" and Bank.next_review("2027-02-04") == "2028-02-03", "and the next one")


func test_the_yearly_review() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	check(farm.notes.any(func(n: String): return n.contains("lent you a line of $150,000")), "a line to start: %s" % [farm.notes])
	while farm.date != "2027-01-28":
		farm.week()
		check(not farm.notes[0].begins_with("Your yearly review"), "no review before February (%s)" % farm.date)
	var interest := farm.bank.interest
	check(interest > 0.0, "interest on the loan since the start: $%.0f" % interest)
	farm.week()
	var worth := farm.net_worth()
	check(farm.date == "2027-02-04" and farm.bank.reviewed == farm.date and farm.notes[0].begins_with("Your yearly review with Roger"),
		farm.notes[0])
	check(is_equal_approx(farm.bank.worth_then, worth) and farm.bank.line == Bank.line_for(worth), "a line on what you're worth: %s" % farm.notes[0])
	check(farm.bank.interest == 0.0 and farm.bank.fees.is_empty(), "the year started over")
	var bank := Bank.opened(100000.0)
	var said := bank.review(150000.0, "2027-02-04")
	check(said.contains("up $50,000 on the year") and said.ends_with("He's raised your line to $450,000."), said)
	said = bank.review(150000.0, "2028-02-03")
	check(said.ends_with("He's kept your line at $450,000."), said)
	said = bank.review(90000.0, "2029-02-01")
	check(said.contains("down $60,000 on the year") and said.ends_with("He's cut your line to $270,000."), said)


func test_over_the_line() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.cash = -farm.bank.line - 10000.0
	farm.week()
	check(farm.bank.over_weeks == 1 and farm.notes[0].begins_with("Roger at the bank called: you're $1") and not farm.bank.calling(),
		farm.notes[0])
	check(farm.spendable() < 0.0, "nothing to spend")
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	ring.open("", farm)
	ring.skip_ahead()
	check(not ring.can_afford() and ring._over.text == "You're over your line: the bank won't let you buy.", ring._over.text)
	ring.free()
	for i in Bank.CALL_WEEKS - 1:
		farm.week()
	check(farm.bank.calling() and farm.notes[0].begins_with("Roger's sending everything you've got to Thursday's sale"), farm.notes[0])
	check(farm.pens.all(func(p: Pen): return p.cattle.is_empty() or p.sell == "one") and farm.floor_share == 0.0 and farm.selling() == farm.head(),
		"every head marked to sell, with no floor")
	farm.cash = 0.0
	farm.week()
	check(farm.bank.over_weeks == 0 and not farm.bank.calling(), "back under: he's off your back")


func test_the_loan_called() -> void:
	var farm := Farm.start("2027-01-28", market, 7)
	farm.cash = -1000000.0
	farm.week()
	check(farm.bank.line == 0.0 and farm.notes[0].contains("he's calling the loan") and farm.bank.calling(), "worth less than nothing: %s" % [farm.notes])
	check(farm.selling() == farm.head(), "everything to the sale")


func test_the_fees() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	check(farm.bank.fees.trucking == Farm.TRUCKING * Farm.START[0], "your calves trucked home")
	check(Farm.selling_fees() == Farm.YARDAGE + Notebook.CHECKOFF + Farm.TRUCKING, "selling: the yardage, the checkoff, the trucking")
	var lot := Lot.new()
	lot.head = 10
	lot.weight = 500.0
	check(is_equal_approx(farm.cost_home(lot, 300.0), 15000.0 + 10.0 * (Farm.TRUCKING + Health.PROCESS)), "what they'd cost you home")
	farm.process = false
	check(is_equal_approx(farm.cost_home(lot, 300.0), 15000.0 + 10.0 * Farm.TRUCKING), "without the shots")
	var into := farm.pens[0].into() / farm.pens[0].cattle.size()
	farm.pens[0].sell = "one"
	var mine: Lot = farm.consign(market)[0]
	var even := SaleRingScreen.break_even(mine) * mine.weight / 100.0
	check(is_equal_approx(even * (1.0 - Notebook.COMMISSION) - Farm.selling_fees(), into), "your own break even after it all")


func test_the_notebook_counts_them() -> void:
	var lot := Lot.new()
	lot.head = 20
	lot.weight = 500.0
	lot.sex = "steer"
	var feedlot := Notebook._priced(lot, market, 344.0, 200.0, 80.0, 180.0, 0.5, "steer")
	var farm := Notebook._priced(lot, market, 344.0, 200.0, 80.0, 180.0, 0.5, "steer", true)
	check(is_equal_approx(feedlot.net - farm.net, 2.0 * Farm.TRUCKING + Farm.YARDAGE), "the trucking both ways and the yardage, on your farm")
	var plan := Notebook.plan(lot, market, 344.0, 0.5, Growth.FEEDING)
	check(plan.ok and plan.has("ration"), "your rations' plan")


func test_the_bank_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "farm"))
	menus.farm_game.farm_title.accept()
	var farm := menus.farm_game.farm
	check(menus.farm_game.farm_menu._subtitle.text.contains(farm.money_text()) and farm.money_text().ends_with("on the loan"), menus.farm_game.farm_menu._subtitle.text)
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "bank"))
	menus.farm_game.farm_menu.accept()
	var texts := QaMenus._texts(menus.farm_game.bank_menu)
	check(menus.farm_game.bank_menu.visible and texts.has("On the operating loan") and texts.has("Your line") and texts.has("Trucking"), "%s" % [texts])
	check(menus.farm_game.bank_menu._subtitle.text.contains("Roger") and menus.farm_game.bank_menu._subtitle.text.contains("Thursday, February"),
		menus.farm_game.bank_menu._subtitle.text)
	menus.farm_game.bank_menu.accept()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm_menu.selected_id() == "bank", "Done: back to the farm")
	farm.bank.over_weeks = Bank.CALL_WEEKS
	farm.sell_out()
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "week"))
	var date := farm.date
	menus.farm_game.farm_menu.accept()
	check(farm.date == date and menus.farm_game.farm_menu._subtitle.text.begins_with("Roger's sending your cattle"), "not past the sale: %s" % menus.farm_game.farm_menu._subtitle.text)
	menus.farm_game._on_sell("pen0", 1)
	check(farm.pens[0].sell == "one" and menus.farm_game.sell_menu._subtitle.text.contains("not up to you"), "and not up to you")
	menus.free()
