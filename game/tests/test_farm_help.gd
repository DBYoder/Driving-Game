extends "res://tests/test_case.gd"
## Help for a new farmer (docs/BACKLOG.md A4, FarmHelp): the neighbor's note on the farm's
## screen its first weeks, and the "How it works" pages off the farm's menu.

const SCREEN_HEIGHT := 720.0  ## the smallest the game's laid out for (1280x720)


func test_a_note_a_week_then_none() -> void:
	var pages: Array[String] = []
	for w in FarmHelp.NOTES.size():
		var n := FarmHelp.note(w)
		check(n.size() == 2 and FarmHelp.title(n[0]) != "" and not _unfilled(n[1]), "week %d: a note about %s" % [w, n[0]])
		pages.append(n[0])
	check(pages.size() == FarmHelp.NOTES.size() and FarmHelp.NOTES.all(func(n: Array): return pages.count(n[0]) == 1),
		"each about something else")
	check(FarmHelp.note(FarmHelp.NOTES.size()).is_empty() and FarmHelp.note(52).is_empty() and FarmHelp.note(-1).is_empty(),
		"and none after the first weeks")
	check(String(FarmHelp.note(5)[1]).begins_with(Bank.BANKER), "the bank's: the banker by name")


func test_every_page_says_something() -> void:
	for p: Array in FarmHelp.PAGES:
		var text := FarmHelp.page(p[0])
		check(text.length() > 200 and not _unfilled(text), "%s: %d characters, the numbers filled in" % [p[1], text.length()])
	check(FarmHelp.page("nothing") == "" and FarmHelp.title("nothing") == "", "nothing for a page that isn't")


func test_the_note_on_the_farm_screen() -> void:
	var was := Settings.farm_notes
	Settings.farm_notes = true
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "farm"))
	menus.farm_game.farm_title.accept()
	var slip := menus.farm_game.farm_note
	check(slip != null and slip.get_parent() == menus.farm_game.farm_menu and _text(slip).contains(FarmHelp.NEIGHBOR)
		and _text(slip).contains(FarmHelp.note(menus.farm_game.farm.weeks)[1]), "the first week: Arlen's note, beside the farm's week")
	check(slip.get_parent() != menus.farm_game.farm_menu._panel and slip.anchor_left == 1.0 and slip.anchor_top == 0.0, "pinned top right, off its panel")
	Settings.farm_notes = false
	menus.farm_game._refresh_farm()
	check(menus.farm_game.farm_note == null and not menus.farm_game.farm_menu.get_children().any(func(c: Node): return c.name == "Note"), "notes off: none")
	Settings.farm_notes = true
	menus.farm_game._refresh_farm()
	check(menus.farm_game.farm_note != null, "on again: there")
	var seen: Array[String] = []
	for w in FarmHelp.NOTES.size() + 2:
		if menus.farm_game.farm_note:
			seen.append(_text(menus.farm_game.farm_note))
		menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "week"))
		menus.farm_game.farm_menu.accept()
	check(seen.size() == FarmHelp.NOTES.size() and range(FarmHelp.NOTES.size()).all(func(w: int):
			return seen.filter(func(t: String): return t.contains(FarmHelp.note(w)[1])).size() == 1),
		"fed a week at a time: each of the %d notes once (%d seen)" % [FarmHelp.NOTES.size(), seen.size()])
	check(menus.farm_game.farm.weeks > FarmHelp.NOTES.size() and menus.farm_game.farm_note == null, "and none once they've all been left")
	menus.free()
	Settings.farm_notes = was


func test_a_full_farm_still_fits() -> void:
	var market := CattleMarket.new()
	var farm := Farm.start("2026-12-10", market, 7)
	var rng := RandomNumberGenerator.new()
	for i in range(1, Farm.PENS):
		var lot := Lot.new()
		lot.head = 20
		lot.weight = 500.0 + 50.0 * i
		farm.buy(lot, 350.0)
	for p: Pen in farm.pastures():
		var lot := Lot.new()
		lot.head = 20
		lot.weight = 600.0
		for k in 20:
			p.cattle.append(Bovine.from_lot(lot, 350.0, rng))
	farm.notes.assign(["Pen 2's got 3 sick: the vet's been out (%s), and one died." % SaleRingScreen._money(240.0),
		"Pen 3's barely gaining on grass hay (0.4 lb a day, at $2.10 a lb).",
		"The feed, their keep and the rent: $4,210, and $112 interest on the loan.",
		"North pasture's running short: 300 lb an acre of grass left for them."])
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.farm_menu.set_body(FarmCards.farm_card(farm, market))
	var tall := menus.farm_game.farm_menu._panel.get_combined_minimum_size().y
	check(tall > SCREEN_HEIGHT - 16.0 and not menus.farm_game.farm_menu.fits(), "%d pens and 4 lines of news: too much for 720 high (%d)" % [farm.pens.size(), tall])
	menus.farm_game.farm = farm
	menus.farm_game._refresh_farm()
	tall = menus.farm_game.farm_menu._panel.get_combined_minimum_size().y
	var shown := QaMenus._texts(menus.farm_game.farm_menu._body).filter(func(t: String): return farm.notes.has(t))
	check(menus.farm_game.farm_menu.fits() and tall <= SCREEN_HEIGHT and shown.size() >= 1 and shown.size() < 4 and shown == farm.notes.slice(0, shown.size()),
		"so the farm's week shows the first %d, and fits (%d)" % [shown.size(), tall])
	for p: Pen in farm.pens.slice(1):
		p.cattle.clear()
	menus.farm_game._refresh_farm()
	shown = QaMenus._texts(menus.farm_game.farm_menu._body).filter(func(t: String): return farm.notes.has(t))
	check(shown.size() == FarmCards.FARM_NEWS and menus.farm_game.farm_menu.fits(), "a pen of calves: all %d lines of news" % shown.size())
	menus.free()


func test_how_it_works() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "farm"))
	menus.farm_game.farm_title.accept()
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "help"))
	check(menus.farm_game.farm_view.yard._to == FarmYard.POSES.house, "How it works: the house")
	menus.farm_game.farm_menu.accept()
	var help := menus.farm_game.help_menu
	check(help.visible and not menus.farm_game.farm_menu.visible and menus.farm_game.farm_view.visible, "How it works, beside the farm")
	check(help.selected_id() == FarmHelp.note(menus.farm_game.farm.weeks)[0] and help._subtitle.text == FarmHelp.title(help.selected_id()),
		"open on the page this week's note's about: %s" % help._subtitle.text)
	check(_text(help._body) == FarmHelp.page(help.selected_id()), "and its page")
	help.open(0)
	for p: Array in FarmHelp.PAGES:
		check(help.selected_id() == p[0] and help._subtitle.text == p[1] and _text(help._body) == FarmHelp.page(p[0]), "▼: %s" % p[1])
		var tall := help._panel.get_combined_minimum_size().y
		check(tall <= SCREEN_HEIGHT, "fits 720 high (%d)" % tall)
		help.move(1)
	check(help.selected_id() == "back", "and Back")
	help.accept()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm_menu.selected_id() == "help" and not help.visible, "back to the farm, on How it works")
	menus.farm_game.farm_menu.accept()
	help.back()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm_menu.selected_id() == "help", "Esc too")
	menus.free()


func test_the_setting() -> void:
	var was := Settings.farm_notes
	Settings.farm_notes = true
	check(Settings.describe("farm_notes") != "Off", "notes on: %s" % Settings.describe("farm_notes"))
	Settings.step("farm_notes", 1)
	check(not Settings.farm_notes and Settings.describe("farm_notes") == "Off", "▶: off")
	Settings.step("farm_notes", 1)
	check(Settings.farm_notes, "▶: on again")
	check(Menus.SETTINGS.any(func(s): return s[0] == "farm_notes"), "on the settings screen")
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	var tall := menus.settings._panel.get_combined_minimum_size().y
	check(tall <= SCREEN_HEIGHT, "the settings, a line longer, still fit 720 high (%d)" % tall)
	menus.free()
	Settings.farm_notes = was


## A number left out: "%s", "%d", "%.2f".
func _unfilled(text: String) -> bool:
	var re := RegEx.create_from_string("%[-+0-9.]*[sdf]")
	return re.search(text) != null


## A control's text: a label's, or the labels' in it, run together.
func _text(node: Node) -> String:
	if node is Label:
		return (node as Label).text
	var parts: Array[String] = []
	for c in node.get_children():
		var t := _text(c)
		if t != "":
			parts.append(t)
	return " ".join(parts)
