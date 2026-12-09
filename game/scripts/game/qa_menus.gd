class_name QaMenus
extends Node
## A scripted walk through the menus, pressing buttons the way a player would:
##   HighwayOne --headless --fixed-fps 60 -- --qa-menus
## The Kalona hub (in the Casey's, its camera turning to each line's thing; on a route without
## it, its car drives itself, on runs that don't count) → your farm's start screen (over the
## farm in 3D) → a sale day's ring (a bid) → the daily sale's card and its ring → your farm's week (a ration, the bank, the neighbor's note and How it works, a week's feeding,
## a pen to sell, sorted, with a floor; its sale, your lot through the ring, out to the Lunchroom for pie) → the market
## report → the records,
## by game → the driving
## game's title screen → Settings (High
## graphics) → Records → Practice from mile 4 (gas, horn, a deputy on your tail) → pause →
## Change car (the chase stays behind) → back to the title → Drive a real run from Kalona →
## pause → quit to the title → the daily challenge (a day's that's on this route): its car,
## condition and seed, the same traps again on a restart → quit to the title → Back to
## Kalona. Checks each
## screen shows up and does what it should; prints a report and exits 0/1.

var main: Node
var _steps: Array[Callable] = []
var _date := ""  ## the farm's, before a week's feeding
var _cash := 0.0  ## the farm's, before your lot sold
var _wait := 0.0
var _problems: Array[String] = []
var _log: Array[String] = []
var _challenge: Challenge
var _traps: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_steps = [
		func(): _expect(main.menus.hub.visible and not main.menus.driving.title.visible, "the Kalona hub is up at the start"),
		func(): _hold(3.0),
		func():
			if main.world.landmarks.caseys.is_empty():  # (a route without the Casey's: the hub's over the title's car)
				_expect(main.car.forward_speed() > 5.0, "the hub's car drives itself (%.0f mph)" % (main.car.forward_speed() * Hud.MPH))
				_expect(main.tracker.running() and not main.tracker.counts(), "on a run that doesn't count (no records, nothing posted)")
			else:
				var cam: Camera3D = main.store.camera
				_expect(cam.current and main.world.focus.distance_to(cam.global_position) < 1.0,
					"the hub's in the Casey's, the world built round its camera")
				_expect(main.store._bill.text.begins_with("KALONA SALES BARN") and main.store._scores.text.begins_with("TOP SCORES"),
					"the board has the sale bill and the scores")
			_press("menu_down")
			_expect(main.menus.hub.selected_id() == "farm", "▼ to Your farm")
			if not main.world.landmarks.caseys.is_empty():
				_expect(main.store._to == CaseysInside.POSES.farm, "the camera turns to the sale bill")
			_press("menu_accept"),
		func():
			var yard: FarmYard = main.menus.farm_game.farm_view.yard
			_expect(main.menus.farm_game.farm_title.visible and main.menus.farm_game.farm_title.selected_id() == "farm"
				and main.menus.farm_game.farm_title.items[0].text == "Start your farm", "your farm's start screen, on Start your farm")
			_expect(main.menus.farm_game.farm_view.visible and get_viewport().disable_3d and yard._to == FarmYard.POSES.wide,
				"over the farm in 3D, all of it in view (the world behind's not drawn)")
			_expect(yard.cattle.size() == FarmYard.SHOWN_PEN and yard.bales == Hay.count(main.menus.farm_game._yard_farm().bales()),
				"the calves you'd start with in pen 1, the hay in the stack (%d bales)" % yard.bales)
			_press("menu_down")
			_expect(main.menus.farm_game.farm_title.selected_id() == "sale" and yard._to == FarmYard.POSES.trailer, "▼ to Sale day: the pickup and the trailer")
			_press("menu_accept"),
		func():
			var ring: SaleRingScreen = main.menus.farm_game.barn
			_expect(ring.visible and not main.menus.farm_game.farm_title.visible and not main.menus.farm_game.farm_view.visible and ring.auction != null and ring.daily == "",
				"the sale ring opens, a lot in the ring")
			_expect(ring.auction.lot.kind == CattleMarket.FAT, "the fat cattle first (%s)" % ring.auction.lot.describe())
			_press("menu_right")
			_expect(ring.sale.fits(ring.auction.lot), "→ skips to a lot on your order (lot %d)" % ring.auction.lot.number)
			_hold(2.5),
		func():
			var ring: SaleRingScreen = main.menus.farm_game.barn
			_expect(ring.auction.time > 2.0, "the auctioneer's selling them (%s)" % ring.chant(ring.auction))
			_expect(ring.ring.cattle.size() > 0 and get_viewport().disable_3d, "in the ring in 3D, the lot coming in (%d of them in)" % ring.ring.in_ring())
			_expect(ring._ticker.text != "", "the auctioneer's chant on the ticker (%s)" % ring._ticker.text)
			if ring.auction.over():
				_press("menu_right")  # (gone already: the next one on your order)
			_press("menu_accept")
			_expect(ring.auction.high == ring.you, "Enter bids: you have it")
			_press("menu_back"),
		func():
			_expect(main.menus.farm_game.farm_title.visible and main.menus.farm_game.farm_title.selected_id() == "sale", "Esc goes back to the start screen")
			_expect(main.menus.farm_game.farm_view.visible and get_viewport().disable_3d, "and the farm's drawn again")
			_press("menu_down")
			_expect(main.menus.farm_game.farm_title.selected_id() == "daily", "▼ to Daily sale")
			_press("menu_accept"),
		func():
			var day: String = main.menus.farm_game.daily_sale_day()
			var order := SaleRingScreen.daily_sale(day, CattleMarket.new()).describe_order()
			_expect(main.menus.farm_game.barn_daily.visible and main.menus.farm_game.barn_daily._subtitle.text.begins_with(Challenge.describe_date(day)),
				"the daily sale's card, for today (%s)" % day)
			_expect(_texts(main.menus.farm_game.barn_daily).any(func(t: String): return t.contains(order)), "with today's order (%s)" % order)
			_press("menu_accept"),
		func():
			var ring: SaleRingScreen = main.menus.farm_game.barn
			var lots := SaleRingScreen.daily_sale(main.menus.farm_game.daily_sale_day(), CattleMarket.new()).lots
			_expect(ring.visible and ring.daily == main.menus.farm_game.daily_sale_day() and ring._when.text.begins_with("DAILY SALE"),
				"Go to the sale: the daily sale, in the ring")
			_expect(ring.sale.lots.size() == lots.size() and range(lots.size()).all(func(i): return ring.sale.lots[i].describe() == lots[i].describe()),
				"its lots, the same as everyone's")
			_press("menu_back"),
		func():
			_expect(main.menus.farm_game.farm_title.visible and main.menus.farm_game.farm_title.selected_id() == "daily", "Esc: back to the start screen, on Daily sale")
			_press("menu_up", 2)
			_expect(main.menus.farm_game.farm_title.selected_id() == "farm", "▲ ▲ to Start your farm")
			_press("menu_accept"),
		func():
			var farm: Farm = main.menus.farm_game.farm
			_expect(main.menus.farm_game.farm_menu.visible and farm != null and farm.head() == Farm.START[0], "your farm, with a pen of calves")
			_expect(main.menus.farm_game.farm_menu.selected_id() == "rations", "on Feed and care")
			_expect(main.menus.farm_game.farm_view.yard._to == FarmYard.POSES.pens and main.menus.farm_game.farm_view.yard.panel > 0.4,
				"the pens and their bunks, framed right of the panel (%.2f of the screen's width)" % main.menus.farm_game.farm_view.yard.panel)
			_press("menu_accept"),
		func():
			var farm: Farm = main.menus.farm_game.farm
			_expect(main.menus.farm_game.rations_menu.visible and main.menus.farm_game.rations_menu.selected_id() == "pen0", "feed and care, on pen 1")
			_press("menu_right")
			_expect(farm.pens[0].ration == "finisher", "▶ puts pen 1 on corn & distillers")
			_press("menu_left")
			for i in Farm.PENS:
				_press("menu_down")
			_expect(main.menus.farm_game.rations_menu.selected_id() == "care" and farm.process, "▼ to the shots: given as they come home")
			_press("menu_right")
			_expect(not farm.process and main.menus.farm_game.rations_menu.items[Farm.PENS].value == "Nothing", "▶: none")
			_press("menu_left")
			_expect(farm.process, "◀: back on")
			_press("menu_down")
			_expect(main.menus.farm_game.rations_menu.selected_id() == "bedding" and farm.bedding, "▼ to the straw: in the cold and the mud")
			_press("menu_right")
			_expect(not farm.bedding and main.menus.farm_game.rations_menu.items[Farm.PENS + 1].value == "No straw", "▶: none")
			_press("menu_left")
			_expect(farm.bedding, "◀: back on")
			_press("menu_down")
			_expect(main.menus.farm_game.rations_menu.selected_id() == "bqa" and main.menus.farm_game.rations_menu.items[Farm.PENS + 2].text.ends_with("take the quiz"),
				"▼ to Beef Quality Assurance: not certified")
			_press("menu_accept"),
		func():
			var farm: Farm = main.menus.farm_game.farm
			var quiz: Menu = main.menus.farm_game.bqa_menu
			_expect(quiz.visible and quiz._subtitle.text.begins_with("Question 1 of %d" % Bqa.ASK), "the BQA quiz: %s" % quiz._subtitle.text)
			for i in Bqa.ASK:
				_press("menu_down", main.menus.farm_game._quiz.right_one())
				_press("menu_accept")
			_expect(main.menus.farm_game.rations_menu.visible and farm.bqa == farm.date and main.menus.farm_game.rations_menu._subtitle.text.begins_with("You passed, 5 of 5"),
				"all %d right: %s" % [Bqa.ASK, main.menus.farm_game.rations_menu._subtitle.text])
			_press("menu_back"),
		func():
			_expect(main.menus.farm_game.farm_menu.visible and main.menus.farm_game.farm_menu.selected_id() == "rations", "Esc: back to the farm")
			_press("menu_down")
			_press("menu_accept"),
		func():
			var move: Menu = main.menus.farm_game.move_menu
			_expect(move.visible and move.items[0].value.begins_with("Pen 1,") and move.items[1].value.begins_with("North pasture,"),
				"Move cattle: pen 1 out to the north pasture")
			_press("menu_down", 2)
			_expect(move.selected_id() == "go", "▼ ▼ to Move them")
			_press("menu_accept"),
		func():
			var farm: Farm = main.menus.farm_game.farm
			_expect(farm.pens[0].cattle.is_empty() and farm.pastures()[0].cattle.size() == Farm.START[0], main.menus.farm_game.move_menu._subtitle.text)
			_press("menu_back"),
		func():
			var farm: Farm = main.menus.farm_game.farm
			_expect(main.menus.farm_game.farm_menu.visible and main.menus.farm_game.farm_menu.selected_id() == "move", "Esc: back to the farm")
			_press("menu_down")
			_expect(main.menus.farm_game.farm_menu.selected_id() == "hay", "▼ to %s" % main.menus.farm_game.farm_menu.items[2].text)
			_press("menu_accept"),
		func():
			var hay: Menu = main.menus.farm_game.hay_menu
			_expect(hay.visible and hay.items[0].text == "Nothing to cut yet" and _texts(hay).has("In your barn"),
				"the hay: what's in the barn, and nothing to cut in December")
			_press("menu_down")
			_press("menu_right", 2)
			_expect(main.menus.farm_game.farm.hay_sell == "all", "▼ to Sell at the hay sale, ▶ ▶: %s" % hay.items[1].value)
			_press("menu_down", 2)
			_press("menu_accept"),
		func():
			var screen: HaySaleScreen = main.menus.farm_game.hay_sale
			_expect(screen.visible and screen.index == 0, "the 11 AM hay sale, lot 1: %s" % screen.auction.lot.describe())
			_cash = main.menus.farm_game.farm.cash
			_press("menu_accept")
			_expect(screen.auction.high == screen.you or screen.auction.over() or not screen.can_afford(), "Enter: you bid (%s)" % screen._chant.text)
			_press("menu_right"),
		func():
			var screen: HaySaleScreen = main.menus.farm_game.hay_sale
			var yours := screen.result.begins_with("Yours: ")
			_expect(screen.index == 1 and (yours == (main.menus.farm_game.farm.cash < _cash)), "→: lot 1 let go: %s" % screen.result)
			_cash = main.menus.farm_game.farm.cash
			_press("menu_right", screen.sale.lots.filter(func(l: Lot): return l.from != Farm.BARN).size() - 1),
		func():
			var screen: HaySaleScreen = main.menus.farm_game.hay_sale
			_expect(screen.yours() and screen._bid.disabled, "→ to your hay, on the end of the sale: %s" % screen._lot.text)
			_press("menu_right", screen.sale.lots.size() - screen.index),
		func():
			var screen: HaySaleScreen = main.menus.farm_game.hay_sale
			var farm: Farm = main.menus.farm_game.farm
			_expect(screen.finished and farm.hay_sell == "" and screen.result.contains(" of yours for ") == (farm.cash > _cash),
				"→: %s" % screen.result)
			_press("menu_back"),
		func():
			var hay: Menu = main.menus.farm_game.hay_menu
			_expect(hay.visible and hay.selected_id() == "sale", "Esc: back to the hay")
			_press("menu_back"),
		func():
			var farm: Farm = main.menus.farm_game.farm
			_expect(main.menus.farm_game.farm_menu.visible and main.menus.farm_game.farm_menu.selected_id() == "hay", "Esc: back to the farm")
			_press("menu_down", 2)
			_expect(main.menus.farm_game.farm_menu.selected_id() == "bank", "▼ ▼ to The bank")
			_press("menu_accept"),
		func():
			var bank: Menu = main.menus.farm_game.bank_menu
			_expect(bank.visible and _texts(bank).has("Your line") and _texts(bank).has("What you're worth"),
				"the bank: your money or the loan, your line, what you're worth")
			_press("menu_back"),
		func():
			var note: PanelContainer = main.menus.farm_game.farm_note
			_expect(main.menus.farm_game.farm_menu.visible and main.menus.farm_game.farm_menu.selected_id() == "bank", "Esc: back to the farm")
			_expect(note != null and note.get_parent() == main.menus.farm_game.farm_menu and _texts(note).has(FarmHelp.note(main.menus.farm_game.farm.weeks)[1]),
				"its first weeks: a note from %s beside it" % FarmHelp.NEIGHBOR)
			_press("menu_down", 3)
			_expect(main.menus.farm_game.farm_menu.selected_id() == "help", "▼ ▼ ▼ to How it works")
			_press("menu_accept"),
		func():
			var help: Menu = main.menus.farm_game.help_menu
			_expect(help.visible and not main.menus.farm_game.farm_menu.visible and help.selected_id() == FarmHelp.note(main.menus.farm_game.farm.weeks)[0],
				"How it works, on the page the note's about: %s" % help._subtitle.text)
			var was := help._subtitle.text
			_press("menu_down")
			_expect(help._subtitle.text != was and _texts(help).has(FarmHelp.page(help.selected_id())), "▼: the next page, %s" % help._subtitle.text)
			_press("menu_back"),
		func():
			var farm: Farm = main.menus.farm_game.farm
			_expect(main.menus.farm_game.farm_menu.visible and main.menus.farm_game.farm_menu.selected_id() == "help", "Esc: back to the farm")
			_date = farm.date
			_cash = farm.cash
			_press("menu_up")
			_expect(main.menus.farm_game.farm_menu.selected_id() == "week", "▲ to Feed to next Thursday")
			_press("menu_accept"),
		func():
			var farm: Farm = main.menus.farm_game.farm
			var north := farm.pastures()[0] as Pasture
			_expect(farm.date != _date and north.last_grazed > 0.0 and farm.head() + farm.died == Farm.START[0],  # (the odd one can die)
				"a week on the north pasture's winter grass: %.1f lb a day, %s" % [north.last_gain, north.describe_grass(farm.day)])
			_expect((_cash >= 0.0) == (farm.bank.last_interest == 0.0), "the week's interest on the loan: $%.2f" % farm.bank.last_interest)
			_press("menu_up", 3)
			_expect(main.menus.farm_game.farm_menu.selected_id() == "sell", "▲ ▲ ▲ to Cattle to sell")
			_press("menu_accept"),
		func():
			var sell: Menu = main.menus.farm_game.sell_menu
			var farm: Farm = main.menus.farm_game.farm
			_expect(sell.visible and sell.selected_id() == "pen0", "the cattle to sell, on pen 1")
			_press("menu_down", 4)
			_press("menu_right", 2)
			_expect(farm.pastures()[0].sell == "sorted", "▼ to the north pasture, ▶ ▶: to the sale, sorted")
			_expect(_texts(sell).has("North pasture steers, tops"), "the lots it makes: the bottoms and the tops")
			_press("menu_down", 2)
			_press("menu_right")
			_expect(farm.floor_share == 0.9, "▼ to your floor, ▶: 90% of what they're worth")
			_press("menu_down")
			_expect(sell.selected_id() == "haul" and sell.items[sell.selected].value == "The trucker", "▼ to how they get there: the trucker")
			_press("menu_down")
			_press("menu_accept"),
		func():
			_expect(main.menus.farm_game.farm_menu.visible and main.menus.farm_game.farm_menu.selected_id() == "sell"
				and main.menus.farm_game.farm.selling() == Farm.START[0] - main.menus.farm_game.farm.died, "Done: back to the farm, the north pasture's to sell")
			_press("menu_down", 2)
			_press("menu_accept"),
		func():
			var ring: SaleRingScreen = main.menus.farm_game.barn
			_expect(ring.visible and ring.farm == main.menus.farm_game.farm and ring.sale.date == main.menus.farm_game.farm.date,
				"Go to the sale: this Thursday's, buying for your farm")
			_expect(ring.sale.lots.filter(func(l: Lot): return l.mine()).size() == 2, "with your two lots in it")
			for i in 40:
				if ring.finished or ring.auction.lot.mine():
					break
				_press("menu_right")
			_expect(ring.auction.lot.mine() and ring.live() and ring._bid.text == "YOURS" and ring._bid.disabled,
				"→ to your own lot (%s): live, and no bidding on it" % ring.auction.lot.describe())
			_hold(2.5),
		func():
			var ring: SaleRingScreen = main.menus.farm_game.barn
			_expect(ring.auction.time > 2.0 and ring._ticker.text != "", "the auctioneer's selling them (%s)" % ring.chant(ring.auction))
			_cash = main.menus.farm_game.farm.cash
			var t := 0.0
			while not ring.auction.over() and t < 300.0:  # (the rest of the lot, at his pace)
				ring._process(0.05)
				t += 0.05
			var sold := ring.result.begins_with("Sold to ")
			_expect((sold and main.menus.farm_game.farm.cash > _cash) or (ring.result.begins_with("No sale") and main.menus.farm_game.farm.cash < _cash),
				ring.result)
			_press("menu_left"),
		func():
			var lunch: Menu = main.menus.farm_game.lunch_menu
			var ring: SaleRingScreen = main.menus.farm_game.barn
			_expect(lunch.visible and not ring.visible and _texts(lunch).has(main.menus.farm_game.lunch.lines[0]),
				"◀: out to the Lunchroom, the rest of the feeders sold (%s)" % main.menus.farm_game.lunch.lines[0])
			_cash = main.menus.farm_game.farm.cash
			_press("menu_up")
			_expect(lunch.selected_id() == "pie", "▲ to the pie (%s)" % lunch.items[lunch.selected].text)
			_press("menu_accept")
			_expect(is_equal_approx(main.menus.farm_game.farm.cash, _cash - 5.0) and main.menus.farm_game.lunch.overheard().size() == Lunchroom.FIRST + 1,
				"pie: $5, and one more thing overheard")
			_press("menu_back"),
		func():
			var ring: SaleRingScreen = main.menus.farm_game.barn
			_expect(ring.visible and not main.menus.farm_game.lunch_menu.visible and (ring.finished or ring.sale.segment(ring.index) != "Feeder cattle"),
				"Esc: back in the ring, %s" % ("the sale's over" if ring.finished else "on to the %s" % ring.sale.segment(ring.index).to_lower()))
			_press("menu_back"),
		func():
			_expect(main.menus.farm_game.farm_menu.visible, "Esc: back to the farm")
			_press("menu_back"),
		func():
			_expect(main.menus.farm_game.farm_title.visible and main.menus.farm_game.farm_title.selected_id() == "farm"
				and main.menus.farm_game.farm_title.items[0].text == "Continue", "Esc: the start screen, on Continue")
			_press("menu_down", 3)
			_expect(main.menus.farm_game.farm_title.selected_id() == "report" and main.menus.farm_game.farm_view.yard._to == FarmYard.POSES.mailbox,
				"▼ ×3 to Market report: the mailbox out at the road")
			_press("menu_accept"),
		func():
			var report: MarketReport = main.menus.farm_game.farm.report
			_expect(main.menus.farm_game.report_menu.visible and report != null and report.date == Farm.shift(main.menus.farm_game.farm.date, -7)
				and report.receipts > 0, "the market report: last Thursday's (this one's isn't over: %s head)" % (report.receipts if report else 0))
			_expect(_texts(main.menus.farm_game.report_menu).has("FEEDER STEERS & BULLS") and not report.early.is_empty(),
				"its feeders by weight, and next week's early consignments")
			_press("menu_back"),
		func():
			_expect(main.menus.farm_game.farm_title.visible and main.menus.farm_game.farm_title.selected_id() == "report", "Esc: the start screen, on Market report")
			_press("menu_back"),
		func():
			_expect(main.menus.hub.visible and main.menus.hub.selected_id() == "farm", "Esc again: the hub, on Your farm")
			_expect(not main.menus.farm_game.farm_view.visible and not get_viewport().disable_3d, "the farm put away, the world drawn again")
			_press("menu_down", 2)
			_expect(main.menus.hub.selected_id() == "records", "▼ ▼ to Records")
			_press("menu_accept"),
		func():
			_expect(main.menus.records.visible and main.menus.barn_records.text != "", "Records opens, with the sale barn's (%s)"
				% main.menus.barn_records.text.replace("\n", " / "))
			_press("menu_accept"),
		func():
			_expect(main.menus.hub.visible and main.menus.hub.selected_id() == "records", "and closes, back to the hub")
			_press("menu_up", 3)
			_expect(main.menus.hub.selected_id() == "driving", "▲ ×3 to Highways 1 & 22")
			_press("menu_accept"),
		func():
			_expect(main.menus.driving.title.visible and not main.menus.hub.visible, "the driving game's title screen")
			var settings_at := _line(main.menus.driving.title, "settings")
			_press("menu_down", settings_at)
			_expect(main.menus.driving.title.selected_id() == "settings", "▼ ×%d gets to Settings" % settings_at)
			_press("menu_accept"),
		func():
			_expect(main.menus.settings.visible and not main.menus.driving.title.visible, "Settings opens over the title")
			_press("menu_right")
			_expect(Settings.preset == "high", "◀ ▶ changes the graphics (now %s)" % Settings.preset)
			_expect(get_viewport().msaa_3d == Viewport.MSAA_2X, "High turns on anti-aliasing")
			_press("menu_left")
			_press("menu_back"),
		func():
			_expect(main.menus.driving.title.visible and main.menus.driving.title.selected_id() == "settings", "Esc goes back to the title")
			_press("menu_down")
			_expect(main.menus.driving.title.selected_id() == "hub", "▼ to Back to Kalona")
			_press("menu_up", 2)
			_press("menu_accept"),
		func():
			_expect(main.menus.records.visible, "Records opens")
			_press("menu_accept"),
		func():
			_expect(main.menus.driving.title.visible, "and closes")
			_press("menu_up")
			_expect(main.menus.driving.title.selected_id() == "practice", "▲ to Practice")
			_press("menu_accept"),
		func():
			_expect(main.garage.visible and main.garage.practice, "Practice opens the garage for a practice run")
			_press("menu_down", 3)
			_press("menu_right", 4)
			_expect(main.garage.start_index == 4, "◀ ▶ picks where to start (mile %d)" % main.garage.start_index)
			_press("menu_accept"),
		func():
			var mile: float = main.route.mile_at(main.car.station)
			_expect(main.hud.visible and not main.garage.visible, "the run starts")
			_expect(absf(mile - 4.0) < 0.1, "at mile 4 (%.2f)" % mile)
			_expect(main.tracker.practice and main.hud.practice, "as practice")
			Input.action_press("accelerate")
			Input.action_press("horn"),
		func(): _hold(3.0),
		func():
			_expect(main.car.forward_speed() > 8.0, "the gas works (%.0f mph)" % (main.car.forward_speed() * Hud.MPH))
			_expect(main.car.horn, "so does the horn")
			_expect(main.tracker.running(), "the clock's running")
			Input.action_release("accelerate")
			Input.action_release("horn")
			main.cops.chase_from_behind()
			_expect(main.cops.chasing(), "a deputy's on your tail")
			_press("pause"),
		func():
			_expect(get_tree().paused and main.menus.driving.pause.visible, "Esc pauses, with the pause menu")
			_press("menu_down", 2)
			_press("menu_accept"),
		func():
			_expect(not get_tree().paused and main.garage.visible and main.garage.practice, "Change car goes to the garage (still practice)")
			_expect(not main.cops.chasing() and not main.cops.siren.on, "and the deputy doesn't follow you there")
			_press("menu_back"),
		func():
			_expect(main.menus.driving.title.visible and not main.garage.visible, "Esc in the garage goes back to the title")
			_expect(not main.tracker.practice, "and that's the end of practice")
			_expect(main.menus.driving.title.selected_id() == "drive", "Drive is picked")
			_press("menu_accept"),
		func():
			_expect(main.garage.visible and not main.garage.practice, "Drive opens the garage for a real run")
			_press("menu_accept"),
		func():
			_expect(main.car.station < main.route.start_station, "a real run starts behind the Kalona line")
			_expect(main.tracker.counts() and not main.hud.practice, "and counts")
			_press("pause"),
		func():
			_expect(main.menus.driving.pause.visible, "paused again")
			_press("menu_up", 2)
			_expect(main.menus.driving.pause.selected_id() == "title", "▲ ▲ to Quit to the title screen")
			_press("menu_accept"),
		func():
			_expect(main.menus.driving.title.visible and not get_tree().paused, "back at the title screen, unpaused")
			_challenge = _challenge_here()
			main.menus.driving.challenge_day = _challenge.date
			_press("menu_down")
			_expect(main.menus.driving.title.selected_id() == "challenge", "▼ to Daily challenge")
			_press("menu_accept"),
		func():
			_expect(main.menus.driving.daily.visible, "the daily challenge's card (%s: %s, %s)" % [_challenge.date, _challenge.car, _challenge.condition])
			_press("menu_accept"),
		func():
			_expect(main.hud.visible and not main.menus.any_open() and main.challenge != null and main.hud.challenge,
				"Drive it starts the challenge")
			_expect(main.car.stats.id == _challenge.car and main.condition.id == _challenge.condition,
				"in its car and condition (%s, %s)" % [main.car.stats.id, main.condition.id])
			_expect(main.car.station < main.route.start_station and main.tracker.counts(), "from Kalona, a run that counts")
			_expect(main._seed == _challenge.seed_value, "on the day's seed")
			_traps = main.cops.traps.map(func(t): return t.station)
			_press("restart"),
		func():
			_expect(main.challenge != null and main._seed == _challenge.seed_value, "R: the challenge again, the same seed")
			_expect(main.cops.traps.map(func(t): return t.station) == _traps, "and the speed traps in the same places (%s)" % [_traps])
			_press("pause"),
		func():
			_press("menu_up", 2)
			_press("menu_accept"),
		func():
			_expect(main.menus.driving.title.visible and main.challenge == null and not main.hud.challenge, "quit to the title: the challenge is over")
			_expect(main.car.stats.id == main.garage.current_car(), "and the garage's car is back")
			for i in main.menus.driving.title.items.size():
				if main.menus.driving.title.selected_id() != "hub":
					_press("menu_down")
			_expect(main.menus.driving.title.selected_id() == "hub", "▼ to Back to Kalona")
			_press("menu_accept"),
		func():
			_expect(main.menus.hub.visible and not main.menus.driving.title.visible, "Back to Kalona: the hub again")
			if not main.world.landmarks.caseys.is_empty():
				_expect(main.store.camera.current and main.car.driver == null, "in the Casey's, the title's car parked")
			_finish(),
	]


## A day whose challenge is on this route (the walk can't build the world again).
func _challenge_here() -> Challenge:
	var t := Time.get_unix_time_from_datetime_string(Challenge.today() + "T12:00:00")
	for i in 60:
		var c := Challenge.for_date(Time.get_date_string_from_unix_time(t + i * 86400))
		if c.route == Routes.current:
			return c
	return Challenge.for_date(Challenge.today())


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		return
	if _steps.is_empty():
		return
	var step: Callable = _steps.pop_front()
	step.call()
	_wait = maxf(_wait, 0.25)  # a few frames for the screens to react


## Press (and let go of) a button `times` times.
func _press(action: String, times := 1) -> void:
	for i in times:
		for pressed: bool in [true, false]:
			var e := InputEventAction.new()
			e.action = action
			e.pressed = pressed
			Input.parse_input_event(e)
		Input.flush_buffered_events()


## Every label's text in a control and under it.
static func _texts(node: Node) -> Array[String]:
	var out: Array[String] = []
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		out.append_array(_texts(child))
	return out


## Where a menu's line is.
static func _line(menu: Menu, id: String) -> int:
	return menu.items.find_custom(func(it): return it.id == id)


func _hold(seconds: float) -> void:
	_wait = seconds


func _expect(ok: bool, what: String) -> void:
	_log.append(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_problems.append(what)


func _finish() -> void:
	print("QA menus:")
	for line in _log:
		print(line)
	if _problems.is_empty():
		print("QA OK")
		get_tree().quit(0)
	else:
		print("QA FAIL: %d problems" % _problems.size())
		get_tree().quit(1)
