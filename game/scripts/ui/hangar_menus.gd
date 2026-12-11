class_name HangarMenus
extends Node
## The hangar at the Kalona airpark (docs/BACKLOG.md A19, docs/DRONE_PLAN.md): the crop
## duster's store, off Crop dusting's start screen. The plane's kit (DusterKit.PARTS: a bigger
## hopper, a wider boom), paid with the money in your farm's bank; and the FAA's Part 107 test
## (Part107), a remote pilot's certificate, $175 a try, that a drone's pilot needs; and the
## drones (Drones.LINE, A21: the DJI Agras T25), once you've passed it, financed on the farm's
## line, and their parts (Drones.PARTS, A22: the T25's spreading system, for seed). Whatever
## the hangar sells, your farm pays for (FarmMenus.farm_if_any): it comes off the year's crop
## dusting pay on the bank's card, and with no farm, nothing's bought.

var menus: Menus
var hangar: Menu  ## what's for sale, and what's yours
var test_menu: Menu  ## the Part 107 test, a question at a time
var _quiz: Bqa  ## the test being taken


func setup(menus_: Menus) -> void:
	menus = menus_
	hangar = Menus.new_menu(self, "THE HANGAR", "", "center", 40, 8)
	hangar.set_row_size(22)
	for id: String in DusterKit.PARTS:
		hangar.add_button(id, "")
	hangar.add_button("part107", "")
	for id: String in Drones.LINE:
		hangar.add_button(id, "")
	for id: String in Drones.PARTS:
		hangar.add_button(id, "")
	hangar.add_button("done", "Done")
	hangar.set_footer("▲ ▼ choose     Enter / A: OK     Esc / B: back")
	hangar.chosen.connect(_on_hangar)
	hangar.closed.connect(close)

	test_menu = Menus.new_menu(self, "THE PART 107 TEST", "", "center", 34, 8)
	test_menu.set_row_size(22)
	for i in 3:
		test_menu.add_button("a%d" % i, "")
	test_menu.set_footer("▲ ▼ choose     Enter / A: answer     Esc / B: leave it")
	test_menu.chosen.connect(_on_answer)
	test_menu.closed.connect(func(): _back_from_test("You left the test: the $%d's spent." % roundi(Part107.FEE)))


## The hangar's screens (Menus: is one up; close them all).
func screens() -> Array[CanvasLayer]:
	return [hangar, test_menu]


## The hangar, off Crop dusting's start screen (closed): on the first thing not yours yet.
func open() -> void:
	menus.duster_title.close()
	hangar.set_subtitle(_money_text())
	_refresh()
	var at := Menus._line(hangar, "done")
	for item: Dictionary in hangar.items:
		if item.id != "done" and not _has(item.id):
			at = Menus._line(hangar, item.id)
			break
	hangar.open(at)


## Back to Crop dusting's start screen, on the hangar's line.
func close() -> void:
	hangar.close()
	menus.show_duster("hangar")


func _on_hangar(id: String) -> void:
	if DusterKit.PARTS.has(id):
		buy_part(id)
	elif id == "part107":
		take_test()
	elif Drones.LINE.has(id):
		buy_drone(id)
	elif Drones.PARTS.has(id):
		buy_drone_part(id)
	else:
		close()


## Whether `id` (a part, or the Part 107 certificate) is yours.
func _has(id: String) -> bool:
	if id == "part107":
		return Part107.passed_on(menus.records_path) != ""
	if Drones.LINE.has(id):
		return Drones.owned(menus.records_path).get(id, false)
	if Drones.PARTS.has(id):
		return Drones.parts(menus.records_path).get(id, false)
	return DusterKit.owned(menus.records_path).get(id, false)


## Why your farm can't pay `dollars` (`on_loan`: it can go on the farm's line), or "".
func _cant_pay(dollars: float, on_loan: bool) -> String:
	var farm := menus.farm_game.farm_if_any()
	if farm == null:
		return "Start your farm first (Your farm, off Casey's): the hangar's paid from its bank"
	if farm.lost:
		return "The bank's taken your farm: nothing more bought"
	if on_loan:
		if farm.bank.calling() or farm.bank.over(farm.cash - dollars) > 0.0:
			return "%s won't lend you %s: it'd be over your line" % [Bank.BANKER, DusterRecords.money(dollars)]
	elif farm.cash < dollars:
		return "Not enough in the bank: it's %s, and you've %s" % [DusterRecords.money(dollars),
			DusterRecords.money(maxf(farm.cash, 0.0))]
	return ""


## `dollars` out of your farm's bank, for `what` (saved).
func _pay(dollars: float, what: String) -> void:
	var farm := menus.farm_game.farm_if_any()
	farm.paid_in("dusting", -dollars, what)
	menus.farm_game.save_farm()


## Buy the crop duster `id` (DusterKit.PARTS): once, with the money in your farm's bank (not on
## the loan), kept in the records. Returns what the hangar says.
func buy_part(id: String) -> String:
	var part: Dictionary = DusterKit.PARTS[id]
	var said := _cant_pay(part.price, false)
	if _has(id):
		said = "The crop duster's got %s already" % part.name
	elif said == "":
		_pay(part.price, "%s for the crop duster" % part.name)
		DusterKit.add(menus.records_path, id)
		said = "Bought the crop duster %s: it flies with it on free jobs" % part.name
	_refresh()
	hangar.set_subtitle(said)
	return said


## Buy drone `id` (Drones.LINE): with the Part 107 certificate, on the farm's line (not past
## it), once; kept in the records. Returns what the hangar says.
func buy_drone(id: String) -> String:
	var drone: Dictionary = Drones.LINE[id]
	var said := _cant_pay(drone.price, true)
	if _has(id):
		said = "%s's yours already" % _capital(drone.name)
	elif not _has("part107"):
		said = "A drone's pilot needs the Part 107 certificate first: take the test"
	elif said == "":
		_pay(drone.price, "a %s spray drone" % drone.name.trim_prefix("the "))
		Drones.add(menus.records_path, id)
		said = "Bought %s on the farm's line: fly it from Crop dusting's screen" % drone.name
	_refresh()
	hangar.set_subtitle(said)
	return said


## Buy drone part `id` (Drones.PARTS): for a drone you have, on the farm's line (not past it),
## once; kept in the records. Returns what the hangar says.
func buy_drone_part(id: String) -> String:
	var part: Dictionary = Drones.PARTS[id]
	var drone: Dictionary = Drones.LINE[part.drone]
	var said := _cant_pay(part.price, true)
	if _has(id):
		said = "%s is yours already" % _capital(part.name)
	elif not _has(part.drone):
		said = "%s is for %s: buy it first" % [_capital(part.name), drone.name]
	elif said == "":
		_pay(part.price, part.name.trim_prefix("the "))
		Drones.add_part(menus.records_path, id)
		said = "Bought %s on the farm's line: frost seed your pastures with it (Move cattle: the pastures)" % part.name
	_refresh()
	hangar.set_subtitle(said)
	return said


## The Part 107 test: $175 out of your farm's bank (it can go on the line), then its questions.
## Returns what the hangar says ("" the test's begun).
func take_test() -> String:
	var said := _cant_pay(Part107.FEE, true)
	if _has("part107"):
		said = "You've passed it already: your certificate's good"
	if said != "":
		hangar.set_subtitle(said)
		return said
	_pay(Part107.FEE, "the FAA's Part 107 test")
	_quiz = Part107.quiz(randi())
	hangar.close()
	_show_question()
	test_menu.open()
	return ""


func _show_question() -> void:
	test_menu.set_subtitle(_quiz.question())
	var answers := _quiz.answers()
	for i in answers.size():
		test_menu.set_text("a%d" % i, answers[i])
	var note := _quiz.said if _quiz.said != "" else ("A drone's pilot needs a remote pilot certificate, and this is its test: "
		+ "the rules of Part 107, the airspace and the weather. Get %d of these %d right (70%%, as the real one's 60 questions)." % [Part107.PASS,
		Part107.ASK])
	var label := CarSelect._label(note, 16, Look.SOFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 640
	test_menu.set_body(label)


func _on_answer(id: String) -> void:
	_quiz.answer(int(id.substr(1)))
	if not _quiz.done():
		_show_question()
		test_menu.open()
		return
	if _quiz.passed():
		Part107.record(menus.records_path, Challenge.today())
		_back_from_test("You passed, %d of %d: you're a remote pilot. (%s)" % [_quiz.right, Part107.ASK, _quiz.said])
	else:
		_back_from_test("%d of %d right, and it takes %d: $%d to try again. (%s)" % [_quiz.right, Part107.ASK, Part107.PASS,
			roundi(Part107.FEE), _quiz.said])


func _back_from_test(said: String) -> void:
	test_menu.close()
	_refresh()
	hangar.set_subtitle(said)
	hangar.open(Menus._line(hangar, "part107"))


## The hangar's lines and what's paying for them.
func _refresh() -> void:
	for id: String in DusterKit.PARTS:
		var part: Dictionary = DusterKit.PARTS[id]
		hangar.set_text(id, "%s for the crop duster: bought" % _capital(part.name) if _has(id)
			else "%s for the crop duster (%s): %s" % [_capital(part.name), part.what, DusterRecords.money(part.price)])
	var passed := Part107.passed_on(menus.records_path)
	hangar.set_text("part107", "Your remote pilot certificate (Part 107): passed %s" % Challenge.describe_date(passed) if passed != ""
		else "The FAA's Part 107 test, for a drone pilot's certificate: %s a try" % DusterRecords.money(Part107.FEE))
	for id: String in Drones.LINE:
		var drone: Dictionary = Drones.LINE[id]
		hangar.set_text(id, "%s spray drone: yours" % _capital(drone.name) if _has(id)
			else "%s, %s: %s on the farm's line%s" % [_capital(drone.name), drone.short, DusterRecords.money(drone.price),
				"" if passed != "" else ", with Part 107"])
	for id: String in Drones.PARTS:
		var part: Dictionary = Drones.PARTS[id]
		hangar.set_text(id, "%s: yours" % _capital(part.name) if _has(id)
			else "%s, %s: %s on the farm's line%s" % [_capital(part.name), part.short, DusterRecords.money(part.price),
				"" if _has(part.drone) else ", with the drone"])
	var said := CarSelect._label(("The plane's kit is paid for with the money in your farm's bank, and free jobs fly with it "
		+ "(today's job's flown in the plane as it came, the same as everyone's). A drone's pilot needs the FAA's Part 107 "
		+ "certificate. The test, the drones and their kit go on the farm's line, as a farm buys its machines."), 16, Look.SOFT)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size.x = 640
	hangar.set_body(said)


## "Paid from your farm: $12,000 in the bank" (or what's stopping it).
func _money_text() -> String:
	var farm := menus.farm_game.farm_if_any()
	if farm == null:
		return "No farm yet: the hangar's paid from your farm's bank"
	if farm.lost:
		return "The bank's taken your farm"
	return "Paid from your farm: %s  ·  its line: %s left" % [farm.money_text(),
		DusterRecords.money(maxf(farm.bank.line - Bank.loan(farm.cash), 0.0))]


## "A bigger hopper" from "a bigger hopper".
static func _capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)
