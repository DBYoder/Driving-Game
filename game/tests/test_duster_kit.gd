extends "res://tests/test_case.gd"
## The crop duster's kit, bought by the farm (docs/BACKLOG.md A18): a bigger hopper and a wider
## boom off the farm's bank screen (once, with the money in the bank), kept in the records;
## free jobs flown with them, the daily job with the stock plane.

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


func test_bought_from_the_farms_bank() -> void:
	var records := _records()
	var menus := _menus(records)
	var fm := menus.farm_game
	fm.farm = Farm.start("2026-12-10", fm.market, 7)
	fm.farm.cash = 5000.0
	fm.open_farm()
	fm._on_farm("bank")
	var bank := fm.bank_menu
	var kit := fm.kit_menu
	check(bank.visible and bank.selected_id() == "done" and _line(bank, "kit") == "The crop duster's kit (0 of 2 bought)",
		"the bank's screen, on Done, a line to the crop duster's kit: %s" % _line(bank, "kit"))
	bank.open(Menus._line(bank, "kit"))
	bank.accept()
	check(kit.visible and not bank.visible and kit.selected_id() == "hopper" and kit._subtitle.text == "In the bank: $5,000",
		"its own screen, on the first part (%s)" % kit._subtitle.text)
	check(_line(kit, "hopper") == "A bigger hopper (200 gallons, not 150): $6,000" and _line(kit, "boom") == "A wider boom (a 22 m swath, not 18): $4,000",
		"the duster's kit for sale: %s" % _line(kit, "hopper"))
	check(fm._yard_line() == "bank", "the yard on the house behind it, as for the bank")
	# Not enough in the bank.
	kit.accept()
	check(kit._subtitle.text == "Not enough in the bank for a bigger hopper: it's $6,000" and fm.farm.cash == 5000.0
		and DusterKit.owned(records).is_empty(), "$5,000 in the bank: not bought (%s)" % kit._subtitle.text)
	fm.farm.cash = -20000.0
	check(fm.buy_kit("boom").begins_with("Not enough") and DusterKit.owned(records).is_empty(), "nor on the loan")
	# Enough.
	fm.farm.cash = 12000.0
	kit.open(Menus._line(kit, "hopper"))
	kit.accept()
	check(kit.visible and kit._subtitle.text == "Bought the crop duster a bigger hopper: it flies with it on free jobs", kit._subtitle.text)
	check(fm.farm.cash == 6000.0 and fm.farm.bank.earned.dusting == -6000.0, "out of the bank, against the year's dusting: %s" % fm.farm.bank.earned)
	check(fm.farm.notes[0].contains("a bigger hopper for the crop duster"), fm.farm.notes[0])
	check(DusterKit.owned(records) == {"hopper": true}, "kept in the records")
	check(_line(kit, "hopper") == "A bigger hopper: bought", _line(kit, "hopper"))
	check(FarmSave.load_farm(FarmSave.path_for(records), CattleMarket.new()).cash == 6000.0, "and the farm saved")
	check(fm.buy_kit("hopper") == "The crop duster's got a bigger hopper already" and fm.farm.cash == 6000.0, "bought once")
	# Back to the bank, which shows it.
	kit.back()
	check(bank.visible and not kit.visible and bank.selected_id() == "kit" and _line(bank, "kit") == "The crop duster's kit (1 of 2 bought)",
		"Esc: back to the bank, on its line: %s" % _line(bank, "kit"))
	check(QaMenus._texts(bank).has("−$6,000"), "the bank's card with it off the year's dusting pay: %s" % [QaMenus._texts(bank)])
	bank.accept()
	check(kit.visible and kit.selected_id() == "boom", "again: on the boom, not bought yet")
	kit.accept()
	check(fm.farm.cash == 2000.0 and DusterKit.owned(records) == {"hopper": true, "boom": true}, "and the boom: $%d left" % fm.farm.cash)
	check(DusterKit.describe(DusterKit.owned(records)) == "a bigger hopper and a wider boom", "both")
	kit.close()
	fm.open_kit()
	check(kit.selected_id() == "done", "all bought: on Done")
	kit.accept()
	check(bank.visible and _line(bank, "kit") == "The crop duster's kit (2 of 2 bought)", "Done: back to the bank")
	bank.open(Menus._line(bank, "done"))
	bank.accept()
	check(not bank.visible and fm.farm_menu.visible, "Done: back to the farm")
	# The bank's screen with every line it can have, and the kit's, still fit 720 high.
	fm.farm.bank.reviewed = "2027-02-01"
	for fee: String in Bank.FEES:
		fm.farm.bank.fees[fee] = 1234.0
	for what: String in Bank.EARNED:
		fm.farm.bank.earned[what] = 5678.0
	fm.farm.cash = -150000.0
	fm._on_farm("bank")
	check(bank.fits(), "every fee, every pay: the bank fits 720 high (%d)" % bank._panel.get_combined_minimum_size().y)
	fm.open_kit()
	check(kit.fits() and kit._subtitle.text == "Nothing in the bank: $150,000 on the loan", "the kit fits (%d): %s" % [kit._panel.get_combined_minimum_size().y, kit._subtitle.text])
	kit.close()
	# On Crop dusting's start screen.
	menus.open_duster(menus.hub)
	var said := ""
	for label in menus.duster_title.find_children("*", "Label", true, false):
		said += (label as Label).text + "\n"
	check(said.contains("Free jobs fly with a bigger hopper and a wider boom from your farm"), "Crop dusting says so")
	menus.free()
	check(DusterKit.owned("").is_empty(), "no records (tests): none")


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
