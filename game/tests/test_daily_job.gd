extends "res://tests/test_case.gd"
## The daily crop dusting job (docs/BACKLOG.md A14): the same field and wind for everyone that
## day (Flight.daily_job), Crop dusting's start screen with it, its job card (onto the day's
## leaderboard, your name asked the first time), and the records keeping your best of them.

const PATH := "user://test_daily_job_records.cfg"


func _order(title := "Test's west 20") -> WorkOrder:
	var o := WorkOrder.new(Rect2(0, 0, 100, 200), Fields.SOYBEANS, title)
	o.on_field = 1.0
	o.wet = o.cols * o.rows
	return o


func _menus() -> Menus:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	return menus


func test_the_days_job() -> void:
	check(Flight.daily_job("2026-12-10") == Flight.daily_job("2026-12-10"), "the same all day")
	var jobs := {}
	for d in 30:
		var day := "2026-07-%02d" % (d + 1)
		var n := Flight.daily_job(day)
		check(n >= 1000, "clear of the free jobs (%s: %d)" % [day, n])
		jobs[n] = true
	check(jobs.size() == 30, "a different one each day")
	# Its field, round the Kalona airpark (as test_work_order's jobs).
	var hw22 := RouteData.load_from(Routes.dir("highway22"))
	var fields := Fields.new(hw22)
	var park := {"a": Vector3(3164, hw22.terrain.height_at(3164, -2080), -2080), "b": Vector3(3164, hw22.terrain.height_at(3164, -1560), -1560)}
	var rects := {}
	for d in 30:
		var day := "2026-07-%02d" % (d + 1)
		var o := WorkOrder.pick(hw22, fields, park, Flight.daily_job(day))
		check(o != null and o.crop in [Fields.CORN, Fields.SOYBEANS], "%s: %s" % [day, o.title if o != null else "none"])
		if o != null:
			rects[o.rect] = true
			check(WorkOrder.pick(hw22, fields, park, Flight.daily_job(day)).title == o.title, "the same for everyone")
	check(rects.size() >= 8, "different fields from day to day (%d in 30 days)" % rects.size())


func test_the_start_screen() -> void:
	var menus := _menus()
	var today := Challenge.today()
	menus.open_duster(menus.hub)
	var title := menus.duster_title
	var text := _texts(title)
	check(title.visible and text.contains("Today's job, %s: wind %s" % [Challenge.describe_date(today), Wind.describe(Wind.for_day(today))]),
		"today's job: its day and wind")
	check(text.contains("The same field and wind for everyone today") and not text.contains("TEN BEST"), "no leaderboard here: no board")
	check(not text.contains("Your best today"), "not flown yet today")
	var board := {"game": Leaderboard.DUSTER_DAILY, "ok": true, "scores": [{"name": "Ace", "score": 610}, {"name": "Bo", "score": -940}]}
	title.set_body(Menus.duster_card(today, board, 515.0))
	text = _texts(title)
	check(text.contains("TODAY'S TEN BEST") and text.contains("Ace") and text.contains("Bo"), "the day's ten best")
	check(text.contains("Your best today: $515"), "and your best today")
	var ten := []
	for i in 10:
		ten.append({"name": "Pilot %d" % i, "score": 900 - i * 70})
	title.set_body(Menus.duster_card(today, {"game": Leaderboard.DUSTER_DAILY, "ok": true, "scores": ten}, 515.0, {"hopper": true, "boom": true}))
	title.set_subtitle("Drone jobs need a drone: the hangar sells one, once you've passed Part 107")
	check(title.fits(), "with all five lines, a full board, the kit, your best and a line under the title, it fits 720 high (%d)"
		% title._panel.get_combined_minimum_size().y)
	title.set_body(Menus.duster_card(today, {"game": Leaderboard.DUSTER_DAILY, "ok": true, "scores": []}, NAN))
	check(_texts(title).contains("No jobs flown yet today"), "none yet: be the first")
	menus._on_jobs_fetched(today, {"game": Leaderboard.BARN_DAILY, "ok": true, "scores": [{"name": "Sale", "score": 9000}]})
	check(not _texts(title).contains("Sale"), "the daily sale's board stays off it")
	menus.free()


func test_the_job_card() -> void:
	var menus := _menus()
	var day := Challenge.today()
	menus.open_job_card(_order(), false, "", day)
	var card := menus.job_card
	check(card._title.text == "TODAY'S JOB DONE" and card.items[Menus._line(card, "next")].text == "Free jobs", "today's job: its card, Free jobs next")
	check(menus.job_leader == "", "no leaderboard here: nothing sent")
	menus.open_job_card(_order(), false)
	check(card._title.text == "JOB DONE" and card.items[Menus._line(card, "next")].text == "Take the next job", "a free job's as it was")
	# With a leaderboard (not reached: nothing's sent), and no name yet: asked for one.
	var url := Leaderboard.base_url
	var name := Settings.player_name
	Leaderboard.base_url = "http://127.0.0.1:1"
	Settings.player_name = ""
	menus.open_job_card(_order(), false, "", day)
	check(menus.job_leader.begins_with("Your name for today's board") and menus._job_name != null and menus._job_name.is_inside_tree(),
		"no name yet: a box for it on the card")
	check(menus._job_pending.game == Leaderboard.DUSTER_DAILY and menus._job_pending.challenge == day
		and menus._job_pending.score == roundi(_order().pay().total), "today's job's pay, ready for the day's board: %s" % menus._job_pending)
	# Enter in the box: the name (none, here) and not the card's Free jobs as well.
	var chosen := []
	card.chosen.connect(func(id: String): chosen.append(id))
	menus._job_name.grab_focus()
	menus._job_name.text = "  "
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	menus.get_viewport().push_input(enter)
	enter = enter.duplicate()
	enter.pressed = false
	menus.get_viewport().push_input(enter)
	check(menus.job_leader == "Not posted: no name" and menus._job_pending.is_empty() and Settings.player_name == "", "none typed: not posted")
	check(chosen.is_empty() and card.visible, "Enter went to the box, not the card's lines (%s)" % [chosen])
	Leaderboard.base_url = url
	Settings.player_name = name
	# Where it placed.
	menus._job_pending = {"game": Leaderboard.DUSTER_DAILY}
	menus._on_job_posted({"game": Leaderboard.BARN_DAILY, "ok": true, "reached": true, "rank": 1, "ever_rank": 1})
	check(not menus._job_pending.is_empty(), "the daily sale's answer isn't the job's")
	menus._on_job_posted({"game": Leaderboard.DUSTER_DAILY, "ok": true, "reached": true, "rank": 2, "ever_rank": 0})
	check(menus.job_leader == "2nd today!" and _texts(card).contains("2nd today!"), "on the card: %s" % menus.job_leader)
	menus.job_card.close()
	menus.free()


func test_the_records() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var day := "2026-12-10"
	check(is_nan(DusterRecords.best_on(PATH, day)), "nothing flown")
	DusterRecords.add_job(PATH, _order())
	check(is_nan(DusterRecords.best_on(PATH, day)) and not DusterRecords.describe(PATH).contains("daily"), "a free job isn't a daily one")
	var o := _order("Daily's west 20")
	DusterRecords.add_job(PATH, o, day)
	var pay: float = o.pay().total
	check(is_equal_approx(DusterRecords.best_on(PATH, day), pay), "your best today: %s" % DusterRecords.best_on(PATH, day))
	var worse := _order("Daily's west 20")
	worse.crashes = 1
	DusterRecords.add_job(PATH, worse, day)
	check(is_equal_approx(DusterRecords.best_on(PATH, day), pay), "a worse go at it doesn't change it")
	var r := DusterRecords.read(PATH)
	check(r.dailies == 2 and is_equal_approx(r.best_daily_pay, pay) and r.best_daily_day == day, "kept: %s" % r)
	DusterRecords.add_job(PATH, worse, "2026-12-11")
	check(is_equal_approx(DusterRecords.best_on(PATH, "2026-12-11"), worse.pay().total) and is_nan(DusterRecords.best_on(PATH, day)),
		"a new day: its own best (%s, %s; was %s)" % [DusterRecords.best_on(PATH, "2026-12-11"), worse.pay().total, DusterRecords.best_on(PATH, day)])
	check(DusterRecords.read(PATH).best_daily_day == day, "the best of them all stays")
	check(DusterRecords.describe(PATH).contains("Best daily job: %s (%s), of 3" % [DusterRecords.money(pay), Challenge.describe_date(day)]),
		DusterRecords.describe(PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## The records screen with everything on it (the barn's best day, your farm, the duster's
## daily jobs) still fits 720 high.
func test_the_records_fit() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	DusterRecords.add_job(PATH, _order("Kesselring's east 20"), "2026-12-10")
	var menus := _menus()
	menus.records_path = PATH
	menus.open_records(menus.hub)
	menus.barn_records.text = "Best day: +$5,100 (Thursday, December 10)\n12 sales, 412 head bought" \
		+ "\nYour farm: 14 weeks since Thursday, December 10, worth $63,200 (your best, $71,000)"
	var text := _texts(menus.records)
	check(text.contains("Best daily job: "), "the daily jobs on it")
	var tall := menus.records._panel.get_combined_minimum_size().y
	check(tall <= 720.0, "fits 720 high (%d)" % tall)
	menus.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func _texts(node: Node) -> String:
	var out := ""
	for child in node.get_children():
		if child is Label:
			out += (child as Label).text + "\n"
		out += _texts(child)
	return out
