extends "res://tests/test_case.gd"
## The crop duster's kit, bought by the farm (docs/BACKLOG.md A18): a bigger hopper and a wider
## boom in the hangar (A19: once, with the money in the farm's bank), kept in the records; free
## jobs flown with them, the daily job with the stock plane.

const DIR := "user://test_duster_kit"
const DT := 1.0 / 60.0

var hw22 := RouteData.load_from(Routes.dir("highway22"))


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


func _line(menu: Menu, id: String) -> String:
	return String(menu.items[Menus._line(menu, id)].text)


func test_bought_in_the_hangar() -> void:
	var records := _records()
	var menus := _menus(records)
	var fm := menus.farm_game
	menus.open_duster(menus.hub)
	menus.duster_title.open(Menus._line(menus.duster_title, "hangar"))
	menus.duster_title.accept()
	var hangar := menus.hangar_game.hangar
	check(hangar.visible and not menus.duster_title.visible and hangar.selected_id() == "hopper", "Crop dusting's hangar, on the first part")
	check(hangar._subtitle.text == "No farm yet: the hangar's paid from your farm's bank", hangar._subtitle.text)
	hangar.accept()
	check(hangar._subtitle.text.begins_with("Start your farm first") and DusterKit.owned(records).is_empty(), "no farm: nothing bought")
	fm.farm = Farm.start("2026-12-10", fm.market, 7)
	fm.farm.cash = 5000.0
	menus.hangar_game.open()
	check(hangar._subtitle.text == "Paid from your farm: $5,000 in the bank  ·  its line: $150,000 left", hangar._subtitle.text)
	check(_line(hangar, "hopper") == "A bigger hopper for the crop duster (200 gallons, not 150): $6,000"
		and _line(hangar, "boom") == "A wider boom for the crop duster (a 22 m swath, not 18): $4,000", "the plane's kit for sale: %s" % _line(hangar, "hopper"))
	# Not enough in the bank.
	hangar.accept()
	check(hangar._subtitle.text == "Not enough in the bank: it's $6,000, and you've $5,000" and fm.farm.cash == 5000.0
		and DusterKit.owned(records).is_empty(), "$5,000 in the bank: not bought (%s)" % hangar._subtitle.text)
	fm.farm.cash = -20000.0
	check(menus.hangar_game.buy_part("boom").begins_with("Not enough") and DusterKit.owned(records).is_empty(), "nor on the loan")
	# Enough.
	fm.farm.cash = 12000.0
	hangar.open(Menus._line(hangar, "hopper"))
	hangar.accept()
	check(hangar.visible and hangar._subtitle.text == "Bought the crop duster a bigger hopper: it flies with it on free jobs", hangar._subtitle.text)
	check(fm.farm.cash == 6000.0 and fm.farm.bank.earned.dusting == -6000.0, "out of the bank, against the year's dusting: %s" % fm.farm.bank.earned)
	check(fm.farm.notes[0].contains("a bigger hopper for the crop duster"), fm.farm.notes[0])
	check(DusterKit.owned(records) == {"hopper": true}, "kept in the records")
	check(_line(hangar, "hopper") == "A bigger hopper for the crop duster: bought", _line(hangar, "hopper"))
	check(FarmSave.load_farm(FarmSave.path_for(records), CattleMarket.new()).cash == 6000.0, "and the farm saved")
	check(menus.hangar_game.buy_part("hopper") == "The crop duster's got a bigger hopper already" and fm.farm.cash == 6000.0, "bought once")
	check(menus.hangar_game.buy_part("boom").begins_with("Bought") and fm.farm.cash == 2000.0
		and DusterKit.owned(records) == {"hopper": true, "boom": true}, "and the boom: $%d left" % fm.farm.cash)
	check(DusterKit.describe(DusterKit.owned(records)) == "a bigger hopper and a wider boom", "both")
	# Back to Crop dusting's screen, which says so.
	hangar.back()
	check(menus.duster_title.visible and not hangar.visible and menus.duster_title.selected_id() == "hangar", "Esc: back to Crop dusting, on the hangar")
	check(_texts(menus.duster_title).contains("Free jobs fly with a bigger hopper and a wider boom from your farm"), "Crop dusting says so")
	menus.hangar_game.open()
	check(hangar.selected_id() == "part107", "again: on what's not yours yet (the Part 107 test)")
	check(hangar.fits(), "the hangar fits 720 high (%d)" % hangar._panel.get_combined_minimum_size().y)
	hangar.open(Menus._line(hangar, "done"))
	hangar.accept()
	check(menus.duster_title.visible and not hangar.visible, "Done: back to Crop dusting")
	menus.duster_title.open(Menus._line(menus.duster_title, "back"))
	menus.duster_title.accept()
	check(menus.hub.visible and menus.hub.selected_id() == "duster", "and Back to Kalona from there still goes to the hub")
	# The farm's bank shows what the hangar's taken.
	fm.open_farm()
	fm._on_farm("bank")
	check(QaMenus._texts(fm.bank_menu).has("−$10,000"), "the bank's card with it off the year's dusting pay")
	fm.bank_menu.close()
	menus.free()
	check(DusterKit.owned("").is_empty(), "no records (tests): none")


func _texts(node: Node) -> String:
	return "\n".join(QaMenus._texts(node))


func test_the_plane_with_it() -> void:
	var stock := CropDuster.new()
	var kitted := CropDuster.new()
	for p: CropDuster in [stock, kitted]:
		(Engine.get_main_loop() as SceneTree).root.add_child(p)
		p.ground_height = func(_p: Vector3) -> float: return 0.0
		p.collide = false
	kitted.fit({"hopper": true, "boom": true})
	check(kitted.mass() == stock.mass() + CropDuster.HOPPER_KG / 3.0, "a third more in a full hopper (%.0f kg)" % kitted.mass())
	check(kitted.swath == DusterKit.SWATH and stock.swath == WorkOrder.SWATH, "a wider swath")
	for p: CropDuster in [stock, kitted]:
		p.place_in_air(Vector3(0, 60, 0), Vector3.FORWARD, 45.0)
		p.throttle = 0.9
		p.spray = true
	for i in int(CropDuster.SPRAY_SECONDS / DT) + 10:
		stock.step(DT)
		kitted.step(DT)
	check(stock.hopper == 0.0 and kitted.hopper > 0.2, "the stock one's dry when the bigger one's a quarter full (%.2f)" % kitted.hopper)
	check(kitted.loads() == DusterKit.HOPPER, "a third more to a load")
	kitted.fit({})
	check(kitted.swath == WorkOrder.SWATH and kitted.spray_seconds == CropDuster.SPRAY_SECONDS, "fitted back to the stock plane")
	stock.free()
	kitted.free()


func test_free_jobs_with_it_the_daily_stock() -> void:
	var h := hw22.terrain.height_at(3164.0, -1820.0)
	var a := Vector3(3164.0, h, -2080.0)
	var b := Vector3(3164.0, h, -1560.0)
	var park := {"a": a, "b": b, "half_width": 9.0, "start": Transform3D(Basis.looking_at(b - a, Vector3.UP), a),
		"hangar": Rect2(3120.0, -1700.0, 20.0, 20.0)}
	var flight := Flight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(flight)
	flight.setup(hw22, park)
	flight.kit = {"hopper": true, "boom": true}
	flight.begin(true)
	check(flight.plane.swath == DusterKit.SWATH and flight.order.swath == DusterKit.SWATH and flight.plane.loads() == DusterKit.HOPPER,
		"a free job: flown with the kit")
	var free_par := flight.order.par()
	flight.finish()
	flight.begin(true, "2026-12-10")
	check(flight.plane.swath == WorkOrder.SWATH and flight.order.swath == WorkOrder.SWATH and flight.plane.loads() == 1.0,
		"today's job: the stock plane, the same as everyone's")
	flight.next_job()
	check(flight.daily == "" and flight.order.swath == DusterKit.SWATH and flight.plane.loads() == DusterKit.HOPPER, "Free jobs after it: the kit again")
	check(free_par > 0.0 and is_equal_approx(flight.order.par(), WorkOrder.pick(hw22, flight.fields, park, flight.job).par()),
		"the par's the job's, not the plane's (so the kit beats it easier)")
	# Spraying with it: the wider swath wets more of the field a pass, the same product a second.
	var o := WorkOrder.new(Rect2(0, 0, 200, 200), Fields.SOYBEANS)
	var wide := WorkOrder.new(Rect2(0, 0, 200, 200), Fields.SOYBEANS)
	wide.swath = DusterKit.SWATH
	for i in 300:
		var p := Vector3(100.0, 3.0, 200.0 - i * 0.7)
		o.spray(p, Vector3.RIGHT, 3.0, DT / CropDuster.SPRAY_SECONDS, i * DT)
		wide.spray(p, Vector3.RIGHT, 3.0, DT / CropDuster.SPRAY_SECONDS, i * DT)
	check(wide.wet > o.wet * 1.15, "a pass with the wider boom wets more (%d squares against %d)" % [wide.wet, o.wet])
	flight.free()
