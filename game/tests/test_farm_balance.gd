extends "res://tests/test_case.gd"
## The farm bot (farm_bot.gd: docs/BACKLOG.md A2) keeps working as the game changes: it buys
## through the real ring and sells on the notebook's plans, and what the plans said a pen
## would make is about what it made. And the pace the farm was tuned to (docs/BACKLOG.md A3),
## broadly, on one seed: a sensible plan makes money its first year. (The full table on many
## seeds is farm_balance.gd's, by hand: too slow for every run.)


func test_the_bot_plays_half_a_year() -> void:
	var bot_script := load("res://tests/farm_bot.gd")
	var screen: SaleRingScreen = bot_script.ring((Engine.get_main_loop() as SceneTree).root)
	var bot = bot_script.new(bot_script.START, 1, "feeders", screen)
	bot.play(26)
	check(bot.worth.size() == 27 and bot.broke < 0, "26 weeks played, not broke (%s)" % [bot.worth])
	check(bot.bought > 0 and bot.sold > 0, "it bought (%d head) and sold (%d)" % [bot.bought, bot.sold])
	var plan := 0.0
	var made := 0.0
	var head := 0
	for b: Dictionary in bot.books:
		plan += b.plan
		made += b.made
		head += b.head
	print("    (%d pens sold out, %d head: planned $%.0f, made $%.0f)" % [bot.books.size(), head, plan, made])
	check(bot.books.size() >= 2, "pens bought, fed and sold out (%d)" % bot.books.size())
	check(absf(made - plan) < 150.0 * head, "made about what the plans said: $%.0f against $%.0f, on %d head" % [made, plan, head])
	screen.free()


func test_a_sensible_plan_makes_money_its_first_year() -> void:
	var bot_script := load("res://tests/farm_bot.gd")
	var screen: SaleRingScreen = bot_script.ring((Engine.get_main_loop() as SceneTree).root)
	var bot = bot_script.new(bot_script.START, 1, "choosy", screen)
	bot.play(52)
	var start: float = bot.worth[0]
	var year: float = bot.worth[52]
	# (A3's table, on 8 seeds: $75,000 to $113,000 at week 52, from about $52,600.)
	check(bot.broke < 0 and year > start + 15000.0, "choosy, a year: worth $%.0f, from $%.0f" % [year, start])
	check(year < start + 100000.0, "but not past belief")
	screen.free()


func test_hay_they_wont_feed_is_sold() -> void:
	var bot_script := load("res://tests/farm_bot.gd")
	var screen: SaleRingScreen = bot_script.ring((Engine.get_main_loop() as SceneTree).root)
	var bot = bot_script.new(bot_script.START, 1, "start", screen)
	bot.play(52)
	var sales: Array = bot.trace.filter(func(t: String): return t.contains(" HAY "))
	check(bot.hay_sold >= Farm.HAY_LOT and not sales.is_empty(), "the start plan's pens are empty by summer: it sells its hay (%d bales: %s)" % [
		bot.hay_sold, sales.back() if not sales.is_empty() else "none"])
	check(bot.farm.bales() < 2.0 * Farm.HAY_LOT, "and a year on, it's not piling up in the barn (%d bales)" % roundi(bot.farm.bales()))
	screen.free()
