extends "res://tests/test_case.gd"
## The haul on the road (docs/BACKLOG.md A8: HaulRun): backing up to a chute, the yard hand,
## a wreck, the way on; and the farm screen's side of it (FarmMenus).

const CHUTES := Vector2(6279.0, -716.0)  ## where the rig's set up (the barn's yard, so the yard counts)
const LOW := -18.0  ## the ground's height there (well under 0: the trailer has to find it)

var _over: Array = []


## A pickup and trailer on flat ground at the barn's yard, with two chutes facing +z (out
## into the yard), on a haul of 10 head.
func _rig() -> Array:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var ground := StaticBody3D.new()
	ground.collision_layer = 1 << (Car.WORLD_LAYER - 1)
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(200.0, 1.0, 200.0)
	slab.position = Vector3(CHUTES.x, LOW - 0.5, CHUTES.y)
	ground.add_child(slab)
	root.add_child(ground)
	var car := Car.new()
	root.add_child(car)
	car.setup(CarStats.preset("pickup"), RouteData.load_from("res://data/routes/highway1"))
	var run := HaulRun.new()
	root.add_child(run)
	run.setup(car, null, [Transform3D(Basis.IDENTITY, Vector3(CHUTES.x - 4.25, LOW, CHUTES.y)),
		Transform3D(Basis.IDENTITY, Vector3(CHUTES.x + 4.25, LOW, CHUTES.y))])
	run.haul = Haul.new()
	run.head = 10
	run.active = true
	run.trailer.visible = true
	run.trailer.hook(car)
	_over = []
	run.over.connect(func(h: Haul): _over.append(h))
	return [root, car, run]


func _tick(run: HaulRun, seconds: float, step := 1.0 / 60.0) -> void:
	for i in ceili(seconds / step):
		if not run.active:
			return
		run._physics_process(step)


func test_backed_up_to_a_chute() -> void:
	var rig := _rig()
	var car: Car = rig[1]
	var run: HaulRun = rig[2]
	run.put_at_dock(1, 0.5)
	check(absf(run.trailer.global_position.y - LOW) < 0.05, "the trailer's on the ground, far under 0 (%.2f)" % run.trailer.global_position.y)
	check(run.at_chute() == 1, "its gate at chute 2's mouth, lined up")
	check(run.status()[1].begins_with("The chutes: 2 ft behind you") and run.status()[2].begins_with("Back the trailer up"),
		"the HUD says how far, to the foot: %s" % run.status()[1].get_slice("\n", 0))
	run.put_at_dock(1, 3.0)
	check(run.at_chute() == -1, "3 m out: not yet")
	run.put_at_dock(0, 0.5)
	var out := Vector3(sin(deg_to_rad(40.0)), 0.0, cos(deg_to_rad(40.0)))
	car.place_on(car.global_position, out)
	run.trailer.lay_out()
	check(run.at_chute() == -1, "in at an angle: not lined up")
	run.put_at_dock(0, 0.5)
	car.linear_velocity = Vector3(0.0, 0.0, -1.0)
	_tick(run, 2.0)
	check(_over.is_empty(), "still rolling: they're not off yet")
	car.linear_velocity = Vector3.ZERO
	_tick(run, HaulRun.DOCK_HOLD * 0.5)
	check(_over.is_empty(), "stopped there, but not for long enough")
	_tick(run, HaulRun.DOCK_HOLD)
	check(_over.size() == 1 and run.docked == 0 and not run.active and not _over[0].wrecked, "held there: unloaded at chute 1")
	check(not run.trailer.visible and run.trailer.car == null, "the trailer's put away")
	(rig[0] as Node).free()


func test_the_yard_hand_backs_it_in() -> void:
	var rig := _rig()
	var car: Car = rig[1]
	var run: HaulRun = rig[2]
	run.put_at_dock(0, 12.0)
	car.linear_velocity = Vector3(0.3, 0.0, 0.0)  # (fiddling about)
	_tick(run, HaulRun.YARD_HAND - 5.0, 0.5)
	check(_over.is_empty() and run.next == HaulRun.WAYPOINTS.size() - 1, "in the yard a while, still at it")
	_tick(run, 10.0, 0.5)
	check(_over.size() == 1 and run.docked == -2, "long enough: the yard hand backs it in")
	(rig[0] as Node).free()


func test_a_wreck_ends_it() -> void:
	var rig := _rig()
	var run: HaulRun = rig[2]
	run.wrecked()
	check(run.haul.wrecked and run.status()[2].begins_with("WRECKED"), "wrecked: the trucker's coming")
	_tick(run, HaulRun.WRECK_HOLD - 0.5)
	check(_over.is_empty(), "a moment to see it")
	_tick(run, 1.0)
	check(_over.size() == 1 and _over[0].wrecked and run.docked == -1, "then over, as a wreck")
	(rig[0] as Node).free()


func test_the_way_on() -> void:
	var rig := _rig()
	var car: Car = rig[1]
	var run: HaulRun = rig[2]
	run.next = 0
	var way: Vector2 = HaulRun.WAYPOINTS[0][0]
	car.place_on(Vector3(way.x + 100.0, 0.0, way.y), Vector3.LEFT)  # (east of it, pointed west at it)
	check(run.status()[1].begins_with("The 4-way stop: 350 ft ahead"), "on to the 4-way: %s" % run.status()[1].get_slice("\n", 0))
	car.place_on(Vector3(way.x + 100.0, 0.0, way.y), Vector3.RIGHT)
	check(run.status()[1].get_slice("\n", 0).ends_with("behind you"), "pointed away: behind you")
	car.place_on(Vector3(way.x + 10.0, 0.0, way.y), Vector3.LEFT)
	_tick(run, 0.1)
	check(run.next == 1 and run.status()[1].begins_with("9th St:"), "past it: on to 9th St")
	check(run.tow_spot().distance_to(Vector3(way.x, 0.0, way.y)) < 0.01, "the tow truck leaves it at the 4-way")
	car.boost.fill(1.0)
	_tick(run, 0.1)
	check(car.boost.meter == 0.0, "no boost with cattle on")
	(rig[0] as Node).free()


func test_hauling_from_the_farm_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	var fg := menus.farm_game
	fg.open_farm()
	var farm := fg.farm
	farm.pens[0].sell = "sorted"
	fg._refresh_sell()
	var sell := fg.sell_menu
	var line := QaMenus._line(sell, "haul")
	check(sell.items[line].value == "The trucker" and not farm.haul_own, "how they get there: the trucker, to start with")
	fg._on_sell("haul", 1)
	check(farm.haul_own and sell.items[line].value == "Your pickup and trailer" and sell.items[line].text == "How they get there (one load: 16 head)",
		"▶: your pickup and trailer, one load (%s)" % sell.items[line].text)
	fg._close_sell()
	var week := fg.farm_menu
	check(week.items[QaMenus._line(week, "sale")].text.ends_with("(hauling them yourself)"), "the farm's week says so")
	var asked: Array = []
	menus.haul.connect(func(f: Farm): asked.append(f))
	week.open(QaMenus._line(week, "sale"))
	week.accept()
	check(asked == [farm] and not fg.barn.visible, "Go to the sale: off on the haul (main's)")
	var haul := Haul.new()
	fg.hauled(farm, haul)
	check(fg.barn.visible and fg.barn.farm == farm and farm.haul_stress == 0.0 and String(farm.notes[0]).begins_with("You hauled 16 head"),
		"back from it: the ring, with them as the haul left them")
	fg._on_sell("haul", 1)
	check(farm.haul_own and sell._subtitle.text == "The sale's under way: too late to change what's in it.", "no changing it now")
	menus.free()
