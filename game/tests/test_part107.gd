extends "res://tests/test_case.gd"
## The FAA's Part 107 test in the hangar (docs/BACKLOG.md A20): ASK of its QUESTIONS, PASS of
## them right, $175 a try out of the farm's bank (it can go on the line), passing kept in the
## records.

const DIR := "user://test_part107"


func _records() -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var records := DIR.path_join("records.cfg")
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)
	return records


func _menus(records: String) -> Menus:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(records)
	return menus


func test_the_questions() -> void:
	check(Part107.QUESTIONS.size() >= Part107.ASK * 2, "twice as many as a test asks (%d)" % Part107.QUESTIONS.size())
	var asked := {}
	for q: Array in Part107.QUESTIONS:
		check(q.size() == 5 and q.all(func(s): return s is String and s != ""), "a question, three answers and why: %s" % q[0])
		check(q[1] != q[2] and q[1] != q[3] and q[2] != q[3], "three different answers: %s" % q[0])
		check(not asked.has(q[0]), "asked once: %s" % q[0])
		asked[q[0]] = true
	var quiz := Part107.quiz(5)
	var seen := {}
	for i in quiz.picked:
		seen[i] = true
	check(quiz.picked.size() == Part107.ASK and seen.size() == Part107.ASK and Part107.quiz(5).picked == quiz.picked,
		"%d different questions, the same off a seed" % Part107.ASK)
	check(quiz.question().begins_with("Question 1 of 10: ") and quiz.answers()[quiz.right_one()] == Part107.QUESTIONS[quiz.picked[0]][1],
		quiz.question())
	# 7 of 10 passes (70%), 6 doesn't.
	for wrong in [3, 4]:
		var q := Part107.quiz(wrong)
		for i in Part107.ASK:
			q.answer((q.right_one() + 1) % 3 if i < wrong else q.right_one())
		check(q.done() and q.right == Part107.ASK - wrong and q.passed() == (wrong == 3), "%d right: %s" % [q.right, "passed" if q.passed() else "not"])
	# The BQA quiz is as it was.
	var bqa := Bqa.quiz(3)
	check(bqa.picked.size() == Bqa.ASK and bqa.pass_at == Bqa.PASS and bqa.bank == Bqa.QUESTIONS, "BQA's own")


func test_taken_in_the_hangar() -> void:
	var records := _records()
	var menus := _menus(records)
	var fm := menus.farm_game
	var hg := menus.hangar_game
	menus.open_duster(menus.hub)
	hg.open()
	check(hg.hangar.items[Menus._line(hg.hangar, "part107")].text == "The FAA's Part 107 test, for a drone pilot's certificate: $175 a try",
		hg.hangar.items[Menus._line(hg.hangar, "part107")].text)
	check(hg.take_test().begins_with("Start your farm first") and not hg.test_menu.visible, "no farm: no test")
	fm.farm = Farm.start("2026-12-10", fm.market, 7)
	fm.farm.cash = 100.0
	# On the line: $100 in the bank, the test's $175.
	hg.hangar.open(Menus._line(hg.hangar, "part107"))
	hg.hangar.accept()
	check(hg.test_menu.visible and not hg.hangar.visible, "the test, on the farm's line")
	check(fm.farm.cash == -75.0 and fm.farm.bank.earned.dusting == -175.0 and fm.farm.notes[0].contains("Part 107"),
		"$175 out of the farm (%.0f left)" % fm.farm.cash)
	check(hg.test_menu._subtitle.text.begins_with("Question 1 of 10: "), hg.test_menu._subtitle.text)
	check(hg.test_menu.fits(), "the test fits 720 high (%d)" % hg.test_menu._panel.get_combined_minimum_size().y)
	var quiz := hg._quiz
	# Fail it: 6 right.
	for i in Part107.ASK:
		hg.test_menu.open((quiz.right_one() + (1 if i < 4 else 0)) % 3)
		hg.test_menu.accept()
		if i == 0:
			check(hg.test_menu.visible and hg.test_menu._subtitle.text.begins_with("Question 2 of 10: "), "on to the next")
			check(QaMenus._texts(hg.test_menu).any(func(t: String): return t.begins_with("Not quite: ")), "and why the last was wrong")
			check(hg.test_menu.fits(), "with the why, it fits (%d)" % hg.test_menu._panel.get_combined_minimum_size().y)
	check(hg.hangar.visible and not hg.test_menu.visible and hg.hangar.selected_id() == "part107", "back in the hangar")
	check(hg.hangar._subtitle.text.begins_with("6 of 10 right, and it takes 7: $175 to try again."), hg.hangar._subtitle.text)
	check(Part107.passed_on(records) == "", "not passed")
	# Leave one partway: the fee's spent.
	hg.hangar.accept()
	check(hg.test_menu.visible and fm.farm.cash == -250.0, "again: another $175")
	hg.test_menu.back()
	check(hg.hangar.visible and hg.hangar._subtitle.text == "You left the test: the $175's spent.", hg.hangar._subtitle.text)
	# Pass it.
	hg.hangar.accept()
	quiz = hg._quiz
	for i in Part107.ASK:
		hg.test_menu.open((quiz.right_one() + (1 if i < 3 else 0)) % 3)
		hg.test_menu.accept()
	check(hg.hangar._subtitle.text.begins_with("You passed, 7 of 10: you're a remote pilot."), hg.hangar._subtitle.text)
	check(Part107.passed_on(records) == Challenge.today(), "kept in the records: %s" % Part107.passed_on(records))
	check(String(hg.hangar.items[Menus._line(hg.hangar, "part107")].text).begins_with("Your remote pilot certificate (Part 107): passed "),
		hg.hangar.items[Menus._line(hg.hangar, "part107")].text)
	check(fm.farm.cash == -425.0 and fm.farm.bank.earned.dusting == -525.0, "three tries, $525 (%.0f)" % fm.farm.bank.earned.dusting)
	check(FarmSave.load_farm(FarmSave.path_for(records), CattleMarket.new()).cash == -425.0, "the farm saved")
	hg.hangar.accept()
	check(hg.hangar.visible and not hg.test_menu.visible and hg.hangar._subtitle.text == "You've passed it already: your certificate's good"
		and fm.farm.cash == -425.0, "passed once")
	# Over the line: no lending.
	menus.free()
	Part107.record(records, "")
	menus = _menus(records)
	fm = menus.farm_game
	fm.farm_if_any().cash = -fm.farm.bank.line + 100.0
	check(menus.hangar_game.take_test().ends_with("it'd be over your line") and fm.farm.cash == -fm.farm.bank.line + 100.0, "over the line: no test")
	menus.free()
	check(Part107.passed_on("") == "", "no records (tests): not passed")
