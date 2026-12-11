class_name QaHaul
extends Node
## A scripted walk through the haul (docs/BACKLOG.md A8), the way a player would go:
##   HighwayOne --headless --fixed-fps 60 -- --qa-haul --route=highway22_east
## A farm's cattle on the trailer at its lane on Highway 22 → a stretch of the highway on
## autopilot (the trailer follows, the cattle ride easy) → the tow truck (back where the haul
## was going) → the sale barn's yard → backed up to a chute and held → into the ring with
## them, hauled → a wreck (the trucker brings them in) → the pause menu's Let the trucker take
## them → Start the haul over → Back to your farm. Checks each does what it should; prints a
## report and exits 0/1.

const DRIVE_SECONDS := 25.0  ## the stretch of highway on autopilot

var main: Node
var _steps: Array[Callable] = []
var _wait := 0.0
var _problems: Array[String] = []
var _log: Array[String] = []
var _farm: Farm
var _head := 0  ## on the trailer
var _from := Vector3.ZERO  ## where the drive started
var _worst_swing := 0.0  ## the trailer's widest angle to the pickup on the drive (°)
var _worst_gap := 0.0  ## the hitch's furthest from its place on the drive (m)
var _top_speed := 0.0
var _driving := false
var _autopilot := Autopilot.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_autopilot.target_speed = 40.0 / Hud.MPH
	_autopilot.traffic = main.traffic
	_autopilot.deer = main.deer
	var haul: HaulRun = main.haul_run
	_steps = [
		func():
			_farm = main.menus.farm_game.farm
			_expect(haul.active and main.car.stats.id == "pickup" and haul.trailer.visible and haul.trailer.car == main.car,
				"the haul's on: the pickup, the stock trailer hooked on")
			_head = haul.head
			_expect(haul.head > 0 and haul.trailer._cattle.get_child_count() > 0, "%d head on the trailer, and in sight" % haul.head)
			_expect(main.hud.visible and not main.cops.enabled and not main.tracker.counts() and not main.menus.any_open(),
				"the HUD's up, the menus down, no speed traps, nothing scored or saved")
			_expect(main.condition.id == main.haul_condition(_farm.day), "the season's weather (%s, day %d)" % [main.condition.id, _farm.day])
			_hold(2.0),
		func():
			var at := Vector2(main.car.global_position.x, main.car.global_position.z)
			_expect(at.distance_to(HaulRun.FARM) < 30.0 and -main.car.global_transform.basis.z.x > 0.9,
				"at the farm's lane, pointed east to town (%.0f m off)" % at.distance_to(HaulRun.FARM))
			_expect(main.car.grounded_wheels() == 4 and _trailer_on_ground(), "the pickup and the trailer are on the ground (%d wheels, trailer %s)"
				% [main.car.grounded_wheels(), _trailer_height()])
			_expect(main.hud._trip.text.begins_with("HAULING %d HEAD" % haul.head) and main.hud._cattle.text.begins_with("The cattle:")
				and not main.hud._score.visible, "the HUD says where to and how they're riding, no score")
			# The drive: the route's own way (the autopilot's), in its lane.
			var s: float = main.route.nearest_station(main.car.global_position)
			main.car.place_at(s)
			haul.trailer.lay_out()
			_from = main.car.global_position
			main.car.driver = _autopilot
			_driving = true
			_hold(DRIVE_SECONDS),
		func():
			_driving = false
			main.car.driver = null
			var gone: float = main.car.global_position.distance_to(_from)
			_expect(gone > 250.0 and _top_speed > 30.0 / Hud.MPH, "%.0f m of highway, up to %.0f mph" % [gone, _top_speed * Hud.MPH])
			_expect(_worst_gap < 0.3 and _worst_swing < 25.0, "the trailer followed on the ball (%.2f m out of place at most, swung %.0f° at most)"
				% [_worst_gap, _worst_swing])
			_expect(haul.haul.stress < 0.1 and haul.haul.knocks == 0 and not haul.trailer.blocked,
				"an easy ride for them (stress %.3f, %d knocks)" % [haul.haul.stress, haul.haul.knocks])
			_expect(main.tracker.running() and haul.active, "still under way (no finish line on a haul)")
			# The tow truck, from 9th St on the way to the barn: back at 9th St, pointed up it.
			haul.next = 2
			main._tow()
			_hold(2.0),
		func():
			var at := Vector2(main.car.global_position.x, main.car.global_position.z)
			var ninth: Vector2 = HaulRun.WAYPOINTS[1][0]
			var barn: Vector2 = HaulRun.WAYPOINTS[2][0]
			var heading := Vector2(-main.car.global_transform.basis.z.x, -main.car.global_transform.basis.z.z).normalized()
			_expect(at.distance_to(ninth) < 15.0 and heading.dot((barn - at).normalized()) > 0.95 and main.car.grounded_wheels() == 4
				and _trailer_on_ground(), "the tow truck left it at 9th St, on the ground, pointed up it to the barn")
			_expect(haul.next == 2 and main.hud._trip.text.contains("The sale barn:"), "on to the sale barn: \"%s\"" % main.hud._trip.text.get_slice("\n", 1))
			# Into the yard (the tow truck from the chutes' leg).
			haul.next = 3
			main._tow()
			_hold(1.0),
		func():
			_expect(haul.next == 3 and main.hud._message.text.begins_with("Back the trailer up"), "in the yard: \"%s\"" % main.hud._message.text)
			_expect(haul.docks.size() == 2, "the barn has its two chutes")
			# Backed up to the first chute, its gate at the mouth, and held there.
			var d: Transform3D = haul.docks[0]
			main.world.warm_up(d.origin)
			haul.put_at_dock(0, 0.6)
			_hold(4.0),
		func():
			var ring: SaleRingScreen = main.menus.farm_game.barn
			_expect(not haul.active and haul.docked == 0, "unloaded at chute 1")
			_expect(ring.visible and ring.farm == _farm, "into the sale ring with them")
			var lots := ring.sale.lots.filter(func(l: Lot): return l.mine())
			var hauled := 0
			var trucked := 0
			for l: Lot in lots:
				if l.hauled:
					hauled += l.head
				else:
					trucked += l.head
			_expect(_farm.haul_stress >= 0.0 and not _farm.haul_trucked and hauled == _head,
				"the %d head off the trailer are in as hauled (no trucking to pay), the other %d by the trucker" % [hauled, trucked])
			_expect(String(_farm.notes[0]).begins_with("You hauled"), "the farm's news: \"%s\"" % _farm.notes[0])
			_expect(not main.hud.visible and main.car.driver == null and main.tracker.start_station == main.route.start_station
				and main.menus.driving.pause.items[_line("restart")].text == "Restart the run", "the driving game's put back as it was")
			# A wreck on the way.
			main.haul_demo()
			_farm = main.menus.farm_game.farm
			_hold(1.0),
		func():
			_expect(haul.active and not main.menus.any_open(), "a new haul's on")
			main.run.wreck("Rolled it")
			_hold(HaulRun.WRECK_HOLD + 1.0),
		func():
			_expect(not haul.active and main.menus.farm_game.barn.visible and _farm.haul_trucked
				and String(_farm.notes[0]).begins_with("Your haul ended in a wreck"),
				"a wreck: the trucker brings them to the ring, shook up")
			main.haul_demo()
			_farm = main.menus.farm_game.farm
			_hold(1.0),
		func():
			main.toggle_pause()
			var pause: Menu = main.menus.driving.pause
			_expect(pause.visible and pause.items[_line("garage")].text == "Let the trucker take them"
				and pause.items[_line("title")].text == "Back to your farm", "the pause menu's for the haul")
			main.menus.driving._on_pause("garage"),
		func():
			_expect(not haul.active and not get_tree().paused and main.menus.farm_game.barn.visible and _farm.haul_stress < 0.0,
				"Let the trucker take them: into the ring, trucked")
			main.haul_demo()
			_farm = main.menus.farm_game.farm
			main.car.driver = _autopilot
			_hold(3.0),
		func():
			main.toggle_pause()
			main.menus.driving._on_pause("restart")
			_hold(1.0),
		func():
			var at := Vector2(main.car.global_position.x, main.car.global_position.z)
			_expect(haul.active and not get_tree().paused and at.distance_to(HaulRun.FARM) < 30.0 and main.car.driver == main._driver,
				"Start the haul over: back at the farm's lane")
			main.toggle_pause()
			main.menus.driving._on_pause("title")
			_hold(0.5),
		func():
			var week: Menu = main.menus.farm_game.farm_menu
			_expect(not haul.active and week.visible and week.selected_id() == "sale"
				and week.items[QaMenus._line(week, "sale")].text.ends_with("(hauling them yourself)"),
				"Back to your farm: its week, on Go to the sale (hauling them yourself)")
			_finish(),
	]


func _physics_process(_delta: float) -> void:
	if not _driving:
		return
	var haul: HaulRun = main.haul_run
	_top_speed = maxf(_top_speed, main.car.forward_speed())
	var ball: Vector3 = main.car.global_transform * haul.trailer.hitch
	var axle: Vector3 = haul.trailer.global_position
	_worst_gap = maxf(_worst_gap, absf(Vector2(ball.x - axle.x, ball.z - axle.z).length() - StockTrailer.REACH))
	_worst_swing = maxf(_worst_swing, rad_to_deg(absf(haul.trailer.hitch_angle)))


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		return
	if _steps.is_empty():
		return
	var step: Callable = _steps.pop_front()
	step.call()
	_wait = maxf(_wait, 0.25)


## The trailer's axle on the ground under it (within a hand's breadth), found from well above.
func _trailer_on_ground() -> bool:
	return absf(_trailer_height()) < 0.15


## How high the trailer's axle is over the ground under it (from well above; INF: none found).
func _trailer_height() -> float:
	var t: StockTrailer = main.haul_run.trailer
	var p := t.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 30.0, p + Vector3.DOWN * 30.0, 1 << (Car.WORLD_LAYER - 1))
	q.exclude = [main.car.get_rid()]
	var hit := t.get_world_3d().direct_space_state.intersect_ray(q)
	return INF if hit.is_empty() else p.y - float(hit.position.y)


func _line(id: String) -> int:
	return QaMenus._line(main.menus.driving.pause, id)


func _hold(seconds: float) -> void:
	_wait = seconds


func _expect(ok: bool, what: String) -> void:
	_log.append(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_problems.append(what)


func _finish() -> void:
	print("QA haul:")
	for line in _log:
		print(line)
	if _problems.is_empty():
		print("QA OK")
		get_tree().quit(0)
	else:
		print("QA FAIL: %d problems" % _problems.size())
		get_tree().quit(1)
