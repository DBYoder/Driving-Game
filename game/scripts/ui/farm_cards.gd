class_name FarmCards
## The farm game's cards, the bodies of its screens: your farm's week, the pens to the sale,
## the rations, the hay, the pastures, the bank, the market report, the neighbor's note and
## the daily sale's (FarmMenus puts them up).

const SELL_ROWS := 5  ## lots the sell screen lists (the most that fit)
const HAY_ROWS := 5  ## stacks the hay screen lists
const FARM_NEWS := 4  ## lines of the week's news on the farm's screen, at the most
const NOTE_WIDTH := 380  ## the neighbor's note, pinned beside the farm's week (its text)


## The pens and pastures (what's in them, how they're doing, what they're worth), the grass,
## and the week's news.
static func farm_card(farm_: Farm, market_: CattleMarket, news := FARM_NEWS) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["", "Avg", "Gain a day", "Cost a lb", "Flesh", "Worth today", "Into them"]]
	for pen: Pen in farm_.pens:
		if pen.cattle.is_empty():
			continue
		var fat := pen.finished().size()
		rows.append([pen.name, "%s#" % Hud._fmt(int(pen.weight())), Farm._lb(pen.last_gain) if pen.last_gain != 0.0 else "—",
			"$%.2f" % pen.cost_of_gain() if pen.cost_of_gain() > 0.0 else "—",
			"%.1f" % pen.flesh() if fat == 0 else "Fat: %d%% Choice" % roundi(pen.grades().x * 100.0),
			SaleRingScreen._money(pen.worth(market_, farm_.day)), SaleRingScreen._money(pen.into())])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	if rows.size() > 1:
		box.add_child(center)
	var grass: Array[String] = []
	for p: Pen in farm_.pastures():
		var thistles := (p as Pasture).thistles
		grass.append("%s: %s%s" % [p.name, (p as Pasture).describe_grass(farm_.day),
			", thistles %d%%" % roundi(thistles * 100.0) if thistles >= Farm.THISTLES_SHOWN else ""])
	var line := CarSelect._label("Grass:  " + "     ".join(grass), 15, Look.INK)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(line)
	var w := farm_.weather.week(farm_.date)
	var sky := CarSelect._label(("This week:  %s.  %s" % [FarmWeather.describe(w),
		FarmWeather.describe_ground(w) if Pasture.growing(farm_.day) else ""]).strip_edges(), 15, Look.INK)
	sky.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sky)
	for note: String in farm_.notes.slice(0, news):  # (the overdraft, then the pens' news, first)
		var label := CarSelect._label(note, 14, Look.SOFT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 720
		box.add_child(label)
	return box


## The neighbor's note, on a slip of its own: "A note from Arlen, down the road", then what he says.
static func note_slip(text: String) -> PanelContainer:
	var slip := PanelContainer.new()
	Look.on_paper(slip, 12.0, true)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(CarSelect._label("A note from %s, down the road:" % FarmHelp.NEIGHBOR, 14, Look.RED))
	var label := CarSelect._label(text, 15, Look.INK)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = NOTE_WIDTH
	box.add_child(label)
	slip.add_child(box)
	slip.name = "Note"
	return slip


## The lots your pens would make at the sale, what they'd bring and your floor on them, and
## what the barn takes.
static func sell_card(farm_: Farm, market_: CattleMarket) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var lots := farm_.consign(market_)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 2)
	var rows: Array = [["Lot", "Head", "Weights", "Looks", "Worth about", "Your floor"]]
	for lot: Lot in lots.slice(0, SELL_ROWS):
		var span := Vector2(INF, 0.0)
		for a: Bovine in lot.cattle:
			span = Vector2(minf(span.x, a.weight), maxf(span.y, a.weight))
		var kind: String = {CattleMarket.COW: "cows", CattleMarket.BRED: "bred cows", CattleMarket.BULL: "bulls"}.get(lot.kind,
			Lot.SEX_WORDS.get(lot.sex, ["", "cattle"])[1])
		var worth := market_.price(lot.kind, farm_.day, lot.quality, lot.weight, lot.sex, lot.holstein)
		rows.append(["%s %s%s" % [lot.from, kind, ", " + lot.cut if lot.cut != "" else ""], str(lot.head),
			"%s–%s#" % [Hud._fmt(int(span.x)), Hud._fmt(int(span.y))], "uneven" if lot.uneven() else "even",
			SaleRingScreen.price_text(snappedf(worth, 0.25), lot.kind), SaleRingScreen.price_text(lot.floor, lot.kind) if lot.floor > 0.0 else "—"])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 15 if r == 0 else 17, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	if rows.size() > 1:
		box.add_child(center)
	if lots.size() > SELL_ROWS:
		var more := lots.slice(SELL_ROWS)
		var label := CarSelect._label("and %d more lots, %d head" % [more.size(), more.reduce(func(n: int, l: Lot): return n + l.head, 0)], 15, Look.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	var notes := "Buyers pay more for an even lot, and for numbers: fewer than %d feeders in a lot bring less. " % Lot.SMALL \
		+ ("The barn takes %s of what they bring, $%d a head yardage and the $%d checkoff; the trucking there's $%d a head. " \
		+ "Under your floor they come home, at $%d a head and the trucking back.") % [Notebook.commission(), roundi(Farm.YARDAGE),
		roundi(Notebook.CHECKOFF), roundi(Farm.TRUCKING), roundi(Farm.NO_SALE_FEE)]
	if lots.is_empty():
		notes = "Nothing to sell yet: ◀ ▶ on a pen to send it to the sale. " + notes
	var label := CarSelect._label(notes, 15, Look.SOFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 720
	box.add_child(label)
	return box


## What each ration'd do for each pen this time of year: lb a day a head, and what a lb on
## costs.
static func rations_card(farm_: Farm) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 2 + Growth.ORDER.size()
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["", "Avg"] + Growth.ORDER.map(func(r: String): return Growth.RATIONS[r].name)]
	for pen: Pen in farm_.drylots():
		if pen.cattle.is_empty():
			continue
		var row: Array = [pen.name, "%s#" % Hud._fmt(int(pen.weight()))]
		var a: Bovine = pen.cattle[0]
		for r: String in Growth.ORDER:
			var gain := Growth.day_gain(pen.weight(), a.sex, r, farm_.day, 1.0, a.kind != CattleMarket.FEEDER)
			row.append("%s, $%.2f a lb" % [Farm._lb(gain), Growth.day_cost(pen.weight(), r, Growth.HAY_IN, farm_.market.corn) / gain] if gain > 0.05 else Farm._lb(gain))
		rows.append(row)
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	if rows.size() > 1:
		box.add_child(center)
	var notes := "Grass hay holds them, and takes flesh off. Hay & corn grows a calf without fleshing it: for feeders going " \
		+ "back through the ring. Corn & distillers puts on the most, and flesh with it: for finishing (feeder buyers dock a " \
		+ "fleshy calf). A lb a day a head as they are now, on average hay bought in and corn at %s; on grass, the move screen.\n" \
			% MarketCycle.corn_text(farm_.market.corn) \
		+ "Shots as they come home take some of the shipping fever off, and buyers pay more for \"double vacc, weaned\". " \
		+ "Straw, in a week under %d°F or in the mud, keeps off some of the cold and half of what the mud costs." % roundi(Farm.BED_COLD) \
		+ (" You've lost %d head." % farm_.died if farm_.died > 0 else "")
	var label := CarSelect._label(notes, 15, Look.SOFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 720
	box.add_child(label)
	return box


## The pastures (their grass, how it's growing, what's on it, how long it lasts them) and what
## moving `from`'s cattle `to` would do.
static func move_card(farm_: Farm, from: Pen, to: Pen) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["", "Grass an acre", "Growing a day", "Thistles", "On it", "It lasts them"]]
	for pen: Pen in farm_.pastures():
		var p := pen as Pasture
		var left := p.weeks_left(farm_.day)
		rows.append([p.describe_land(), "%s lb" % Hud._fmt(int(snappedf(p.grass, 50.0))),
			"%d lb" % roundi(p.growth(farm_.day)) if Pasture.growing(farm_.day) else "not growing",
			"%d%%" % maxi(roundi(p.thistles * 100.0), 1), p.describe() if not p.cattle.is_empty() else "resting",
			Pasture.weeks_text(left) if not p.cattle.is_empty() else "—"])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	box.add_child(center)
	var lines: Array[String] = []
	if from and to:
		var n := mini(from.cattle.size(), to.room())
		var going: Array[Bovine] = []
		going.assign(from.cattle.slice(0, n))
		var a: Bovine = from.cattle[0]
		var now := Growth.day_gain(from.weight(), a.sex, from.ration, farm_.day, 1.0, a.kind != CattleMarket.FEEDER)
		var then := Growth.day_gain(from.weight(), a.sex, to.ration, farm_.day, 1.0, a.kind != CattleMarket.FEEDER)
		var move := "Moving %s: %d head to %s, %s a day a head on %s (%s on %s now)" % [from.name, n, to.name, Farm._lb(then),
			String(Growth.RATIONS[to.ration].name).to_lower(), Farm._lb(now), String(Growth.RATIONS[from.ration].name).to_lower()]
		if to is Pasture:
			move += "; the grass'd last them %s." % Pasture.weeks_text((to as Pasture).weeks_left(farm_.day, going)).trim_prefix("it ")
		else:
			move += "."
		lines.append(move)
	lines.append("A head an acre at the most. The grass grows from April, most in May, slows in the summer and comes again in " \
		+ "the fall; from November what's standing weathers and isn't much feed. Grazed under %s lb an acre, it's overgrazed, " % \
		Hud._fmt(int(Pasture.RESIDUAL)) + "and grows less next year till it's rested.")
	for text: String in lines:
		var label := CarSelect._label(text, 15, Look.SOFT if text != lines[0] or not (from and to) else Look.INK)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 720
		box.add_child(label)
	return box


## The hay in your barn (each stack: what it is, how many bales, what it feeds like, what it
## cost and what it'd bring), how long it lasts, and the hay ground.
static func hay_card(farm_: Farm) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["In your barn", "Bales", "Feeds like", "Cost a bale", "Worth today"]]
	for h: Hay in farm_.hay.slice(0, HAY_ROWS):
		rows.append([h.describe_kind(), str(Hay.count(h.bales)), "%d%%" % roundi(h.feed_value() * 100.0),
			"$%d" % roundi(h.cost), "$%d" % roundi(farm_.market.hay(h.kind, farm_.day, h.quality))])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	if rows.size() > 1:
		box.add_child(center)
	var lines: Array[String] = []
	if farm_.hay.size() > HAY_ROWS:
		lines.append("and %d more stacks" % (farm_.hay.size() - HAY_ROWS))
	var week := farm_.hay_a_week()
	if farm_.hay.is_empty():
		lines.append("No hay in the barn: it's bought in for the pens at %s delivered." % SaleRingScreen.price_text(farm_.hay_in_price(), CattleMarket.HAY))
	elif week > 0.0:
		lines.append("The pens go through about %s bales a week: %s." % ["%.1f" % week if week < 10.0 else str(roundi(week)),
			"it lasts " + Pasture.weeks_text(farm_.hay_weeks()).trim_prefix("about ")])
	var field := farm_.hay_field
	var ground := "%s, %d acres (rented): %s lb an acre standing" % [field.name, roundi(field.acres), Hud._fmt(int(snappedf(field.standing, 50.0)))]
	if field.can_cut(farm_.day):
		ground += "; cut now, about %d bales, %s" % [field.bales_now(), Hay.grade(field.quality_now())]
	elif Pasture.growing(farm_.day):
		ground += ", growing %d lb a day" % roundi(Pasture.rate(farm_.day) * HayField.YIELD)
	else:
		ground += ", not growing"
	lines.append(ground + (" (%d cut this year)." % field.cuttings if field.cuttings > 0 else "."))
	for text: String in lines:
		var label := CarSelect._label(text, 16, Look.INK)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 760
		box.add_child(label)
	var notes := CarSelect._label(("Cut it young and it's good hay, but less of it; past its bloom (%s lb an acre) it's coarser. Rain on " \
		+ "hay that's down takes the best of it. Mowing and raking's $%d an acre, baling $%d a bale. Out of hay, the pens get it bought in, " \
		+ "delivered. What you sell goes through the hay sale on the end, at your floor: the barn takes %d%%, the hauling's $%d a bale.") % [
		Hud._fmt(int(HayField.PRIME)), roundi(HayField.MOW), roundi(HayField.BALING), roundi(HaySale.COMMISSION * 100.0), roundi(Farm.HAY_HAUL)],
		15, Look.SOFT)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.custom_minimum_size.x = 760
	box.add_child(notes)
	return box


## The pastures (BACKLOG A22): each one's grass, how it's doing, its thistles and when it was
## last sprayed; and when and how thistles are sprayed, and what it costs.
static func pastures_card(farm_: Farm) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["", "Grass", "Growing", "Thistles", "Last sprayed", "Clover"]]
	for pen: Pen in farm_.pastures():
		var p := pen as Pasture
		rows.append([p.describe_land(), "%s lb an acre" % Hud._fmt(int(snappedf(p.grass, 50.0))),
			"%d%%" % roundi(p.growing_share() * 100.0), "%d%%" % maxi(roundi(p.thistles * 100.0), 1),
			Challenge.describe_date(p.sprayed_on).trim_prefix("Thursday, ") if p.sprayed_on != "" else "never", Pasture.clover_text(p)])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	box.add_child(center)
	var notes := CarSelect._label(("Musk and Canada thistle: noxious weeds under Iowa's weed law. The cattle graze round them, so a " \
		+ "pasture grows that much less grass (Growing: of a healthy one's), and they spread every summer, faster where it's " \
		+ "overgrazed. Sprayed with 2,4-D as rosettes, in the spring before they bolt or in the fall, most of them die; bolted and " \
		+ "in flower, about half. Some always come back from the seed in the ground. A custom rig's $%.2f an acre, the 2,4-D " \
		+ "$%.2f an acre: with a drone of your own, you'd only buy the 2,4-D. Red clover frost seeded in February or March " \
		+ "($%.2f an acre of seed, flown on for $%.2f) comes up in the spring, and a stand grows about a third more grass for " \
		+ "two summers. 2,4-D kills most of the clover it lands on.") % [Pasture.HIRE, Pasture.PRODUCT,
		Pasture.SEED_LB * Pasture.SEED_PRICE, Pasture.HIRE_SEED], 15, Look.SOFT)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.custom_minimum_size.x = 760
	box.add_child(notes)
	return box


## Your money and the loan, what you're worth (and were at the last review), and what the
## interest, the barn and the trucking have taken since.
static func bank_card(farm_: Farm) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var bank := farm_.bank
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 0)
	var loan := Bank.loan(farm_.cash)
	var rows: Array = [
		["On the operating loan" if loan > 0.0 else "In the bank", SaleRingScreen._money(absf(farm_.cash))],
		["Your line", "%s at %s%% a year: %s" % [SaleRingScreen._money(bank.line), ("%.1f" % (Bank.RATE * 100.0)).trim_suffix(".0"),
			"%s over it" % SaleRingScreen._money(bank.over(farm_.cash)) if bank.over(farm_.cash) > 0.0
			else "%s left on it" % SaleRingScreen._money(bank.line - loan)]],
		["Your cattle, at this week's prices", SaleRingScreen._money(farm_.worth(farm_.market))],
		["Your hay, at this week's prices", SaleRingScreen._money(farm_.hay_worth())],
		["What you're worth", "%s (%s %s)" % [SaleRingScreen._money(farm_.net_worth()),
			"at the review, " + Challenge.describe_date(bank.reviewed) if bank.reviewed != "" else "to start with",
			SaleRingScreen._money(bank.worth_then)]],
		["", ""],
		["SINCE %s" % ("THE REVIEW" if bank.reviewed != "" else "YOU STARTED"), ""],
		["Interest", SaleRingScreen._money(bank.interest)]]
	for fee: String in Bank.FEES:
		if bank.fees.get(fee, 0.0) > 0.0:
			rows.append([Bank.FEE_NAMES[fee], SaleRingScreen._money(bank.fees[fee])])
	for what: String in Bank.EARNED:
		if bank.earned.has(what):
			rows.append(["%s pay, off the farm" % Bank.EARNED_NAMES[what], DusterRecords.money(bank.earned[what])])
	for row: Array in rows:
		for i in 2:
			if row[0] == "":  # (a gap, not a line's height: the bank's screen fits 720 high with every fee on it)
				var gap := Control.new()
				gap.custom_minimum_size.y = 8
				grid.add_child(gap)
				continue
			var label := CarSelect._label(row[i], 16, Look.RED if row[0].begins_with("SINCE") or i == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	box.add_child(center)
	var notes := CarSelect._label(("What you spend comes out of your own money first, then off the line; what comes in pays the loan " \
		+ "down first. It's %s%% a year on the loan, and %d%% more on anything over the line. Over it, %s calls: nothing more bought " \
		+ "till you're back under, and %d weeks over, he sends your cattle to the sale. Each February he goes over your year and sets " \
		+ "the line for the next: %d times what you're worth, up to %s.") % [("%.1f" % (Bank.RATE * 100.0)).trim_suffix(".0"),
		roundi(Bank.PENALTY * 100.0), Bank.BANKER, Bank.CALL_WEEKS, roundi(Bank.LEVERAGE), SaleRingScreen._money(Bank.MOST)], 15, Look.SOFT)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.custom_minimum_size.x = 720
	box.add_child(notes)
	return box


## The report as the barn lays it out: the fat cattle, cows, bulls and bred cows down the left,
## the feeders down the right, and the early consignments under them.
static func report_card(report: MarketReport) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(columns)
	for sections: Array in [["Fat cattle", "Holstein steers", "Market cows", "Bulls", "Bred cows & pairs"],
			["Feeder steers & bulls", "Feeder heifers"]]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 1)
		columns.add_child(column)
		for section: String in sections:
			if not report.rows.has(section):
				continue
			column.add_child(CarSelect._label(section.to_upper(), 14, Look.RED))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 18)
			grid.add_theme_constant_override("v_separation", 0)
			for row: Array in report.rows[section]:
				for text: String in report.row_text(section, row):
					var label := CarSelect._label(text, 15, Look.INK)
					label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
					grid.add_child(label)
			var center := CenterContainer.new()
			center.add_child(grid)
			column.add_child(center)
		if sections[0] == "Feeder steers & bulls":
			for top: String in report.tops:
				var label := CarSelect._label(top, 14, Look.SOFT)
				label.custom_minimum_size.y = 0
				column.add_child(label)
	if not report.early.is_empty():
		box.add_child(CarSelect._label("EARLY CONSIGNMENTS FOR %s" % report.early_title().to_upper(), 14, Look.RED))
		var early := CarSelect._label("  ·  ".join(report.early), 14, Look.INK)
		early.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		early.custom_minimum_size.x = 760
		box.add_child(early)
	return box


## What the day's daily sale is (the order you've come to fill), and its ten best days so
## far (`board`: {} while they're on their way; not ok with error "off": no leaderboard
## here, so none).
static func sale_card(day: String, board: Dictionary) -> Control:
	var sale := SaleRingScreen.daily_sale(day, CattleMarket.new())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	for line: Array in [["%s at the Kalona Sales Barn" % sale.describe_date(), 24, Look.INK],
			["Your order: %s, %s to spend" % [sale.describe_order(), SaleRingScreen._money(sale.order.budget)], 20, Look.INK],
			["The lots and the buyers' minds are the same for everyone today. Your score: what you buy makes, less $%d a head you're short." % int(SaleDay.SHORT), 16, Look.SOFT]]:
		var label := CarSelect._label(line[0], line[1], line[2])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 640
		box.add_child(label)
	if board.get("error", "") == "off":
		return box
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)
	box.add_child(CarSelect._label("TODAY'S TEN BEST", 18, Look.RED))
	box.add_child(CarSelect._label("Loading...", 16, Look.SOFT) if board.is_empty() else sales_table(board))
	return box


## A day's ten best daily sales (or daily jobs: `none` says there are none yet): name and score.
static func sales_table(board: Dictionary, none := "No sales yet today: be the first", halves := 1) -> Control:
	if not board.get("ok", false):
		return CarSelect._label("Couldn't reach the leaderboard (%s)" % board.get("error", "?"), 18, Look.SOFT)
	var entries: Array = board.get("scores", [])
	if entries.is_empty():
		return CarSelect._label(none, 16, Look.SOFT)
	# In `halves` side by side (the first half down the left), for a screen short of room.
	var grid := GridContainer.new()
	grid.columns = 3 * halves
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 1)
	var rows := ceili(entries.size() / float(halves))
	for row in rows:
		for half in halves:
			var i := row + half * rows
			var texts := ["", "", ""]
			if i < entries.size():
				var e: Dictionary = entries[i]
				texts = ["%d." % (i + 1), String(e.get("name", "")), SaleRingScreen._signed(float(e.get("score", 0)))]
			for n in 3:
				var label := CarSelect._label(texts[n], 16, Look.INK)
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				if n == 0 and half > 0:
					label.custom_minimum_size.x = 48.0  # (a gap between the halves)
					label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	return center
