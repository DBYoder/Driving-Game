extends "res://tests/test_case.gd"
## Time in the crop duster's score (docs/BACKLOG.md A17): a job's par time (WorkOrder.par: the
## field's size and how far it is), the pay for beating it, on the gauges and the job card.

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _order(field := Rect2(0, 0, 185, 386), strip := Vector2(0, -800)) -> WorkOrder:
	var o := WorkOrder.new(field, Fields.CORN, "Test's west 20")
	o.strip = strip
	return o


func _done(o: WorkOrder, elapsed: float) -> WorkOrder:
	o.on_field = 1.0
	o.wet = o.cols * o.rows
	o.elapsed = elapsed
	return o


func test_the_par() -> void:
	var o := _order()
	var par := o.par()
	check(par > 9.0 * 60.0 and par < 15.0 * 60.0, "a 20-acre field 900 m out: a par of %s" % WorkOrder.clock(par))
	var far := _order(Rect2(0, 0, 185, 386), Vector2(0, -2500))
	check(far.par() > par + 60.0, "further out, more time (%s)" % WorkOrder.clock(far.par()))
	var big := _order(Rect2(0, 0, 370, 386))
	check(big.par() > par * 1.6, "twice the field, nearly twice the time (%s)" % WorkOrder.clock(big.par()))
	var here := WorkOrder.new(Rect2(0, 0, 185, 386), Fields.CORN)
	check(here.par() < par, "no strip known: as if it's next to the field (%s)" % WorkOrder.clock(here.par()))
	# The real jobs out of the Kalona airpark.
	var fields := Fields.new(hw22)
	var park := {"a": Vector3(3164, 0, -2080), "b": Vector3(3164, 0, -1560)}
	var pars := []
	for job in 8:
		var j := WorkOrder.pick(hw22, fields, park, job)
		check(j.strip == Vector2(3164, -1820), "flown from the strip's middle")
		pars.append(j.par())
		check(j.par() > 7.0 * 60.0 and j.par() < 18.0 * 60.0, "%s: a par of %s" % [j.title, WorkOrder.clock(j.par())])
	check(pars.max() > pars.min() + 30.0, "longer for the fields further out (%s to %s)" % [WorkOrder.clock(pars.min()), WorkOrder.clock(pars.max())])


func test_quick_pays_more() -> void:
	var par := _order().par()
	var quick := _done(_order(), par * 0.8).pay()
	var slow := _done(_order(), par * 1.5).pay()
	var slowest := _done(_order(), par * 2.5).pay()
	check(quick.time == WorkOrder.TIME_BONUS, "done in the par: $%d for the time" % quick.time)
	check(slow.time == WorkOrder.TIME_BONUS / 2.0, "half again over it: half ($%d)" % slow.time)
	check(slowest.time == 0.0, "past twice it: nothing")
	check(quick.total - slow.total == WorkOrder.TIME_BONUS / 2.0, "the quick job pays more: $%d against $%d" % [quick.total, slow.total])
	var unfinished := _order()
	unfinished.elapsed = 60.0
	check(unfinished.time_pay() == 0.0 and unfinished.pay().time == 0.0, "nothing for the time till it's done")
	check(WorkOrder.clock(400.0) == "6:40" and WorkOrder.clock(59.9) == "0:59", "the clock")


func test_on_the_gauges_and_the_card() -> void:
	var o := _order()
	var plane := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(plane)
	var hud := FlightHud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	hud.setup(plane)
	hud.visible = true
	hud.order = o
	o.elapsed = 192.0
	hud._process(0.1)
	check(hud._job.text.contains("Time: 3:12 of " + WorkOrder.clock(o.par())), "the gauges keep the time against the par: %s" % hud._job.text.get_slice("\n", 2))
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	_done(o, 400.0)
	menus.open_job_card(o, false)
	var text := _texts(menus.job_card)
	check(text.contains("Done in 6:40, par " + WorkOrder.clock(o.par())) and text.contains(DusterRecords.money(WorkOrder.TIME_BONUS)),
		"the job card: done in 6:40 and the time's pay")
	check(text.contains(DusterRecords.money(o.pay().total)), "in the pay")
	menus.job_card.close()
	menus.open_duster(menus.hub)
	check(_texts(menus.duster_title).contains("beating the par time"), "Crop dusting's screen says the time counts")
	menus.free()
	hud.free()
	plane.free()


## The job card with every line it can have (every complaint, crashes, under the wires, the
## time, the pay held for a farm, today's job asking for a name) still fits 720 high.
func test_the_job_card_fits() -> void:
	var o := _done(_order(), 400.0)
	o.onto = {"creek": 0.1, "yard": 0.1, "pasture": 0.1}
	o.buzzed = WorkOrder.BUZZED
	o.crashes = 2
	o.under = {1: true, 2: true, 3: true}
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	var url := Leaderboard.base_url
	var name := Settings.player_name
	Leaderboard.base_url = "http://127.0.0.1:1"
	Settings.player_name = ""
	menus.open_job_card(o, true, "Held for your farm: $1,234", Challenge.today())
	Leaderboard.base_url = url
	Settings.player_name = name
	check(o.complaints().size() == 4 and _texts(menus.job_card).contains("Done in 6:40"), "every line on it")
	var tall := menus.job_card._panel.get_combined_minimum_size().y
	check(tall <= 720.0, "fits 720 high (%d)" % tall)
	menus.free()


func _texts(node: Node) -> String:
	var out := ""
	if node is Label:
		out += (node as Label).text + "\n"
	for c: Node in node.get_children():
		out += _texts(c)
	return out
