extends "res://tests/test_case.gd"
## Your farm in 3D (FarmYard, FarmView) and the farm game's own start screen: the Casey's hub
## picks the game, the farm's start screen and its week are over the farm, dressed for the
## week (the season, your cattle where they are, the hay), the camera on each line's thing.


func _menus() -> Menus:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	return menus


## Whether the yard's ground and buildings have `color` anywhere on them (as near as a mesh keeps it).
func _has(yard: FarmYard, color: Color) -> bool:
	var colors: PackedColorArray = yard._land.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for c in colors:
		if absf(c.r - color.r) + absf(c.g - color.g) + absf(c.b - color.b) < 0.01:
			return true
	return false


func test_dressed_for_the_week() -> void:
	var farm := Farm.start("2027-07-08", CattleMarket.new(), 7)
	var yard := FarmYard.new()
	yard.dress(farm)
	check(yard.month == 7 and FarmYard.season_of(7) == "summer", "July's")
	check(yard.cattle.size() == FarmYard.SHOWN_PEN and yard.bales == Hay.count(farm.bales()), "pen 1's calves (%d of %d), the hay (%d bales)"
		% [yard.cattle.size(), farm.head(), yard.bales])
	var pen1 := FarmYard.area(0)
	check(yard.cattle.all(func(c: Dictionary): return pen1.grow(1.6).has_point(Vector2((c.node as Node3D).position.x, (c.node as Node3D).position.z))),
		"all of them in pen 1")
	var first: Node3D = yard.cattle[0].node
	yard.dress(farm)
	check(yard.cattle[0].node == first, "the same week: left as they are")
	var out: Array[Bovine] = []
	for i in 10:
		out.append(farm.pens[0].cattle.pop_back())
	farm.pens[Farm.PENS].cattle.append_array(out)
	yard.dress(farm)
	var grass := FarmYard.area(Farm.PENS)
	var on_grass := yard.cattle.filter(func(c: Dictionary): return grass.has_point(Vector2((c.node as Node3D).position.x, (c.node as Node3D).position.z)))
	check(yard.cattle.size() == FarmYard.SHOWN_PEN + 10 and on_grass.size() == 10, "ten moved out to the north pasture: there they are")
	for i in 600:
		yard._mill(0.1)
	check(yard.cattle.all(func(c: Dictionary): return (c.area as Rect2).grow(1.6).has_point(Vector2((c.node as Node3D).position.x, (c.node as Node3D).position.z))),
		"a minute's milling about: they stay where they're kept")
	check(yard.cattle.any(func(c: Dictionary): return c.wait == INF), "some at the bunk, eating")
	yard.free()


func test_the_seasons() -> void:
	var yard := FarmYard.new()
	var farm := Farm.start("2027-01-07", CattleMarket.new(), 7)
	yard.dress(farm)
	check(_has(yard, FarmYard.SNOW) and yard._crop("corn", 1)[2] == 0.0, "January: snow on the ground and the roofs, the corn long picked")
	farm.set_date("2027-07-08")
	yard.dress(farm)
	check(not _has(yard, FarmYard.SNOW) and yard._crop("corn", 1)[2] > 2.0 and yard._crop("beans", 1)[2] == 0.0,
		"July: green, the corn standing")
	check(yard.sun.rotation_degrees.x < -40.0, "the summer sun high")
	farm.set_date("2027-10-07")
	yard.dress(farm)
	check(yard._crop("corn", 3)[2] > 2.0 and yard._crop("corn", 1)[2] == 0.0, "October: some of it picked, some not yet")
	check([12, 1, 2].all(func(m: int): return FarmYard.season_of(m) == "winter") and FarmYard.season_of(4) == "spring"
		and FarmYard.season_of(10) == "fall", "the seasons by the month")
	yard.free()


func test_the_camera() -> void:
	var yard := FarmYard.new()
	for id: String in FarmYard.LINES:
		check(FarmYard.POSES.has(FarmYard.LINES[id]), "%s: a place to look (%s)" % [id, FarmYard.LINES[id]])
	yard.frame("hay", true)
	check(yard._to == FarmYard.POSES.hay and yard.camera.position.distance_to(FarmYard.POSES.hay[0]) < 1.0, "Hay: the stack, straight there")
	var straight := yard.camera.transform.basis.z
	yard.panel = 0.6
	yard.frame("hay", true)
	check(yard.camera.transform.basis.z.angle_to(straight) > 0.2, "turned so the stack's right of a menu on the left")
	yard.frame("nothing")
	check(yard._to == FarmYard.POSES.wide, "anything else: all of it")
	yard.free()


func test_the_start_screen() -> void:
	var menus := _menus()
	menus.hub.open(Menus._line(menus.hub, "farm"))
	menus.hub.accept()
	var yard := menus.farm_game.farm_view.yard
	check(menus.farm_game.farm_title.visible and not menus.hub.visible and menus.farm_game.farm_title.items[0].text == "Start your farm"
		and menus.farm_game.farm_title._subtitle.text == FarmMenus.FARM_SUBTITLE, "Your farm: its own start screen, no farm yet")
	check(menus.farm_game.farm_view.visible and menus.get_viewport().disable_3d and yard._to == FarmYard.POSES.wide, "over the farm, all of it in view")
	check(menus.farm_game.farm == null and yard.cattle.size() == FarmYard.SHOWN_PEN and yard.bales == Hay.count(menus.farm_game._yard_farm().bales())
		and yard.bales > 20, "the calves and the hay you'd start with (%d bales)" % yard.bales)
	menus.farm_game.farm_title.move(1)
	check(yard._to == FarmYard.POSES.trailer, "Sale day: the pickup and the trailer")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "records"))
	menus.farm_game.farm_title.accept()
	check(menus.records.visible and menus.farm_game.farm_view.visible, "Records, over the farm")
	menus.records.back()
	check(menus.farm_game.farm_title.visible and menus.farm_game.farm_title.selected_id() == "records", "and back")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "settings"))
	menus.farm_game.farm_title.accept()
	check(menus.settings.visible and menus.farm_game.farm_view.visible, "Settings, over the farm")
	menus.settings.back()
	menus.farm_game.farm_title.open(0)
	menus.farm_game.farm_title.accept()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm_menu.side == "left" and menus.farm_game.farm != null and menus.farm_game.farm_view.visible, "Start your farm: its week, beside the farm")
	check(yard._to == FarmYard.POSES.pens, "on Feed and care: the pens")
	for pair: Array in [["move", "pasture"], ["hay", "hay"], ["sell", "trailer"], ["bank", "house"], ["week", "wide"]]:
		menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, pair[0]))
		check(yard._to == FarmYard.POSES[pair[1]], "%s: the %s" % pair)
	for pair: Array in [["rations", menus.farm_game.rations_menu, "pens"], ["hay", menus.farm_game.hay_menu, "hay"], ["bank", menus.farm_game.bank_menu, "house"]]:
		menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, pair[0]))
		menus.farm_game.farm_menu.accept()
		check((pair[1] as Menu).visible and menus.farm_game.farm_view.visible and yard._to == FarmYard.POSES[pair[2]], "%s's screen: the %s" % [pair[0], pair[2]])
		(pair[1] as Menu).back()
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "week"))
	menus.farm_game.farm_menu.accept()
	menus.farm_game._process(0.0)
	check(yard.month == int(menus.farm_game.farm.date.substr(5, 2)) and yard._cattle_key.begins_with(menus.farm_game.farm.date), "a week on: dressed for it")
	menus.farm_game.farm_menu.back()
	check(menus.farm_game.farm_title.visible and menus.farm_game.farm_title.items[0].text == "Continue"
		and menus.farm_game.farm_title._subtitle.text.begins_with(Challenge.describe_date(menus.farm_game.farm.date)), "back: Continue, the farm's week on the start screen")
	menus.farm_game.farm_title.back()
	check(menus.hub.visible and menus.hub.selected_id() == "farm" and not menus.farm_game.farm_view.visible and not menus.get_viewport().disable_3d,
		"Esc: back to Kalona, the farm put away")
	menus.free()

