class_name FarmYard
extends Node3D
## Your farm, to look at: the farm game's start screen and its week's screens are over it
## (FarmView). The house, the red barn, the machine shed and the bins, the four drylot pens
## with their bunks and the open-front shed along the back of them, the two pastures and the
## creek, the hay stack, the pickup and the stock trailer, the tractor, and fields out to the
## horizon. dress() makes it your farm's week: the season (snow in the winter, the corn
## standing in the summer and picked in the fall), your cattle in their pens and pastures, your
## bales in the stack. The camera goes to what each menu line's about (frame), turned so it's
## right of the menu's panel (`panel`).

## Where the camera goes: [eye, look, fov].
const POSES := {
	"wide": [Vector3(-60.0, 30.0, 66.0), Vector3(16.0, 0.0, -22.0), 50.0],  # the whole farmstead
	"pens": [Vector3(4.0, 6.0, 18.0), Vector3(20.0, 1.0, -8.0), 46.0],  # the pens and their bunks
	"pasture": [Vector3(55.0, 8.0, 40.0), Vector3(120.0, 0.0, -10.0), 46.0],  # out over the pastures
	"hay": [Vector3(-43.0, 5.5, 4.0), Vector3(-35.0, 1.5, -24.0), 46.0],  # the hay stack by the barn
	"trailer": [Vector3(-22.0, 4.5, 22.0), Vector3(-4.0, 1.2, -2.0), 44.0],  # the pickup and the stock trailer
	"house": [Vector3(-78.0, 6.0, 30.0), Vector3(-60.0, 4.0, -2.0), 46.0],  # the house (the books are on the kitchen table)
	"mailbox": [Vector3(-31.0, 1.9, 71.0), Vector3(-35.5, 1.3, 65.0), 40.0],  # the mailbox out at the road (the market report)
	"lane": [Vector3(-48.0, 5.0, 80.0), Vector3(-20.0, 3.0, -10.0), 46.0],  # the farm from the road, on your way to town
	"fields": [Vector3(-130.0, 60.0, 120.0), Vector3(0.0, 0.0, -60.0), 52.0],  # the farm and the fields round it
}
## Each menu line's (the start screen's and the week's) and each screen's.
const LINES := {
	"farm": "wide", "sale": "trailer", "daily": "trailer", "report": "mailbox", "records": "house",
	"settings": "wide", "new": "fields", "hub": "lane",
	"rations": "pens", "move": "pasture", "hay": "hay", "sell": "trailer", "bank": "house", "week": "wide", "help": "house", "back": "wide",
}
const EASE := 2.2  ## how quickly the camera gets there (1/s)
const DRIFT := 0.6  ## m the camera sways round its eye, so the yard's not a still
const SHOWN_PEN := 12  ## the most cattle shown in a pen...
const SHOWN_PASTURE := 16  ## ...and out on a pasture
const STACK_MOST := 64  ## bales shown in the stack
const MATURE := 1500.0  ## lb: a cow this heavy's drawn full size
const WALK := 0.45  ## m/s a steer ambles
# Where things are (m): x east, z south (toward the road), y up.
const ROAD_Z := 70.0
const LANE_X := -40.0
const HOUSE := Vector3(-60.0, 0.0, -2.0)
const BARN := Vector3(-18.0, 0.0, -24.0)  ## its middle; its door end faces the yard (+z)
const BARN_SIZE := Vector2(14.0, 22.0)
const SHED := Vector3(26.0, 0.0, -42.0)
const SHED_SIZE := Vector2(30.0, 14.0)
const BINS: Array[Vector3] = [Vector3(62.0, 0.0, -40.0), Vector3(62.0, 0.0, -28.0), Vector3(72.0, 0.0, -34.0)]
const PEN_X := 0.0  ## pen 1's west fence; the pens run east from it...
const PEN_SIZE := Vector2(12.0, 18.0)  ## ...each this wide and deep, their bunks along the south fence (z 0)
const PEN_SHED := 6.0  ## m of open-front shed over the back of each pen
const PASTURES: Array[Rect2] = [Rect2(84.0, -170.0, 150.0, 130.0), Rect2(84.0, -26.0, 150.0, 96.0)]  ## x, z, w, d
const HAY := Vector3(-36.0, 0.0, -36.0)  ## the stack's first bale; its rows run south (+z)
const PICKUP := Vector3(-4.5, 0.0, 6.0)  ## facing south, the trailer behind it to pen 1's gate
const TRACTOR := Vector3(-31.0, 0.0, -6.0)
const MAILBOX := Vector3(-35.0, 0.0, 66.0)
# Colors.
const SNOW := Color(0.78, 0.8, 0.84)
const RED := Color(0.56, 0.11, 0.09)
const WHITE := Color(0.9, 0.89, 0.85)
const STEEL := Color(0.74, 0.75, 0.77)
const PIPE := Color(0.52, 0.54, 0.56)
const WOOD := Color(0.4, 0.3, 0.2)
const CONCRETE := Color(0.66, 0.65, 0.62)
const GRAVEL := Color(0.6, 0.57, 0.51)
const DIRT := Color(0.3, 0.23, 0.17)
const WINDOW := Color(0.11, 0.14, 0.2)
const SHINGLES := Color(0.24, 0.23, 0.23)
const SPRUCE := Color(0.11, 0.22, 0.14)
const BARK := Color(0.26, 0.21, 0.17)
const WATER := Color(0.2, 0.27, 0.3)
const THISTLE_LEAF := Color(0.26, 0.34, 0.22)  ## (grey-green, spiny)
const THISTLE_HEAD := Color(0.58, 0.2, 0.52)  ## a musk thistle's nodding purple head
const THISTLE_CLUMPS := 320  ## clumps on a pasture all thistles (a share of them, for a share)
const THISTLE_CLUMP := 6  ## plants a clump

var camera: Camera3D
var panel := 0.0  ## the share of the screen's width the menu's panel covers, from the left: what's framed is right of it
var month := 0  ## the month it's dressed for (0: not yet)
var cattle: Array[Dictionary] = []  ## {node, area (Rect2: where it can go), to, wait, size}
var bales := 0  ## in the stack
var sky: ShaderMaterial
var sun: DirectionalLight3D
var shadows := true  ## the sun's (Settings.shadows); drawn with them the sun's brighter, so it's turned down (as Condition.light)
var env: Environment
var _land: MeshInstance3D
var _hay: MeshInstance3D
var _thistles: MeshInstance3D  ## the pastures' thistles (BACKLOG A22), as many as they're in
var _cattle_key := ""
var _thistle_key := ""
var _meshes := {}  ## [breed, grazing]: the cow's
var _rng := RandomNumberGenerator.new()
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 50.0
var _panel := 0.0
var _to: Array = POSES.wide
var _time := 0.0
var _snap := 0.0  ## s the panel's share is taken straight (just shown: no swinging over to it)


func _init() -> void:
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 6000.0
	add_child(camera)
	_land = MeshInstance3D.new()
	add_child(_land)
	_hay = MeshInstance3D.new()
	add_child(_hay)
	_thistles = MeshInstance3D.new()
	add_child(_thistles)
	_build_lights()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2  # (a dark red pickup)
	var pickup := _add(TrafficModels.build("pickup", rng))
	pickup.position = PICKUP
	pickup.rotation.y = PI  # (its front's -z: turned, it faces south, down the lane)
	var trailer := _add(_stock_trailer())
	trailer.position = PICKUP + Vector3(0.0, 0.0, -3.2)
	var tractor := _add(TrafficModels.build("tractor", rng))
	tractor.position = TRACTOR
	tractor.rotation.y = 0.6
	frame("farm", true)


## The yard as it is in `farm`'s week (with none: an empty one, this week): the season, the
## cattle where they are, the hay.
func dress(farm: Farm) -> void:
	var date := farm.date if farm else SaleDay.thursday_from(Challenge.today())
	var m := int(date.substr(5, 2))
	if m != month:
		month = m
		_land.mesh = _build_land()
		_set_sky()
	var shares: Array[float] = []
	for i in PASTURES.size():
		shares.append((farm.pens[Farm.PENS + i] as Pasture).thistles if farm and farm.pens.size() > Farm.PENS + i else Pasture.THISTLE_START)
	var thistle_key := "%d %s" % [month, shares.map(func(t: float): return roundi(t * 100.0))]
	if thistle_key != _thistle_key:
		_thistle_key = thistle_key
		_thistles.mesh = _build_thistles(shares)
	var key := date
	if farm:
		for pen: Pen in farm.pens:
			key += " %d" % pen.head()
		key += " %d" % Hay.count(farm.bales())
	if key == _cattle_key:
		return
	_cattle_key = key
	_rng.seed = hash(key)
	for c: Dictionary in cattle:
		(c.node as Node).queue_free()
	cattle.clear()
	if farm:
		for i in farm.pens.size():
			_put_cattle(farm.pens[i], i)
	bales = mini(Hay.count(farm.bales()), STACK_MOST) if farm else 0
	_hay.mesh = _build_hay(bales)


## Turn to what menu line (or screen) `id`'s about (straight there with `now`).
func frame(id: String, now := false) -> void:
	_to = POSES[LINES.get(id, id) if POSES.has(LINES.get(id, id)) else "wide"]
	if now:
		_eye = _to[0]
		_look = _to[1]
		_fov = _to[2]
		_panel = panel
		_snap = 0.4
		_place()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var k := 1.0 - exp(-EASE * delta)
	_eye = _eye.lerp(_to[0], k)
	_look = _look.lerp(_to[1], k)
	_fov = lerpf(_fov, _to[2], k)
	_snap -= delta
	_panel = panel if _snap > 0.0 else lerpf(_panel, panel, 1.0 - exp(-6.0 * delta))
	_place()
	_mill(delta)


## The camera at the eye (swaying a little), looking at the thing, turned so the thing's
## right of the menu panel.
func _place() -> void:
	var aspect := 16.0 / 9.0
	if is_inside_tree():
		aspect = get_viewport().get_visible_rect().size.aspect()
	var aside := atan(_panel * tan(deg_to_rad(_fov) / 2.0) * aspect)
	var sway := Vector3(sin(_time * 0.21), sin(_time * 0.17) * 0.4, cos(_time * 0.13)) * DRIFT
	var eye := _eye + sway
	var look := Transform3D(Basis(), eye).looking_at(_look, Vector3.UP)
	camera.transform = Transform3D(Basis(Vector3.UP, aside) * look.basis, eye)
	camera.fov = _fov


## The season this month: "winter" (snow on the ground), "spring", "summer" or "fall".
static func season_of(m: int) -> String:
	if m == 12 or m <= 2:
		return "winter"
	if m <= 5:
		return "spring"
	return "summer" if m <= 8 else "fall"


# --- The cattle ---------------------------------------------------------------------------

## Where the cattle of farm.pens[i] can go: a drylot pen's lot (the bunk's along its south
## fence), or a pasture.
static func area(i: int) -> Rect2:
	if i < Farm.PENS:
		return Rect2(PEN_X + i * PEN_SIZE.x + 1.2, -PEN_SIZE.y + 1.2, PEN_SIZE.x - 2.4, PEN_SIZE.y - 2.6)
	var p := PASTURES[mini(i - Farm.PENS, PASTURES.size() - 1)]
	return p.grow(-6.0)


func _put_cattle(pen: Pen, i: int) -> void:
	var grass := i >= Farm.PENS
	var shown := mini(pen.head(), SHOWN_PASTURE if grass else SHOWN_PEN)
	var where := area(i)
	for k in shown:
		var b: Bovine = pen.cattle[k]
		var at_bunk := not grass and k % 3 == 0  # (some at the bunk, heads in it)
		var size := clampf(pow(b.weight / MATURE, 1.0 / 3.0), 0.5, 1.15)
		var node := MeshInstance3D.new()
		node.mesh = _cow(b.breed, grass or at_bunk)
		node.scale = Vector3.ONE * size
		var spot := _spot(where)
		if at_bunk:
			spot = Vector3(where.position.x + _rng.randf() * where.size.x, 0.0, -1.0 - 1.35 * size)
			node.rotation.y = PI  # (facing south, into the bunk)
		else:
			node.rotation.y = _rng.randf() * TAU
		node.position = spot
		add_child(node)
		cattle.append({"node": node, "area": where, "to": spot, "wait": _rng.randf_range(0.0, 8.0) if not at_bunk else INF})


## The cattle that aren't eating mill about: a few steps somewhere else, then a while standing.
func _mill(delta: float) -> void:
	for c: Dictionary in cattle:
		var node: Node3D = c.node
		if c.wait > 0.0:
			c.wait -= delta
			if c.wait <= 0.0:
				c.to = _spot(c.area)
			continue
		var to: Vector3 = c.to - node.position
		var far := to.length()
		if far < 0.2:
			c.wait = _rng.randf_range(4.0, 14.0)
			continue
		node.position += to / far * minf(far, WALK * delta)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 2.0))


func _spot(where: Rect2) -> Vector3:
	return Vector3(where.position.x + _rng.randf() * where.size.x, 0.0, where.position.y + _rng.randf() * where.size.y)


func _cow(breed: String, grazing: bool) -> ArrayMesh:
	var key := [breed, grazing]
	if not _meshes.has(key):
		var c: Array = SaleRing.COLORS.get(breed, SaleRing.COLORS["Angus"])
		_meshes[key] = Livestock.cow_colored(c[0], c[1], grazing)
	return _meshes[key]


# --- Building it -----------------------------------------------------------------------------

func _add(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	add_child(node)
	return node


func _build_lights() -> void:
	sun = DirectionalLight3D.new()
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	sky = ShaderMaterial.new()
	sky.shader = preload("res://shaders/sky.gdshader")
	var s := Sky.new()
	s.sky_material = sky
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.83, 0.8)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.76, 0.81, 0.85)
	env.fog_depth_begin = 300.0
	env.fog_depth_end = 3200.0
	env.fog_sky_affect = 0.2
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_set_sky()


## The sun's shadows on or off (and its light to suit).
func set_shadows(on: bool) -> void:
	shadows = on
	_set_sky()


## The sky and the sun for the season: high and blue in the summer, low under a gray winter sky.
func _set_sky() -> void:
	var winter := season_of(month) == "winter"
	sun.rotation_degrees = Vector3(-24.0 if winter else -50.0, -38.0, 0.0)
	sun.shadow_enabled = shadows
	sun.shadow_opacity = 0.75
	sun.light_energy = (0.85 if winter else 1.05) * (0.33 if shadows else 1.0)
	env.ambient_light_energy = (0.5 if winter else 0.55) * (0.85 if shadows else 1.0)
	sun.light_color = Color(1.0, 0.95, 0.88) if winter else Color(1.0, 0.98, 0.94)
	sky.set_shader_parameter("sky_top_color", Color(0.5, 0.6, 0.74) if winter else Color(0.36, 0.55, 0.82))
	sky.set_shader_parameter("sky_horizon_color", Color(0.82, 0.84, 0.86) if winter else Color(0.78, 0.83, 0.86))
	sky.set_shader_parameter("cloud_cover", 0.55 if winter else 0.35)
	env.fog_light_color = Color(0.82, 0.84, 0.87) if winter else Color(0.76, 0.81, 0.85)


## Everything that doesn't move, for the month: the ground, the fields and the roads, the
## buildings, the pens and fences, the trees. One mesh.
func _build_land() -> ArrayMesh:
	var st := MeshKit.begin(true)
	var season := season_of(month)
	var snow := season == "winter"
	_ground(st)
	_fields(st)
	_yard(st, snow)
	_house(st, snow)
	_barn(st, snow)
	_machine_shed(st, snow)
	for b: Vector3 in BINS:
		_bin(st, b, snow)
	_pens(st, snow)
	_pastures(st, snow)
	_trees(st)
	return _srgb(MeshKit.finish(st))


## The colors here are as they'd be picked off a photo (sRGB), not MeshKit's linear ones.
static func _srgb(mesh: ArrayMesh) -> ArrayMesh:
	(mesh.surface_get_material(0) as StandardMaterial3D).vertex_color_is_srgb = true
	return mesh


func _grass() -> Color:
	match month:
		12, 1, 2:
			return SNOW
		3, 11:
			return Color(0.5, 0.46, 0.3)
		4:
			return Color(0.42, 0.5, 0.26)
		5, 6:
			return Color(0.3, 0.46, 0.18)
		7, 8:
			return Color(0.34, 0.45, 0.19)
		9:
			return Color(0.42, 0.47, 0.24)
	return Color(0.52, 0.48, 0.3)  # (October)


## A flat rectangle at height `y`, from (x0, z0) to (x1, z1).
static func _flat(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float, color: Color) -> void:
	MeshKit.quad(st, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.UP, color)


## The ground out to the horizon, under the fields.
func _ground(st: SurfaceTool) -> void:
	_flat(st, -6000.0, -6000.0, 6000.0, 6000.0, -0.4, _grass().darkened(0.08))


## A mile of fields round the farm, quarter by quarter: corn, beans and hay, by the season;
## and the gravel roads between them.
func _fields(st: SurfaceTool) -> void:
	var cell := 200.0
	var grass := _grass()
	for i in range(-9, 9):
		for j in range(-9, 9):
			var x0 := i * cell
			var z0 := j * cell
			if x0 >= -200.0 and x0 < 400.0 and z0 >= -200.0 and z0 < 200.0:
				continue  # (the farmstead and its pastures)
			_flat(st, x0, z0, x0 + cell, z0 + cell, 0.0, grass)
			var h := absi(hash(Vector2i(i, j))) % 100
			var crop := "hay" if h < 18 else ("corn" if h < 62 else "beans")
			var far := Vector2(x0 + cell / 2.0, z0 + cell / 2.0).length() > 700.0
			_field(st, Rect2(x0 + 4.0, z0 + 4.0, cell - 8.0, cell - 8.0), crop, h, far)
	for road: Rect2 in [Rect2(-1800.0, ROAD_Z - 3.5, 3600.0, 7.0), Rect2(596.0, -1800.0, 7.0, 3600.0)]:
		_flat(st, road.position.x, road.position.y, road.end.x, road.end.y, 0.08, GRAVEL if month > 2 and month < 12 else SNOW.darkened(0.06))
	# The power line along the road.
	for x in range(-1000, 1000, 60):
		var post := Vector3(x, 0.0, ROAD_Z + 6.0)
		MeshKit.box(st, Vector3(0.28, 9.0, 0.28), post + Vector3(0, 4.5, 0), WOOD)
		MeshKit.box(st, Vector3(0.14, 0.14, 2.2), post + Vector3(0, 8.4, 0), WOOD)
		for dz: float in [-0.9, 0.9]:
			MeshKit.box(st, Vector3(60.0, 0.03, 0.03), post + Vector3(30.0, 8.2, dz), Color(0.15, 0.15, 0.15))


## One field: its rows (near), standing corn when it's up.
func _field(st: SurfaceTool, r: Rect2, crop: String, h: int, far: bool) -> void:
	var colors := _crop(crop, h)
	var tall: float = colors[2]
	if tall > 0.0:  # standing corn: a block of it, the tassels on top
		MeshKit.box(st, Vector3(r.size.x, tall, r.size.y), Vector3(r.get_center().x, tall / 2.0, r.get_center().y), colors[0])
		if not far:
			for k in range(int(r.size.x / 3.0)):
				var x := r.position.x + (k + 0.5) * 3.0
				MeshKit.box(st, Vector3(1.4, 0.04, r.size.y), Vector3(x, tall + 0.02, r.get_center().y), colors[1])
		return
	_flat(st, r.position.x, r.position.y, r.end.x, r.end.y, 0.03, colors[0])
	if far or colors[0] == colors[1]:
		return
	var across := h % 2 == 0  # (the rows run east-west or north-south)
	var span := r.size.y if across else r.size.x
	for k in range(int(span / 4.0)):
		var a := (r.position.y if across else r.position.x) + k * 4.0
		if across:
			_flat(st, r.position.x, a, r.end.x, a + 1.6, 0.05, colors[1])
		else:
			_flat(st, a, r.position.y, a + 1.6, r.end.y, 0.05, colors[1])


## A crop's colors this month: [ground, rows, height of standing corn (0: none)].
func _crop(crop: String, h: int) -> Array:
	var dirt := Color(0.24, 0.2, 0.16)
	var stubble := Color(0.6, 0.53, 0.38)
	if season_of(month) == "winter":
		return [SNOW, SNOW.darkened(0.08) if crop != "hay" else SNOW, 0.0]
	if crop == "hay":
		var g := _grass()
		return [g.lightened(0.04), g.darkened(0.06), 0.0]
	match month:
		3:
			return [stubble.darkened(0.15), stubble, 0.0]
		4, 5:
			return [dirt, dirt.lightened(0.06), 0.0]
		6:
			return [dirt.lightened(0.05), Color(0.3, 0.46, 0.18), 0.0]
		7, 8:
			return [Color(0.2, 0.38, 0.13), Color(0.36, 0.44, 0.2), 2.6] if crop == "corn" else [Color(0.2, 0.36, 0.13), Color(0.24, 0.4, 0.15), 0.0]
		9:
			return [Color(0.5, 0.5, 0.26), Color(0.62, 0.56, 0.32), 2.5] if crop == "corn" else [Color(0.7, 0.62, 0.28), Color(0.62, 0.55, 0.25), 0.0]
		10:
			if h % 3 == 0:  # (not picked yet)
				return [Color(0.66, 0.58, 0.38), Color(0.6, 0.52, 0.33), 2.4] if crop == "corn" else [Color(0.62, 0.5, 0.3), Color(0.56, 0.45, 0.27), 0.0]
	return [stubble, stubble.darkened(0.08), 0.0]


## The farmstead's ground: the grass, the lane, the gravel yard and the feed alley.
func _yard(st: SurfaceTool, snow: bool) -> void:
	_flat(st, -200.0, -200.0, 400.0, 200.0, 0.0, _grass())
	var gravel := SNOW.darkened(0.1) if snow else GRAVEL
	_flat(st, LANE_X - 3.0, 10.0, LANE_X + 3.0, ROAD_Z - 3.5, 0.04, gravel)  # the lane
	_flat(st, -46.0, -12.0, PEN_X, 14.0, 0.04, gravel)  # the yard, round the barn's door
	_flat(st, PEN_X, 0.0, PEN_X + 4 * PEN_SIZE.x + 36.0, 8.0, 0.04, gravel)  # the feed alley, on out to the pastures
	_flat(st, -46.0, -40.0, -28.0, -12.0, 0.04, gravel)  # by the hay
	MeshKit.box(st, Vector3(0.1, 1.1, 0.1), MAILBOX + Vector3(0, 0.55, 0), WOOD)
	MeshKit.box(st, Vector3(0.24, 0.24, 0.5), MAILBOX + Vector3(0, 1.2, 0.05), Color(0.12, 0.12, 0.13))
	MeshKit.box(st, Vector3(0.03, 0.16, 0.05), MAILBOX + Vector3(0.14, 1.38, -0.05), Color(0.8, 0.1, 0.08))
	# The yard light.
	MeshKit.box(st, Vector3(0.26, 8.0, 0.26), Vector3(-26.0, 4.0, 8.0), WOOD)
	MeshKit.box(st, Vector3(1.2, 0.1, 0.1), Vector3(-25.5, 7.6, 8.0), PIPE)
	MeshKit.box(st, Vector3(0.5, 0.25, 0.4), Vector3(-25.0, 7.45, 8.0), Color(0.85, 0.85, 0.8))


## A gable roof over walls `w` wide (x) and `l` long (z), ridge along z: `eave` m out, its ridge
## `rise` over the walls' top (`top`). `turn` turns it (and its gable ends) to run along x.
static func _gable(st: SurfaceTool, at: Vector3, w: float, l: float, top: float, rise: float, eave: float,
		roof: Color, wall: Color, turn := false) -> void:
	var b := Basis(Vector3.UP, PI / 2.0) if turn else Basis()
	var hw := w / 2.0 + eave
	var hl := l / 2.0 + eave
	var drop := eave * rise / (w / 2.0)
	for side: float in [-1.0, 1.0]:
		var a := b * Vector3(side * hw, top - drop, -hl)
		var c := b * Vector3(0.0, top + rise, -hl)
		var d := b * Vector3(0.0, top + rise, hl)
		var e := b * Vector3(side * hw, top - drop, hl)
		MeshKit.quad(st, at + a, at + c, at + d, at + e, b * Vector3(side * rise, w / 2.0, 0.0), roof)
		MeshKit.quad(st, at + a, at + c, at + d, at + e, b * Vector3(-side * rise, -w / 2.0, 0.0), roof.darkened(0.3))  # (underneath)
		# The gable end.
		var z := side * l / 2.0
		MeshKit.tri(st, at + b * Vector3(-w / 2.0, top, z), at + b * Vector3(w / 2.0, top, z), at + b * Vector3(0.0, top + rise, z),
			b * Vector3(0, 0, side), wall)


## A strip `width` wide from `a` to `b`, flat on a wall facing `normal` (a brace, a trim board).
static func _strip(st: SurfaceTool, a: Vector3, b: Vector3, width: float, normal: Vector3, color: Color) -> void:
	var across := normal.cross(b - a).normalized() * width / 2.0
	var out := normal * 0.04
	MeshKit.quad(st, a - across + out, b - across + out, b + across + out, a + across + out, normal, color)


## The house: a white two-story farmhouse facing the road, its porch across the front.
func _house(st: SurfaceTool, snow: bool) -> void:
	var size := Vector3(10.0, 6.0, 8.0)
	MeshKit.box(st, size, HOUSE + Vector3(0, size.y / 2.0, 0), WHITE)
	MeshKit.box(st, Vector3(size.x + 0.2, 0.5, size.z + 0.2), HOUSE + Vector3(0, 0.25, 0), CONCRETE.darkened(0.2))
	_gable(st, HOUSE, size.z, size.x, size.y, 3.2, 0.5, SNOW if snow else SHINGLES, WHITE, true)
	# The windows: two rows across the front and the sides; the door.
	for y: float in [1.7, 4.6]:
		for x: float in [-3.4, -1.2, 1.2, 3.4]:
			if y < 3.0 and absf(x) < 2.0:
				continue
			MeshKit.box(st, Vector3(0.9, 1.3, 0.06), HOUSE + Vector3(x, y, size.z / 2.0 + 0.02), WINDOW)
			MeshKit.box(st, Vector3(1.1, 0.12, 0.08), HOUSE + Vector3(x, y - 0.7, size.z / 2.0 + 0.03), WHITE.lightened(0.3))
		for z: float in [-2.0, 2.0]:
			for side: float in [-1.0, 1.0]:
				MeshKit.box(st, Vector3(0.06, 1.3, 0.9), HOUSE + Vector3(side * (size.x / 2.0 + 0.02), y, z), WINDOW)
	MeshKit.box(st, Vector3(1.0, 2.1, 0.06), HOUSE + Vector3(0.0, 1.55, size.z / 2.0 + 0.02), Color(0.36, 0.22, 0.14))
	# The porch: its floor, posts and roof.
	var front := HOUSE.z + size.z / 2.0
	MeshKit.box(st, Vector3(size.x, 0.4, 2.6), Vector3(HOUSE.x, 0.5, front + 1.3), Color(0.55, 0.53, 0.5))
	for x: float in [-4.8, -1.6, 1.6, 4.8]:
		MeshKit.box(st, Vector3(0.16, 2.6, 0.16), Vector3(HOUSE.x + x, 2.0, front + 2.45), WHITE)
	MeshKit.box(st, Vector3(size.x + 0.4, 0.16, 3.0), Vector3(HOUSE.x, 3.35, front + 1.4), SNOW if snow else SHINGLES)
	MeshKit.box(st, Vector3(0.8, 1.6, 0.8), HOUSE + Vector3(2.8, size.y + 2.6, -1.0), Color(0.5, 0.26, 0.2))  # the chimney


## The red barn: a gambrel roof, white trim, the big door and the haymow door over it, facing
## the yard.
func _barn(st: SurfaceTool, snow: bool) -> void:
	var w := BARN_SIZE.x
	var l := BARN_SIZE.y
	var top := 5.0
	MeshKit.box(st, Vector3(w, top, l), BARN + Vector3(0, top / 2.0, 0), RED)
	MeshKit.box(st, Vector3(w + 0.1, 0.6, l + 0.1), BARN + Vector3(0, 0.3, 0), CONCRETE)
	# The roof: steep below the knee, flatter above it.
	var knee := Vector2(w / 2.0 - 1.4, top + 4.2)
	var peak := top + 6.4
	var roof := SNOW if snow else Color(0.36, 0.36, 0.38)
	var hl := l / 2.0 + 0.5
	for side: float in [-1.0, 1.0]:
		var eave := Vector3(side * (w / 2.0 + 0.5), top - 0.4, 0.0)
		var k := Vector3(side * knee.x, knee.y, 0.0)
		var p := Vector3(0.0, peak, 0.0)
		MeshKit.quad(st, BARN + eave + Vector3(0, 0, -hl), BARN + k + Vector3(0, 0, -hl), BARN + k + Vector3(0, 0, hl), BARN + eave + Vector3(0, 0, hl),
			Vector3(side, 0.3, 0), roof.darkened(0.04))
		MeshKit.quad(st, BARN + k + Vector3(0, 0, -hl), BARN + p + Vector3(0, 0, -hl), BARN + p + Vector3(0, 0, hl), BARN + k + Vector3(0, 0, hl),
			Vector3(side * 0.4, 1.0, 0), roof)
		for z: float in [-l / 2.0, l / 2.0]:  # the gable ends, red, trimmed white
			var e0 := BARN + Vector3(side * w / 2.0, top, z)
			var k0 := BARN + Vector3(side * knee.x, knee.y, z)
			var p0 := BARN + Vector3(0.0, peak, z)
			var c0 := BARN + Vector3(0.0, top, z)
			var n := Vector3(0, 0, signf(z))
			MeshKit.tri(st, c0, e0, k0, n, RED)
			MeshKit.tri(st, c0, k0, p0, n, RED)
			_strip(st, e0 + Vector3(side * 0.4, -0.3, 0), k0 + Vector3(side * 0.3, 0.2, 0), 0.3, n, WHITE)
			_strip(st, k0 + Vector3(side * 0.3, 0.2, 0), p0 + Vector3(0, 0.3, 0), 0.3, n, WHITE)
	# The big door and the haymow's, on the yard's end: white trim and an X across each.
	var front := BARN.z + l / 2.0
	var n := Vector3(0, 0, 1)
	for door: Array in [[Vector2(0.0, 0.0), Vector2(5.0, 4.2)], [Vector2(0.0, top + 0.6), Vector2(2.6, 2.4)]]:
		var c: Vector2 = door[0]
		var s: Vector2 = door[1]
		var lo := Vector3(BARN.x + c.x - s.x / 2.0, c.y, front)
		var hi := Vector3(BARN.x + c.x + s.x / 2.0, c.y + s.y, front)
		_strip(st, lo, Vector3(lo.x, hi.y, front), 0.28, n, WHITE)
		_strip(st, Vector3(hi.x, lo.y, front), hi, 0.28, n, WHITE)
		_strip(st, Vector3(lo.x, hi.y, front), hi, 0.28, n, WHITE)
		_strip(st, lo, Vector3(hi.x, lo.y, front), 0.28, n, WHITE)
		_strip(st, lo, hi, 0.22, n, WHITE)
		_strip(st, Vector3(lo.x, hi.y, front), Vector3(hi.x, lo.y, front), 0.22, n, WHITE)
	# The corners' trim, and windows down the sides.
	for x: float in [-w / 2.0, w / 2.0]:
		for z: float in [-l / 2.0, l / 2.0]:
			MeshKit.box(st, Vector3(0.3, top, 0.3), BARN + Vector3(x, top / 2.0, z), WHITE)
		for z: float in [-6.0, 0.0, 6.0]:
			MeshKit.box(st, Vector3(0.06, 1.0, 1.2), BARN + Vector3(x + signf(x) * 0.03, 2.6, z), WINDOW)
			MeshKit.box(st, Vector3(0.08, 1.24, 1.44), BARN + Vector3(x + signf(x) * 0.02, 2.6, z), WHITE)


## The machine shed: light steel, a low roof, the big door to the south.
func _machine_shed(st: SurfaceTool, snow: bool) -> void:
	var top := 5.6
	MeshKit.box(st, Vector3(SHED_SIZE.x, top, SHED_SIZE.y), SHED + Vector3(0, top / 2.0, 0), STEEL)
	_gable(st, SHED, SHED_SIZE.y, SHED_SIZE.x, top, 1.6, 0.4, SNOW if snow else STEEL.darkened(0.12), STEEL, true)
	var front := SHED.z + SHED_SIZE.y / 2.0
	MeshKit.box(st, Vector3(12.0, 4.8, 0.08), Vector3(SHED.x - 4.0, 2.4, front + 0.03), STEEL.darkened(0.25))  # the sliding door, open a crack
	MeshKit.box(st, Vector3(1.2, 4.6, 0.06), Vector3(SHED.x + 2.6, 2.3, front + 0.02), Color(0.12, 0.12, 0.13))
	MeshKit.box(st, Vector3(SHED_SIZE.x, 0.25, 0.1), Vector3(SHED.x, top - 0.1, front + 0.05), RED)
	MeshKit.box(st, Vector3(1.0, 2.1, 0.06), Vector3(SHED.x + 11.0, 1.05, front + 0.03), WHITE)


## A grain bin: corrugated steel, its cone roof, the rings of it, the ladder.
func _bin(st: SurfaceTool, at: Vector3, snow: bool) -> void:
	var r := 4.5
	var wall := 7.5
	MeshKit.cylinder(st, r, wall, at + Vector3(0, wall / 2.0, 0), STEEL, STEEL, 16, Vector3.UP)
	for y in range(1, 8):
		MeshKit.cylinder(st, r + 0.03, 0.08, at + Vector3(0, y * wall / 8.0, 0), STEEL.darkened(0.15), STEEL.darkened(0.15), 16, Vector3.UP)
	var cone := SNOW if snow else STEEL.lightened(0.08)
	for i in 16:
		var t0 := TAU * i / 16.0
		var t1 := TAU * (i + 1) / 16.0
		var a := at + Vector3(cos(t0) * (r + 0.2), wall, sin(t0) * (r + 0.2))
		var b := at + Vector3(cos(t1) * (r + 0.2), wall, sin(t1) * (r + 0.2))
		var mid := (t0 + t1) / 2.0
		MeshKit.tri(st, a, b, at + Vector3(0, wall + 2.4, 0), Vector3(cos(mid), 1.0, sin(mid)), cone)
	MeshKit.cylinder(st, 0.5, 0.5, at + Vector3(0, wall + 2.5, 0), STEEL, STEEL, 8, Vector3.UP)
	MeshKit.box(st, Vector3(0.5, wall, 0.08), at + Vector3(0, wall / 2.0, r + 0.15), PIPE)


## The four drylot pens: pipe fence round them, the fence-line bunks along the front, the
## open-front shed over the back, a waterer between each two.
func _pens(st: SurfaceTool, snow: bool) -> void:
	var east := PEN_X + Farm.PENS * PEN_SIZE.x
	_flat(st, PEN_X, -PEN_SIZE.y, east, 0.0, 0.03, Color(0.62, 0.6, 0.6) if snow else DIRT)
	# The shed: its back wall, posts up the open front, the roof sloping down to the back.
	var back := -PEN_SIZE.y
	var front := back + PEN_SHED
	MeshKit.box(st, Vector3(east - PEN_X, 3.0, 0.2), Vector3((PEN_X + east) / 2.0, 1.5, back), STEEL.darkened(0.1))
	var lo := Vector3(PEN_X - 0.3, 3.1, back - 0.4)
	var hi := Vector3(east + 0.3, 4.3, front + 0.3)
	var roof := SNOW if snow else STEEL.darkened(0.05)
	MeshKit.quad(st, lo, Vector3(hi.x, lo.y, lo.z), hi, Vector3(lo.x, hi.y, hi.z), Vector3(0, 1, 0.2), roof)
	MeshKit.quad(st, lo, Vector3(hi.x, lo.y, lo.z), hi, Vector3(lo.x, hi.y, hi.z), Vector3(0, -1, -0.2), STEEL.darkened(0.4))
	MeshKit.box(st, Vector3(east - PEN_X + 0.6, 0.3, 0.12), Vector3((PEN_X + east) / 2.0, 4.15, front + 0.3), RED)
	for x in range(int(PEN_X), int(east) + 1, 6):
		MeshKit.box(st, Vector3(0.2, 4.2, 0.2), Vector3(x, 2.1, front), WOOD)
	# The fences: round the lot, and between the pens.
	for i in Farm.PENS + 1:
		var x := PEN_X + i * PEN_SIZE.x
		_pipe_fence(st, Vector3(x, 0, back + 0.1), Vector3(x, 0, 0.0))
	_pipe_fence(st, Vector3(PEN_X, 0, 0.0), Vector3(east, 0, 0.0), 2)  # (low over the bunks)
	# The bunks: concrete, the feed in them, a neck rail over.
	for i in Farm.PENS:
		var x0 := PEN_X + i * PEN_SIZE.x
		var c := Vector3(x0 + PEN_SIZE.x / 2.0, 0.0, 0.6)
		MeshKit.box(st, Vector3(PEN_SIZE.x - 0.3, 0.7, 1.0), c + Vector3(0, 0.35, 0), CONCRETE)
		MeshKit.box(st, Vector3(PEN_SIZE.x - 0.7, 0.04, 0.6), c + Vector3(0, 0.71, 0), Color(0.55, 0.47, 0.28))
		MeshKit.box(st, Vector3(PEN_SIZE.x, 0.08, 0.08), Vector3(c.x, 1.45, 0.05), PIPE)
		if i % 2 == 1:  # a waterer on the fence between two pens
			MeshKit.box(st, Vector3(1.0, 0.8, 1.0), Vector3(x0, 0.4, -6.0), Color(0.26, 0.42, 0.3))
	# The gate out of pen 1, to the trailer.
	MeshKit.box(st, Vector3(0.1, 1.5, 3.6), Vector3(PEN_X - 0.1, 0.9, -6.0), PIPE.lightened(0.15))


## A pipe fence from `a` to `b`: posts every 3 m, `rails` rails.
func _pipe_fence(st: SurfaceTool, a: Vector3, b: Vector3, rails := 5) -> void:
	var run := b - a
	var mid := (a + b) / 2.0
	var along_x := absf(run.x) > absf(run.z)
	for k in rails:
		var y := 0.35 + k * 0.28
		MeshKit.box(st, Vector3(absf(run.x) if along_x else 0.06, 0.06, 0.06 if along_x else absf(run.z)), mid + Vector3(0, y, 0), PIPE)
	var posts := maxi(1, int(run.length() / 3.0))
	for k in posts + 1:
		MeshKit.box(st, Vector3(0.1, 1.7, 0.1), a + run * k / posts + Vector3(0, 0.85, 0), PIPE.darkened(0.2))


## The pastures: wire fence on wood posts round each, the creek through the south one with
## trees along it.
func _pastures(st: SurfaceTool, snow: bool) -> void:
	for p: Rect2 in PASTURES:
		var corners := [Vector3(p.position.x, 0, p.position.y), Vector3(p.end.x, 0, p.position.y), Vector3(p.end.x, 0, p.end.y),
			Vector3(p.position.x, 0, p.end.y)]
		for k in 4:
			var a: Vector3 = corners[k]
			var b: Vector3 = corners[(k + 1) % 4]
			var run := b - a
			var posts := int(run.length() / 5.0)
			for i in posts + 1:
				MeshKit.box(st, Vector3(0.12, 1.3, 0.12), a + run * i / posts + Vector3(0, 0.65, 0), WOOD)
			for y: float in [0.55, 0.85, 1.15]:
				MeshKit.box(st, Vector3(absf(run.x) + 0.02, 0.025, absf(run.z) + 0.02), (a + b) / 2.0 + Vector3(0, y, 0), Color(0.2, 0.2, 0.2))
	# The creek, winding through the south pasture.
	var p: Rect2 = PASTURES[1]
	var last := Vector3(p.position.x - 40.0, 0.06, p.position.y + 50.0)
	for k in range(1, 15):
		var x := p.position.x - 40.0 + k * 18.0
		var next := Vector3(x, 0.06, p.position.y + 50.0 + sin(k * 0.8) * 14.0)
		var side := (next - last).cross(Vector3.UP).normalized() * 2.2
		MeshKit.quad(st, last - side, next - side, next + side, last + side, Vector3.UP, SNOW.darkened(0.12) if snow else WATER)
		last = next


## The windbreak behind the house and the yard (rows of spruce), the yard's shade trees, trees
## along the creek.
func _trees(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	for row in 2:
		for x in range(-110, -10, 7):
			_spruce(st, Vector3(x + row * 3.5 + rng.randf_range(-1.0, 1.0), 0.0, -62.0 - row * 7.0), rng.randf_range(8.0, 12.0))
		for z in range(-55, 30, 7):
			_spruce(st, Vector3(-96.0 - row * 7.0, 0.0, z + row * 3.5 + rng.randf_range(-1.0, 1.0)), rng.randf_range(8.0, 12.0))
	for at: Vector3 in [Vector3(-72.0, 0, 12.0), Vector3(-48.0, 0, 16.0), Vector3(-76.0, 0, -14.0), Vector3(-50.0, 0, -16.0),
			Vector3(-30.0, 0, 30.0), Vector3(-52.0, 0, 44.0)]:
		_tree(st, at, rng.randf_range(10.0, 14.0), rng)
	var p: Rect2 = PASTURES[1]
	for k in range(0, 15, 2):
		var x := p.position.x - 40.0 + k * 18.0 + rng.randf_range(-4.0, 4.0)
		_tree(st, Vector3(x, 0.0, p.position.y + 50.0 + sin(k * 0.8) * 14.0 + rng.randf_range(5.0, 9.0) * (1.0 if k % 4 == 0 else -1.0)),
			rng.randf_range(9.0, 15.0), rng)


## A spruce `tall` m: two cones of boughs on a short trunk.
func _spruce(st: SurfaceTool, at: Vector3, tall: float) -> void:
	var color := SPRUCE
	MeshKit.box(st, Vector3(0.4, 1.2, 0.4), at + Vector3(0, 0.6, 0), BARK)
	_cone(st, at + Vector3(0, 0.8, 0), tall * 0.32, tall * 0.62, color)
	_cone(st, at + Vector3(0, tall * 0.42, 0), tall * 0.24, tall * 0.58, color.lightened(0.04))
	if season_of(month) == "winter":
		_cone(st, at + Vector3(0, tall * 0.78, 0), tall * 0.1, tall * 0.22, SNOW)


static func _cone(st: SurfaceTool, base: Vector3, r: float, h: float, color: Color) -> void:
	for i in 8:
		var t0 := TAU * i / 8.0
		var t1 := TAU * (i + 1) / 8.0
		var a := base + Vector3(cos(t0) * r, 0, sin(t0) * r)
		var b := base + Vector3(cos(t1) * r, 0, sin(t1) * r)
		var mid := (t0 + t1) / 2.0
		MeshKit.tri(st, a, b, base + Vector3(0, h, 0), Vector3(cos(mid), r / h, sin(mid)), color)
		MeshKit.tri(st, a, b, base, Vector3.DOWN, color.darkened(0.3))


## A shade tree `tall` m: leaves on it for the season (green, the fall's colors), bare limbs
## in the winter and early spring.
func _tree(st: SurfaceTool, at: Vector3, tall: float, rng: RandomNumberGenerator) -> void:
	var trunk := tall * 0.4
	MeshKit.cylinder(st, tall * 0.035, trunk, at + Vector3(0, trunk / 2.0, 0), BARK, BARK, 6, Vector3.UP)
	var leaves := Color()
	match month:
		5, 6, 7, 8, 9:
			leaves = Color(0.22, 0.38, 0.14) if month < 9 else Color(0.3, 0.4, 0.16)
		10:
			leaves = [Color(0.72, 0.42, 0.12), Color(0.7, 0.58, 0.16), Color(0.55, 0.2, 0.1)][rng.randi() % 3]
		4:
			leaves = Color(0.45, 0.56, 0.26)
	if leaves == Color():  # bare: the limbs
		for k in 5:
			var turn := TAU * k / 5.0 + rng.randf() * 0.6
			var dir := Vector3(cos(turn), 1.3, sin(turn)).normalized()
			var length := tall * 0.45
			MeshKit.cylinder(st, tall * 0.014, length, at + Vector3(0, trunk * 0.85, 0) + dir * length / 2.0, BARK, BARK, 4, dir)
		return
	var r := tall * 0.32
	MeshKit.cylinder(st, r, tall * 0.34, at + Vector3(0, trunk + tall * 0.12, 0), leaves, leaves.lightened(0.05), 8, Vector3.UP)
	MeshKit.cylinder(st, r * 0.72, tall * 0.2, at + Vector3(0, trunk + tall * 0.38, 0), leaves.lightened(0.04), leaves.lightened(0.08), 8, Vector3.UP)


## The hay stack: round bales on their sides in rows, a second tier nested on top.
## The pastures' thistles: `shares` of each in them, as clumps of THISTLE_CLUMP plants
## scattered over it (the same spots each time, so more come as they spread). Rosettes, flat
## on the ground, in the spring and the fall; bolted, the summer: stalks with purple heads;
## the winter's under the snow.
func _build_thistles(shares: Array[float]) -> ArrayMesh:
	var season := season_of(month)
	if season == "winter":
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	var any := false
	for i in PASTURES.size():
		var r := PASTURES[i].grow(-3.0)
		rng.seed = 41 + i
		var clumps := roundi(shares[i] * THISTLE_CLUMPS)
		for c in clumps:
			var at := Vector3(r.position.x + rng.randf() * r.size.x, 0.0, r.position.y + rng.randf() * r.size.y)
			if i == 1 and absf(at.z - _creek_z(at.x)) < 4.0:
				continue
			for k in THISTLE_CLUMP:
				var p := at + Vector3(rng.randf_range(-1.6, 1.6), 0.0, rng.randf_range(-1.6, 1.6))
				var yaw := rng.randf() * TAU
				var size := rng.randf_range(0.7, 1.2)
				any = true
				if season == "summer" and month >= 6:
					var tall := 1.1 * size
					MeshKit.box(st, Vector3(0.05, tall, 0.05), p + Vector3(0, tall / 2.0, 0), THISTLE_LEAF, yaw)
					for leaf in 3:
						MeshKit.box(st, Vector3(0.5 * size, 0.03, 0.09), p + Vector3(0, 0.25 + leaf * 0.25 * size, 0), THISTLE_LEAF, yaw + leaf * 1.1)
					MeshKit.box(st, Vector3(0.12, 0.08, 0.12) * size, p + Vector3(0, tall - 0.02, 0), THISTLE_LEAF, yaw)
					MeshKit.box(st, Vector3(0.2, 0.14, 0.2) * size, p + Vector3(0, tall + 0.08 * size, 0), THISTLE_HEAD, yaw)
				else:
					for leaf in 4:
						MeshKit.box(st, Vector3(0.7 * size, 0.04, 0.16 * size), p + Vector3(0, 0.03, 0), THISTLE_LEAF, yaw + leaf * PI / 4.0)
	return _srgb(MeshKit.finish(st)) if any else null


## The creek's middle (z) at `x`, through the south pasture (as _pastures() draws it).
static func _creek_z(x: float) -> float:
	var p: Rect2 = PASTURES[1]
	var k := (x - (p.position.x - 40.0)) / 18.0
	var a := floori(k)
	return p.position.y + 50.0 + lerpf(sin(a * 0.8), sin((a + 1) * 0.8), k - a) * 14.0


func _build_hay(count: int) -> ArrayMesh:
	var st := MeshKit.begin()
	var r := 0.85
	var width := 1.5
	var row := 16  # bales a row
	var placed := 0
	var tier := 0
	while placed < count and tier < 3:
		var n := row - tier
		for k in n:
			if placed >= count:
				break
			var at := HAY + Vector3(0.0, r + tier * r * 1.7, k * 2.0 * r + tier * r)
			MeshKit.cylinder(st, r, width, at, Color(0.74, 0.64, 0.36), Color(0.62, 0.52, 0.28), 12, Vector3.RIGHT)
			placed += 1
		if placed < count and tier == 0 and count - placed > n:  # a second row beside the first
			for k in n:
				if placed >= count:
					break
				var at := HAY + Vector3(width + 0.1, r, k * 2.0 * r)
				MeshKit.cylinder(st, r, width, at, Color(0.74, 0.64, 0.36), Color(0.62, 0.52, 0.28), 12, Vector3.RIGHT)
				placed += 1
		tier += 1
	if placed == 0:
		return null
	return _srgb(MeshKit.finish(st))


## A stock trailer behind the pickup: aluminum, slatted along the top half, a tongue to the hitch.
static func _stock_trailer() -> ArrayMesh:
	var st := MeshKit.begin(true)
	var length := 7.2
	var c := Vector3(0, 0, -length / 2.0 - 0.6)  # (behind the pickup's hitch: its tail's at -z of the trailer's own)
	var alu := Color(0.8, 0.81, 0.82)
	MeshKit.box(st, Vector3(2.1, 1.9, length), c + Vector3(0, 1.45, 0), alu)
	MeshKit.box(st, Vector3(2.14, 0.05, length + 0.04), c + Vector3(0, 2.42, 0), alu.lightened(0.1))
	for y: float in [1.75, 2.05]:  # the slats' gaps
		MeshKit.box(st, Vector3(2.16, 0.1, length - 0.6), c + Vector3(0, y, 0), Color(0.08, 0.08, 0.09))
	MeshKit.box(st, Vector3(0.12, 0.12, 1.6), c + Vector3(0, 0.55, length / 2.0 + 0.8), Color(0.15, 0.15, 0.15))  # the tongue
	for z: float in [-0.6, 0.6]:
		for side: float in [-1.0, 1.0]:
			MeshKit.cylinder(st, 0.36, 0.24, c + Vector3(side * 0.95, 0.36, z - 1.0), Color(0.08, 0.08, 0.09), Color(0.6, 0.6, 0.6), 10)
	MeshKit.box(st, Vector3(2.0, 1.7, 0.05), c + Vector3(0, 1.4, -length / 2.0 - 0.03), alu.darkened(0.08))  # the back gate
	var mesh := _srgb(MeshKit.finish(st))
	var m := mesh.surface_get_material(0) as StandardMaterial3D
	m.roughness = 0.45
	m.metallic = 0.3
	return mesh
