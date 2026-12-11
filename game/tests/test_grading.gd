extends "res://tests/test_case.gd"
## Fat cattle (docs/COLLECTION_PLAN.md §4.4, item 24): the grade and the yield grade, a feeder
## finishing into fat cattle, the farm's news and screens, the packers and BQA, the quiz, and
## the notebook's plans to finish them.

var market := CattleMarket.new()


func _steer(weight: float, days: float, breed := "Angus") -> Bovine:
	var a := Bovine.new()
	a.weight = weight
	a.corn_days = days
	a.breed = breed
	a.marbling = Grading.marbling(breed)
	return a


func test_the_grade() -> void:
	check(is_equal_approx(Grading.choice(Grading.CHOICE_DAYS, 0.0), 0.5), "an average one's even odds at %d days" % Grading.CHOICE_DAYS)
	check(Grading.choice(180.0, 0.0) > Grading.choice(120.0, 0.0) and Grading.choice(60.0, 0.0) < 0.25, "more days on corn, more Choice")
	check(Grading.choice(150.0, Grading.marbling("Angus")) > Grading.choice(150.0, Grading.marbling("Charolais-cross")) + 0.15,
		"Angus grade better than Charolais: %.2f, %.2f" % [Grading.choice(150.0, Grading.marbling("Angus")), Grading.choice(150.0, Grading.marbling("Charolais-cross"))])
	check(Grading.yield_grade(0.0) == 1.0 and is_equal_approx(Grading.yield_grade(200.0), 3.0) and Grading.yield_grade(900.0) == 5.0,
		"yield grade with days on corn, 1 to 5")
	check(Grading.yield_grade(200.0, "heifer") > Grading.yield_grade(200.0), "a heifer fattens sooner")
	check(Grading.grid(0.9, 3.0, 1300.0) > Grading.grid(0.4, 3.0, 1300.0), "Choice brings more than Select")
	check(is_equal_approx(Grading.grid(0.9, 4.0, 1300.0), Grading.grid(0.9, 3.0, 1300.0) - Grading.YIELD_DOCK), "docked over yield grade 3")
	check(Grading.grid(0.9, 3.0, 1650.0) < Grading.grid(0.9, 3.0, 1500.0) and Grading.grid(0.9, 3.0, 1500.0) == Grading.grid(0.9, 3.0, 1300.0),
		"and over %d#" % Grading.HEAVY)
	check(Grading.describe(0.724, 2.91) == "72% Choice, yield grade 2.9", Grading.describe(0.724, 2.91))


func test_a_feeder_finishes() -> void:
	var a := _steer(1149.0, 150.0)
	check(not a.finished() and a.sells_as() == CattleMarket.FEEDER, "a feeder under %d#" % Grading.FAT_FROM.steer)
	a.weight = 1150.0
	check(a.finished() and a.sells_as() == CattleMarket.FAT and a.looks() == Grading.grid(a.choice(), a.yield_grade(), a.weight),
		"fat cattle at %d#, on the packers' grid" % Grading.FAT_FROM.steer)
	check(is_equal_approx(a.worth(market, 100.0), market.value(CattleMarket.FAT, 100.0, a.looks(), a.weight)), "worth a fat steer's price")
	var h := _steer(1050.0, 150.0)
	h.sex = "heifer"
	check(h.finished(), "a heifer at %d#" % Grading.FAT_FROM.heifer)
	var bought := _steer(1300.0, 0.0)
	bought.kind = CattleMarket.FAT
	bought.quality = 0.8
	check(not bought.finished() and bought.sells_as() == CattleMarket.FAT and bought.looks() == 0.8, "fat cattle bought as fat: as they were")
	var b := _steer(600.0, 0.0)
	b.feed("finisher", 100.0)
	b.feed("grower", 101.0)
	b.feed("hay", 102.0)
	check(b.corn_days == 1.0 + Grading.GROWER, "days on corn: the finisher's, half the grower's, none on hay")


func test_their_knack() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var knack := func(breed: String) -> float:
		var lot := Lot.new()
		lot.breed = breed
		lot.weight = 550.0
		var total := 0.0
		for i in 200:
			total += Bovine.from_lot(lot, 300.0, rng).marbling
		return total / 200.0
	var angus: float = knack.call("Angus")
	var char: float = knack.call("Charolais-cross")
	check(absf(angus - Grading.marbling("Angus")) < 0.1 and absf(char - Grading.marbling("Charolais-cross")) < 0.1,
		"the breed's knack, and their own: %.2f, %.2f" % [angus, char])
	var lot := Lot.new()
	var one := RandomNumberGenerator.new()
	one.seed = 9
	var first := Bovine.from_lot(lot, 300.0, one)
	var again := RandomNumberGenerator.new()
	again.seed = 9
	check(Bovine.from_lot(lot, 300.0, again).marbling == first.marbling and one.state == again.state, "the same each time, off what's drawn already")


func test_the_farm_finishes_them() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var pen := farm.pens[0]
	pen.ration = "finisher"
	for a: Bovine in pen.cattle:
		a.weight = 1140.0
		a.corn_days = 120.0
	farm.week()
	var said := farm.notes.filter(func(n: String): return n.begins_with("Pen 1's finished"))
	check(said.size() == 1 and said[0].contains("% Choice") and said[0].ends_with("who want you BQA certified (Feed and care)."), "%s" % [farm.notes])
	farm.week()
	check(not farm.notes.any(func(n: String): return n.begins_with("Pen 1's finished")), "said once")
	var texts := QaMenus._texts(FarmCards.farm_card(farm, market))
	check(texts.any(func(t: String): return t.begins_with("Fat: ") and t.ends_with("% Choice")), "the farm screen: %s" % [texts])
	pen.sell = "one"
	var lots := farm.consign(market)
	check(lots.size() == 1 and lots[0].kind == CattleMarket.FAT and not lots[0].bqa and lots[0].describe().contains("fat Angus steers"),
		"to the sale as fat cattle: %s" % lots[0].describe())
	check(is_equal_approx(lots[0].choice, pen.grades().x) and lots[0].yield_grade > 2.0, "graded: %s" % Grading.describe(lots[0].choice, lots[0].yield_grade))
	check(SaleRingScreen._grid_text(lots[0]).contains("You're not BQA certified"), SaleRingScreen._grid_text(lots[0]))
	farm.bqa = farm.date
	check(farm.consign(market)[0].bqa and not SaleRingScreen._grid_text(farm.consign(market)[0]).contains("BQA"), "certified: the packers bid")
	for a: Bovine in pen.cattle:
		a.corn_days = 330.0
	farm.week()
	check(farm.notes.any(func(n: String): return n.begins_with("Pen 1's past finished")), "kept too long: %s" % [farm.notes])
	pen.cattle.clear()
	farm.week()
	check(not pen.fat_said and not pen.over_said, "an empty pen starts over")


func test_the_packers_and_bqa() -> void:
	var lot := Lot.new()
	lot.kind = CattleMarket.FAT
	lot.weight = 1350.0
	lot.head = 20
	var doug: Regular = Regular.cast().filter(func(r: Regular): return r.packer)[0]
	var online: Regular = Regular.cast().filter(func(r: Regular): return r.name == "Online")[0]
	check(doug.wants(lot) and lot.care_price() == 1.0, "the packer buyer, on BQA cattle")
	lot.bqa = false
	check(not doug.wants(lot) and online.wants(lot) and lot.care_price() == Grading.NO_BQA, "without BQA: no packers, and less from the rest")
	var feeder := Lot.new()
	feeder.bqa = false
	check(feeder.care_price() == Health.price(feeder.kind, feeder.vacc, feeder.weaned, feeder.sources, feeder.weight), "feeders don't need it")
	check(Bqa.until("2026-12-10") == "2029-12-10" and Bqa.current("2026-12-10", "2029-12-03") and not Bqa.current("2026-12-10", "2029-12-10")
		and not Bqa.current("", "2026-12-10") and Bqa.until_text("2026-12-10") == "December 2029", "good for %d years" % Bqa.YEARS)


func test_the_quiz() -> void:
	var quiz := Bqa.quiz(3)
	var seen := {}
	for i: int in quiz.picked:
		seen[i] = true
	check(quiz.picked.size() == Bqa.ASK and seen.size() == Bqa.ASK and Bqa.quiz(3).picked == quiz.picked, "%d questions, the same off a seed" % Bqa.ASK)
	check(Bqa.QUESTIONS.all(func(q: Array): return q.size() == 5), "each with its answers and why")
	var answers := quiz.answers()
	check(answers.size() == 3 and answers[quiz.right_one()] == Bqa.QUESTIONS[quiz.picked[0]][1] and quiz.question().begins_with("Question 1 of 5: "),
		quiz.question())
	check(not quiz.answer((quiz.right_one() + 1) % 3) and quiz.said.begins_with("Not quite: ") and quiz.at == 1, quiz.said)
	while not quiz.done():
		check(quiz.answer(quiz.right_one()) and quiz.said.begins_with("Right: "), quiz.said)
	check(quiz.right == 4 and quiz.passed(), "4 of 5 passes")
	var poor := Bqa.quiz(4)
	for i in Bqa.ASK:
		poor.answer((poor.right_one() + 1) % 3 if i < 2 else poor.right_one())
	check(poor.done() and poor.right == 3 and not poor.passed(), "3 doesn't")
	var orders := {}
	for s in 20:
		orders[Bqa.quiz(s).right_one()] = true
	check(orders.size() == 3, "the right answer's anywhere")


func test_the_quiz_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.open_farm()
	var farm := menus.farm_game.farm
	menus.farm_game._on_farm("rations")
	var rations := menus.farm_game.rations_menu
	check(rations.items[Menus._line(rations, "bqa")].text == "Beef Quality Assurance:   take the quiz", rations.items[Menus._line(rations, "bqa")].text)
	rations.open(Menus._line(rations, "bqa"))
	rations.accept()
	check(menus.farm_game.bqa_menu.visible and not rations.visible and menus.farm_game.bqa_menu._subtitle.text.begins_with("Question 1 of 5"), menus.farm_game.bqa_menu._subtitle.text)
	menus.farm_game.bqa_menu.back()
	check(rations.visible and farm.bqa == "", "Esc: back, not certified")
	rations.accept()
	for i in Bqa.ASK:
		var quiz: Bqa = menus.farm_game._quiz
		menus.farm_game.bqa_menu.open((quiz.right_one() + (1 if i == 0 else 0)) % 3)
		menus.farm_game.bqa_menu.accept()
		if i == 0:
			check(QaMenus._texts(menus.farm_game.bqa_menu).any(func(t: String): return t.begins_with("Not quite: ")), "a wrong one: why")
	check(rations.visible and farm.bqa == farm.date and rations._subtitle.text.begins_with("You passed, 4 of 5: BQA certified through %s."
		% Bqa.until_text(farm.date)),
		rations._subtitle.text)
	check(rations.items[Menus._line(rations, "bqa")].text.begins_with("Beef Quality Assurance:   certified through"), "certified")
	var back := FarmSave.unpack(bytes_to_var(var_to_bytes(FarmSave.pack(farm))), CattleMarket.new())
	check(back.bqa == farm.bqa and back.pens[0].cattle[0].marbling == farm.pens[0].cattle[0].marbling, "saved")
	menus.free()


func test_the_notebook_finishes_them() -> void:
	var lot := Lot.new()
	lot.head = 20
	lot.weight = 650.0
	lot.sex = "bull"
	var p := Notebook._finish(lot, market, 344.0, "steer")
	check(p.ok and p.ration == "finisher" and p.sell_weight == Grading.FAT_FROM.steer + Grading.FINISH and p.choice > 0.5, "on to fat cattle: %s" % [p])
	check(is_equal_approx(p.sell_price, market.price(CattleMarket.FAT, p.sell_day, Grading.grid(p.choice, Grading.yield_grade(p.days), p.sell_weight), p.sell_weight)),
		"at the packers' grid")
	lot.weight = 200.0
	check(Notebook._finish(lot, market, 344.0, "steer").is_empty(), "not calves that'd take more than %d days" % Notebook.FINISH_DAYS)
	lot.weight = 650.0
	var dear := CattleMarket.new()
	dear.factors = {CattleMarket.FAT: 1.3}
	var plan := Notebook.plan(lot, dear, 344.0, 0.5, Growth.FEEDING)
	check(plan.has("choice") and not Notebook.plan(lot, market, 344.0, 0.5, Growth.FEEDING).has("choice"),
		"with fat cattle dear, the notebook's best plan finishes them")
	check(not Notebook.plan(lot, dear, 344.0, 0.5).has("choice"), "not buying for an order")
