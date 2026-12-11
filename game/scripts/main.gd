extends Node3D
## Entry point: loads the baked road, builds the world around the car (WorldBuilder), and
## runs the drive: the car, the run, the HUD, the traffic, the cops, the deer and the menus.
##
## Command-line options (after `--`):
##   --route=<id>         highway1 (Kalona to Iowa City) or highway22 (Kalona to Wellman);
##                        default: the garage's pick (highway1 in tests)
##   --station=<m>        start the car here instead of at the Kalona 4-way stop
##   --view=<n>           camera: 0 chase, 1 in car, 2 far chase, 3 drone, 4 hood
##   --autopilot          let the autopilot drive (demo mode)
##   --autopilot-mph=<n>  the autopilot's cruising speed (default 70)
##   --car=<id>           windstar, tercel or legend (skips the car-select screen)
##   --garage             open the car-select screen even with other options (--practice: for a practice run)
##   --title              open the driving game's title screen (not the Kalona hub) even with other options
##                        (the hub's in the Casey's on Highway 22: the game starts on that route unless
##                        --route says otherwise, and goes to the garage's route for the driving game)
##   --menu=<id>          and open settings, records, hub (the Kalona games), farm-title (your farm's start
##                        screen, over the farm), barn (the sale ring), barn-daily
##                        (the daily sale's card), farm (your farm's week), farm-rations, farm-move,
##                        farm-pastures, farm-hay, farm-bank, farm-help (its rations; moving pen 1 out to grass;
##                        the pastures' thistles and clover, in July; its hay; the bank; how it works), farm-haysale (the
##                        hay sale, on its first lot), farm-sale (its sale), farm-sell
##                        (pen 1 to the sale, sorted, at a floor), farm-selling (and in the ring, on its
##                        first lot), farm-lunch (stepped out of its sale to the Lunchroom, with pie),
##                        report (the market report), duster (Crop dusting's start screen), hangar (its
##                        store) or pause
##                        (screenshots)
##   --barn-skip          and in the sale ring, skip to the first lot on your order
##   --hub-line=<id>      and on the hub (or your farm's start screen), open on that line (driving, farm, duster,
##                        records, settings, quit; farm, sale, daily, report, records, settings, new, hub)
##   --damage=<0..1>      start with the car beaten up (for looking at the damage)
##   --orbit              circle the car with the camera (for screenshots)
##   --chase              start with a deputy on your tail
##   --boost              a full boost meter, burned on autopilot from the start (screenshots)
##   --deer[=<m>]         send a herd of deer across the road just ahead (45 m)
##   --condition=<id>     summer, harvest, night, storm or winter (default: the garage's pick)
##   --scenery=<0..1>     how much of the buildings and trees to draw (F2 in the game)
##   --preset=<id>        graphics preset for this run: low, medium or high (not saved)
##   --shadows=<0|1>      the sun's shadows off or on for this run (not saved)
##   --seed=<n>           fix where the speed traps and deer are (random each run
##                        otherwise; tests and screenshots default to 1)
##   --challenge[=<day>]  drive the daily challenge (today's, or YYYY-MM-DD's)
##   --tune=<k:v,...>     override CarStats values, e.g. --tune=handbrake_grip:0.2
##   --no-traffic         an empty road
##   --no-cops            no speed traps
##   --no-deer            no deer
##   --traffic-near       start with a buggy, a tractor and oncoming traffic in view
##   --qa-drive           autopilot the whole route, check for problems, exit 0/1
##   --qa-stress          random inputs for 4 minutes, check the physics holds up, exit 0/1
##   --qa-drift           a scripted handbrake turn; checks it slides and recovers, exit 0/1
##   --qa-cops=bust|line  speed past a speed trap: then stop and get busted, or run for
##                        the county line; checks the chase plays out, exit 0/1
##   --qa-menus           click through the title screen, settings, records, practice,
##                        the pause menu and back; checks each does what it should, exit 0/1
##   --qa-deer            drive through a herd of deer (one freezes in the lane), then
##                        hit one; checks they miss, then that the hit does what it should
##                        (--seed=<n> picks the random sequence; run the QA modes
##                        headless with --fixed-fps 60 to go faster than real time)
##   --haul               haul a farm's cattle to the sale (a farm of its own, not yours: pen 1's,
##                        sorted) in the pickup and stock trailer, from the farm's lane on Highway 22
##                        (--haul-at=<n>: lined up with the barn's chute n, a few meters out)
##   --qa-haul            the haul: from the farm's lane, a stretch of road, the tow truck, the
##                        barn's yard, backed up to a chute and into the ring; then a wreck, the
##                        pause menu's trucker, Start the haul over and Back to your farm; exit 0/1
##                        (on Highway 22 either way: --route=highway22 or highway22_east)
##   --fly                the crop duster: a job from the Kalona airpark's strip (Highway 22)
##   --qa-fly             the flight: from the hub's Crop dusting line, the bot's takeoff, circuit and
##                        landing, the job's field sprayed pass by pass (a reload on the way) and paid,
##                        a crash and back on the strip, off the edge of the map, the pause menu's
##                        lines and back to the hub; exit 0/1 (on Highway 22)
##   --drone              a drone job: the DJI Agras T25 on its pad by the truck at a field's edge
##                        (--drone-air: a few passes in, flying one, spraying; --drone-view=<n>:
##                        0 from the truck, 1 the drone's camera, 2 behind it; --drone-mode=Route:
##                        flying the rest by its route; --drone=field: a whole field and the
##                        DJI Agras T50; --drone-model=t50 or ag272: the job flown by that drone,
##                        the Hylio AG-272's whole field with --drone=field; for pictures)
##   --pasture=<i>        your drone over your farm's pasture i (0 north, 1 the creek's): a farm of its
##                        own in July, a sixth of it in thistles in flower (with --drone-air and
##                        --drone-view as --drone's; --pasture-day=<date>: another day of its, as
##                        2027-02-11 for frost seeding it with clover; for pictures)
##   --qa-drone           the drone: from Crop dusting's Drone jobs line, the bot takes off and flies the
##                        strip's passes (back to the truck for a fresh battery and the tank filled),
##                        lands and is paid; the views, a crash, the pause menu; then your own farm's
##                        pastures' thistles, and back to its screen; exit 0/1 (on Highway 22)
##   --smoke-test         load everything, drop the car on the road, check it, exit 0/1
##   --benchmark          autopilot at 70 mph for 40 s, print fps, draw calls, triangles
##                        (--budget-draw-calls=<n> --budget-triangles=<k>: exit 1 if over;
##                        with --gallery, over its pictures' average: the same frames on
##                        any machine, where the benchmark's depend on how far it got)
##   --time=<frames>      with --gallery: after each picture, time that many frames of it held
##                        still (a steadier way to compare two shaders than --benchmark)
##   --screenshot=<path>  let the car settle, save a PNG, exit
##   --still              hold the world still for pictures: the corn's sway and the water's
##                        ripples stopped, no falling rain or snow, lightning or gusts, no dust or
##                        smoke, the camera where it's going, the night's lamps picked from
##                        there; with --gallery, the same code
##                        takes the same pictures (to within a few pixels)
##   --gallery=<json>     take a list of pictures from anywhere along the route (written
##                        by tools/gfx_loop.py: see _gallery), save PNGs, exit

const SPAWN_BEHIND_START := 3.0  ## stopped with the bumper at the start line in Kalona
const LOST_SECONDS := 2.0  ## off the edge of the world this long -> towed back


## Floors it on autopilot with the boost held (--boost, for screenshots).
class BoostDemo:
	var autopilot := Autopilot.new()

	func update(car: Car, delta: float) -> void:
		autopilot.target_speed = 100.0
		autopilot.update(car, delta)
		car.boost_held = true


var route: RouteData
var world: WorldBuilder  ## the ground, the road, the buildings, the sky and the condition's look
var ghost: Ghost
var tire_marks: TireMarks
var weather: Weather
var radio: Radio
var condition: Condition
var props: PropField
var livestock: Livestock
var traffic: Traffic
var cops: Cops
var deer: Deer
var corn: CornField
var car: Car
var camera: ChaseCamera
var tracker: RunTracker
var run: Run
var hud: Hud
var garage: CarSelect
var menus: Menus
var touch_pad: TouchPad  ## the on-screen wheel and pedals (when Touch says so)
var _driver: Object
var _demo: Autopilot  ## drives the title screen's car
var _still := false  ## --still: pictures that come out the same every time
var _demo_wait := 0.0
var store: CaseysInside  ## the hub's view, from behind the Casey's counter (on a route with the Casey's)
var _in_store := false
var _condition_arg := ""  ## --condition's, kept over the garage's pick when the title or hub opens
var _practice := false  ## the garage was opened for a practice run
var _pending_run := {}  ## the run on its way to the leaderboard
var _default_spawn := 0.0  ## where a run starts (just behind the Kalona line, or --station)
var _testing := false
var _spawn_station := 0.0
var _lost_time := 0.0
var _seed := 0  ## where the speed traps and deer are this run (fixed in tests, random otherwise)
var challenge: Challenge  ## the daily challenge being driven, or null
var haul_run: HaulRun  ## your farm's cattle to the sale in the pickup and stock trailer (start_haul)
var _haul_farm: Farm  ## the farm whose cattle are on the trailer
var _pasture_farm: Farm  ## your farm, while your drone sprays one of its pastures (start_pasture_drone)
var _pasture_index := -1  ## which (Farm.PASTURES)
var _cops_were := true  ## (the haul turns the speed traps off, and back as they were)
var flight: Flight  ## the crop duster, on a job from the airpark (start_flight)
var drone_flight: DroneFlight  ## the spray drone, on a job by its truck (start_drone)
var _flight_was := {}  ## (the flight turns the speed traps and the deer off: as they were)
## Set when the game reloaded on another route: open the garage again ("garage" or
## "practice") on the new route, which takes over from --route; "challenge": start the daily
## challenge (on _challenge_day) that's on this route; "hub": the hub, in the Casey's; "title":
## the driving game's title screen; "haul": your farm's haul to the sale (start_haul); "fly": the
## crop duster (start_flight); "drone": a drone job (start_drone).
static var _reopen := ""
static var _pasture_job := -1  ## (reloading for it: the pasture your drone's to spray, _reopen "pasture")
static var _challenge_day := ""
static var _fly_day := ""  ## (reopening "fly": the day of the daily job, or "" free jobs)


func _ready() -> void:
	var args := _parse_args()
	_still = args.has("still")
	var shooting := args.has("screenshot") or args.has("gallery")  # (pictures: the defaults, a fixed seed)
	var testing_args := args.has("qa-drive") or args.has("qa-stress") or args.has("qa-drift") \
		or args.has("qa-cops") or args.has("qa-deer") or args.has("qa-menus") or args.has("smoke-test") \
		or shooting
	if _reopen.is_empty():
		var picked := Routes.DEFAULT if testing_args else Routes.saved(RunTracker.SAVE_PATH)
		if not testing_args and _boots_to_hub(args):
			picked = hub_route(picked)
		Routes.current = String(args.get("route", picked))
	if not Routes.current in Routes.IDS:
		push_error("unknown route %s" % Routes.current)
		Routes.current = Routes.DEFAULT
	route = RouteData.load_route(Routes.current)
	if route == null:
		get_tree().quit(1)
		return
	_testing = args.has("qa-drive") or args.has("qa-stress") or args.has("qa-drift") or args.has("qa-cops") \
		or args.has("qa-deer") or args.has("qa-menus")

	# The player's settings; tests and screenshots always use the defaults.
	if _testing or args.has("smoke-test") or shooting or args.has("qa-haul") or args.has("qa-fly") or args.has("qa-drone"):
		Settings.save_path = ""
		Settings.reset()
	else:
		Settings.load_file()
	Touch.refresh()
	if args.has("preset") and args.preset in Settings.PRESETS:
		Settings.set_preset(args.preset, false)
	if args.has("scenery"):
		Settings.scenery = float(args.scenery)
	if args.has("shadows"):
		Settings.shadows = str(args.shadows) != "0"
	world = WorldBuilder.new()
	world.still = _still
	add_child(world)
	world.build(route)
	add_child(preload("res://scripts/game/pause_control.gd").new())

	var stats := CarStats.preset(args.get("car", "legend"))
	if args.has("tune"):
		_apply_tuning(stats, args.tune)
	car = Car.new()
	add_child(car)
	car.setup(stats, route)
	var drift := _pick_driver(args)
	var sound := EngineSound.new()
	sound.car = car
	car.add_child(sound)

	tracker = RunTracker.new(route.start_station, route.finish_station, car.stats.display_name,
		"" if _testing else RunTracker.SAVE_PATH)
	run = Run.new()
	add_child(run)
	ghost = Ghost.new()
	if _testing:
		ghost.dir = ""
	add_child(ghost)
	run.ghost = ghost
	run.setup(car, tracker)
	run.score.par_seconds = route.info.par_seconds
	run.wrecked.connect(_on_wrecked)
	run.finished.connect(_on_run_over)
	run.wrecked.connect(func(_reason: String): _on_run_over())
	var feel := CarFeel.new()
	add_child(feel)
	feel.setup(car, run)
	tire_marks = TireMarks.new()
	add_child(tire_marks)
	tire_marks.setup(car)

	props = PropField.new()
	add_child(props)
	props.setup(route, world.fields, car, run.score)
	props.smashed.connect(feel.on_smash)
	livestock = Livestock.new()
	livestock.still = _still
	add_child(livestock)
	livestock.setup(route, world.fields, car)
	corn = CornField.new()
	add_child(corn)
	corn.setup(route, world.fields, car, run.score)
	corn.canopy_material = world.streamer.canopy_material
	car.part_lost.connect(props.add_debris)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(route, car, run, int(args.get("seed", "1")))
	traffic.enabled = not args.has("no-traffic") and not args.has("qa-drift")
	cops = Cops.new()
	add_child(cops)
	var fixed_seed: bool = _testing or args.has("seed") or shooting
	_seed = int(args.get("seed", "1")) if fixed_seed else randi()
	cops.setup(route, car, run, traffic, _seed)
	cops.enabled = not args.has("no-cops") and not args.has("qa-drift") and not args.has("qa-deer")
	deer = Deer.new()
	add_child(deer)
	deer.setup(route, car, run, props, traffic, _seed)
	deer.enabled = not args.has("no-deer") and not args.has("qa-drift") and not args.has("qa-cops")
	if _driver is Autopilot:
		_driver.traffic = traffic
		_driver.deer = deer

	camera = ChaseCamera.new()
	add_child(camera)
	world.night_lamps.camera = camera
	world.night_lamps.traffic = traffic
	if args.has("view"):
		camera.mode = int(args.view)
	_spawn_station = float(args.station) if args.has("station") else route.start_station - SPAWN_BEHIND_START
	if drift:
		_spawn_station = route.start_station + 1.5 * RouteData.MILE_M  # the long straight out of Kalona
	_default_spawn = _spawn_station
	_spawn(_spawn_station)
	camera.setup(car)

	weather = Weather.new()
	weather.still = _still
	add_child(weather)
	weather.setup(car, camera, world.environment, world.sky_material, _seed)
	world.weather = weather
	radio = Radio.new()
	add_child(radio)
	apply_settings()
	Settings.changed.connect(apply_settings)
	Settings.apply_window()

	hud = Hud.new()
	add_child(hud)
	hud.setup(route, car, run, camera)
	hud.name_entered.connect(_on_name_entered)
	hud.set_touch(Touch.active)
	Touch.changed.connect(hud.set_touch)
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 2  # over the HUD, under the garage and the menus
	add_child(touch_layer)
	touch_pad = TouchPad.new()
	touch_layer.add_child(touch_pad)
	touch_pad.should_drive = func() -> bool:  # (and on past the finish, into town; not once wrecked)
		return Touch.active and not _testing and not garage.visible and not menus.any_open() and not get_tree().paused \
			and (flight.active or (hud.visible and tracker.state != RunTracker.State.WRECKED and car.driver == _driver))
	touch_pad.meter = func() -> float: return flight.plane.hopper if flight.active else car.boost.meter
	Leaderboard.posted.connect(_on_posted)
	hud.cops = cops
	hud.deer = deer
	hud.ghost = ghost
	radio.now_playing.connect(func(title: String):
		hud.note(title)
		Cockpit.radio_text = title.trim_prefix("♪  ").to_upper())
	cops.chase_started.connect(func(county):
		hud.banner("SPEED TRAP!\n%s County deputy" % county)
		hud.note("Near misses fill your boost: %s to lose the deputy" % ("hold BOOST" if Touch.active else "Shift or B"), 6.0))
	haul_run = HaulRun.new()
	add_child(haul_run)
	haul_run.setup(car, camera, world.landmarks.sale_barn.get("docks", []))
	haul_run.over.connect(_on_haul_over)
	hud.haul = haul_run
	flight = Flight.new()
	add_child(flight)
	flight.setup(route, world.landmarks.airpark, world.fields, world.power_lines)
	flight.job_done.connect(_on_job_done)
	flight.hud.touch = Touch.active
	Touch.changed.connect(func(on: bool): flight.hud.touch = on)
	drone_flight = DroneFlight.new()
	add_child(drone_flight)
	drone_flight.setup(route, world.landmarks.airpark, world.fields, world.power_lines)
	drone_flight.job_done.connect(_on_job_done)
	garage = CarSelect.new()
	add_child(garage)
	garage.setup("" if _testing else RunTracker.SAVE_PATH)
	garage.browsed.connect(_show_car)
	garage.chosen.connect(_drive)
	garage.back.connect(open_title)
	garage.route_changed.connect(change_route)
	garage.starts = _practice_starts()
	menus = Menus.new()
	add_child(menus)
	menus.setup("" if _testing or args.has("qa-haul") or args.has("qa-fly") or args.has("qa-drone") else RunTracker.SAVE_PATH)
	if shooting:
		menus.farm_game.farm_save = ""  # (pictures: a farm of their own, not the player's)
	menus.drive.connect(open_garage)
	menus.challenge.connect(start_challenge)
	menus.resume.connect(resume)
	menus.restart.connect(func():
		resume()
		restart())
	menus.garage.connect(func():  # (hauling: Let the trucker take them; flying: Drive a car instead)
		if haul_run.active:
			_haul_to_ring(null)
		elif flight.active or drone_flight.active:
			_end_flight()
			open_garage()
		else:
			open_garage(_practice))
	menus.to_title.connect(func():  # (hauling: Back to your farm; flying: Back to Kalona)
		if haul_run.active:
			_haul_home()
		elif flight.active or drone_flight.active:
			_flight_home()
		else:
			open_title())
	menus.haul.connect(start_haul)
	menus.fly.connect(start_flight)
	menus.fly_drone.connect(start_drone)
	menus.fly_pasture.connect(start_pasture_drone)
	menus.job_card.chosen.connect(func(id: String):
		if id == "home":
			_flight_home()
		else:
			_next_job())
	menus.job_card.closed.connect(_next_job)
	menus.to_driving.connect(_to_driving)
	menus.to_hub.connect(_to_hub)
	menus.quit.connect(func(): get_tree().quit())
	_demo = Autopilot.new()
	_demo.traffic = traffic
	_demo.deer = deer
	_demo.target_speed = 55.0 / Hud.MPH
	var condition_id: String = args.get("condition", "summer" if _testing else garage.current_condition())
	if not condition_id in Condition.IDS:
		push_error("unknown condition %s" % condition_id)
		condition_id = "summer"
	_condition_arg = condition_id if args.has("condition") else ""
	apply_condition(Condition.preset(condition_id))
	# Dev and screenshot setups, now the condition's set (traffic mix, deer).
	if args.has("traffic-near"):
		traffic.populate_near()
	if args.has("damage"):
		_beat_up(float(args.damage))
	camera.showroom = args.has("orbit")
	if args.has("chase"):
		cops.chase_from_behind()
	if args.has("boost"):
		car.boost.fill(1.0)
		_driver = BoostDemo.new()
		car.driver = _driver
	if args.has("deer"):
		deer.cross_now(45.0 if args.deer is bool else float(args.deer))
	var skip_garage := args.has("car") or _testing or args.has("smoke-test") or shooting \
		or args.has("benchmark") or args.has("autopilot")
	if _reopen == "challenge":
		_reopen = ""
		start_challenge(_challenge_day)
	elif _reopen == "hub" or _reopen == "title":
		open_title(_reopen == "hub")
		_reopen = ""
	elif _reopen == "haul":
		_reopen = ""
		start_haul(menus.farm_game.the_farm())
	elif _reopen == "fly":
		_reopen = ""
		start_flight(_fly_day)
	elif _reopen == "drone":
		_reopen = ""
		start_drone(drone_flight.kind)
	elif _reopen == "pasture":
		_reopen = ""
		start_pasture_drone(menus.farm_game.the_farm(), _pasture_job)
	elif not _reopen.is_empty():
		var practice_run := _reopen == "practice"
		_reopen = ""
		open_garage(practice_run, true)
	elif args.has("challenge"):
		start_challenge(Challenge.today() if args.challenge is bool else String(args.challenge))
	elif args.has("garage"):
		open_garage(args.has("practice"))
	elif args.has("title") or args.has("qa-menus") or not skip_garage:
		open_title(not args.has("title"))  # (the game starts at the hub; --title: the driving game's title)
	elif not _testing and not args.has("smoke-test") and not shooting and not args.has("benchmark"):
		radio.start()
	match args.get("menu", ""):
		"settings":
			menus.open_settings(menus.driving.title if menus.driving.title.visible else menus.driving.pause)
		"records":
			menus.open_records(menus.driving.title)
		"hub":
			open_title(true)
			if args.has("hub-line"):
				menus.hub.open(Menus._line(menus.hub, String(args["hub-line"])))
				if store != null:
					store.frame(menus.hub.selected_id(), true)
		"barn":
			menus.close_all()
			menus.farm_game.barn.open()
			if args.has("barn-skip"):
				menus.farm_game.barn.skip_ahead()
		"farm-title":
			open_title(true)
			menus.close_all()
			menus.farm_game.open_farm_title(Menus._line(menus.farm_game.farm_title, String(args.get("hub-line", "farm"))))
		"barn-daily":
			open_title(true)
			menus.close_all()
			menus.farm_game.open_barn_daily(menus.farm_game.farm_title)
		"duster":
			open_title(true)
			menus.close_all()
			menus.open_duster(menus.hub)
		"hangar":
			open_title(true)
			menus.close_all()
			menus.open_duster(menus.hub)
			menus.hangar_game.open()
		"report":
			open_title(true)
			menus.close_all()
			menus.farm_game.open_report()
		"farm", "farm-rations", "farm-bqa", "farm-move", "farm-pastures", "farm-hay", "farm-bank", "farm-help", "farm-haysale", "farm-sale", "farm-feeders", "farm-sell", "farm-selling", "farm-lunch":
			open_title(true)  # (the hub's view behind it)
			menus.close_all()
			menus.farm_game.open_farm()
			if args.menu in ["farm-sell", "farm-selling"]:
				menus.farm_game.farm.pens[0].sell = "sorted"
				menus.farm_game.farm.floor_share = 0.95
			if args.menu == "farm-pastures":  # (a July, the thistles in flower: the north pasture bad with them, the creek's frost seeded)
				var farm := menus.farm_game.farm
				farm.set_date("2027-07-15")
				(farm.pastures()[0] as Pasture).thistles = 0.35
				(farm.pastures()[1] as Pasture).thistles = 0.12
				(farm.pastures()[1] as Pasture).frost_seed("2027-02-11")
				(farm.pastures()[1] as Pasture).clover_days = 154
				menus.farm_game._on_farm("move")
				menus.farm_game._on_move("pastures")
			if args.menu in ["farm-sell", "farm-rations", "farm-move", "farm-hay", "farm-bank", "farm-help"]:
				menus.farm_game._on_farm(args.menu.trim_prefix("farm-"))
			elif args.menu == "farm-bqa":
				menus.farm_game._on_farm("rations")
				menus.farm_game._start_quiz()
			elif args.menu == "farm-haysale":
				menus.farm_game._on_farm("hay")
				menus.farm_game._on_hay("sale")
			elif args.menu in ["farm-sale", "farm-feeders", "farm-selling", "farm-lunch"]:
				menus.farm_game._on_farm("sale")
			if args.menu == "farm-lunch":
				menus.farm_game.barn.step_out()
				menus.farm_game._on_lunch("pie")
			while args.menu == "farm-selling" and not menus.farm_game.barn.finished and not menus.farm_game.barn.auction.lot.mine():
				menus.farm_game.barn.skip_ahead()
			while args.menu == "farm-feeders" and not menus.farm_game.barn.finished and menus.farm_game.barn.auction.lot.kind != CattleMarket.FEEDER:
				menus.farm_game.barn.skip_ahead()
		"pause":
			toggle_pause()
	if args.has("fly"):
		start_flight(Challenge.today() if args.has("daily") else "")
	if args.has("drone") or args.has("pasture"):
		if args.has("pasture"):
			menus.farm_game.farm_save = ""
			var farm := Farm.start(str(args.get("pasture-day", "2027-07-15")), menus.farm_game.market, 7)
			menus.farm_game.farm = farm
			var i := clampi(int(args.pasture), 0, Farm.PASTURES.size() - 1)
			(farm.pastures()[i] as Pasture).thistles = 0.16
			start_pasture_drone(farm, i)
		else:
			start_drone("field" if str(args.get("drone", "")) == "field" else "strip", str(args.get("drone-model", "")))
		if drone_flight.active and args.has("drone-air"):
			_drone_mid_job()
		if drone_flight.active and str(args.get("drone-mode", "")) == "Route":  # (the rest of it on its route)
			var hand := DronePilot.new()
			drone_flight.pilot = hand
			drone_flight.drone.driver = hand
			drone_flight.drone.mode = "Route"
			drone_flight.ops.go(drone_flight.drone, "Route")
		if drone_flight.active and args.has("drone-view"):
			drone_flight.camera.view = clampi(int(args["drone-view"]), 0, DroneCamera.VIEWS.size() - 1)
			drone_flight.camera.snap()
	if args.has("haul") or args.has("qa-haul"):
		haul_demo()
		if args.has("haul-at") and haul_run.active:
			var chute := clampi(int(args["haul-at"]), 0, haul_run.docks.size() - 1)
			world.warm_up((haul_run.docks[chute] as Transform3D).origin)
			haul_run.put_at_dock(chute, 4.0)

	if args.has("smoke-test"):
		_smoke_test()
	elif args.has("qa-menus"):
		var walk := QaMenus.new()
		walk.main = self
		add_child(walk)
	elif args.has("qa-haul"):
		var haul_walk := QaHaul.new()
		haul_walk.main = self
		add_child(haul_walk)
	elif args.has("qa-fly"):
		var fly_walk := QaFly.new()
		fly_walk.main = self
		add_child(fly_walk)
	elif args.has("qa-drone"):
		var drone_walk := QaDrone.new()
		drone_walk.main = self
		add_child(drone_walk)
	elif _testing:
		var qa := QaDrive.new()
		qa.car = car
		qa.run = run
		qa.stress = args.has("qa-stress")
		qa.drift = drift
		qa.cop_scenario = args.get("qa-cops", "")
		qa.deer_scenario = args.has("qa-deer")
		add_child(qa)
	elif args.has("screenshot"):
		_screenshot(args.screenshot)
	elif args.has("gallery"):
		_gallery(args.gallery, int(args.get("time", 0)), float(args.get("budget-draw-calls", 0)), float(args.get("budget-triangles", 0)))
	elif args.has("benchmark"):
		var bench := Benchmark.new()
		bench.max_draw_calls = float(args.get("budget-draw-calls", 0))
		bench.max_triangles_k = float(args.get("budget-triangles", 0))
		add_child(bench)


## Who's driving. Returns the drift script when that's the test being run.
func _pick_driver(args: Dictionary) -> DriftDriver:
	var drift: DriftDriver = null
	if args.has("qa-stress"):
		_driver = StressDriver.new(int(args.get("seed", "1")))
	elif args.has("qa-drift"):
		drift = DriftDriver.new()
		drift.pull_time = float(args.get("drift-pull", drift.pull_time))
		drift.countersteer = float(args.get("drift-counter", drift.countersteer))
		drift.handbrake = args.get("drift-handbrake", "1") != "0"
		if args.has("drift-mph"):
			drift.set_entry_speed(float(args["drift-mph"]) / Hud.MPH)
		_driver = drift
	elif args.has("autopilot") or args.has("qa-drive") or args.has("qa-cops") or args.has("qa-deer") \
			or args.has("benchmark"):
		var autopilot := Autopilot.new()
		if args.has("autopilot-mph"):
			autopilot.target_speed = float(args["autopilot-mph"]) / Hud.MPH
		_driver = autopilot
	else:
		_driver = PlayerDriver.new()
	car.driver = _driver
	return drift


func _physics_process(delta: float) -> void:
	if flight.active:
		world.focus = flight.plane.global_position
		return
	if drone_flight.active:
		world.focus = drone_flight.drone.global_position
		return
	world.focus = store.camera.global_position if _in_store else car.global_position
	# The title screen's car: off again from Kalona if it wrecks or gets to the finish.
	if (menus.driving.title.visible or (menus.hub.visible and not _in_store)) and (tracker.over() or car.driver == null):
		_demo_wait += delta
		if _demo_wait > 3.0:
			_start_demo()
	# Tow a car that's left the corridor or fallen out of the world.
	var pos := car.global_position
	var ground := route.terrain.height_at(pos.x, pos.z)
	if is_nan(ground) or pos.y < ground - 5.0:
		_lost_time += delta
		if _lost_time > LOST_SECONDS:
			_tow()
	else:
		_lost_time = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if garage.visible or menus.any_open():
		return
	if event.is_action_pressed("change_car") and tracker.over() and not haul_run.active and not flight.active \
			and not drone_flight.active:
		open_garage(_practice)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart"):
		restart()
	elif event.is_action_pressed("recover") and not drone_flight.active:  # (T and X are the drone's own: go, the mode)
		_tow()
	elif event.is_action_pressed("scenery_detail"):
		Settings.step("scenery", 1)
		hud.note("Scenery: " + Settings.describe("scenery"))
	elif event.is_action_pressed("mute"):
		var master := AudioServer.get_bus_index("Master")
		AudioServer.set_bus_mute(master, not AudioServer.is_bus_mute(master))


## Back to the start (Kalona, or a practice run's mile) with a fresh car and everything
## put back (hauling: the haul from the farm's lane again; flying: back on the strip).
func restart() -> void:
	if flight.active:
		flight.reset()
		return
	if drone_flight.active:
		drone_flight.reset()
		return
	if haul_run.active:
		start_haul(_haul_farm)
		return
	_reset_world()
	car.driver = _driver
	_pending_run = {}
	hud.clear_leaderboard()


## A run ended (finished or wrecked): onto the shared leaderboard, if there is one, under
## the player's name (asked for the first time). Only whole runs from Kalona count: not
## practice, not the title screen's car, and not a run started down the road with --station.
func _on_run_over() -> void:
	var from_kalona := is_equal_approx(_spawn_station, route.start_station - SPAWN_BEHIND_START)
	if _testing or not tracker.counts() or not from_kalona or not Leaderboard.enabled():
		return
	var seconds := tracker.elapsed if tracker.state == RunTracker.State.FINISHED else 0.0
	_pending_run = Leaderboard.run_body(Routes.current, Settings.player_name, run.score.banked, seconds,
		car.stats.id, condition.id, Menus.VERSION, challenge.date if challenge else "")
	if Settings.player_name.is_empty():
		hud.ask_name()
	else:
		_send_run()


func _on_name_entered(text: String) -> void:
	if _pending_run.is_empty():
		return
	var player := Leaderboard.tidy_name(text)
	if player.is_empty():
		if hud.asking_in_page:  # skipped the phone's name box: not this time
			_pending_run = {}
			hud.set_leaderboard("Not posted: no name")
		return
	Settings.player_name = player
	Settings.save()
	_pending_run.name = player
	_send_run()


func _send_run() -> void:
	hud.set_leaderboard("Sending...")
	Leaderboard.post_run(_pending_run)


func _on_posted(result: Dictionary) -> void:
	if not _pending_run.is_empty():
		hud.set_leaderboard(Leaderboard.placing(result, String(route.info.title).capitalize(), _pending_run.has("challenge")))
		_pending_run = {}


func _reset_world() -> void:
	run.restart()
	car.repair()
	camera.crash_cam = false
	props.reset()
	corn.reset()
	if challenge:  # every try the same: the traps, the deer, the traffic, the gusts
		_seed = challenge.seed_value
		traffic.reset(_seed)
		weather.reseed(_seed)
	else:
		_seed += 1
		traffic.reset()
	cops.reset(_seed)
	deer.reset(_seed)
	_spawn(_spawn_station)


## Pause (the pause menu) or carry on. Not over the garage or the other menus.
func toggle_pause() -> void:
	if garage.visible or (menus.any_open() and not menus.driving.pause.visible):
		return
	if get_tree().paused:
		resume()
	else:
		get_tree().paused = true
		menus.driving.pause.open()


func resume() -> void:
	menus.driving.pause.close()
	get_tree().paused = false


## The title screen: the car you drove last cruising up the road on its own in the
## conditions you drove in, the camera circling it, the menu beside it (`hub`: the Kalona
## games' menu, where the game starts; otherwise the driving game's). The hub's in the
## Casey's, on a route that has it (_enter_store); on one that doesn't (Highway 1 in the
## tests), it's over the car like the title.
func open_title(hub := false) -> void:
	get_tree().paused = false
	menus.close_all()
	_leave_store()
	garage.visible = false
	hud.visible = false
	_practice = false
	tracker.practice = false
	hud.practice = false
	_end_challenge()
	_spawn_station = _default_spawn
	var c := garage.current_condition() if _condition_arg == "" else _condition_arg
	if condition == null or condition.id != c:
		apply_condition(Condition.preset(c))
	var stats := CarStats.preset(garage.current_car())
	stats.body_color = stats.paints[clampi(garage.paint_index, 0, stats.paints.size() - 1)][1]
	car.change(stats)
	run.car_changed()
	if hub and _enter_store():
		menus.hub.open()
		radio.start()
		return
	_start_demo()
	camera.showroom = true
	(menus.hub if hub else menus.driving.title).open()
	radio.start()


## The route the hub's on: `saved` if its world has the Casey's, else Highway 22.
static func hub_route(saved: String) -> String:
	return saved if Routes.dir(saved) == Routes.dir("highway22") else "highway22"


## Whether the game starts at the hub (see _ready's options).
static func _boots_to_hub(args: Dictionary) -> bool:
	for opt: String in ["title", "garage", "challenge", "car", "autopilot", "benchmark", "screenshot", "gallery", "smoke-test"]:
		if args.has(opt):
			return false
	return true


## Into the Casey's for the hub: its camera behind the counter, the world built round it,
## the board brought up to date, the title's car parked. False on a route without it.
func _enter_store() -> bool:
	if world.landmarks.caseys.is_empty():
		return false
	if store == null:
		store = CaseysInside.new()
		add_child(store)
		store.setup(world.landmarks.caseys)
		menus.hub.moved.connect(func(id: String): store.frame(id))
	store.refresh(menus.records_path, "", menus.farm_game.farm_save)
	store.visible = true
	store.frame(menus.hub.selected_id(), true)
	store.camera.make_current()
	world.night_lamps.camera = store.camera
	world.warm_up(store.camera.global_position)
	car.driver = null
	_in_store = true
	return true


func _leave_store() -> void:
	if not _in_store:
		return
	_in_store = false
	store.visible = false
	camera.make_current()
	world.night_lamps.camera = camera


## The hub's Highways 1 & 22: the driving game's title, on the route last picked in the
## garage (the game reloads for it if that's not this one; tests stay on theirs).
func _to_driving() -> void:
	var saved := Routes.saved(RunTracker.SAVE_PATH)
	if not _testing and menus.records_path != "" and saved != Routes.current and saved in Routes.IDS:
		menus.hub.set_subtitle("Loading %s..." % String(Routes.info(saved).title).capitalize())
		menus.hub.open(menus.hub.selected)
		_reload_for(saved, "title")
		return
	open_title()


## The driving title's Back to Kalona: the hub, in the Casey's (the game reloads on Highway
## 22 for it if this route hasn't the Casey's; tests stay on theirs).
func _to_hub() -> void:
	if not _testing and menus.records_path != "" and world.landmarks.caseys.is_empty():
		menus.driving.title.set_subtitle("Loading Kalona...")
		menus.driving.title.open(menus.driving.title.selected)
		_reload_for(hub_route(Routes.current), "hub")
		return
	open_title(true)


func _start_demo() -> void:
	_demo_wait = 0.0
	tracker.demo = true  # its runs don't count: no records, nothing posted
	_reset_world()
	car.driver = _demo


## Where practice runs can start: the start (Kalona, or the far end on a way back), then
## every mile (with the crossroad there, if there's one close by).
func _practice_starts() -> Array:
	var first := "Kalona (the 4-way stop)"
	if route.info.get("start", "4way") != "4way":  # (a way back: from the far end)
		first = String(route.info.from)
		for c: Dictionary in route.crossroads:
			if absf(float(c.station) - route.start_station) < Intersections.NEAR and c.kind != "ramp":
				first = "%s (%s)" % [route.info.from, c.name]
				break
	var out: Array = [[route.start_station - SPAWN_BEHIND_START, first]]
	var mile := 1
	while route.start_station + (mile + 0.5) * RouteData.MILE_M < route.finish_station:
		var s := route.start_station + mile * RouteData.MILE_M
		var label := "Mile %d" % mile
		for c: Dictionary in route.crossroads:
			if absf(float(c.station) - s) < 0.25 * RouteData.MILE_M and c.kind != "ramp":
				label += "  ·  %s" % c.name
				break
		out.append([s, label])
		mile += 1
	return out


## Hits from all around adding up to `amount` of the car's health.
func _beat_up(amount: float) -> void:
	var hits := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD + Vector3.LEFT]
	for d: Vector3 in hits:
		car.apply_hit(car.stats.durability * amount / hits.size(), true, car.global_transform.basis * d)


## The car-select screen: the car waits on the road while you choose (at the start line,
## or for practice wherever you pick).
func open_garage(practice := false, on_route := false) -> void:
	get_tree().paused = false
	menus.close_all()
	_leave_store()
	_practice = practice
	_end_challenge()
	tracker.demo = false
	run.restart()
	cops.reset(_seed)  # a deputy on your tail doesn't follow you into the garage
	car.driver = null
	camera.crash_cam = false
	camera.showroom = true
	hud.visible = false
	garage.open(practice, on_route)


## The daily challenge for `day`: its route (the world's built again for it first, if it's
## another), car, paint and condition, from Kalona, with its seed every try.
func start_challenge(day: String) -> void:
	var c := Challenge.for_date(day)
	if not _reopen.is_empty():
		return  # (on its way already)
	if c.route != Routes.current:
		_challenge_day = day
		menus.driving.daily.set_body(CarSelect._label("Loading %s..." % String(Routes.info(c.route).title).capitalize(), 22, Look.SOFT))
		_reload_for(c.route, "challenge")
		return
	get_tree().paused = false
	menus.close_all()
	_leave_store()
	garage.visible = false
	_practice = false
	tracker.practice = false
	tracker.demo = false
	hud.practice = false
	challenge = c
	hud.challenge = true
	if condition == null or condition.id != c.condition:
		apply_condition(Condition.preset(c.condition))
	car.change(c.car_stats())
	run.car_changed()
	camera.showroom = false
	hud.visible = true
	_spawn_station = _default_spawn
	restart()
	radio.start()


func _end_challenge() -> void:
	challenge = null
	hud.challenge = false


## Your farm's Go to the sale, hauling your own (Menus.haul, BACKLOG A8): the farm's pickup
## and stock trailer at its lane on Highway 22, loaded (Farm.haul_load), in the season's
## weather, and off to the sale barn (HaulRun); nothing's scored, saved or posted, and no
## speed traps. On a route without the barn the game reloads on Highway 22 for it first (in
## tests and pictures, which can't: the trucker takes them).
func start_haul(farm: Farm) -> void:
	var load := farm.haul_load(menus.farm_game.market)
	var head := 0
	var lb := 0.0
	var breeds := []
	for lot: Lot in load:
		head += lot.head
		lb += lot.weight * lot.head
		for a: Bovine in lot.cattle:
			breeds.append(a.breed)
	if head == 0 or farm.haul_stress >= 0.0 or (world.landmarks.sale_barn.is_empty() and menus.records_path == ""):
		menus.close_all()
		menus.farm_game.barn.open("", farm)
		return
	if world.landmarks.sale_barn.is_empty():
		menus.farm_game.farm_menu.set_subtitle("Hooking up the trailer...")
		_reload_for(hub_route(Routes.current), "haul")
		return
	_haul_farm = farm
	get_tree().paused = false
	menus.close_all()
	_leave_store()
	garage.visible = false
	_end_challenge()
	_practice = false
	tracker.practice = false
	hud.practice = false
	tracker.demo = true  # (nothing's saved or posted)
	tracker.start_station = -1e9  # (on the clock from the lane, and no finish line: the chutes are)
	tracker.finish_station = 1e9
	var c := haul_condition(farm.day)
	if condition == null or condition.id != c:
		apply_condition(Condition.preset(c))
	if not haul_run.active:
		_cops_were = cops.enabled
	car.change(CarStats.preset("pickup"))
	run.car_changed()
	run.restart()
	car.repair()
	cops.reset(_seed)
	cops.enabled = false
	traffic.reset()
	camera.crash_cam = false
	camera.showroom = false
	tire_marks.clear()
	world.warm_up(Vector3(HaulRun.FARM.x, 0.0, HaulRun.FARM.y))
	haul_run.begin(head, lb / head, breeds)
	props.refresh()
	livestock.refresh()
	corn.warm_up()
	car.driver = _driver
	_haul_labels(true)
	hud.visible = true
	radio.start()


## --haul (and the QA walk): a new farm of its own (not the player's) hauling pen 1's cattle,
## sorted, to its first Thursday's sale.
func haul_demo() -> void:
	menus.farm_game.farm_save = ""
	menus.farm_game.farm = null
	var farm := menus.farm_game.the_farm()
	farm.pens[0].sell = "sorted"
	farm.haul_own = true
	start_haul(farm)


## The weather on the way to the sale, by the farm's day of the year: snow from December
## into March, the fall's stubble September into November, summer otherwise.
static func haul_condition(day: int) -> String:
	if day >= 335 or day < 75:
		return "winter"
	return "harvest" if day >= 245 else "summer"


## The haul's over (HaulRun.over): unloaded at a chute, or wrecked; on into the ring with them.
func _on_haul_over(haul: Haul) -> void:
	_haul_to_ring(haul)


## Off the road and into the sale ring: as the haul (`haul`) left them, or (null) brought in by
## the trucker after all (the pause menu's Let the trucker take them).
func _haul_to_ring(haul: Haul) -> void:
	var farm := _haul_farm
	_end_haul()
	if farm:
		menus.farm_game.hauled(farm, haul)


## The pause menu's Back to your farm: the haul called off, the farm's week again.
func _haul_home() -> void:
	var farm := _haul_farm
	_end_haul()
	open_title(true)  # (the hub's view behind it)
	menus.close_all()
	if farm:
		menus.farm_game.open_farm(Menus._line(menus.farm_game.farm_menu, "sale"))


func _end_haul() -> void:
	get_tree().paused = false
	menus.close_all()
	haul_run.finish()
	_haul_farm = null
	_haul_labels(false)
	tracker.start_station = route.start_station
	tracker.finish_station = route.finish_station
	run.restart()
	cops.enabled = _cops_were
	camera.crash_cam = false
	car.driver = null
	hud.visible = false


## The pause menu's lines for a haul (`on`), or the driving game's.
func _haul_labels(on: bool) -> void:
	var pause := menus.driving.pause
	pause.set_text("restart", "Start the haul over" if on else "Restart the run")
	pause.set_text("garage", "Let the trucker take them" if on else "Change car")
	pause.set_text("title", "Back to your farm" if on else "Quit to the title screen")
	pause.set_subtitle("Hauling to the sale" if on else "")


## The hub's Crop dusting (Menus.fly, BACKLOG A10): the crop duster on the Kalona airpark's
## strip with a job to do (Flight, WorkOrder), on a summer day, no speed traps or deer. On a
## route without the airpark the game reloads on Highway 22 for it first (in tests, which can't,
## the hub says where it is).
## Crop dusting: in the plane on the airpark's strip, on `daily`'s daily job (a day) or on free
## jobs (""); on a route without the airpark, Highway 22 loaded first.
func start_flight(daily := "") -> void:
	if not flight.available():
		if _testing or menus.records_path == "":
			menus.duster_title.set_subtitle("Crop dusting flies from the Kalona airpark, on Highway 22")
			return
		menus.duster_title.set_subtitle("Loading Kalona...")
		_fly_day = daily
		_reload_for(hub_route(Routes.current), "fly")
		return
	if drone_flight.active:
		_end_flight()
	_into_the_air()
	world.warm_up(flight.start_spot().origin)
	props.refresh()
	livestock.refresh()
	corn.warm_up()
	flight.kit = DusterKit.owned(menus.records_path)
	flight.begin(true, daily)
	flight.livestock = livestock
	livestock.follow(flight.plane)
	weather.camera = flight.camera
	world.night_lamps.camera = flight.camera
	touch_pad.flying = true
	_flight_labels(true)


## Crop dusting's Drone jobs (Menus.fly_drone, BACKLOG A21): the DJI Agras T25 on its pad by
## its truck at a job's field (DroneFlight, DroneJob), on a summer day, no speed traps or deer;
## on a route without the airpark, Highway 22 loaded first (in tests, which can't, Crop
## dusting's screen says where the jobs are). `kind` "field": Whole fields (A24); the jobs are
## flown by the drone you've got for them (Drones.flies: the T50 or the AG-272 for whole
## fields), or by `model`.
func start_drone(kind := "strip", model := "") -> void:
	if kind != drone_flight.kind:
		drone_flight.kind = kind
		drone_flight.job = 0
	drone_flight.model = model if model != "" else Drones.flies(Drones.owned(menus.records_path), kind)
	if not drone_flight.available():
		if _testing or menus.records_path == "":
			menus.duster_title.set_subtitle("Drone jobs are round the Kalona airpark, on Highway 22")
			return
		menus.duster_title.set_subtitle("Loading Kalona...")
		_reload_for(hub_route(Routes.current), "drone")
		return
	if flight.active:
		_end_flight()
	_into_the_air()
	drone_flight.new_job(drone_flight.job)
	world.warm_up(drone_flight.start_spot().origin)
	props.refresh()
	livestock.refresh()
	corn.warm_up()
	drone_flight.begin()
	weather.camera = drone_flight.camera
	world.night_lamps.camera = drone_flight.camera
	_flight_labels(true, true)


## Your farm's Pastures screen, a pasture's thistles with your own drone (Menus.fly_pasture,
## BACKLOG A22): the truck in the pasture on Highway 22 (ThistleJob), in the farm's season with
## its thistle patches to spray, flown as a drone job is; or at frost seeding time its clover
## seeded (CloverJob), the snow gone and the ground frozen. Back to the Pastures screen after
## (_pasture_done). On a route without the farm, Highway 22 loaded first (in tests, which can't,
## the screen says where they are).
func start_pasture_drone(farm: Farm, i: int) -> void:
	var screen := menus.farm_game.pastures_menu
	if not ThistleJob.available(drone_flight.route, drone_flight.fields):
		if _testing or menus.records_path == "":
			screen.set_subtitle("Your pastures are on Highway 22, west of Kalona")
			return
		screen.set_subtitle("Loading Kalona...")
		_pasture_job = i
		_reload_for(hub_route(Routes.current), "pasture")
		return
	var seeding := Pasture.frost_seeding(farm.day)
	var job: Callable = CloverJob.make if seeding else ThistleJob.make
	var pick: Dictionary = job.call(drone_flight.route, drone_flight.fields, farm.pastures()[i] as Pasture, i,
		Drones.flies(Drones.owned(menus.records_path), "seed" if seeding else "farm"))
	if pick.is_empty():
		screen.set_subtitle("There's nowhere in %s to park the truck" % farm.pastures()[i].name)
		return
	if flight.active or drone_flight.active:
		_end_flight()
	_pasture_farm = farm
	_pasture_index = i
	_into_the_air("thaw" if seeding else haul_condition(farm.day))
	drone_flight.day = farm.date
	drone_flight.season_day = farm.day
	drone_flight.farm_job(pick)
	world.warm_up(drone_flight.start_spot().origin)
	props.refresh()
	livestock.refresh()
	corn.warm_up()
	drone_flight.begin()
	weather.camera = drone_flight.camera
	world.night_lamps.camera = drone_flight.camera
	_flight_labels(true, true, ("Your %s's clover" if seeding else "Your %s's thistles") % farm.pastures()[i].name.to_lower())


## Your drone's done with your pasture (landed with it sprayed, or the pause menu's Back to
## your farm): what it got goes to the farm (FarmMenus.pasture_sprayed), and its Pastures
## screen again.
func _pasture_done() -> void:
	var order := drone_flight.order
	var farm := _pasture_farm
	_pasture_farm = null
	_end_flight()
	if farm and order and order.seeding:
		menus.farm_game.pasture_seeded(farm, _pasture_index, order)
	elif farm and order:
		menus.farm_game.pasture_sprayed(farm, _pasture_index, order)


## Flying your own pasture (start_pasture_drone).
func _on_pasture() -> bool:
	return drone_flight.active and drone_flight.order != null and drone_flight.order.own


## (Pictures, --drone-air) The drone job's first passes sprayed, and the drone on the bot
## (DroneBot) a third of the way down the next, spraying.
func _drone_mid_job() -> void:
	var order := drone_flight.order
	var bot := DroneBot.new()
	bot.plan(order, drone_flight.truck.pad())
	var terrain := drone_flight.route.terrain
	for i in mini(3, bot.passes.size() - 1):
		var a: Vector2 = bot.passes[i][0]
		var b: Vector2 = bot.passes[i][1]
		var way := (b - a).normalized()
		for n in ceili(a.distance_to(b) / 2.0) + 1:
			var p := a + way * minf(n * 2.0, a.distance_to(b))
			var at := Vector3(p.x, terrain.height_at(p.x, p.y) + order.top + SprayDrone.HOLD, p.y)
			order.spray(at, Vector3(-way.y, 0.0, way.x), order.top + SprayDrone.HOLD, 2.0 * order.swath / SprayDrone.HOPPER_AREA, n * 0.3)
	bot.at_pass = mini(3, bot.passes.size() - 1)
	bot.state = "pass"
	var from: Vector2 = bot.passes[bot.at_pass][0]
	var to: Vector2 = bot.passes[bot.at_pass][1]
	var p := from.lerp(to, 0.3)
	var drone := drone_flight.drone
	var start := Vector3(p.x, 0.0, p.y)
	start.y = drone.surface(start) + SprayDrone.LEGS + SprayDrone.HOLD
	drone.place_in_air(start, Vector3(-sin(bot.nose), 0.0, -cos(bot.nose)))
	drone.velocity = Vector3(to.x - from.x, 0.0, to.y - from.y).normalized() * SprayDrone.MPLUS_SPEED
	drone.tank = 0.55
	drone.battery = 0.7
	drone_flight.pilot = bot
	drone.driver = bot
	world.warm_up(start)
	if drone_flight.marker != null:
		drone_flight.marker.refresh()
	drone_flight.camera.snap()


## Out of the car and the menus, into a day for flying (the plane or the drone: summer, or a
## `season` of Condition's): nothing saved or posted, no speed traps or deer.
func _into_the_air(season := "summer") -> void:
	get_tree().paused = false
	menus.close_all()
	_leave_store()
	garage.visible = false
	_end_challenge()
	_practice = false
	tracker.practice = false
	hud.practice = false
	tracker.demo = true  # (nothing's saved or posted)
	run.restart()
	if not flight.active and not drone_flight.active:
		_flight_was = {"cops": cops.enabled, "deer": deer.enabled}
	cops.reset(_seed)
	cops.enabled = false
	deer.enabled = false
	car.driver = null
	car.visible = false
	car.process_mode = Node.PROCESS_MODE_DISABLED  # (out of the physics too: parked out of the way)
	if condition == null or condition.id != season:  # (spraying season)
		apply_condition(Condition.preset(season))
	camera.crash_cam = false
	camera.showroom = false
	hud.visible = false


## A job done (Flight.job_done, DroneFlight.job_done): kept in the records, and its pay on the
## job card.
func _on_job_done(order: WorkOrder) -> void:
	if order.own:
		_pasture_done()
		return
	var daily := flight.daily if flight.active else ""
	var best := DusterRecords.add_job(menus.records_path, order, daily)
	var where := menus.farm_game.deposit("dusting", order.pay().total, order.title)
	get_tree().paused = true
	menus.open_job_card(order, best, where, daily)


## The job card's Take the next job: another field, from the strip.
func _next_job() -> void:
	menus.job_card.close()
	get_tree().paused = false
	if drone_flight.active:
		drone_flight.next_job()
		world.warm_up(drone_flight.start_spot().origin)
		drone_flight.reset()
		return
	flight.next_job()
	flight.reset()


## The pause menu's Back to Kalona: the hub again, on its Crop dusting line.
func _flight_home() -> void:
	if _on_pasture():
		_pasture_done()
		return
	_end_flight()
	open_title(true)
	if menus.hub.visible:
		menus.hub.open(Menus._line(menus.hub, "duster"))
		if store != null and _in_store:
			store.frame("duster", true)


func _end_flight() -> void:
	get_tree().paused = false
	menus.close_all()
	if flight.active:
		flight.finish()
	if drone_flight.active:
		drone_flight.finish()
	livestock.follow(null)
	touch_pad.flying = false
	_flight_labels(false)
	weather.camera = camera
	world.night_lamps.camera = camera
	camera.make_current()
	car.process_mode = Node.PROCESS_MODE_INHERIT
	car.visible = true
	cops.enabled = bool(_flight_was.get("cops", cops.enabled))
	deer.enabled = bool(_flight_was.get("deer", deer.enabled))


## The pause menu's lines for a flight (`on`: the plane's, or the drone's; on your own
## pasture, `pasture` says the job: "Your north pasture's thistles"), or the driving game's.
func _flight_labels(on: bool, drone := false, pasture := "") -> void:
	var pause := menus.driving.pause
	pause.set_text("restart", ("Start over at the truck" if drone else "Start over on the strip") if on else "Restart the run")
	pause.set_text("garage", "Drive a car instead" if on else "Change car")
	pause.set_text("title", ("Back to your farm" if pasture != "" else "Back to Kalona") if on else "Quit to the title screen")
	var jobs := "Whole fields by drone" if drone_flight.kind == "field" else "Drone jobs"
	pause.set_subtitle(((pasture if pasture != "" else jobs) if drone else "Crop dusting") if on else "")


## The garage picked another route: build the world again for it. The whole game reloads
## (a frame later, so the garage's "Loading..." shows) and the garage opens again.
func change_route(id: String) -> void:
	if id == Routes.current or not id in Routes.IDS:
		return
	_reload_for(id, "practice" if _practice else "garage")


## The whole game again on route `id`, then `reopen` (see _reopen).
func _reload_for(id: String, reopen: String) -> void:
	Routes.current = id
	_reopen = reopen
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	get_tree().reload_current_scene()


## Show a car in the garage (it's swapped in for real, so it sits on the road).
func _show_car(car_id: String, paint: int, condition_id: String) -> void:
	if condition == null or condition.id != condition_id:
		apply_condition(Condition.preset(condition_id))
	var stats := CarStats.preset(car_id)
	stats.body_color = stats.paints[paint][1]
	car.change(stats)
	run.car_changed()
	garage.set_records(tracker.best_score, tracker.best_time)
	var at := garage.start_station()
	_spawn_station = at if at >= 0.0 else _default_spawn
	_spawn(_spawn_station)


## The graphics settings (and again whenever they change): the world's (WorldBuilder), and
## how much rain, snow and dust.
func apply_settings() -> void:
	weather.set_particle_scale(Settings.particles())
	tire_marks.particle_scale = Settings.particles()
	world.apply_settings()


## One of the five conditions: the world's look, light and weather (WorldBuilder), and the
## drive's corn, traffic, deer and grip.
func apply_condition(c: Condition) -> void:
	var harvest_changed := condition == null or condition.harvested != c.harvested
	condition = c
	Cockpit.clock_start = c.clock
	Cockpit.rain = c.rain
	Cockpit.clock_since = Time.get_ticks_msec()
	world.apply_condition(c)
	corn.apply_condition(c)
	if harvest_changed:
		corn.reset()
		corn.warm_up()
	tire_marks.wet = c.rain > 0.0
	tire_marks.snowy = c.snow > 0.0
	car.grip_scale = c.grip
	car.ice_grip = c.ice_grip
	car.ice = Weather.ice_patches(route) if c.ice_grip < 1.0 else PackedFloat32Array()
	world.streamer.set_ice(car.ice)
	car.headlights = c.night > 0.5
	traffic.apply_condition(c)
	cops.night = c.night > 0.5
	deer.rate = c.deer_rate
	deer.set_coat(c.deer_coat)
	livestock.apply_condition(c)
	deer.reset(_seed)
	run.condition = c
	run.car_changed()
	hud.condition_name = c.display_name


func _drive(_car_id: String, _paint: int, _condition_id: String) -> void:
	camera.showroom = false
	hud.visible = true
	var at := garage.start_station()
	_spawn_station = at if at >= 0.0 else _default_spawn
	tracker.practice = at >= 0.0
	tracker.demo = false
	hud.practice = tracker.practice
	restart()
	radio.start()


func _on_wrecked(_reason: String) -> void:
	haul_run.wrecked()
	camera.crash_cam = true
	if not _testing:
		car.driver = null  # hands off the wheel; let it tumble


## The tow truck: back on the road at the nearest point, facing up the route. Costs points
## once the clock is running.
func _tow() -> void:
	if flight.active:  # (flying: back on the strip)
		flight.reset()
		return
	if drone_flight.active:  # (the drone: back on its pad)
		drone_flight.reset()
		return
	if tracker.state == RunTracker.State.WRECKED:
		return
	if cops.chasing():
		cops.bust()  # calling a tow truck with a deputy on your tail: busted
		return
	_lost_time = 0.0
	run.tow()
	if haul_run.active:  # (back where the haul was going)
		tire_marks.clear()
		world.warm_up(haul_run.tow_spot())
		haul_run.tow()
		props.refresh()
		livestock.refresh()
		return
	_spawn(clampf(car.station, 0.0, minf(route.road_end - 15.0, route.length - 10.0)))


## Put the car on the road and build everything around it right away.
func _spawn(station: float) -> void:
	if tire_marks:
		tire_marks.clear()
	world.warm_up(route.position_at(station))
	car.place_at(station)
	props.refresh()
	livestock.refresh()
	corn.warm_up()
	if camera.car:
		camera.snap()


## --tune=handbrake_grip:0.2,top_speed:50 overrides CarStats values, for tuning sweeps.
func _apply_tuning(stats: CarStats, spec: String) -> void:
	for pair in spec.split(",", false):
		var kv := pair.split(":")
		if kv.size() == 2 and kv[0] in stats:
			stats.set(kv[0], float(kv[1]))
		else:
			push_warning("ignoring --tune entry '%s'" % pair)


func _parse_args() -> Dictionary:
	var out := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		out[parts[0]] = parts[1] if parts.size() > 1 else true
	return out


## Proves an exported build can find its data and that the car lands on the road.
## Run by CI on the packaged game.
func _smoke_test() -> void:
	var problems: Array[String] = []
	var expect := route.info
	if route.mile_at(route.finish_station) < float(expect.min_miles):
		problems.append("route is only %.2f mi" % route.mile_at(route.finish_station))
	if route.crossroads.size() < 10:
		problems.append("only %d crossroads" % route.crossroads.size())
	if world.streamer.collider_count() < 3:
		problems.append("only %d colliders around the start" % world.streamer.collider_count())
	for i in 90:
		await get_tree().physics_frame
	if car.grounded_wheels() != 4:
		problems.append("car has %d wheels on the ground after landing" % car.grounded_wheels())
	if absf(car.forward_speed()) > 0.5:
		problems.append("car is creeping at %.2f m/s with no input" % car.forward_speed())
	if car.health < car.stats.durability:
		problems.append("car took %.1f damage just landing" % (car.stats.durability - car.health))
	for station in [route.length * 0.5, route.finish_station]:
		world.streamer.warm_up(route.position_at(station))
	if world.streamer.loaded_tile_count() < 20 or world.streamer.loaded_chunk_count() < 5:
		problems.append("streaming loaded %d tiles, %d road chunks" % [
			world.streamer.loaded_tile_count(), world.streamer.loaded_chunk_count()])
	if route.buildings.size() < int(expect.min_buildings) or route.trees.size() / 5 < int(expect.min_trees):
		problems.append("only %d buildings and %d trees in the data" % [route.buildings.size(), route.trees.size() / 5])
	if expect.landmark and (route.landmarks.is_empty() or world.landmarks.box_count() < 8):
		problems.append("the landmark didn't build (%d landmarks, %d solid boxes)" % [route.landmarks.size(), world.landmarks.box_count()])
	world.scenery.warm_up(route.position_at(route.length * 0.5))
	if world.scenery.instance_count() < 100:
		problems.append("only %d buildings and trees around mid-route" % world.scenery.instance_count())
	if problems.is_empty():
		print("SMOKE OK: %s, %.2f mi, %d crossroads, %d terrain tiles, %d buildings, %d trees, car settled on %s" % [
			route.id, route.mile_at(route.finish_station), route.crossroads.size(), route.terrain.count(),
			route.buildings.size(), route.trees.size() / 5, car.wheels[0].surface])
		get_tree().quit(0)
	else:
		for p in problems:
			printerr("SMOKE FAIL: ", p)
		get_tree().quit(1)


## Pictures for the graphics loop (tools/gfx_loop.py). `path` is a JSON file:
## {"out": <folder>, "shots": [<shot>...]}, and each shot is taken from a station along the
## road (its "station", where the car's put and the world's built around), with the HUD
## hidden: through the chase camera ("view", as --view), or from "eye" looking at "look"
## (each [x, z] in the world, "eye_up" and "look_up" meters over the ground there; "fov"
## degrees). "hide_car" leaves the car out, "traffic" puts some in view (--traffic-near).
## A PNG each into `out`, named for the shot's "name" ("out": "" saves none); exits 1 if any
## couldn't be saved, or (a budget given: CI) if its pictures' draw calls or triangles are over
## it on average. A budget's measured here, not by --benchmark, because these are the same
## frames on any machine: the benchmark's frames are wherever it had got to, and a slow one
## (CI's software renderer at High: 2 s a frame) never leaves the start, the busiest place.
func _gallery(path: String, time_frames := 0, max_draw_calls := 0.0, max_triangles_k := 0.0) -> void:
	var spec = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(spec) != TYPE_DICTIONARY:
		push_error("gallery: can't read %s" % path)
		get_tree().quit(1)
		return
	var out := String(spec.get("out", path.get_base_dir()))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	hud.visible = false
	var failed := 0
	var draw_calls := 0.0
	var triangles := 0.0
	var shots := 0
	for shot: Dictionary in spec.get("shots", []):
		_spawn(clampf(float(shot.get("station", route.start_station)), 0.0, route.length))
		traffic.reset()
		if shot.get("traffic", false):
			traffic.populate_near()
		for v: Array in shot.get("vehicles", []):  # [kind, 1 going our way or -1 oncoming, m ahead]
			traffic._add(String(v[0]), float(v[1]), car.station + float(v[2]))
		deer.reset(_seed)
		if shot.has("deer"):  # [m ahead, m right of the centerline]: a herd of three crossing, held there
			var spot := deer.add_spot(car.station + float(shot.deer[0]), 1.0, 3, false)
			spot.used = true
			for i in spot.herd:
				deer._add_animal(spot, i, float(shot.deer[1]) + i * 3.0)
		car.visible = not shot.get("hide_car", false)
		camera.mode = int(shot.get("view", 0))
		camera.set_process(true)
		camera.snap()
		for i in 30:  # (the car settles; the props, corn and near scenery catch up)
			await get_tree().physics_frame
		if _still:
			camera.snap()  # (where it's following to, not where frame-timed easing has got it)
			camera.set_process(false)
			# The car's dust, the corn's leaves: kicked up at random and moved by the frames'
			# own time, so cleared (and the weather's falling: Weather.still).
			for p: Node in find_children("*", "CPUParticles3D", true, false):
				(p as CPUParticles3D).emitting = false
				(p as CPUParticles3D).visible = false
		if shot.has("eye"):
			camera.set_process(false)  # (held where it's put)
			var eye := world.over_ground(shot.eye, float(shot.get("eye_up", 2.0)))
			var look := world.over_ground(shot.look, float(shot.get("look_up", 0.0)))
			camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(look, Vector3.UP)
			camera.fov = float(shot.get("fov", 60.0))
		if _still:
			world.night_lamps.set_process(false)
			if world.night_lamps.lit:
				world.night_lamps.pick(camera.global_position)  # (from here: not wherever its timer last fell)
		for i in 4:
			await RenderingServer.frame_post_draw
		draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		shots += 1
		if out != "":
			var file := out.path_join(String(shot.get("name", "shot")) + ".png")
			var err := get_viewport().get_texture().get_image().save_png(file)
			print("gallery ", file, " -> ", error_string(err))
			failed += int(err != OK)
		if time_frames > 0:  # --time=<frames>: how long the picture takes to draw, held still
			var from := Time.get_ticks_usec()
			for i in time_frames:
				await RenderingServer.frame_post_draw
			print("gallery time ", shot.get("name", "shot"), " ", "%.1f" % ((Time.get_ticks_usec() - from) / 1000.0 / time_frames), " ms a frame, ",
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " draw calls, ",
					"%.0fk" % (Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), " triangles")
	if max_draw_calls > 0.0 or max_triangles_k > 0.0:
		var over := Benchmark.over_budget(draw_calls / maxi(shots, 1), triangles / maxi(shots, 1) / 1000.0, max_draw_calls, max_triangles_k)
		print("BUDGET: %.0f draw calls, %.0fk triangles a frame (%d places)" % [draw_calls / maxi(shots, 1), triangles / maxi(shots, 1) / 1000.0, shots])
		if not over.is_empty():
			print("OVER BUDGET: " + ", ".join(over))
			failed += 1
	get_tree().quit(1 if failed > 0 else 0)


func _screenshot(path: String) -> void:
	for i in 90:
		await get_tree().physics_frame
	for i in 4:
		await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("screenshot ", path, " -> ", error_string(err))
	get_tree().quit(0 if err == OK else 1)
