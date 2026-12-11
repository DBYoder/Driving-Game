extends "res://tests/test_case.gd"
## One bank across the games (docs/BACKLOG.md A11): the crop duster's pay into your farm's
## bank (Farm.paid_in, FarmMenus.deposit), kept for the year and saved; held for a farm you
## haven't started, or one the bank's taken; and where it went, on the job card.

const DIR := "user://test_one_bank"

var market := CattleMarket.new()


func _menus(records: String) -> Menus:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(records)
	return menus


func _texts(node: Node) -> String:
	var out := ""
	if node is Label:
		out += (node as Label).text + "\n"
	for child in node.get_children():
		out += _texts(child)
	return out


func test_paid_in() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.cash = 1000.0
	farm.paid_in("dusting", 210.0, "Test's west 20")
	check(farm.cash == 1210.0 and farm.bank.earned.dusting == 210.0, "into the bank, and kept for the year: %s" % farm.bank.earned)
	check(farm.notes[0] == "Crop dusting, Test's west 20: $210 into the bank.", farm.notes[0])
	farm.paid_in("dusting", -86.0, "Test's east 20")
	check(farm.cash == 1124.0 and farm.bank.earned.dusting == 124.0 and farm.notes[0].ends_with("it cost you $86."), farm.notes[0])
	var back := FarmSave.unpack(bytes_to_var(var_to_bytes(FarmSave.pack(farm))), CattleMarket.new())
	check(back.bank.earned.get("dusting", 0.0) == 124.0, "saved with the farm")
	farm.bank.review(farm.net_worth(), "2027-02-04")
	check(farm.bank.earned.is_empty(), "a new year at the review")
	farm.cash = -1000.0
	farm.paid_in("dusting", 600.0, "Test's west 20")
	check(farm.cash == -400.0, "on the loan, it pays it down first")


func test_deposit() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var records := DIR.path_join("records.cfg")
	var path := FarmSave.path_for(records)
	FarmSave.erase(path)
	DirAccess.remove_absolute(records)
	var menus := _menus(records)
	var said := menus.farm_game.deposit("dusting", 210.0, "Test's west 20")
	check(said.begins_with("Held for your farm") and said.ends_with("$210") and menus.farm_game.held() == 210.0, said)
	check(menus.farm_game.farm == null and not FarmSave.exists(path), "no farm started for it")
	menus.farm_game.deposit("dusting", 90.0, "Test's east 20")
	check(menus.farm_game.held() == 300.0, "held, adding up")
	said = menus.farm_game.deposit("dusting", -500.0, "Test's south 20")
	check(said == "Owed by your farm when you start one: $200", "more lost than held: owed (%s)" % said)
	menus.farm_game.open_farm_title()
	check(menus.farm_game.farm_title._subtitle.text == "Your farm starts $200 down: crop dusting that cost you", menus.farm_game.farm_title._subtitle.text)
	menus.farm_game.farm_title.close()
	menus.farm_game.deposit("dusting", 500.0, "Test's north 20")
	menus.free()

	var again := _menus(records)
	check(again.farm_game.held() == 300.0, "kept in the records, read back")
	again.farm_game.open_farm_title()
	check(again.farm_game.farm_title._subtitle.text == "$300 held for your farm: it starts with it", again.farm_game.farm_title._subtitle.text)
	again.farm_game.farm_title.close()
	again.farm_game.open_farm()
	var farm := again.farm_game.farm
	var start := Farm.start(farm.started, CattleMarket.new(), farm.seed_value).cash
	check(farm.cash == start + 300.0 and farm.bank.earned.dusting == 300.0, "a new farm starts with it: %s" % farm.money_text())
	check(farm.notes[0].begins_with("Crop dusting, the pay held for you") and farm.notes[0].ends_with("$300 into the bank."), farm.notes[0])
	check(again.farm_game.held() == 0.0 and FarmSave.load_farm(path, CattleMarket.new()).cash == farm.cash, "none held now; the farm saved")
	again.farm_game.farm_menu.close()
	var card := FarmCards.bank_card(farm)
	check(_texts(card).contains("Crop dusting pay, off the farm\n$300"), "on the bank's screen")
	card.free()

	said = again.farm_game.deposit("dusting", 500.0, "Test's north 20")
	check(said == "Paid into your farm's bank: " + farm.money_text() and farm.cash == start + 800.0, said)
	check(FarmSave.load_farm(path, CattleMarket.new()).cash == start + 800.0, "and saved")
	said = again.farm_game.deposit("dusting", -100.0, "Test's south 20")
	check(said == "Taken out of your farm's bank: " + farm.money_text() and farm.cash == start + 700.0, said)
	again.free()

	var third := _menus(records)
	third.farm_game.deposit("dusting", 50.0, "Test's west 20")
	check(third.farm_game.farm.cash == start + 750.0 and third.farm_game.held() == 0.0, "a farm that's saved: read back, and paid into")
	third.farm_game.farm.lost = true
	FarmSave.save(third.farm_game.farm, path)
	said = third.farm_game.deposit("dusting", 40.0, "Test's west 20")
	check(said.begins_with("Held for your farm") and third.farm_game.farm.cash == start + 750.0, "the bank's taken the farm: held for the next")
	third.free()
	FarmSave.erase(path)
	DirAccess.remove_absolute(records)
	DirAccess.remove_absolute(DIR)


func test_in_the_tests() -> void:
	var menus := _menus("")
	var said := menus.farm_game.deposit("dusting", 210.0, "Test's west 20")
	check(said.begins_with("Held for your farm") and menus.farm_game.held() == 210.0, "nothing written, but held: %s" % said)
	menus.farm_game.open_farm()
	var farm := menus.farm_game.farm
	check(farm.cash == Farm.start(farm.started, CattleMarket.new(), farm.seed_value).cash + 210.0, "and paid into the farm that's started")
	menus.farm_game.farm_menu.close()
	menus.free()
	DirAccess.make_dir_recursive_absolute(DIR)
	var records := DIR.path_join("records.cfg")
	DirAccess.remove_absolute(records)
	var pictures := _menus(records)
	pictures.farm_game.farm_save = ""  # (as main has it for pictures and the haul demo: a farm of the game's own)
	pictures.farm_game.deposit("dusting", 210.0, "Test's west 20")
	var cfg := ConfigFile.new()
	check(pictures.farm_game.held() == 210.0 and (cfg.load(records) != OK or not cfg.has_section(FarmMenus.HELD)), "a farm of the game's own: the player's records left alone")
	pictures.free()
	DirAccess.remove_absolute(records)
	DirAccess.remove_absolute(DIR)


func test_the_job_card() -> void:
	var menus := _menus("")
	var order := WorkOrder.new(Rect2(0, 0, 100, 200), Fields.SOYBEANS, "Test's west 20")
	menus.open_job_card(order, false, "Paid into your farm's bank: $50,210 in the bank")
	check(_texts(menus.job_card).contains("Paid into your farm's bank: $50,210 in the bank"), "where the pay went")
	menus.job_card.close()
	menus.free()
