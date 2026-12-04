extends Node3D
## Entry point: loads the baked road, builds the world around the car, and runs the game.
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
##   --menu=<id>          and open settings, records, hub (the Kalona games), barn (the sale ring), barn-daily
##                        (the daily sale's card) or pause (screenshots)
##   --barn-skip          and in the sale ring, skip to the first lot on your order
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
const TOWN_GLOW := {"Iowa City": 1.0, "Kalona": 0.45, "Wellman": 0.35}  ## each town's lights on the night sky
const GLOW_REAIM_M := 400.0
const FOG_BEGIN := 450.0
const FOG_END := 3000.0  ## nothing past this is visible


## Floors it on autopilot with the boost held (--boost, for screenshots).
class BoostDemo:
	var autopilot := Autopilot.new()

	func update(car: Car, delta: float) -> void:
		autopilot.target_speed = 100.0
		autopilot.update(car, delta)
		car.boost_held = true


var route: RouteData
var fields: Fields
var streamer: WorldStreamer
var scenery: Scenery
var landmarks: Landmarks
var lots: Lots
var night_lamps: NightLamps
var ghost: Ghost
var intersections: Intersections
var junction: Junction
var bridges: Bridges
var tire_marks: TireMarks
var power_lines: PowerLines
var weather: Weather
var radio: Radio
var condition: Condition
var environment: Environment
var sky_material: ShaderMaterial  ## shaders/sky.gdshader
var sun: DirectionalLight3D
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
var _clock := 0.0
var _demo_wait := 0.0
var _practice := false  ## the garage was opened for a practice run
var _pending_run := {}  ## the run on its way to the leaderboard
var _default_spawn := 0.0  ## where a run starts (just behind the Kalona line, or --station)
var _testing := false
var _spawn_station := 0.0
var _glow_at := Vector3.INF  ## where the car was when the towns' glow was last aimed
var _lost_time := 0.0
var _seed := 0  ## where the speed traps and deer are this run (fixed in tests, random otherwise)
var challenge: Challenge  ## the daily challenge being driven, or null
## Set when the garage switched routes and the game reloaded for it: open the garage
## again ("garage" or "practice") on the new route, which takes over from --route; or
## "challenge": start the daily challenge (on _challenge_day) that's on this route.
static var _reopen := ""
static var _challenge_day := ""


func _ready() -> void:
	var args := _parse_args()
	_still = args.has("still")
	var shooting := args.has("screenshot") or args.has("gallery")  # (pictures: the defaults, a fixed seed)
	var testing_args := args.has("qa-drive") or args.has("qa-stress") or args.has("qa-drift") \
		or args.has("qa-cops") or args.has("qa-deer") or args.has("qa-menus") or args.has("smoke-test") \
		or shooting
	if _reopen.is_empty():
		var picked := Routes.DEFAULT if testing_args else Routes.saved(RunTracker.SAVE_PATH)
		Routes.current = String(args.get("route", picked))
	if not Routes.current in Routes.IDS:
		push_error("unknown route %s" % Routes.current)
		Routes.current = Routes.DEFAULT
	route = RouteData.load_route(Routes.current)
	if route == null:
		get_tree().quit(1)
		return
	fields = Fields.new(route)
	_testing = args.has("qa-drive") or args.has("qa-stress") or args.has("qa-drift") or args.has("qa-cops") \
		or args.has("qa-deer") or args.has("qa-menus")

	_add_environment()
	add_child(preload("res://scripts/game/pause_control.gd").new())
	streamer = WorldStreamer.new()
	streamer.setup(route)
	streamer.fields = fields  # one patchwork, so harvest cuts the same fields everywhere
	add_child(streamer)
	scenery = Scenery.new()
	add_child(scenery)
	scenery.setup(route)
	landmarks = Landmarks.new()
	add_child(landmarks)
	landmarks.setup(route)
	# The player's settings; tests and screenshots always use the defaults.
	if _testing or args.has("smoke-test") or shooting:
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
	scenery.density = Settings.scenery
	var roadside := Roadside.new()
	add_child(roadside)
	roadside.setup(route, streamer.streets)
	lots = Lots.new()
	add_child(lots)
	lots.setup(route)
	junction = Junction.new()
	add_child(junction)
	junction.setup(route)
	intersections = Intersections.new()
	add_child(intersections)
	intersections.setup(route)
	bridges = Bridges.new()
	add_child(bridges)
	bridges.setup(route)
	power_lines = PowerLines.new()
	add_child(power_lines)
	power_lines.setup(route, streamer.streets)
	night_lamps = NightLamps.new()
	add_child(night_lamps)
	night_lamps.add_all(Scenery.yard_lamps(route), "yard")
	for kind: String in landmarks.lamps:
		night_lamps.add_all(landmarks.lamps[kind], kind)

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
	props.setup(route, fields, car, run.score)
	props.smashed.connect(feel.on_smash)
	livestock = Livestock.new()
	livestock.still = _still
	add_child(livestock)
	livestock.setup(route, fields, car)
	corn = CornField.new()
	add_child(corn)
	corn.setup(route, fields, car, run.score)
	corn.canopy_material = streamer.canopy_material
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
	night_lamps.camera = camera
	night_lamps.traffic = traffic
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
	weather.setup(car, camera, environment, sky_material, _seed)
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
		return Touch.active and not _testing and hud.visible and not garage.visible and not menus.any_open() \
			and not get_tree().paused and tracker.state != RunTracker.State.WRECKED and car.driver == _driver
	touch_pad.meter = func() -> float: return car.boost.meter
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
	menus.setup("" if _testing else RunTracker.SAVE_PATH)
	menus.drive.connect(open_garage)
	menus.challenge.connect(start_challenge)
	menus.resume.connect(resume)
	menus.restart.connect(func():
		resume()
		restart())
	menus.garage.connect(func(): open_garage(_practice))
	menus.to_title.connect(open_title)
	menus.quit.connect(func(): get_tree().quit())
	_demo = Autopilot.new()
	_demo.traffic = traffic
	_demo.deer = deer
	_demo.target_speed = 55.0 / Hud.MPH
	var condition_id: String = args.get("condition", "summer" if _testing else garage.current_condition())
	if not condition_id in Condition.IDS:
		push_error("unknown condition %s" % condition_id)
		condition_id = "summer"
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
			menus.open_settings(menus.title if menus.title.visible else menus.pause)
		"records":
			menus.open_records(menus.title)
		"hub":
			menus.close_all()
			menus.hub.open()
		"barn":
			menus.close_all()
			menus.barn.open()
			if args.has("barn-skip"):
				menus.barn.skip_ahead()
		"barn-daily":
			menus.close_all()
			menus.open_barn_daily(menus.barn_menu)
		"pause":
			toggle_pause()

	if args.has("smoke-test"):
		_smoke_test()
	elif args.has("qa-menus"):
		var walk := QaMenus.new()
		walk.main = self
		add_child(walk)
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


## The clock the corn and the water move by (the world_clock shader global, as TIME but
## held still with --still), wrapped the way TIME rolls over.
func _process(delta: float) -> void:
	if not _still:
		_clock = fposmod(_clock + delta, 3600.0)
		RenderingServer.global_shader_parameter_set("world_clock", _clock)


func _physics_process(delta: float) -> void:
	streamer.focus = car.global_position
	scenery.focus = car.global_position
	_aim_town_glow()
	# The title screen's car: off again from Kalona if it wrecks or gets to the finish.
	if (menus.title.visible or menus.hub.visible) and (tracker.over() or car.driver == null):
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
	if event.is_action_pressed("change_car") and tracker.over():
		open_garage(_practice)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart"):
		restart()
	elif event.is_action_pressed("recover"):
		_tow()
	elif event.is_action_pressed("scenery_detail"):
		Settings.step("scenery", 1)
		hud.note("Scenery: " + Settings.describe("scenery"))
	elif event.is_action_pressed("mute"):
		var master := AudioServer.get_bus_index("Master")
		AudioServer.set_bus_mute(master, not AudioServer.is_bus_mute(master))


## Back to the start (Kalona, or a practice run's mile) with a fresh car and everything
## put back.
func restart() -> void:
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
	if garage.visible or (menus.any_open() and not menus.pause.visible):
		return
	if get_tree().paused:
		resume()
	else:
		get_tree().paused = true
		menus.pause.open()


func resume() -> void:
	menus.pause.close()
	get_tree().paused = false


## The title screen: the car you drove last cruising up the road on its own in the
## conditions you drove in, the camera circling it, the menu beside it (`hub`: the Kalona
## games' menu, where the game starts; otherwise the driving game's).
func open_title(hub := false) -> void:
	get_tree().paused = false
	menus.close_all()
	garage.visible = false
	hud.visible = false
	_practice = false
	tracker.practice = false
	hud.practice = false
	_end_challenge()
	_spawn_station = _default_spawn
	var c := garage.current_condition()
	if condition == null or condition.id != c:
		apply_condition(Condition.preset(c))
	var stats := CarStats.preset(garage.current_car())
	stats.body_color = stats.paints[clampi(garage.paint_index, 0, stats.paints.size() - 1)][1]
	car.change(stats)
	run.car_changed()
	_start_demo()
	camera.showroom = true
	(menus.hub if hub else menus.title).open()
	radio.start()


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
		menus.daily.set_body(CarSelect._label("Loading %s..." % String(Routes.info(c.route).title).capitalize(), 22, Menu.DIM))
		_reload_for(c.route, "challenge")
		return
	get_tree().paused = false
	menus.close_all()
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


## The graphics settings, applied to the world (and again whenever they change): the 3D
## resolution, anti-aliasing, how much scenery and how detailed, how much rain and snow,
## the sun's shadows.
func apply_settings() -> void:
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = Settings.render_scale
	vp.msaa_3d = Viewport.MSAA_2X if Settings.msaa() else Viewport.MSAA_DISABLED
	scenery.near_lod = Settings.detail_distance()
	if scenery.density != Settings.scenery:
		scenery.density = Settings.scenery
	weather.set_particle_scale(Settings.particles())
	tire_marks.particle_scale = Settings.particles()
	RenderingServer.global_shader_parameter_set("ground_detail", Settings.ground_detail())
	night_lamps.max_lamps = 6 if Settings.preset == "low" else NightLamps.MAX_LAMPS
	_apply_light()


## The sun and the sky's light for the condition, with the sun's shadows if the setting's
## on and the condition has any (Condition.light: the light's turned down to suit them).
## Trees, buildings, poles, signs, fences and everything on the road cast them; the ground,
## the road and the corn don't.
func _apply_light() -> void:
	if condition == null:
		return
	var light := condition.light(Settings.shadows)
	sun.light_energy = light.sun
	environment.ambient_light_energy = light.ambient
	weather.base_ambient = light.ambient
	sky_material.set_shader_parameter("sun_energy", condition.sun_energy)  # (the disk in the sky stays as bright)
	sun.shadow_enabled = light.shadows
	# For the lit shaders' fix (shaders/sun.gdshaderinc): what the two passes are drawn with.
	var sky := condition.ambient.srgb_to_linear()
	var haze := condition.haze.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("sun_shadow_scale", condition.shadow_sun if light.shadows else 0.0)
	RenderingServer.global_shader_parameter_set("sky_light_drawn", Vector3(sky.r, sky.g, sky.b) * float(light.ambient))
	RenderingServer.global_shader_parameter_set("sky_light_full", Vector3(sky.r, sky.g, sky.b) * condition.ambient_energy)
	RenderingServer.global_shader_parameter_set("haze_color", Vector3(haze.r, haze.g, haze.b))
	RenderingServer.global_shader_parameter_set("haze_range", Vector2(condition.fog_begin, condition.fog_end))
	RenderingServer.global_shader_parameter_set("sky_sheen", condition.sky_sheen)
	RenderingServer.global_shader_parameter_set("cloud_shadows", Vector2(condition.cloud_cover, condition.cloud_shadows))
	RenderingServer.global_shader_parameter_set("ground_wet", condition.rain)
	RenderingServer.global_shader_parameter_set("ground_snow", condition.snow)
	if light.shadows:
		sun.shadow_opacity = condition.shadow
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Settings.shadow_splits() >= 4 \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = Settings.shadow_distance()


## Light, weather, land, traffic, deer and grip for one of the five conditions.
func apply_condition(c: Condition) -> void:
	var harvest_changed := condition == null or condition.harvested != c.harvested
	condition = c
	Cockpit.clock_start = c.clock
	Cockpit.rain = c.rain
	Cockpit.clock_since = Time.get_ticks_msec()
	for pair: Array in [["sky_top_color", c.sky_top], ["sky_horizon_color", c.sky_horizon],
			["ground_horizon_color", c.haze], ["ground_bottom_color", c.haze], ["cloud_cover", c.cloud_cover],
			["cloud_color", c.cloud_color], ["cloud_shade", c.cloud_shade], ["stars", c.stars]]:
		sky_material.set_shader_parameter(pair[0], pair[1])
	environment.ambient_light_color = c.ambient
	environment.adjustment_enabled = true
	environment.adjustment_saturation = c.saturation
	environment.adjustment_contrast = c.contrast
	environment.adjustment_brightness = c.brightness
	environment.fog_light_color = c.haze
	environment.fog_depth_begin = c.fog_begin
	environment.fog_depth_end = c.fog_end
	sun.rotation_degrees = c.sun_rotation
	sun.light_color = c.sun_color
	streamer.apply_condition(c)
	corn.apply_condition(c)
	if harvest_changed:
		corn.reset()
		corn.warm_up()
	scenery.set_look(c.leaf, c.snow, c.night, c.fall, c.bare, c.haze)
	lots.set_look(c.asphalt, c.snow)
	landmarks.set_look(c.snow, c.night)
	junction.apply_condition(c)
	bridges.set_look(c.snow)
	weather.apply(c)
	tire_marks.wet = c.rain > 0.0
	tire_marks.snowy = c.snow > 0.0
	car.grip_scale = c.grip
	car.ice_grip = c.ice_grip
	car.ice = Weather.ice_patches(route) if c.ice_grip < 1.0 else PackedFloat32Array()
	streamer.set_ice(car.ice)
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
	_apply_light()  # (after the weather's had the condition: it flashes the sky's light)
	_aim_town_glow(true)
	RenderingServer.global_shader_parameter_set("lamp_glow", c.night)
	night_lamps.set_lit(c.night > 0.5)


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
	camera.crash_cam = true
	if not _testing:
		car.driver = null  # hands off the wheel; let it tumble


## The tow truck: back on the road at the nearest point, facing up the route. Costs points
## once the clock is running.
func _tow() -> void:
	if tracker.state == RunTracker.State.WRECKED:
		return
	if cops.chasing():
		cops.bust()  # calling a tow truck with a deputy on your tail: busted
		return
	_lost_time = 0.0
	run.tow()
	_spawn(clampf(car.station, 0.0, minf(route.road_end - 15.0, route.length - 10.0)))


## Put the car on the road and build everything around it right away.
func _spawn(station: float) -> void:
	if tire_marks:
		tire_marks.clear()
	streamer.warm_up(route.position_at(station))
	scenery.warm_up(route.position_at(station))
	car.place_at(station)
	props.refresh()
	livestock.refresh()
	corn.warm_up()
	if camera.car:
		camera.snap()


func _add_environment() -> void:
	sky_material = ShaderMaterial.new()
	sky_material.shader = preload("res://shaders/sky.gdshader")
	# Below the horizon the sky only shows past the edge of the terrain; it's haze (each
	# condition sets its own: apply_condition).
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Neutral fill light; sky-colored ambient turns the asphalt blue.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.82, 0.78)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Summer haze: a long view over the fields that fades out before the world ends
	# (the coarse horizon ground reaches ~4 km past the road) and hides things arriving.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.76, 0.81, 0.85)
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_sky_affect = 0.25

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = false  # (the Shadows setting turns them on: _apply_light)
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	add_child(sun)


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
	if streamer.collider_count() < 3:
		problems.append("only %d colliders around the start" % streamer.collider_count())
	for i in 90:
		await get_tree().physics_frame
	if car.grounded_wheels() != 4:
		problems.append("car has %d wheels on the ground after landing" % car.grounded_wheels())
	if absf(car.forward_speed()) > 0.5:
		problems.append("car is creeping at %.2f m/s with no input" % car.forward_speed())
	if car.health < car.stats.durability:
		problems.append("car took %.1f damage just landing" % (car.stats.durability - car.health))
	for station in [route.length * 0.5, route.finish_station]:
		streamer.warm_up(route.position_at(station))
	if streamer.loaded_tile_count() < 20 or streamer.loaded_chunk_count() < 5:
		problems.append("streaming loaded %d tiles, %d road chunks" % [
			streamer.loaded_tile_count(), streamer.loaded_chunk_count()])
	if route.buildings.size() < int(expect.min_buildings) or route.trees.size() / 5 < int(expect.min_trees):
		problems.append("only %d buildings and %d trees in the data" % [route.buildings.size(), route.trees.size() / 5])
	if expect.landmark and (route.landmarks.is_empty() or landmarks.box_count() < 8):
		problems.append("the landmark didn't build (%d landmarks, %d solid boxes)" % [route.landmarks.size(), landmarks.box_count()])
	scenery.warm_up(route.position_at(route.length * 0.5))
	if scenery.instance_count() < 100:
		problems.append("only %d buildings and trees around mid-route" % scenery.instance_count())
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
			var eye := _over_ground(shot.eye, float(shot.get("eye_up", 2.0)))
			var look := _over_ground(shot.look, float(shot.get("look_up", 0.0)))
			camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(look, Vector3.UP)
			camera.fov = float(shot.get("fov", 60.0))
		if _still:
			night_lamps.set_process(false)
			if night_lamps.lit:
				night_lamps.pick(camera.global_position)  # (from here: not wherever its timer last fell)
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


## The towns at each end of the route, lighting the haze over them at night: a glow along
## the horizon toward each in the sky (sky.gdshader), brighter the bigger and nearer the
## town, fading out as you drive into it (you're among its lights then). Aimed again only
## when the car's come GLOW_REAIM_M on (the sky's lighting is drawn again when it changes),
## and never by day.
func _aim_town_glow(force := false) -> void:
	if condition == null or car == null:
		return
	var here := car.global_position
	if not force and (condition.night <= 0.0 or here.distance_to(_glow_at) < GLOW_REAIM_M):
		return
	_glow_at = here
	var ends := [[String(route.info.get("from", "")), route.position_at(route.start_station)],
		[String(route.info.get("to", "")), route.position_at(route.road_end)]]
	for k in 2:
		var away := Vector2(ends[k][1].x - here.x, ends[k][1].z - here.z)
		var dist := maxf(away.length(), 1.0)
		var strength := condition.night * float(TOWN_GLOW.get(ends[k][0], 0.3)) \
			* clampf(2500.0 / dist, 0.5, 1.5) * clampf(dist / 600.0, 0.0, 1.0)
		sky_material.set_shader_parameter("glow_a" if k == 0 else "glow_b",
			Vector4(away.x / dist, away.y / dist, strength, 0.0))


## A point `up` meters over the ground at [x, z] (over the road's height where there's no
## ground baked).
func _over_ground(xz: Array, up: float) -> Vector3:
	var x := float(xz[0])
	var z := float(xz[1])
	var h := route.terrain.height_at(x, z)
	if is_nan(h):
		h = route.position_at(route.nearest_station(Vector3(x, 0.0, z))).y
	return Vector3(x, h + up, z)


func _screenshot(path: String) -> void:
	for i in 90:
		await get_tree().physics_frame
	for i in 4:
		await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("screenshot ", path, " -> ", error_string(err))
	get_tree().quit(0 if err == OK else 1)
