extends "res://tests/test_case.gd"
## The ring in 3D (SaleRing): a lot walks in through the gate, mills about in the ring, and
## goes out the other gate once it's sold; the board; your seat.


func _ring() -> SaleRing:
	var ring := SaleRing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	return ring


func _lot(head: int, weight: float, breed := "Hereford", kind := CattleMarket.FEEDER) -> Lot:
	var lot := Lot.new()
	lot.head = head
	lot.weight = weight
	lot.breed = breed
	lot.kind = kind
	return lot


func _run(ring: SaleRing, seconds: float) -> void:
	for i in int(seconds * 10.0):
		ring.step(0.1)


func test_a_lot_walks_in_and_out() -> void:
	var ring := _ring()
	ring.bring_in(_lot(6, 550.0))
	check(ring.cattle.size() == 6 and ring.in_ring() == 0, "6 head, waiting behind the gate")
	_run(ring, 1.0)
	check(ring.open_in > 0.5, "the gate opens for them")
	_run(ring, 25.0)
	check(ring.in_ring() == 6, "and they all walk in (%d)" % ring.in_ring())
	check(ring.open_in == 0.0, "and it shuts behind them")
	var least := INF
	for i in ring.cattle.size():
		for j in range(i + 1, ring.cattle.size()):
			least = minf(least, ring.cattle[i].node.position.distance_to(ring.cattle[j].node.position))
	check(least > 0.9, "never standing in each other (closest %.2f m)" % least)
	for b: SaleRing.Beast in ring.cattle:
		var p := b.node.position
		check(not ring.BLOCK.has_point(Vector2(p.x, p.z)), "nor in the block")
		for r: Vector3 in SaleRing.RINGMEN:
			check(r.distance_to(p) > 1.0, "nor in the ringmen")
	var moved := ring.cattle.map(func(b): return b.node.position)
	_run(ring, 12.0)
	check(range(ring.cattle.size()).any(func(i): return ring.cattle[i].node.position.distance_to(moved[i]) > 0.5), "they mill about")
	ring.send_out()
	_run(ring, 3.0)
	check(ring.open_out > 0.5, "sold: the gate out opens")
	_run(ring, 25.0)
	check(ring.cattle.is_empty() and ring.open_out == 0.0, "and they're gone, the gate shut")
	ring.free()


func test_how_many_and_how_big() -> void:
	var ring := _ring()
	ring.bring_in(_lot(40, 450.0))
	check(ring.cattle.size() == SaleRing.SHOWN, "a big lot: as many as there's room for (%d)" % ring.cattle.size())
	var calf := ring.cattle[0].size
	ring.bring_in(_lot(20, 1450.0, "Angus", CattleMarket.FAT))
	check(ring.cattle.size() == SaleRing.SHOWN_BIG, "the next lot: the last one's that hadn't got in yet are dropped, fewer big ones")
	var fat := ring.cattle[0].size
	check(calf < 0.8 and fat > 1.0, "a 450# calf is smaller than a 1,450# fat steer (%.2f, %.2f)" % [calf, fat])
	ring.bring_in(_lot(1, 1900.0, "Angus", CattleMarket.BULL))
	check(ring.cattle.size() == 1 and ring.cattle[0].size > fat, "a bull comes in alone, bigger still")
	ring.free()


func test_the_breeds() -> void:
	for breed: String in Lot.BREEDS + ["Holstein"]:
		check(SaleRing.COLORS.has(breed), "%s cattle have their colors" % breed)
	check(SaleRing._cow("Hereford") == SaleRing._cow("Hereford") and SaleRing._cow("Hereford") != SaleRing._cow("Angus"),
		"one mesh a breed")


func test_the_room() -> void:
	var ring := _ring()
	check(ring.camera.current and ring.camera.position.z > SaleRing.HALF.y and ring.camera.position.y > 1.5,
		"you sit in the seats, looking over the fence")
	var forward := -ring.camera.global_transform.basis.z
	check(forward.z < -0.8 and forward.y < 0.0, "looking at the ring and down a little")
	var block := Vector3(SaleRing.BLOCK.get_center().x, 1.5, SaleRing.BLOCK.get_center().y)
	check(ring.camera.is_position_in_frustum(block) and ring.camera.is_position_in_frustum(ring.board.global_position),
		"the block and the board in view")
	check(ring.board.text == "", "the board's blank till a lot comes in")
	ring.free()


func test_the_ringmen_take_bids() -> void:
	var ring := _ring()
	var you := Bidder.new()
	you.you = true
	check(ring.seat(you) == ring.camera.position, "you sit in your seat")
	var regulars := Regular.cast()
	check(ring.seat(regulars[0]) == SaleRing.SEATS[14], "Merle on the back row")
	var online: Regular = regulars.filter(func(r): return r.style == Regular.Style.ONLINE)[0]
	check(ring.seat(online).z < -SaleRing.HALF.y + 0.5, "the online bids from the block")
	var crowd := Bidder.new()
	for n in [101, 233, 399]:
		crowd.number = n
		var at := ring.seat(crowd)
		check(at.z > SaleRing.HALF.y and absf(at.x) < SaleRing.HALF.x, "the crowd in the seats (%s)" % at)
	ring.yep(ring.seat(you))
	_run(ring, 0.5)
	var man: Node3D = ring._ringmen[ring.pointing]
	var to := ring.camera.position - man.position
	var facing := -man.global_transform.basis.z
	check(ring.shout.visible and ring.shout.text == "YEP!", "a ringman yells \"YEP!\"")
	check(Vector2(facing.x, facing.z).normalized().dot(Vector2(to.x, to.z).normalized()) > 0.95, "turned to you")
	var shoulder: Node3D = man.get_node("Shoulder")
	check(shoulder.rotation.x > 1.4, "pointing at you (%.2f)" % shoulder.rotation.x)
	_run(ring, 2.0)
	check(ring.pointing == -1 and not ring.shout.visible and shoulder.rotation.x < 0.2, "then he's done")
	ring.yep(SaleRing.SEATS[14])
	check(ring.RINGMEN[ring.pointing].distance_to(SaleRing.SEATS[14]) <= ring.RINGMEN[1 - ring.pointing].distance_to(SaleRing.SEATS[14]),
		"the nearer ringman takes it")
	ring.free()


func test_behind_the_ring_screen() -> void:
	var screen := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	screen.setup(12)
	screen.open()
	check(screen.ring.cattle.size() > 0 and screen.ring.board.text.begins_with("HEAD %d" % screen.auction.lot.head), "the lot in the ring, on the board")
	var t := 0.0
	while not screen.auction.over() and t < 60.0:
		screen._process(0.1)
		t += 0.1
	check(screen.ring.cattle.all(func(b): return b.leaving), "sold: they head out")
	screen._took = null
	screen.skip_ahead()
	var yelled := false
	var ticker := false
	t = 0.0
	while not screen.auction.over() and t < 60.0:
		if screen.auction.state == Auction.State.BIDDING and screen.auction.high != screen.you:
			screen.bid()
		screen._process(0.05)
		yelled = yelled or screen.ring.pointing >= 0
		ticker = ticker or screen._ticker.text != ""
		t += 0.05
	check(yelled and ticker, "a lot on your order: the chant's on the ticker, and the ringmen yell")
	check(screen.get_viewport().disable_3d and screen._viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"open: the ring's drawn, not the world behind it")
	screen.close()
	check(screen._viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and not screen.get_viewport().disable_3d,
		"closed: the world, not the ring")
	screen.open()
	screen.visible = false
	check(not screen.get_viewport().disable_3d, "however it's hidden")
	screen.free()
