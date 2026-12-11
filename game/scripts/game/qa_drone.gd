class_name QaDrone
extends Node
## A scripted walk through a drone job (docs/BACKLOG.md A21), the way a player would go:
##   HighwayOne --headless --fixed-fps 60 -- --qa-drone --route=highway22
## Crop dusting's Drone jobs line → the DJI Agras T25 on its pad by the truck at a strip of
## field → the bot (DroneBot) takes off and flies the strip's passes in M+, back to the truck
## for a fresh battery and the tank filled, and lands on the pad: paid (the job card) → the
## next job (the truck by another field) → the three views → into the ground in Manual (a
## crash, back on the pad) → Route mode (A23): go, and it flies the field by itself, till a
## touch of the stick stops it → the pause menu's lines for the drone, Start over at the truck,
## Back to Kalona (the car and the hub put back) → Whole fields (A24): the DJI Agras T50 at a
## farmer's 18 acres, flown by its route a while, and Back to Kalona → your own farm's Creek pasture (BACKLOG A22),
## from its Pastures screen: the truck in the pasture, the bot sprays its thistle patches and
## lands, and the farm's screen is back with them cleared and the 2,4-D paid for → the North
## pasture, left from the pause menu's Back to your farm, nothing sprayed → February: the North
## pasture frost seeded with clover, the drone's spreader on (the late winter's look), the bot
## seeding part of it, Back to your farm (what's seeded kept and its seed paid for) → flown
## again, starting with that seeded, and left. Checks each does what it should; prints a report
## and exits 0/1. In real time: the jobs are about twenty minutes of the game's clock.

const DAY := "2026-07-13"  ## the day's wind (Wind): south-west at 7 mph
const JOB_LIMIT := 1.6  ## the job should be done in this many of its par
const FARM_DAY := "2027-05-10"  ## your farm's day: the thistles rosettes, the time to spray them
const THISTLES := 0.03  ## the Creek pasture's share in thistles: a short job
const SEED_DAY := "2027-02-11"  ## frost seeding time
const SEEDING := 120.0  ## s of the North pasture's seeding flown (a piece of it)
const ROUTE_FOR := 45.0  ## s of the next job flown by its route

var main: Node
var _steps: Array[Callable] = []
var _wait := 0.0
var _until := Callable()
var _problems: Array[String] = []
var _log: Array[String] = []
var _bot: DroneBot
var _crash := ""
var _first := ""  ## the first job's title
var _views: Array[String] = []
var _lowest_battery := 1.0
var _farm: Farm  ## your own (not saved)
var _money := 0.0  ## the farm's, before the drone
var _seeded := 0  ## squares of the North pasture seeded on the first flight
var _wet := 0  ## squares wet before the route


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var flight: DroneFlight = main.drone_flight
	flight.crashed.connect(func(why: String): _crash = why)
	flight.camera.view_changed.connect(func(view: String): _views.append(view))
	flight.day = DAY
	_steps = [
		func():
			_expect(flight.available(), "this route has the airpark")
			var hub: Menu = main.menus.hub
			_expect(hub.visible, "the game's at the hub")
			hub.open(QaMenus._line(hub, "duster"))
			hub.accept()
			var title: Menu = main.menus.duster_title
			_expect(title.visible and title.items.map(func(it): return it.id) == ["today", "free", "drone", "fields", "hangar", "back"],
				"Crop dusting: today's job, free jobs, drone jobs or the hangar")
			title.open(QaMenus._line(title, "drone"))
			title.accept()
			_hold(1.0),
		func():
			var order := flight.order
			var drone := flight.drone
			_expect(flight.active and drone.visible and flight.truck.visible and flight.hud.visible and flight.camera.current,
				"Drone jobs: the drone, the truck, the controller's screen and the pilot's view")
			_expect(order != null and order.machine == "drone" and order.swath == SprayDrone.SWATH and order.acres() > 3.0
				and order.acres() < 4.5, "the job: %s, %.1f acres" % [order.title if order != null else "none", order.acres() if order != null else 0.0])
			_expect(flight.on_pad() and not drone.motors and drone.tank == 1.0 and drone.battery == 1.0, "on the pad by the truck, full")
			_expect(flight.camera.view_name() == "From the truck" and flight.camera.global_position.distance_to(flight.truck.pilot_eye()) < 0.1,
				"looking from where the pilot stands")
			_expect(_texts(flight.hud).contains("Left stick up (Shift) to take off"), "the gauges say how to start")
			_expect(main.menus.driving.pause.items[_line("restart")].text == "Start over at the truck", "the pause menu's for the drone")
			_first = order.title
			_bot = DroneBot.new()
			_bot.plan(order, flight.truck.pad())
			flight.pilot = _bot
			drone.driver = _bot
			_hold(order.par() * JOB_LIMIT + 60.0, func() -> bool: return flight.paid),
		func():
			var order := flight.order
			var card: Menu = main.menus.job_card
			_expect(flight.paid and card.visible and get_tree().paused, "the strip done and landed on the pad: paid, the job card's up")
			_expect(_crash == "" and order.crashes == 0, "no crash on the way (%s)" % _crash)
			_expect(order.coverage() >= WorkOrder.DONE_AT, "%d%% of it wet" % roundi(order.coverage() * 100.0))
			_expect(_bot.refills >= 1 and _lowest_battery > SprayDrone.CRITICAL, "back to the truck %d time(s) for a battery and a tank (the battery never under %d%%)" % [
				_bot.refills, roundi(_lowest_battery * 100.0)])
			_expect(order.drift_share() < 0.08 and order.complaints().is_empty(), "%d%% drifted off it, and no complaints" % roundi(order.drift_share() * 100.0))
			_expect(order.elapsed < order.par() * JOB_LIMIT, "flown in %s against a par of %s" % [WorkOrder.clock(order.elapsed), WorkOrder.clock(order.par())])
			var pay := order.pay()
			_expect(pay.total > 0.0 and _texts(card).contains(order.title), "the job card: %s (%s flying it, %s of product wasted)" % [
				DusterRecords.money(pay.total), DusterRecords.money(pay.fee), DusterRecords.money(pay.wasted)])
			card.open(QaMenus._line(card, "next"))
			card.accept()
			_hold(1.0),
		func():
			var order := flight.order
			_expect(flight.active and not get_tree().paused and order != null and order.title != _first and order.wet == 0 and flight.on_pad(),
				"the next job: %s, the drone on the pad by the truck there" % (order.title if order != null else "none"))
			flight.pilot = DronePilot.new()
			flight.drone.driver = null
			for i in 3:
				var press := InputEventAction.new()
				press.action = "camera_next"
				press.pressed = true
				flight.camera._unhandled_input(press)
			_expect(_views == ["The drone's camera", "Behind it", "From the truck"], "C: the drone's camera, behind it, and back to the truck (%s)" % [_views])
			# Into the ground: Manual, down and forward fast.
			var drone := flight.drone
			drone.place_in_air(drone.global_position + Vector3.UP * 6.0, drone.forward())
			drone.mode = "Manual"
			drone.forward_in = 1.0
			drone.climb_in = -1.0
			_hold(8.0, func() -> bool: return _crash != ""),
		func():
			_expect(_crash == "Hit the ground" and flight.order.crashes == 1, "flown into the ground: %s" % _crash)
			_expect(flight.order.pay().crashes == DroneJob.CRASH_COST, "a crash costs $%d in parts" % roundi(DroneJob.CRASH_COST))
			_hold(DroneFlight.RESET_AFTER + 1.0),
		func():
			_expect(flight.on_pad() and flight.drone.wrecked == "" and flight.drone.mode == "M+", "a few seconds later, a drone on the pad again")
			# Route (A23): V or X twice, then go (T or B): it flies the field by itself.
			flight.drone.driver = flight.pilot  # (the player's controller again)
			Input.action_press("drone_mode")
			_hold(0.2),
		func():
			Input.action_release("drone_mode")
			_hold(0.2),
		func():
			Input.action_press("drone_mode")
			_hold(0.2),
		func():
			Input.action_release("drone_mode")
			_expect(flight.drone.mode == "Route", "V or X twice: Route (%s)" % flight.drone.mode)
			_expect(_texts(flight.hud).contains("Route: the field's planned on the map. Go (T or B) to fly it"), "the gauges: the route's planned")
			Input.action_press("drone_go")
			_hold(0.2),
		func():
			Input.action_release("drone_go")
			_wet = flight.order.wet
			_hold(ROUTE_FOR),
		func():
			var ops: DroneRoute = flight.ops
			_expect(ops.running and not flight.drone.on_ground and flight.order.wet > _wet + 100 and _crash == "Hit the ground",
				"go: it took off and flies the route by itself (%d squares wet), no crash" % (flight.order.wet - _wet))
			_expect(_texts(flight.hud).contains("Flying the route: pass "), "the gauges: which pass it's on")
			Input.action_press("drone_forward")
			_hold(0.3),
		func():
			Input.action_release("drone_forward")
			var ops: DroneRoute = flight.ops
			_expect(not ops.running and ops.bot.resume != Vector2.INF, "a touch of the stick stops it, its breakpoint kept")
			_hold(1.0),
		func():
			main.toggle_pause()
			var pause: Menu = main.menus.driving.pause
			_expect(pause.visible and pause.items[_line("restart")].text == "Start over at the truck" and pause._subtitle.text == "Drone jobs",
				"the pause menu: Drone jobs")
			main.menus.driving._on_pause("title")
			_hold(1.0),
		func():
			var hub: Menu = main.menus.hub
			_expect(not flight.active and not flight.drone.visible and not flight.truck.visible and not flight.hud.visible,
				"Back to Kalona: the drone and its truck put away")
			_expect(hub.visible and hub.selected_id() == "duster", "at the hub, on Crop dusting")
			_expect(main.car.visible and main.car.process_mode == Node.PROCESS_MODE_INHERIT, "the car back")
			_expect(main.menus.driving.pause.items[_line("restart")].text == "Restart the run", "the pause menu's the driving game's again")
			# Whole fields (A24): the DJI Agras T50 at a farmer's whole field, flown by its route.
			hub.open(QaMenus._line(hub, "duster"))
			hub.accept()
			var title: Menu = main.menus.duster_title
			title.open(QaMenus._line(title, "fields"))
			title.accept()
			_hold(1.0),
		func():
			var order := flight.order
			var drone := flight.drone
			_expect(flight.active and order != null and order.drone == "t50" and drone.model == "t50" and drone._rotors.size() == 8
				and absf(order.acres() - 17.7) < 0.3, "Whole fields: the T50 by %s, %.1f acres" % [order.title if order != null else "none",
					order.acres() if order != null else 0.0])
			_expect(flight.on_pad() and drone.tank == 1.0 and _texts(flight.hud).contains("T50    M+") and _texts(flight.hud).contains("SPARES 100%  100%"),
				"on the pad, full, the controller's screen: the T50 and its spares")
			flight.pilot = DronePilot.new()
			drone.driver = flight.pilot
			drone.mode = "Route"
			_wet = order.wet
			Input.action_press("drone_go")
			_hold(0.2),
		func():
			Input.action_release("drone_go")
			_hold(ROUTE_FOR),
		func():
			_expect(flight.ops.running and not flight.drone.on_ground and flight.order.wet > _wet + 40 and _crash == "Hit the ground",
				"go: the T50 flies the field's route (%d squares wet in %d s), no crash" % [flight.order.wet - _wet, roundi(ROUTE_FOR)])
			_expect(_texts(flight.hud).contains("Flying the route: pass 1 of %d" % flight.ops.bot.passes.size()), "the gauges: the first of its passes")
			main.toggle_pause()
			main.menus.driving._on_pause("title")
			_hold(1.0),
		func():
			_expect(not flight.active and main.menus.hub.visible, "Back to Kalona from the whole field")
			# Your own farm's Pastures screen: the Creek pasture's thistles with your drone.
			var game: FarmMenus = main.menus.farm_game
			game.farm_save = ""
			_farm = Farm.start(FARM_DAY, game.market, 7)
			game.farm = _farm
			(_farm.pastures()[1] as Pasture).thistles = THISTLES
			_money = _farm.cash
			main.menus.fly_pasture.emit(_farm, 1)
			_hold(1.0),
		func():
			var order := flight.order
			_expect(flight.active and order != null and order.own and order.title == "Creek pasture's thistles" and not order.spots.is_empty(),
				"your own Creek pasture: %s, %d patches of thistles" % [order.title if order != null else "none", order.spots.size() if order != null else 0])
			_expect(flight.thistles != null and flight.thistles.plants > 0 and flight.on_pad() and flight.drone.battery == 1.0,
				"the thistles in it, the drone on the pad by the truck")
			_expect(_texts(flight.hud).contains("spray the purple patches"), "the gauges say to spray the patches")
			_expect(main.menus.driving.pause.items[_line("title")].text == "Back to your farm", "the pause menu goes back to your farm")
			_crash = ""
			_bot = DroneBot.new()
			_bot.plan(order, flight.truck.pad())
			flight.pilot = _bot
			flight.drone.driver = _bot
			_hold(order.par() * JOB_LIMIT + 60.0, func() -> bool: return not flight.active),
		func():
			var game: FarmMenus = main.menus.farm_game
			var p := _farm.pastures()[1] as Pasture
			_expect(not flight.active and game.pastures_menu.visible and not main.menus.job_card.visible,
				"landed with it sprayed: the farm's Pastures screen again, no job card")
			_expect(_crash == "", "no crash on the way (%s)" % _crash)
			_expect(p.sprayed_on == _farm.date and p.thistles <= maxf(THISTLES * (1.0 - Pasture.KILL_ROSETTE), Pasture.THISTLE_SEED) + 0.001,
				"the thistles cleared, all but the seed in the ground: about %d%% of it was, %.1f%% now" % [
				roundi(THISTLES * 100.0), p.thistles * 100.0])
			var paid := _money - _farm.cash
			_expect(paid > 0.0 and paid < Pasture.PRODUCT * p.acres * THISTLES * 2.0, "the 2,4-D paid for: %s" % DusterRecords.money(paid))
			_expect(game.pastures_menu._subtitle.text.contains("with your drone"), "the screen says so: %s" % game.pastures_menu._subtitle.text)
			# The North pasture: up, and back to the farm from the pause menu.
			_money = _farm.cash
			main.menus.fly_pasture.emit(_farm, 0)
			_hold(1.0),
		func():
			_expect(flight.active and flight.order.own and flight.order.title == "North pasture's thistles", "your North pasture's")
			main.toggle_pause()
			main.menus.driving._on_pause("title")
			_hold(1.0),
		func():
			var game: FarmMenus = main.menus.farm_game
			_expect(not flight.active and game.pastures_menu.visible and game.pastures_menu._subtitle.text.ends_with("nothing sprayed."),
				"Back to your farm: its Pastures screen, nothing sprayed (%s)" % game.pastures_menu._subtitle.text)
			_expect(_farm.cash == _money and (_farm.pastures()[0] as Pasture).sprayed_on == "", "and nothing paid")
			# February: the North pasture frost seeded, your drone and its spreader.
			_farm.set_date(SEED_DAY)
			flight.pilot = DronePilot.new()
			main.menus.fly_pasture.emit(_farm, 0)
			_hold(1.0),
		func():
			var order := flight.order
			_expect(flight.active and order != null and order.seeding and order.title == "North pasture's clover" and order.start_wet == 0,
				"February: the North pasture's clover (%s)" % (order.title if order != null else "none"))
			_expect(flight.drone.seeder and flight.thistles == null and main.condition.id == "thaw", "the spreader on, the late winter's look, no thistles")
			_expect(_texts(flight.hud).contains("spread the seed 3 m over the ground") and _texts(flight.hud).contains("SEED 100%"),
				"the gauges: the hopper, and how to spread it")
			_crash = ""
			_bot = DroneBot.new()
			_bot.plan(order, flight.truck.pad())
			flight.pilot = _bot
			flight.drone.driver = _bot
			_hold(SEEDING),
		func():
			var order := flight.order
			_seeded = order.wet
			_expect(_crash == "" and CloverJob.seeded(order) > 0.03, "%s of it: %.1f%% seeded" % [WorkOrder.clock(SEEDING), CloverJob.seeded(order) * 100.0])
			_expect(_texts(flight.hud).contains("Seeded: "), "the gauges count it seeded")
			_money = _farm.cash
			main.toggle_pause()
			main.menus.driving._on_pause("title")
			_hold(1.0),
		func():
			var game: FarmMenus = main.menus.farm_game
			var p := _farm.pastures()[0] as Pasture
			var said := game.pastures_menu._subtitle.text
			_expect(not flight.active and game.pastures_menu.visible and said.begins_with("North pasture, with your drone: ") and said.contains("of it all told"),
				"Back to your farm: %s" % said)
			_expect(p.seeding_now() and p.seeded_share > 0.03 and p.seeded_on == SEED_DAY and p.seeded_mask.count(1) == _seeded,
				"what's seeded kept: %.1f%% of it" % (p.seeded_share * 100.0))
			var paid := _money - _farm.cash
			_expect(paid > 0.0 and paid < p.seed_cost(false) * p.seeded_share * 1.6, "its seed paid for: %s" % DusterRecords.money(paid))
			flight.pilot = DronePilot.new()  # (the player's sticks: the bot's done)
			main.menus.fly_pasture.emit(_farm, 0)
			_hold(1.0),
		func():
			var order := flight.order
			_expect(flight.active and order.seeding and order.start_wet == _seeded and order.wet == _seeded,
				"flown again: it starts with what's seeded (%d squares)" % order.start_wet)
			_expect(_texts(flight.hud).contains("the dark's seeded already"), "and says so")
			_money = _farm.cash
			main.toggle_pause()
			main.menus.driving._on_pause("title")
			_hold(1.0),
		func():
			var game: FarmMenus = main.menus.farm_game
			_expect(not flight.active and not flight.drone.seeder and game.pastures_menu._subtitle.text.ends_with("nothing seeded."),
				"left: %s" % game.pastures_menu._subtitle.text)
			_expect(_farm.cash == _money and (_farm.pastures()[0] as Pasture).seeded_mask.count(1) == _seeded, "nothing paid, what was seeded still")
			_finish(),
	]


func _physics_process(_delta: float) -> void:
	var flight: DroneFlight = main.drone_flight
	if flight.active and not flight.drone.on_ground:
		_lowest_battery = minf(_lowest_battery, flight.drone.battery)


func _texts(node: Node) -> String:
	var out := ""
	for child in node.get_children():
		if child is Label:
			out += (child as Label).text + "\n"
		out += _texts(child)
	return out


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _until.is_valid() and _until.call():
			_wait = 0.0
		else:
			return
	if _steps.is_empty():
		return
	_until = Callable()
	var step: Callable = _steps.pop_front()
	step.call()
	_wait = maxf(_wait, 0.25)


func _line(id: String) -> int:
	return QaMenus._line(main.menus.driving.pause, id)


## Wait `seconds`, or till `until` says (checked every frame).
func _hold(seconds: float, until := Callable()) -> void:
	_wait = seconds
	_until = until


func _expect(ok: bool, what: String) -> void:
	_log.append(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_problems.append(what)


func _finish() -> void:
	print("QA drone:")
	for line in _log:
		print(line)
	if _problems.is_empty():
		print("QA OK")
		get_tree().quit(0)
	else:
		print("QA FAIL: %d problems" % _problems.size())
		get_tree().quit(1)
