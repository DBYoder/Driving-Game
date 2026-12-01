class_name Roadside
extends Node3D
## Street-name signs at the real crossroads and green mile markers (the start and finish
## intersections have their own: Intersections). From the map data (tools/bake_places.py): the names of the creeks at their
## bridges, the county line and the city limits with their populations. And the usual:
## 55 mph once out of Kalona, route markers (NORTH over IOWA 1, WEST over IOWA 22), the
## first one right out of the 4-way stop with the miles to go on a sign past it.

const SIGN_GREEN := Color(0.05, 0.40, 0.18)
const POST_GRAY := Color(0.55, 0.55, 0.57)
const SIGN_RANGE := 1100.0  ## signs further than this are a pixel or two in the haze: not drawn
const WHITE := Color(0.95, 0.95, 0.93)
const BLACK := Color(0.08, 0.08, 0.08)
const POST := 0.08  ## a sign post's side
const FACE := 0.04  ## a sign face's depth: the post stands flush behind it, not through it
const LAYER := 0.01  ## a border or inset on a face: this deep, its front a little proud of the face
const TWO_POSTS_OVER := 1.6  ## a sign wider than this is on two posts
const SPEED_LIMIT_EVERY := 4.0 * RouteData.MILE_M  ## a 55 sign about this often...
const CLEAR_OF_CROSSROADS := 120.0  ## ...but not crowding a crossroad's own signs
const OFF_PAVEMENT := 1.4  ## a sign's post stands at least this far from any street's or driveway's surface
const SIGNS_APART := 3.0  ## and this far from the next sign (the pushing past the 4-way's pavement put some in one place)
const SEARCH_STEP := 4.0  ## m along the road, each way, a sign looks for room

var route: RouteData
var streets: Streets
var _standing: Array[Vector3] = []  ## where the signs stand


func setup(r: RouteData, street_lookup: Streets = null) -> void:
	route = r
	streets = street_lookup if street_lookup != null else Streets.new(r)
	var green := _material(SIGN_GREEN, true)
	var gray := _material(POST_GRAY)

	for c in route.crossroads:
		if c.kind == "ramp" or Intersections.at_line(route, c) or route.in_junction(c.station):
			continue
		var text: String = c.name
		if c.route != "":
			text = "%s\n%s" % [c.route, c.name]
		_add_sign(c.station - 12.0, 8.5, text, green, gray)

	var mile := 1
	while route.start_station + mile * RouteData.MILE_M < route.finish_station:
		_add_marker(route.start_station + mile * RouteData.MILE_M, mile, green, gray)
		mile += 1


	var white := _material(WHITE, true)
	# Out of the 4-way stop in Kalona: which highway and which way (WEST over IOWA 22), and
	# how far to the end of it.
	var middle := route.start_station + float(route.info.start_stop_line)
	_add_route_marker(middle + 45.0, white, gray)
	var miles := (route.finish_station - (middle + 150.0)) / RouteData.MILE_M
	_add_sign(middle + 150.0, 8.5, "%s  %d" % [String(route.info.to).to_upper(), roundi(miles)], green, gray)
	for c: Dictionary in route.places.creeks:
		_add_sign(_bridge_start(c.station) - 20.0, 7.6, String(c.name).to_upper(), green, gray)
	for c: Dictionary in route.places.counties:
		_add_sign(c.station, 8.5, "%s\nCOUNTY" % String(c.entering).to_upper(), green, gray)
	var leave_town := route.start_station
	for c: Dictionary in route.places.cities:
		if c.entering:
			_add_sign(c.station, 8.5, "%s\nPOP %s" % [String(c.name).to_upper(), _thousands(int(c.population))], green, gray)
		elif c.station > route.start_station and c.station < route.start_station + 1.5 * RouteData.MILE_M:
			leave_town = c.station
	var s := leave_town + 150.0
	while s < route.finish_station - RouteData.MILE_M:
		s = _clear_spot(s)
		_add_plate(s, 7.6, "SPEED\nLIMIT\n55", Vector2(0.75, 0.95), white, BLACK, gray)
		_add_route_marker(_clear_spot(s + 400.0), white, gray)
		s += SPEED_LIMIT_EVERY


## A sign's material: `reflective` for its face (it shines in your headlights at night:
## shaders/sign.gdshader), else plain (posts, lettering).
func _material(color: Color, reflective := false) -> Material:
	if reflective:
		var face := ShaderMaterial.new()
		face.shader = preload("res://shaders/sign.gdshader")
		face.set_shader_parameter("color", color)
		return face
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


## A sign standing on the right shoulder, facing us.
func _add_sign(station: float, offset: float, text: String, face: Material, post: Material) -> void:
	var holder := _place(station, offset)
	var lines := text.count("\n") + 1
	var width := clampf(text.length() * 0.09 / lines + 0.6, 1.2, 3.2)
	_posts(holder, width, 2.6, FACE, POST, post)
	_box(holder, Vector3(width, 0.38 * lines, FACE), Vector3(0, 2.5, 0), face)
	var label := _label(text, 40)
	label.position = Vector3(0, 2.5, 0.03)
	label.visibility_range_end = SIGN_RANGE
	holder.add_child(label)


## A regulatory-style sign: `face` colored, dark text, a set size.
func _add_plate(station: float, offset: float, text: String, size: Vector2, face: Material,
		text_color: Color, post: Material) -> void:
	var holder := _place(station, offset)
	_posts(holder, size.x, 2.4, FACE, POST, post)
	_box(holder, Vector3(size.x, size.y, FACE), Vector3(0, 2.1, 0), face)
	_layer(holder, Vector2(size.x - 0.06, size.y - 0.06), Vector2(0, 2.1), 0.002, _material(text_color))  # (the border)
	_layer(holder, Vector2(size.x - 0.1, size.y - 0.1), Vector2(0, 2.1), 0.004, face)
	var label := _label(text, 44)
	label.modulate = text_color
	label.position = Vector3(0, 2.1, 0.03)
	label.visibility_range_end = SIGN_RANGE
	holder.add_child(label)


## Iowa's route marker (IOWA over the route's number in a black-rimmed white square) under
## its direction (NORTH, WEST).
func _add_route_marker(station: float, white: Material, post: Material) -> void:
	var holder := _place(station, 7.6)
	var black := _material(BLACK)
	_posts(holder, 0.62, 2.9, FACE, POST, post)
	_box(holder, Vector3(0.62, 0.62, FACE), Vector3(0, 2.3, 0), black)
	_layer(holder, Vector2(0.56, 0.56), Vector2(0, 2.3), 0.002, white)
	_box(holder, Vector3(0.62, 0.24, FACE), Vector3(0, 2.78, 0), white)
	var number: String = route.info.number
	var rows := [[route.info.heading, 26, 2.78], ["IOWA", 22, 2.47], [number, 80 if number.length() < 2 else 64, 2.24]]
	for row: Array in rows:
		var label := _label(row[0], row[1])
		label.modulate = BLACK
		label.position = Vector3(0, row[2], 0.03)
		label.visibility_range_end = SIGN_RANGE
		holder.add_child(label)


## Where a creek's bridge starts (the bridge nearest the crossing), or the crossing.
func _bridge_start(station: float) -> float:
	for b: Array in route.bridges:
		if station > float(b[0]) - 60.0 and station < float(b[1]) + 60.0:
			return float(b[0])
	return station


## The first station from `s` on that isn't crowding a crossroad's signs.
func _clear_spot(s: float) -> float:
	for c in route.crossroads:
		if absf(float(c.station) - s) < CLEAR_OF_CROSSROADS:
			s = float(c.station) + CLEAR_OF_CROSSROADS
	return s


static func _thousands(n: int) -> String:
	var digits := str(n)
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return out


func _add_marker(station: float, mile: int, face: Material, post: Material) -> void:
	var holder := _place(station, 7.6)
	_posts(holder, 0.45, 1.3, 0.03, 0.06, post)
	_box(holder, Vector3(0.45, 0.6, 0.03), Vector3(0, 1.3, 0), face)
	var label := _label(str(mile), 56)
	label.position = Vector3(0, 1.3, 0.02)
	label.visibility_range_end = SIGN_RANGE
	holder.add_child(label)


func _place(station: float, offset: float) -> Node3D:
	var deck := route.deck_at(station)
	if not deck.is_empty():  # not out over the river: past the bridge
		station = float(deck[1]) + RouteData.RAIL_APPROACH_M + 10.0
	for i in 60:  # not out on the 4-way's pavement (a turning lane): on past it
		var at := route.position_at(station) + route.right_at(station) * offset
		if not route.near_junction(at.x, at.z):
			break
		station += 4.0
	station = _room_for_a_sign(station, offset)
	var holder := Node3D.new()
	add_child(holder)
	var pos := route.position_at(station) + route.right_at(station) * offset
	_standing.append(pos)
	pos.y = route.position_at(station).y - 0.1
	holder.position = pos
	# Face the approaching (northbound) driver: +Z of the holder points back down the road.
	holder.basis = Basis.looking_at(route.tangent_at(station), Vector3.UP)
	return holder


## The post (two, for a wide sign) up to `height`, standing flush behind a face `depth`
## deep: its front against the face's back, so it doesn't come out through the face.
func _posts(holder: Node3D, width: float, height: float, depth: float, side: float, material: Material) -> void:
	var xs := [0.0] if width <= TWO_POSTS_OVER else [-width * 0.3, width * 0.3]
	for x: float in xs:
		_box(holder, Vector3(side, height, side), Vector3(x, height / 2.0, -(depth + side) / 2.0), material)


## A border or an inset on the front of a face: `proud` m out past it, only `LAYER` deep
## (its back is inside the face, so nothing shows out the back of the sign).
func _layer(holder: Node3D, size: Vector2, at: Vector2, proud: float, material: Material) -> void:
	_box(holder, Vector3(size.x, size.y, LAYER), Vector3(at.x, at.y, FACE / 2.0 + proud - LAYER / 2.0), material)


## The station nearest `station` (back from it first, then on past it, SEARCH_STEP m at a
## time) where a sign `offset` m out has room: its post off every street, driveway and the
## 4-way's pavement, and clear of the other signs.
func _room_for_a_sign(station: float, offset: float) -> float:
	for k in 40:
		for direction: float in [-1.0, 1.0]:
			var s := clampf(station + direction * SEARCH_STEP * k, 0.0, route.length - 1.0)
			if _has_room(s, offset):
				return s
	return station


func _has_room(station: float, offset: float) -> bool:
	var at := route.position_at(station) + route.right_at(station) * offset
	if route.near_junction(at.x, at.z):
		return false
	var along := route.tangent_at(station) * OFF_PAVEMENT
	var across := route.right_at(station) * OFF_PAVEMENT
	for d: Vector3 in [Vector3.ZERO, along, -along, across, -across]:
		if not streets.street_at(at.x + d.x, at.z + d.z).is_empty():
			return false
	for other: Vector3 in _standing:
		if Vector2(other.x - at.x, other.z - at.z).length() < SIGNS_APART:
			return false
	return true


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.visibility_range_end = SIGN_RANGE
	parent.add_child(node)


func _label(text: String, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.005
	label.outline_size = 0
	label.modulate = Color.WHITE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.double_sided = false
	return label
