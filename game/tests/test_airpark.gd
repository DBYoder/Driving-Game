extends "res://tests/test_case.gd"
## The Kalona airpark (Highway 22's landmarks, scripts/world/airpark.gd): a grass strip running
## north and south, clear of the lidar's trees and buildings, on ground flat enough to land on,
## the plane's start at its north end facing down it, and the hangar built solid by that end.

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _park() -> Dictionary:
	for l: Dictionary in hw22.landmarks:
		if l.id == "airpark":
			return l
	return {}


func _ends(l: Dictionary) -> Array[Vector2]:
	return [Vector2(float(l.strip[0]), float(l.strip[1])), Vector2(float(l.strip[2]), float(l.strip[3]))]


func test_a_strip_north_and_south() -> void:
	var l := _park()
	check(not l.is_empty(), "the airpark is in Highway 22's data")
	if l.is_empty():
		return
	var ends := _ends(l)
	var length := ends[0].distance_to(ends[1])
	check(length > 450.0 and length < 700.0, "a strip %.0f m long" % length)
	check(absf((ends[1] - ends[0]).normalized().y) > 0.99 and ends[0].y < ends[1].y, "running south from its start (north) end")
	check(float(l.width) >= 20.0, "%.0f m wide" % float(l.width))
	var map_north := ends[0].y
	while not is_nan(hw22.terrain.height_at(ends[0].x, map_north - 10.0)):
		map_north -= 10.0
	check(ends[0].y - map_north > 250.0, "with room north of it to climb out on the map (%.0f m)" % (ends[0].y - map_north))


func test_clear_and_flat() -> void:
	var l := _park()
	if l.is_empty():
		return
	var ends := _ends(l)
	var half := float(l.width) / 2.0 + 5.0
	var on_strip := func(x: float, z: float) -> bool:
		var q := Geometry2D.get_closest_point_to_segment(Vector2(x, z), ends[0], ends[1])
		return q.distance_to(Vector2(x, z)) < half
	for b: Dictionary in hw22.buildings:
		check(not on_strip.call(b.x, b.z), "a lidar %s at %.0f, %.0f on the strip" % [b.kind, b.x, b.z])
	for i in hw22.trees.size() / 5:
		check(not on_strip.call(hw22.trees[i * 5], hw22.trees[i * 5 + 1]),
			"a lidar tree at %.0f, %.0f on the strip" % [hw22.trees[i * 5], hw22.trees[i * 5 + 1]])
	var steepest := 0.0
	var dir := (ends[1] - ends[0]).normalized()
	var prev := NAN
	for i in int(ends[0].distance_to(ends[1]) / 20.0) + 1:
		var p := ends[0] + dir * i * 20.0
		var h := hw22.terrain.height_at(p.x, p.y)
		check(not is_nan(h), "the ground's on the map at %.0f, %.0f" % [p.x, p.y])
		if not is_nan(prev):
			steepest = maxf(steepest, absf(h - prev) / 20.0)
		prev = h
	check(steepest < 0.05, "the ground along it is gentle (%.1f%% at the steepest)" % (steepest * 100.0))


func test_built_with_a_start_and_a_hangar() -> void:
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var park := landmarks.airpark
	check(not park.is_empty(), "the landmarks have the airpark")
	if park.is_empty():
		landmarks.free()
		return
	var a: Vector3 = park.a
	var b: Vector3 = park.b
	var start: Transform3D = park.start
	var down := (b - a).normalized()
	check(start.origin.distance_to(a) < 20.0, "the plane starts by the strip's start end (%.0f m in)" % start.origin.distance_to(a))
	check((-start.basis.z).dot(down) > 0.99, "facing down the strip")
	check(absf(a.y - hw22.terrain.height_at(a.x, a.z)) < 0.01, "the ends on the ground")
	var hangar: Rect2 = park.hangar
	var center := Vector3(hangar.get_center().x, 0.0, hangar.get_center().y)
	check(not landmarks.building_boxes(center, 20.0).is_empty(), "the hangar's built solid")
	check(hangar.position.x > a.x + float(park.half_width) and hangar.get_center().distance_to(Vector2(a.x, a.z)) < 120.0,
		"beside the strip by its start end")
	landmarks.free()
