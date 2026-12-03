class_name TrafficModels
extends RefCounted
## Low-poly traffic. Every model faces -Z, sits on y = 0 and is centered on its footprint.

const GLOSSY := ["car", "pickup", "semi", "grain_truck", "snowplow"]  ## painted steel (not a buggy, tractor or combine)
const TIRE := Color(0.06, 0.06, 0.06)
const GLASS := Color(0.12, 0.15, 0.18)
const PAINT := [
	Color(0.55, 0.08, 0.10), Color(0.12, 0.22, 0.45), Color(0.85, 0.85, 0.82), Color(0.15, 0.35, 0.22),
	Color(0.62, 0.55, 0.42), Color(0.35, 0.35, 0.37), Color(0.08, 0.08, 0.09), Color(0.58, 0.47, 0.18),
]
const SEMI_FRONT := -11.2  ## the bumper (Traffic.KINDS: 21.4 m long, centered 0.5 m forward)
const SEMI_TRAILER := -5.05  ## the trailer's nose
const SEMI_BACK := 10.2
const GRAIN_FRONT := -6.1  ## (Traffic.KINDS: 10.6 m long, centered 0.8 m forward)
const GRAIN_BACK := 4.5
const TRUCK_NOSE := 2.45  ## bumper to windshield
const TRUCK_CAB := 1.6
const SLEEPER := 1.5
const CAB_FLOOR := 1.05
const CAB_ROOF := 3.0
const SLEEPER_TOP := 3.75
const VAN_FLOOR := 1.2
const VAN_TOP := 4.1
const VAN_HALF := 1.3
const CHROME := Color(0.72, 0.73, 0.75)
const DARK := Color(0.1, 0.1, 0.11)
const VAN_WHITE := Color(0.88, 0.88, 0.86)
const AMBER := Color(0.95, 0.55, 0.1)
const RED_LENS := Color(0.6, 0.06, 0.05)
const VAN_MARKERS := [0.01, 0.5]  ## amber side markers, as shares of the trailer's length
const MARKER_Y := 1.55
const ROOF_LAMPS := [-0.6, -0.3, 0.0, 0.3, 0.6]  ## amber, across the front of the cab's roof
## Where lamps() puts the right-hand head and tail lamps (mirrored for the left), on each
## model's own face: its lamps, a hood, a cab, a box. A car's and a pickup's go by
## Traffic.KINDS's footprint.
const LAMPS := {
	"car": [Vector3(0.58, 0.56, -2.375), Vector3(0.58, 0.62, 2.375)],  # (on the nose and the tail, either side)
	"pickup": [Vector3(0.68, 0.8, -2.775), Vector3(0.86, 0.98, 2.775)],  # (the bed's corners)
	"semi": [Vector3(1.0, 1.13, SEMI_FRONT - 0.03), Vector3(1.05, 1.05, SEMI_BACK + 0.03)],
	"grain_truck": [Vector3(1.0, 1.13, GRAIN_FRONT - 0.03), Vector3(1.0, 1.15, GRAIN_BACK + 0.03)],
	"tractor": [Vector3(0.24, 1.5, -4.63), Vector3(0.95, 0.9, 4.63)],  # (the nose; the bar under the wagon's bed)
	"combine": [Vector3(0.7, 4.1, -2.43), Vector3(1.2, 1.4, 3.43)],  # (high on the cab; the body)
	"snowplow": [Vector3(0.9, 2.2, -4.355), Vector3(1.05, 1.4, 4.43)],  # (the plow lights over the blade; the tailgate)
}
const SEDAN_HALF := 0.9  ## a sedan's body, each side of its middle
const SEDAN_WHEELS := [-1.4, 1.42]
const PICKUP_HALF := 1.0
const PICKUP_WHEELS := [-1.75, 1.6]
const BUGGY_LEGS := [-2.3, -1.3]  ## the horse's fore and hind legs (z)
const TRACTOR_FRONT := -4.6  ## (Traffic.KINDS: 9.2 m long, centered)
const COMBINE_FRONT := -5.55  ## the corn head's snouts (Traffic.KINDS: 10.5 m long, 0.3 m forward)...
const COMBINE_CAB := -2.4  ## ...the cab's front...
const COMBINE_BACK := 4.95  ## ...and the straw spreader
const PLOW_FRONT := -4.65  ## the plow truck's bumper (Traffic.KINDS: 10.6 m long, 0.5 m forward)...
const PLOW_BACK := 4.4  ## ...and its tailgate
const BUGGY_HIP := 1.0  ## the horse's legs swing from this high (buggy.gdshader: HIP)...
const BUGGY_WHEEL := 0.6  ## ...and the buggy's wheels are this big, their axles this high (WHEEL)
## The amber beacon on the roof of the slow ones.
## The third brake light, high in the middle (on cars and light trucks since '86): on the
## sedan's deck lid, up the back of the pickup's cab.
const HIGH_STOP := {"car": Vector3(0, 0.88, 2.15), "pickup": Vector3(0, 1.78, -0.186)}
const NO_BRAKE_LIGHTS := ["buggy", "tractor", "combine"]
const SPRAY_SLICES := 5
const SPRAY_LENGTH := 9.0  ## m behind the back at 25 m/s (Traffic stretches it with the speed)
const BRAKE := Color(1.0, 0.1, 0.06)
const BEACONS := {"tractor": Vector3(0, 3.175, -2.2), "combine": Vector3(0, 4.425, -1.6), "snowplow": Vector3(0, 3.075, -1.55)}


static func build(kind: String, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := MeshKit.begin()
	st.set_smooth_group(-1)  # flat faces: crisp edges (smoothed, boxes and wheels go soft and blobby)
	match kind:
		"car":
			_sedan(st, PAINT[rng.randi() % PAINT.size()])
		"pickup":
			_pickup(st, PAINT[rng.randi() % PAINT.size()])
		"semi":
			_semi(st, PAINT[rng.randi() % PAINT.size()])
		"buggy":
			_buggy(st)
		"tractor":
			_tractor(st)
		"combine":
			_combine(st, rng)
		"grain_truck":
			_grain_truck(st, PAINT[rng.randi() % PAINT.size()])
		"snowplow":
			_snowplow(st)
	var mesh := MeshKit.finish(st)
	if kind in GLOSSY:  # (painted steel with the sky in it; MeshKit's own is matte)
		var m := mesh.surface_get_material(0) as StandardMaterial3D
		m.roughness = 0.3
		m.metallic = 0.2
	elif kind == "buggy":  # (the horse trots and the wheels turn as it goes: Traffic sets its travel)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/buggy.gdshader")
		mesh.surface_set_material(0, m)
	return mesh


## How far a buggy built by build() has gone, for its horse's stride and its wheels (0: standing).
static func set_travel(mesh: Mesh, meters: float) -> void:
	var m := mesh.surface_get_material(0) as ShaderMaterial
	if m:
		m.set_shader_parameter("travel", meters)


## Head and tail lights for night: white at the front, red at the back (a buggy's lantern
## and red flashers instead), unshaded so they shine in the dark. `length`/`width` are
## the vehicle's footprint; `center` where it sits along the model (Traffic.KINDS).
static func lamps(kind: String, spec: Dictionary) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back: float = spec.length / 2.0 + spec.center
	var white := Color(1.0, 0.97, 0.85)
	var red := Color(0.95, 0.08, 0.05)
	var amber := Color(1.0, 0.65, 0.15)
	var halos := PackedVector3Array()  # (and a halo round each: Glow)
	var halo_colors := PackedColorArray()
	match kind:
		"buggy":
			for at: Vector3 in [Vector3(0.82, 1.6, back - 1.8), Vector3(-0.82, 1.6, back - 1.8)]:
				MeshKit.box(st, Vector3(0.14, 0.14, 0.14), at, amber)
				halos.append(at)
				halo_colors.append(Glow.LANTERN)
			for at: Vector3 in [Vector3(0.55, 1.2, back + 0.02), Vector3(-0.55, 1.2, back + 0.02)]:
				MeshKit.box(st, Vector3(0.12, 0.12, 0.05), at, red)
				halos.append(at + Vector3(0, 0, 0.1))
				halo_colors.append(Glow.TAIL * 0.6)
		_:
			var right := _lamp_spots(kind, spec)
			for side: float in [-1.0, 1.0]:
				var mirror := Vector3(side, 1.0, 1.0)
				var head: Vector3 = right[0] * mirror
				var tail: Vector3 = right[1] * mirror
				MeshKit.box(st, Vector3(0.28, 0.14, 0.05), head, white)
				MeshKit.box(st, Vector3(0.22, 0.14, 0.05), tail, red)
				halos.append_array([head - Vector3(0, 0, 0.1), tail + Vector3(0, 0, 0.1)])
				halo_colors.append_array([Glow.HEAD, Glow.TAIL * 0.7])
			if BEACONS.has(kind):
				var beacon: Vector3 = BEACONS[kind]
				MeshKit.box(st, Vector3(0.5, 0.15, 0.25), beacon, amber)
				halos.append(beacon)
				halo_colors.append(Glow.LANTERN)
			if kind == "semi":
				# Amber markers down the trailer's sides and across the cab's roof, red
				# clearance lamps across the trailer's back (no halos: they're small).
				for side: float in [-1.0, 1.0]:
					for z: float in VAN_MARKERS:
						MeshKit.box(st, Vector3(0.04, 0.1, 0.14), Vector3(side * (VAN_HALF + 0.02), MARKER_Y, SEMI_TRAILER + z * (SEMI_BACK - SEMI_TRAILER)), amber)
				for x: float in [-1.15, -0.25, 0.0, 0.25, 1.15]:
					MeshKit.box(st, Vector3(0.1, 0.06, 0.05), Vector3(x, VAN_TOP - 0.125, SEMI_BACK + 0.03), red)
				for x: float in ROOF_LAMPS:
					MeshKit.box(st, Vector3(0.1, 0.07, 0.09), Vector3(x, CAB_ROOF + 0.035, _roof_lamps_z()), amber)
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, m)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(Glow.colored(halos, halo_colors, 0.45))
	return node


## The right-hand head and tail lamps' places (LAMPS, or the corners of the footprint).
static func _lamp_spots(kind: String, spec: Dictionary) -> Array:
	var y := 0.7 if kind == "car" else 1.0
	var half: float = spec.width / 2.0
	var front: float = -spec.length / 2.0 + spec.center
	var back: float = spec.length / 2.0 + spec.center
	return LAMPS.get(kind, [Vector3(half - 0.3, y, front - 0.03), Vector3(half - 0.25, y, back + 0.03)])


static var _brake_meshes := {}


## Brake lights, day or night: the tail lamps lit bright (over the night's dimmer ones) and
## a high stop lamp; hidden until Traffic shows them as it slows. null for a kind with none.
static func brake_lamps(kind: String, spec: Dictionary) -> MeshInstance3D:
	if kind in NO_BRAKE_LIGHTS:
		return null
	if not _brake_meshes.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tail: Vector3 = _lamp_spots(kind, spec)[1]
		var halos := PackedVector3Array()
		for side: float in [-1.0, 1.0]:
			var at := tail * Vector3(side, 1.0, 1.0)
			MeshKit.box(st, Vector3(0.25, 0.17, 0.06), at, BRAKE)
			halos.append(at + Vector3(0, 0, 0.1))
		if HIGH_STOP.has(kind):
			MeshKit.box(st, Vector3(0.36, 0.05, 0.05), HIGH_STOP[kind], BRAKE)
			halos.append(HIGH_STOP[kind] + Vector3(0, 0, 0.1))
		var mesh := st.commit()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		mesh.surface_set_material(0, m)
		_brake_meshes[kind] = [mesh, halos]
	var node := MeshInstance3D.new()
	node.mesh = _brake_meshes[kind][0]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halos: PackedVector3Array = _brake_meshes[kind][1]
	var colors := PackedColorArray()
	colors.resize(halos.size())
	colors.fill(Glow.TAIL)
	node.add_child(Glow.colored(halos, colors, 0.6))
	node.visible = false
	return node


static var _spray_meshes := {}
static var spray_material: ShaderMaterial  ## shared by every vehicle's spray (tinted by Traffic per condition)


## The spray off a wet road behind a vehicle (shaders/spray.gdshader): slices of mist across
## its back, from the tires back SPRAY_LENGTH m, rising and spreading as they go, and one
## down each side so it shows from beside it too. Its origin is the vehicle's back, so
## Traffic stretches it back with the speed (scale.z). Hidden until then.
static func spray(kind: String, spec: Dictionary) -> MeshInstance3D:
	if not _spray_meshes.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var half: float = spec.width / 2.0
		for i in SPRAY_SLICES:
			var f := float(i) / (SPRAY_SLICES - 1)  # 0 at the tires, 1 at the end
			var z := -1.2 + f * (SPRAY_LENGTH + 1.2)
			var w := half + 0.2 + f * 1.4
			var h := 0.9 + f * 1.8
			_spray_quad(st, Vector3(-w, 0.05, z), Vector3(w, 0.05, z), h, f)
		for side: float in [-1.0, 1.0]:
			_spray_quad(st, Vector3(side * (half + 0.1), 0.05, -1.2), Vector3(side * (half + 1.4), 0.05, SPRAY_LENGTH), 1.6, 0.35)
		_spray_meshes[kind] = st.commit()
	var pivot := MeshInstance3D.new()
	pivot.mesh = _spray_meshes[kind]
	pivot.material_override = _spray_material()
	pivot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.position = Vector3(0, 0, float(spec.length) / 2.0 + float(spec.center))
	pivot.visible = false
	return pivot


## The spray's color (the rain's haze) and how thick it is at its thickest.
static func set_spray_look(tint: Color, strength: float) -> void:
	_spray_material().set_shader_parameter("tint", tint)
	_spray_material().set_shader_parameter("strength", strength)


static func _spray_material() -> ShaderMaterial:
	if spray_material == null:
		spray_material = ShaderMaterial.new()
		spray_material.shader = preload("res://shaders/spray.gdshader")
	return spray_material


## One upright slice of spray from `a` to `b` (on the road), `height` tall, `back` (0..1) of
## the way along the plume.
static func _spray_quad(st: SurfaceTool, a: Vector3, b: Vector3, height: float, back: float) -> void:
	var up := Vector3.UP * height
	var color := Color(back, 0, 0)
	for v: Array in [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [b + up, Vector2(1, 1)], [a, Vector2(0, 0)], [b + up, Vector2(1, 1)], [a + up, Vector2(0, 1)]]:
		st.set_color(color)
		st.set_uv(v[1])
		st.add_vertex(v[0])


static func _wheels(st: SurfaceTool, half_track: float, zs: Array, radius: float, width := 0.22,
		hub := Color(0.55, 0.55, 0.56)) -> void:
	for z in zs:
		for x: float in [-half_track, half_track]:
			MeshKit.cylinder(st, radius, width, Vector3(x, radius, z), TIRE, TIRE, 8)
			# The wheel inside the tire, just proud of its sidewall.
			MeshKit.cylinder(st, radius * 0.58, 0.02, Vector3(x + signf(x) * (width / 2.0 + 0.005), radius, z), hub, hub, 8)


## A 90s sedan: a body lofted from a sloped nose over the hood to a raised deck, its shoulders
## rounded, the wheels in dark arches; a raked greenhouse with its pillars; grille, bumpers,
## lamps, mirrors and the doors' seams.
static func _sedan(st: SurfaceTool, paint: Color) -> void:
	var sill := paint.darkened(0.5)
	MeshKit.loft(st, [
		[-2.35, MeshKit.rounded(0.80, 0.32, 0.66, 0.08)],
		[-2.24, MeshKit.rounded(0.88, 0.27, 0.77, 0.09)],
		[-1.15, MeshKit.rounded(SEDAN_HALF, 0.25, 0.86, 0.09)],
		[1.30, MeshKit.rounded(SEDAN_HALF, 0.25, 0.88, 0.09)],
		[2.22, MeshKit.rounded(0.88, 0.28, 0.86, 0.09)],
		[2.35, MeshKit.rounded(0.82, 0.33, 0.80, 0.08)],
	], [DARK, sill, paint, paint, paint], [paint, paint])
	_cabin(st, 0.86, 1.40, Vector2(-1.15, 1.30), Vector2(-0.42, 0.78), 1.72, 1.42, paint)
	_face(st, -2.35, 0.80, 0.56, 0.30, Vector2(0.46, 0.62), 0.36, 0.58)
	_face(st, 2.35, 0.82, 0.62, 0.0, Vector2.ZERO, 0.40, 0.58)
	MeshKit.box(st, Vector3(0.3, 0.14, 0.01), Vector3(0, 0.52, 2.356), Color(0.85, 0.85, 0.8))  # the plate
	_doors(st, SEDAN_HALF, [-1.05, 0.08, 1.12], 0.33, 0.83)
	_mirrors(st, 0.86, 0.96, -0.98, paint)
	for z: float in SEDAN_WHEELS:
		_arch(st, SEDAN_HALF, z, 0.33)
	_wheels(st, SEDAN_HALF - 0.08, SEDAN_WHEELS, 0.33)


## A full-size pickup: the hood and cab lofted like a sedan's, a tall greenhouse, a chrome
## grille and bumpers, and an open bed (walls, a tailgate, the liner and the wheel wells in it).
static func _pickup(st: SurfaceTool, paint: Color) -> void:
	var sill := paint.darkened(0.5)
	MeshKit.loft(st, [
		[-2.75, MeshKit.rounded(0.90, 0.46, 0.94, 0.08)],
		[-2.62, MeshKit.rounded(0.98, 0.42, 1.08, 0.09)],
		[-1.30, MeshKit.rounded(PICKUP_HALF, 0.40, 1.16, 0.09)],
		[-0.12, MeshKit.rounded(PICKUP_HALF, 0.40, 1.16, 0.09)],
	], [DARK, sill, paint, paint, paint], [paint, paint])
	_cabin(st, 1.16, 1.86, Vector2(-1.30, -0.16), Vector2(-0.80, -0.22), 1.86, 1.62, paint)
	_face(st, -2.75, 0.90, 0.80, 0.42, Vector2(0.58, 0.9), 0.46, 0.68, CHROME)
	# The bed: its walls and tailgate in the paint, the liner, the wheel wells in it.
	var liner := Color(0.1, 0.1, 0.11)
	var bed := Vector2(-0.06, 2.75)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.07, 0.72, bed.y - bed.x), Vector3(side * (PICKUP_HALF - 0.035), 0.80, (bed.x + bed.y) / 2.0), paint)
		MeshKit.box(st, Vector3(0.09, 0.03, bed.y - bed.x), Vector3(side * (PICKUP_HALF - 0.035), 1.175, (bed.x + bed.y) / 2.0), liner)
		MeshKit.box(st, Vector3(0.28, 0.26, 0.95), Vector3(side * (PICKUP_HALF - 0.21), 0.92, PICKUP_WHEELS[1]), liner)
	MeshKit.box(st, Vector3(PICKUP_HALF * 2.0 - 0.14, 0.05, bed.y - bed.x - 0.12), Vector3(0, 0.79, (bed.x + bed.y) / 2.0), liner)
	MeshKit.box(st, Vector3(PICKUP_HALF * 2.0 - 0.14, 0.40, 0.07), Vector3(0, 0.96, bed.x + 0.035), paint)
	MeshKit.box(st, Vector3(PICKUP_HALF * 2.0 - 0.14, 0.56, 0.07), Vector3(0, 0.88, bed.y - 0.035), paint)  # the tailgate
	MeshKit.box(st, Vector3(PICKUP_HALF * 2.0, 0.16, 0.14), Vector3(0, 0.52, bed.y + 0.04), CHROME)
	MeshKit.box(st, Vector3(0.3, 0.14, 0.01), Vector3(0, 0.75, bed.y + 0.006), Color(0.85, 0.85, 0.8))  # the plate
	for side: float in [-1.0, 1.0]:  # the tail lamps up the bed's corners
		MeshKit.box(st, Vector3(0.2, 0.3, 0.02), Vector3(side * 0.86, 0.98, bed.y + 0.01), RED_LENS)
	_doors(st, PICKUP_HALF, [-1.22, -0.18], 0.48, 1.12)
	_mirrors(st, 0.94, 1.32, -1.15, paint)
	for z: float in PICKUP_WHEELS:
		_arch(st, PICKUP_HALF, z, 0.38)
	_wheels(st, PICKUP_HALF - 0.1, PICKUP_WHEELS, 0.38, 0.26)


## A car's face at `z` (its front if negative): a bumper across it, a pair of lamps
## `lamp_x` out at `lamp_y` (white in front, red behind: lamps() lights them at night) and,
## in front, a grille `grille_half` wide over `grille_y` between them.
static func _face(st: SurfaceTool, z: float, half: float, lamp_y: float, grille_half: float, grille_y: Vector2,
		bumper_y: float, lamp_x: float, bumper := DARK) -> void:
	var out := signf(z)
	MeshKit.box(st, Vector3(half * 2.0 + 0.1, 0.14, 0.12), Vector3(0, bumper_y, z + out * 0.04), bumper)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.28, 0.12, 0.02), Vector3(side * lamp_x, lamp_y, z + out * 0.006),
			Color(0.92, 0.9, 0.82) if out < 0.0 else RED_LENS)
	if grille_half > 0.0:
		MeshKit.box(st, Vector3(grille_half * 2.0, grille_y.y - grille_y.x, 0.02), Vector3(0, (grille_y.x + grille_y.y) / 2.0, z + out * 0.006),
			Color(0.07, 0.07, 0.08))
		for y: float in [grille_y.x + 0.25 * (grille_y.y - grille_y.x), grille_y.x + 0.6 * (grille_y.y - grille_y.x)]:
			MeshKit.box(st, Vector3(grille_half * 2.0, 0.02, 0.01), Vector3(0, y, z + out * 0.018), Color(0.3, 0.3, 0.32))


## The doors' seams down a body's sides (`half` out) at each z, from `y0` to `y1`.
static func _doors(st: SurfaceTool, half: float, zs: Array, y0: float, y1: float) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in zs:
			var x := side * (half + 0.004)
			MeshKit.quad(st, Vector3(x, y0, z - 0.012), Vector3(x, y0, z + 0.012), Vector3(x, y1, z + 0.012), Vector3(x, y1, z - 0.012),
				Vector3(side, 0, 0), Color(0.05, 0.05, 0.06))


## Door mirrors at the corners of the windshield: a stalk out from the glass `x0` out, the
## mirror on it, at `y` and `z`.
static func _mirrors(st: SurfaceTool, x0: float, y: float, z: float, paint: Color) -> void:
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.1, 0.03, 0.04), Vector3(side * (x0 + 0.05), y - 0.04, z), DARK)
		MeshKit.box(st, Vector3(0.06, 0.12, 0.18), Vector3(side * (x0 + 0.12), y, z), paint)


## A wheel arch: a dark half disc on each side of a body `half` out, round the top of the
## wheel at `z` (its tire stands proud of it, so the wheel's seen in it).
static func _arch(st: SurfaceTool, half: float, z: float, radius: float) -> void:
	var r := radius + 0.07
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * (half + 0.008), radius, z)
		for i in 8:
			var a0 := PI * i / 8.0
			var a1 := PI * (i + 1) / 8.0
			MeshKit.tri(st, c, c + Vector3(0, sin(a0), cos(a0)) * r, c + Vector3(0, sin(a1), cos(a1)) * r, Vector3(side, 0, 0),
				Color(0.03, 0.03, 0.035))


## A car's cabin from y0 to y1: glass all round, narrower and shorter at the top
## (`top` z span over `bottom`'s: the windshield and back glass raked), a painted roof.
static func _cabin(st: SurfaceTool, y0: float, y1: float, bottom: Vector2, top: Vector2, w0: float, w1: float,
		roof: Color) -> void:
	var b: Array[Vector3] = [Vector3(-w0 / 2, y0, bottom.x), Vector3(w0 / 2, y0, bottom.x), Vector3(w0 / 2, y0, bottom.y), Vector3(-w0 / 2, y0, bottom.y)]
	var t: Array[Vector3] = [Vector3(-w1 / 2, y1, top.x), Vector3(w1 / 2, y1, top.x), Vector3(w1 / 2, y1, top.y), Vector3(-w1 / 2, y1, top.y)]
	MeshKit.quad(st, b[0], b[1], t[1], t[0], Vector3(0, 0.5, -1), GLASS)  # windshield
	MeshKit.quad(st, b[2], b[3], t[3], t[2], Vector3(0, 0.5, 1), GLASS)  # back glass
	MeshKit.quad(st, b[1], b[2], t[2], t[1], Vector3(1, 0.2, 0), GLASS)
	MeshKit.quad(st, b[3], b[0], t[0], t[3], Vector3(-1, 0.2, 0), GLASS)
	MeshKit.quad(st, t[0], t[1], t[2], t[3], Vector3.UP, roof)
	# The pillars: up the windshield's edges, the back glass's (broader) and between the side windows.
	for x: float in [-1.0, 1.0]:
		var side_out := Vector3(x, 0.2, 0).normalized() * 0.006
		for edge: Array in [[b[1], t[1], 1.0, 0.07], [b[2], t[2], -1.0, 0.16]]:
			var lo: Vector3 = edge[0] * Vector3(x, 1, 1) + side_out
			var hi: Vector3 = edge[1] * Vector3(x, 1, 1) + side_out
			var along := Vector3(0, 0, float(edge[2]) * float(edge[3]))
			MeshKit.quad(st, lo, lo + along, hi + along, hi, Vector3(x, 0.2, 0), roof)
	for x: float in [-1.0, 1.0]:
		var mid := (b[1].z + b[2].z) / 2.0
		var top_mid := (t[1].z + t[2].z) / 2.0
		var p0 := Vector3(x * (w0 / 2 + 0.005), y0, mid)
		var p1 := Vector3(x * (w1 / 2 + 0.005), y1, top_mid)
		MeshKit.quad(st, p0 - Vector3(0, 0, 0.07), p0 + Vector3(0, 0, 0.07), p1 + Vector3(0, 0, 0.07), p1 - Vector3(0, 0, 0.07),
			Vector3(x, 0, 0), roof)


## A semi: a long-hood tractor with a sleeper (SEMI_*: where it ends and the trailer starts),
## coupled at the fifth wheel to a 50-foot dry van.
static func _semi(st: SurfaceTool, paint: Color) -> void:
	var front := SEMI_FRONT
	_truck_front(st, paint, front)
	var cab_back := front + TRUCK_NOSE + TRUCK_CAB
	# A mid-roof sleeper behind the cab, the roof faired up to it.
	MeshKit.box(st, Vector3(2.44, SLEEPER_TOP - CAB_FLOOR, SLEEPER), Vector3(0, (SLEEPER_TOP + CAB_FLOOR) / 2.0, cab_back + SLEEPER / 2.0), paint)
	_slab(st, 1.14, cab_back - 1.2, cab_back, CAB_ROOF, CAB_ROOF + 0.02, SLEEPER_TOP, paint)
	for x: float in ROOF_LAMPS:
		MeshKit.box(st, Vector3(0.08, 0.06, 0.07), Vector3(x, CAB_ROOF + 0.03, _roof_lamps_z()), AMBER)
	var gap := cab_back + SLEEPER + 0.2  # between the sleeper and the trailer: the stacks
	for x: float in [-1.1, 1.1]:
		MeshKit.cylinder(st, 0.09, 3.45, Vector3(x, 2.675, gap), CHROME, CHROME, 6, Vector3.UP)
	# The frame, the fifth wheel under the trailer's kingpin, the drive tandem under that.
	var fifth := SEMI_TRAILER + 0.9
	MeshKit.box(st, Vector3(0.9, 0.28, fifth + 1.4 - front - 0.25), Vector3(0, 0.8, (front + 0.25 + fifth + 1.4) / 2.0), DARK)
	MeshKit.box(st, Vector3(1.3, 0.25, 1.1), Vector3(0, 1.07, fifth), DARK)
	_flaps(st, fifth + 1.48)
	_wheels(st, 1.0, [front + 1.1], 0.5, 0.35)
	_wheels(st, 0.95, [fifth - 0.45, fifth + 0.85], 0.5, 0.55)
	_van(st, SEMI_TRAILER, SEMI_BACK)


## Where the semi's roof lamps sit: on the cab's roof, just ahead of the fairing.
static func _roof_lamps_z() -> float:
	return SEMI_FRONT + TRUCK_NOSE + TRUCK_CAB - 1.2 - 0.07


## A truck's nose and day cab from the bumper at z = `front` back: bumper, a sloping hood
## between the fenders, a chrome grille, the cab and its glass, mirrors, the fuel tanks.
static func _truck_front(st: SurfaceTool, paint: Color, front: float) -> void:
	var hood_end := front + TRUCK_NOSE - 0.15
	var cab_back := front + TRUCK_NOSE + TRUCK_CAB
	MeshKit.box(st, Vector3(2.5, 0.38, 0.25), Vector3(0, 0.72, front + 0.125), CHROME)
	_slab(st, 0.75, front + 0.25, hood_end, 0.95, 1.85, 2.05, paint)
	MeshKit.box(st, Vector3(1.2, 0.85, 0.04), Vector3(0, 1.4, front + 0.23), CHROME)  # grille
	MeshKit.box(st, Vector3(1.0, 0.65, 0.02), Vector3(0, 1.4, front + 0.2), DARK)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.5, 0.2, 1.8), Vector3(side, 1.13, front + 0.9), paint)  # fender
		MeshKit.box(st, Vector3(0.3, 0.14, 0.04), Vector3(side, 1.13, front - 0.01), Color(0.92, 0.9, 0.82))
		MeshKit.box(st, Vector3(0.22, 0.04, 0.04), Vector3(side * 1.26, 2.45, hood_end + 0.25), DARK)  # mirror arm
		MeshKit.box(st, Vector3(0.1, 0.45, 0.2), Vector3(side * 1.42, 2.45, hood_end + 0.25), DARK)
		MeshKit.cylinder(st, 0.3, 1.3, Vector3(side * 1.05, 0.68, cab_back - 0.75), CHROME, CHROME, 8, Vector3.BACK)
	MeshKit.box(st, Vector3(2.4, 2.2 - CAB_FLOOR, TRUCK_CAB + 0.15), Vector3(0, (2.2 + CAB_FLOOR) / 2.0, cab_back - (TRUCK_CAB + 0.15) / 2.0), paint)
	_cabin(st, 2.2, CAB_ROOF, Vector2(hood_end + 0.03, cab_back), Vector2(hood_end + 0.4, cab_back), 2.36, 2.28, paint)


## A slab `half_w` either side of x = 0 from z0 to z1 (z0 < z1), its bottom at y0, its top
## sloping from y_front over z0 to y_back over z1 (a hood, a roof fairing).
static func _slab(st: SurfaceTool, half_w: float, z0: float, z1: float, y0: float, y_front: float, y_back: float,
		color: Color) -> void:
	var b: Array[Vector3] = [Vector3(-half_w, y0, z0), Vector3(half_w, y0, z0), Vector3(half_w, y0, z1), Vector3(-half_w, y0, z1)]
	var t: Array[Vector3] = [Vector3(-half_w, y_front, z0), Vector3(half_w, y_front, z0), Vector3(half_w, y_back, z1), Vector3(-half_w, y_back, z1)]
	MeshKit.quad(st, t[0], t[1], t[2], t[3], Vector3(0, z1 - z0, y_front - y_back), color)
	MeshKit.quad(st, b[0], b[1], b[2], b[3], Vector3.DOWN, color)
	MeshKit.quad(st, b[0], b[1], t[1], t[0], Vector3.FORWARD, color)
	MeshKit.quad(st, b[3], b[2], t[2], t[3], Vector3.BACK, color)
	MeshKit.quad(st, b[1], b[2], t[2], t[1], Vector3.RIGHT, color)
	MeshKit.quad(st, b[0], b[3], t[3], t[0], Vector3.LEFT, color)


## Flat panels side by side in one plane (no two overlap, so nothing flickers): from
## `corner`, each [length, color] of `runs` laid along `along` (a unit vector), `up` tall.
static func _strip(st: SurfaceTool, corner: Vector3, along: Vector3, up: Vector3, out: Vector3, runs: Array) -> void:
	var p := corner
	for run: Array in runs:
		var q := p + along * float(run[0])
		MeshKit.quad(st, p, q, q + up, p + up, out, run[1])
		p = q


## [length, color] runs over `total` m: `piece` long, alternating `a` and `b` (the last
## one cut to fit).
static func _alternating(total: float, piece: float, a: Color, b: Color) -> Array:
	var runs := []
	var done := 0.0
	while done < total - 0.001:
		var l := minf(piece, total - done)
		runs.append([l, a if runs.size() % 2 == 0 else b])
		done += l
	return runs


## A dry van from z0 (its nose) to z1: ribbed white sides over a dark bottom rail with red
## and white reflective tape, two rear doors with their lock rods, the rear sill and
## underride bar, the landing gear, the tandem under the back.
static func _van(st: SurfaceTool, z0: float, z1: float) -> void:
	var length := z1 - z0
	var post := Color(0.74, 0.75, 0.74)
	var rail := Color(0.28, 0.28, 0.29)
	var panels := []  # 12 panels between 13 posts
	var panel := (length - 13 * 0.08) / 12.0
	for i in 12:
		panels.append_array([[0.08, post], [panel, VAN_WHITE]])
	panels.append([0.08, post])
	for side: float in [-1.0, 1.0]:
		var x := side * VAN_HALF
		var out := Vector3(side, 0, 0)
		var y := VAN_FLOOR
		for row: Array in [[0.07, [[length, rail]]], [0.07, _alternating(length, 0.75, RED_LENS, Color(0.92, 0.92, 0.9))],
				[0.11, [[length, rail]]], [VAN_TOP - 0.12 - VAN_FLOOR - 0.25, panels], [0.12, [[length, Color(0.8, 0.8, 0.8)]]]]:
			_strip(st, Vector3(x, y, z0), Vector3.BACK, Vector3(0, row[0], 0), out, row[1])
			y += float(row[0])
		for share: float in VAN_MARKERS:
			MeshKit.box(st, Vector3(0.03, 0.08, 0.12), Vector3(side * (VAN_HALF + 0.01), MARKER_Y, z0 + share * length), AMBER)
	var w := VAN_HALF * 2.0
	MeshKit.quad(st, Vector3(-VAN_HALF, VAN_FLOOR, z0), Vector3(VAN_HALF, VAN_FLOOR, z0), Vector3(VAN_HALF, VAN_TOP, z0),
		Vector3(-VAN_HALF, VAN_TOP, z0), Vector3.FORWARD, VAN_WHITE)
	MeshKit.quad(st, Vector3(-VAN_HALF, VAN_TOP, z0), Vector3(VAN_HALF, VAN_TOP, z0), Vector3(VAN_HALF, VAN_TOP, z1),
		Vector3(-VAN_HALF, VAN_TOP, z1), Vector3.UP, Color(0.8, 0.8, 0.8))
	MeshKit.quad(st, Vector3(-VAN_HALF, VAN_FLOOR, z0), Vector3(VAN_HALF, VAN_FLOOR, z0), Vector3(VAN_HALF, VAN_FLOOR, z1),
		Vector3(-VAN_HALF, VAN_FLOOR, z1), Vector3.DOWN, DARK)
	# The back: two doors (each with two lock rods) in a frame, a header above.
	var frame := Color(0.55, 0.56, 0.57)
	var door := Color(0.85, 0.85, 0.83)
	var rod := Color(0.42, 0.42, 0.43)
	var leaf := [[0.25, door], [0.035, rod], [0.6, door], [0.035, rod], [0.25, door]]
	var doors := [[0.12, frame]] + leaf + [[0.02, Color(0.2, 0.2, 0.2)]] + leaf + [[0.12, frame]]
	var header := 0.25
	_strip(st, Vector3(-VAN_HALF, VAN_FLOOR, z1), Vector3.RIGHT, Vector3(0, VAN_TOP - header - VAN_FLOOR, 0), Vector3.BACK, doors)
	_strip(st, Vector3(-VAN_HALF, VAN_TOP - header, z1), Vector3.RIGHT, Vector3(0, header, 0), Vector3.BACK, [[w, frame]])
	MeshKit.box(st, Vector3(w, 0.3, 0.18), Vector3(0, VAN_FLOOR - 0.15, z1 - 0.09), frame)  # sill
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.22, 0.12, 0.04), Vector3(side * (VAN_HALF - 0.25), 1.05, z1 + 0.01), RED_LENS)
		MeshKit.box(st, Vector3(0.1, 0.34, 0.1), Vector3(side * 0.8, 0.73, z1 - 0.12), DARK)  # underride posts
	for i in 5:  # the underride bar, taped red and white
		MeshKit.box(st, Vector3(0.48, 0.12, 0.14), Vector3(-0.96 + i * 0.48, 0.5, z1 - 0.12), RED_LENS if i % 2 == 0 else Color(0.9, 0.9, 0.88))
	# Landing gear, wound up, behind the tractor.
	var legs := z0 + 3.75
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.12, VAN_FLOOR - 0.35, 0.12), Vector3(side * 0.85, (VAN_FLOOR + 0.35) / 2.0, legs), DARK)
		MeshKit.box(st, Vector3(0.28, 0.05, 0.28), Vector3(side * 0.85, 0.325, legs), DARK)
	MeshKit.box(st, Vector3(1.58, 0.06, 0.06), Vector3(0, 0.9, legs), DARK)
	# The tandem on its slider, near the back.
	var axle := z1 - 2.6
	MeshKit.box(st, Vector3(1.0, 0.25, 3.2), Vector3(0, VAN_FLOOR - 0.125, axle + 0.35), DARK)
	_flaps(st, axle + 1.25 + 0.68)
	_wheels(st, 0.95, [axle, axle + 1.25], 0.5, 0.55)


## Mud flaps behind the wheels, hung from a bar whose back is at z.
static func _flaps(st: SurfaceTool, z: float) -> void:
	MeshKit.box(st, Vector3(2.0, 0.08, 0.08), Vector3(0, 0.91, z - 0.04), DARK)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.55, 0.62, 0.03), Vector3(side * 0.95, 0.56, z - 0.04), DARK)


static func _buggy(st: SurfaceTool) -> void:
	# Horse in front (-Z), the buggy behind: a black box under a rounded roof, on the four
	# spoked wheels, an orange slow-moving-vehicle triangle on its back. UV.x marks what moves
	# (buggy.gdshader): +1 and -1 the legs (a trot's two diagonal pairs, swinging opposite
	# ways), 2 a wheel; UV.y the z of what it turns about.
	st.set_uv(Vector2.ZERO)
	_horse(st)
	var black := Color(0.06, 0.06, 0.07)
	var glass := Color(0.16, 0.18, 0.21)
	var front := -0.05
	var back := 1.85
	MeshKit.loft(st, [[front, MeshKit.rounded(0.675, 0.85, 2.14, 0.04)], [back, MeshKit.rounded(0.675, 0.85, 2.14, 0.04)]],
		[black, black, black, black, black], [black, black])
	# The roof: arched, over the front a little.
	var roof := PackedVector2Array([Vector2(0, 2.12), Vector2(0.70, 2.12), Vector2(0.72, 2.17), Vector2(0.62, 2.27),
		Vector2(0.36, 2.33), Vector2(0, 2.35)])
	MeshKit.loft(st, [[front - 0.22, roof], [back + 0.05, roof]], [black, black, black, black, black], [black, black])
	# The front: the windshield, the dash under it, the splashboard and the floor out to it.
	MeshKit.box(st, Vector3(1.1, 0.5, 0.02), Vector3(0, 1.78, front - 0.01), glass)
	MeshKit.box(st, Vector3(1.24, 0.32, 0.04), Vector3(0, 1.08, front - 0.32), black)
	MeshKit.box(st, Vector3(1.3, 0.05, 0.32), Vector3(0, 0.88, front - 0.16), black)
	# A window in each side, up front, and two in the back.
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.02, 0.36, 0.42), Vector3(side * 0.68, 1.78, 0.3), glass)
		MeshKit.box(st, Vector3(0.32, 0.26, 0.02), Vector3(side * 0.3, 1.86, back + 0.01), glass)
		# The lanterns' brackets, out from the front corners (lamps() hangs the lit lantern there).
		MeshKit.box(st, Vector3(0.12, 0.03, 0.03), Vector3(side * 0.73, 1.52, 0.05), black)
		MeshKit.box(st, Vector3(0.11, 0.12, 0.11), Vector3(side * 0.82, 1.6, 0.05), Color(0.12, 0.11, 0.09))
		MeshKit.box(st, Vector3(0.1, 0.1, 0.02), Vector3(side * 0.55, 1.2, back + 0.011), RED_LENS)
	# The running gear: the axles and their springs under the box.
	for z: float in [0.2, 1.6]:
		MeshKit.box(st, Vector3(1.4, 0.06, 0.06), Vector3(0, BUGGY_WHEEL, z), black)
		MeshKit.box(st, Vector3(1.0, 0.2, 0.08), Vector3(0, 0.75, z), black)
	# The shafts, from the dash to the horse's collar.
	for side: float in [-1.0, 1.0]:
		var a := Vector3(side * 0.44, 1.05, front - 0.3)
		var b := Vector3(side * 0.34, 1.32, BUGGY_LEGS[0] - 0.08)
		MeshKit.cylinder(st, 0.025, a.distance_to(b), (a + b) / 2.0, Color(0.15, 0.12, 0.1), Color(0.15, 0.12, 0.1), 4, b - a)
	_spoked_wheels(st, 0.72, [0.2, 1.6])
	st.set_uv(Vector2.ZERO)
	# SMV emblem: an orange triangle with a red border, facing backward (+Z).
	var emblem := Vector3(0, 1.4, back + 0.02)
	MeshKit.tri(st, emblem + Vector3(-0.4, -0.3, 0), emblem + Vector3(0.4, -0.3, 0), emblem + Vector3(0, 0.38, 0),
		Vector3.BACK, Color(0.85, 0.08, 0.05))
	emblem.z += 0.01
	MeshKit.tri(st, emblem + Vector3(-0.28, -0.22, 0), emblem + Vector3(0.28, -0.22, 0), emblem + Vector3(0, 0.26, 0),
		Vector3.BACK, Color(1.0, 0.45, 0.05))


## A bay standardbred in harness, nose at -3.1: a barrel lofted from the rump to the chest, the
## neck up and forward from the withers, a head tapering down to the muzzle, ears, a black
## mane and tail and legs (lower legs black, as a bay's are), the collar and saddle band.
static func _horse(st: SurfaceTool) -> void:
	var bay := Color(0.36, 0.2, 0.1)
	var black := Color(0.07, 0.06, 0.06)
	var harness := Color(0.05, 0.05, 0.05)
	var coat: Array = [bay.darkened(0.2), bay, bay, bay.lightened(0.06), bay.lightened(0.06)]
	MeshKit.loft(st, [
		[-1.12, MeshKit.rounded(0.15, 1.08, 1.40, 0.06)],
		[-1.24, MeshKit.rounded(0.25, 0.94, 1.50, 0.1)],
		[-1.6, MeshKit.rounded(0.28, 0.88, 1.47, 0.1)],
		[-2.05, MeshKit.rounded(0.28, 0.88, 1.5, 0.1)],
		[-2.36, MeshKit.rounded(0.25, 0.95, 1.57, 0.09)],
		[-2.5, MeshKit.rounded(0.18, 1.06, 1.5, 0.07)],
	], coat, [bay, bay])
	MeshKit.loft(st, [  # the neck
		[-2.28, MeshKit.rounded(0.15, 1.28, 1.62, 0.05)],
		[-2.55, MeshKit.rounded(0.13, 1.5, 1.86, 0.05)],
		[-2.74, MeshKit.rounded(0.11, 1.72, 2.04, 0.04)],
	], coat, [bay, bay])
	MeshKit.loft(st, [  # the head
		[-2.68, MeshKit.rounded(0.11, 1.8, 2.07, 0.04)],
		[-2.9, MeshKit.rounded(0.1, 1.66, 1.93, 0.04)],
		[-3.1, MeshKit.rounded(0.08, 1.5, 1.68, 0.03)],
	], coat, [bay, black])
	MeshKit.loft(st, [  # the mane, along the top of the neck
		[-2.26, MeshKit.rounded(0.035, 1.6, 1.68, 0.01)],
		[-2.72, MeshKit.rounded(0.035, 2.02, 2.11, 0.01)],
	], [black, black, black, black, black], [black, black])
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.04, 0.13, 0.06), Vector3(side * 0.07, 2.12, -2.72), bay.darkened(0.15))  # ears
	MeshKit.cylinder(st, 0.055, 0.7, Vector3(0, 1.08, -1.02), black, black, 4, Vector3(0, -0.92, 0.39))  # the tail
	# The harness: the collar round the neck's foot and the saddle band round the barrel.
	MeshKit.loft(st, [[-2.33, MeshKit.rounded(0.18, 1.24, 1.7, 0.06)], [-2.43, MeshKit.rounded(0.17, 1.27, 1.74, 0.06)]],
		[harness, harness, harness, harness, harness], [harness, harness])
	MeshKit.loft(st, [[-1.94, MeshKit.rounded(0.295, 0.86, 1.52, 0.1)], [-2.04, MeshKit.rounded(0.295, 0.86, 1.52, 0.1)]],
		[harness, harness, harness, harness, harness], [harness, harness])
	# The legs, each tagged for buggy.gdshader to swing about its hip: the trot's diagonal
	# pairs (near fore with off hind) swing together.
	for x: float in [-0.15, 0.15]:
		for z: float in BUGGY_LEGS:
			st.set_uv(Vector2(1.0 if (x < 0.0) == (z == BUGGY_LEGS[0]) else -1.0, z))
			MeshKit.box(st, Vector3(0.13, 0.46, 0.17), Vector3(x, BUGGY_HIP - 0.23, z), bay)
			MeshKit.box(st, Vector3(0.08, 0.5, 0.09), Vector3(x, 0.3, z), black)
			MeshKit.box(st, Vector3(0.1, 0.07, 0.12), Vector3(x, 0.035, z - 0.01), Color(0.04, 0.04, 0.04))
	st.set_uv(Vector2.ZERO)


## A buggy's wheels: a rim, six spokes and a hub each (open, so they're seen to turn),
## marked for buggy.gdshader to turn about their axles.
static func _spoked_wheels(st: SurfaceTool, half_track: float, zs: Array) -> void:
	var wood := Color(0.11, 0.10, 0.09)
	var r := BUGGY_WHEEL
	for z: float in zs:
		st.set_uv(Vector2(2.0, z))
		for x: float in [-half_track, half_track]:
			var hub := Vector3(x, r, z)
			for i in 10:  # the rim
				var p0 := hub + Vector3(0.0, cos(TAU * i / 10.0), sin(TAU * i / 10.0)) * (r - 0.03)
				var p1 := hub + Vector3(0.0, cos(TAU * (i + 1) / 10.0), sin(TAU * (i + 1) / 10.0)) * (r - 0.03)
				MeshKit.cylinder(st, 0.03, p0.distance_to(p1) + 0.02, (p0 + p1) / 2.0, wood, wood, 4, p1 - p0)
			for i in 3:  # the spokes, through the hub
				MeshKit.cylinder(st, 0.015, (r - 0.04) * 2.0, hub, wood, wood, 4, Vector3(0.0, cos(PI * i / 3.0), sin(PI * i / 3.0)))
			MeshKit.cylinder(st, 0.07, 0.12, hub, wood, wood, 6)
	st.set_uv(Vector2.ZERO)


## A combine on the road with its corn head on (wider than the lane): the head's snouts, the
## feeder house up to a lofted body, the flared grain tank on top with the unloading auger
## folded along it, a glass cab out front with its ladder, the radiator screen and the
## straw spreader behind, lugged drive tires.
static func _combine(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var body := Color(0.13, 0.42, 0.14) if rng.randf() < 0.6 else Color(0.62, 0.08, 0.06)
	var trim := body.darkened(0.4)
	var yellow := Color(0.85, 0.72, 0.12)
	var white := Color(0.9, 0.9, 0.88)
	# The corn head: a trough across, eight snouts pointing ahead and down.
	var head := COMBINE_FRONT + 0.85
	MeshKit.box(st, Vector3(4.2, 0.6, 0.6), Vector3(0, 1.05, head + 0.3), body)
	MeshKit.box(st, Vector3(4.1, 0.12, 0.62), Vector3(0, 1.41, head + 0.3), trim)
	for i in 8:
		var x := -1.84 + i * 0.526
		var tip := Vector3(x, 0.55, COMBINE_FRONT)
		var w := 0.22
		var b0 := Vector3(x - w, 0.78, head)
		var b1 := Vector3(x + w, 0.78, head)
		var t0 := Vector3(x, 1.3, head)
		MeshKit.tri(st, b0, t0, tip, Vector3(-1, 0.4, -0.3), yellow if i % 2 == 0 else body)
		MeshKit.tri(st, t0, b1, tip, Vector3(1, 0.4, -0.3), yellow if i % 2 == 0 else body)
		MeshKit.tri(st, b0, b1, tip, Vector3(0, -1, -0.2), DARK)
	# The feeder house up to the body, the body, the grain tank.
	_slab(st, 0.65, head + 0.55, -2.25, 0.85, 1.45, 2.35, body)
	MeshKit.loft(st, [
		[-2.3, MeshKit.rounded(1.3, 0.95, 2.9, 0.12)],
		[-1.6, MeshKit.rounded(1.42, 0.8, 3.0, 0.15)],
		[3.1, MeshKit.rounded(1.42, 0.8, 3.0, 0.15)],
		[3.4, MeshKit.rounded(1.3, 0.95, 2.8, 0.12)],
	], [DARK, trim, body, body, body], [body, body])
	var tank := PackedVector2Array([Vector2(0, 3.0), Vector2(1.3, 3.0), Vector2(1.62, 3.72), Vector2(1.66, 3.92), Vector2(1.5, 3.96), Vector2(0, 3.96)])
	MeshKit.loft(st, [[-0.4, tank], [2.7, tank]], [body, body, body, trim, trim], [body, body])
	# The cab: glass on posts, a white roof over it with the beacon.
	var cab := Vector2(COMBINE_CAB, -0.85)
	MeshKit.box(st, Vector3(1.9, 1.35, cab.y - cab.x), Vector3(0, 3.6, (cab.x + cab.y) / 2.0), GLASS)
	for x: float in [-0.97, 0.97]:
		for z: float in [cab.x + 0.03, cab.y - 0.03]:
			MeshKit.box(st, Vector3(0.06, 1.4, 0.06), Vector3(x, 3.6, z), trim)
	MeshKit.box(st, Vector3(2.1, 0.1, cab.y - cab.x + 0.3), Vector3(0, 4.3, (cab.x + cab.y) / 2.0), white)
	# The ladder down the left from the cab's door, its rails and rungs.
	for z: float in [-1.35, -0.95]:
		var top := Vector3(-1.45, 2.9, z)
		var foot := Vector3(-1.62, 0.35, z - 0.25)
		MeshKit.cylinder(st, 0.03, top.distance_to(foot), (top + foot) / 2.0, DARK, DARK, 4, foot - top)
	for k in 6:
		var y := 0.6 + k * 0.42
		var t := (2.9 - y) / 2.55
		MeshKit.box(st, Vector3(0.04, 0.04, 0.42), Vector3(-1.45 - 0.17 * t, y, -1.15 - 0.25 * t), DARK)
	# The unloading auger, folded along the tank's left side and down to its rest by the cab.
	var a := Vector3(-1.55, 3.75, 2.5)
	var b := Vector3(-1.75, 3.2, -0.6)
	MeshKit.cylinder(st, 0.17, a.distance_to(b), (a + b) / 2.0, body, trim, 8, b - a)
	MeshKit.box(st, Vector3(0.1, 0.9, 0.1), Vector3(-1.6, 2.75, -0.55), trim)  # (its rest)
	# The engine at the back: the radiator's round screen, the stack; the straw spreader.
	MeshKit.cylinder(st, 0.55, 0.05, Vector3(-1.44, 2.3, 2.3), DARK, Color(0.18, 0.18, 0.19), 12)
	MeshKit.cylinder(st, 0.08, 0.8, Vector3(0.6, 4.3, 2.9), DARK, DARK, 6, Vector3.UP)
	MeshKit.box(st, Vector3(1.8, 0.45, COMBINE_BACK - 3.4), Vector3(0, 1.0, (3.4 + COMBINE_BACK) / 2.0), DARK)
	for x: float in [-0.45, 0.45]:
		MeshKit.cylinder(st, 0.38, 0.06, Vector3(x, 0.74, COMBINE_BACK - 0.45), trim, trim, 10, Vector3.UP)
	for side: float in [-1.0, 1.0]:
		_farm_wheel(st, side * 1.78, -1.4, 0.92, 0.62, yellow, 15)
		_fender(st, side * 1.78, -1.4, 0.92, 0.7, body)
		_farm_wheel(st, side * 1.62, 2.8, 0.55, 0.38, yellow, 9)


## A straight truck: the semi's nose and day cab, a ribbed grain box on a hoist, its
## tarp pulled over the load and the roll bar along the far edge, a tailgate with a grain
## door, a tandem under the back.
static func _grain_truck(st: SurfaceTool, paint: Color) -> void:
	var front := GRAIN_FRONT
	_truck_front(st, paint, front)
	var cab_back := front + TRUCK_NOSE + TRUCK_CAB
	var b0 := cab_back + 0.3  # the box
	var b1 := GRAIN_BACK
	var floor_y := 1.25
	var top := 2.75
	var half := 1.25
	var red := Color(0.70, 0.12, 0.10)
	var rib := red.darkened(0.3)
	MeshKit.box(st, Vector3(0.9, 0.28, b1 - 0.4 - front - 0.25), Vector3(0, 0.8, (front + 0.25 + b1 - 0.4) / 2.0), DARK)  # frame, to the flaps
	MeshKit.box(st, Vector3(1.0, 0.3, b1 - b0 - 0.22), Vector3(0, 1.1, (b0 + 0.1 + b1 - 0.12) / 2.0), DARK)  # the box's rails
	MeshKit.cylinder(st, 0.13, top - 0.3 - 0.95, Vector3(0, (top - 0.3 + 0.95) / 2.0, b0 - 0.15), CHROME, CHROME, 6, Vector3.UP)  # hoist
	var ribs := []
	var n := 10
	var bay := (b1 - b0 - (n + 1) * 0.07) / n
	for i in n:
		ribs.append_array([[0.07, rib], [bay, red]])
	ribs.append([0.07, rib])
	for side: float in [-1.0, 1.0]:
		var out := Vector3(side, 0, 0)
		_strip(st, Vector3(side * half, floor_y, b0), Vector3.BACK, Vector3(0, 0.12, 0), out, [[b1 - b0, rib]])
		_strip(st, Vector3(side * half, floor_y + 0.12, b0), Vector3.BACK, Vector3(0, top - floor_y - 0.24, 0), out, ribs)
		_strip(st, Vector3(side * half, top - 0.12, b0), Vector3.BACK, Vector3(0, 0.12, 0), out, [[b1 - b0, rib]])
		MeshKit.box(st, Vector3(0.22, 0.12, 0.04), Vector3(side * (half - 0.25), 1.15, b1 + 0.01), RED_LENS)
	MeshKit.quad(st, Vector3(-half, floor_y, b0), Vector3(half, floor_y, b0), Vector3(half, top, b0), Vector3(-half, top, b0), Vector3.FORWARD, red)
	MeshKit.quad(st, Vector3(-half, floor_y, b0), Vector3(half, floor_y, b0), Vector3(half, floor_y, b1), Vector3(-half, floor_y, b1), Vector3.DOWN, DARK)
	var tarp := Color(0.2, 0.24, 0.2)
	MeshKit.quad(st, Vector3(-half, top, b0), Vector3(half, top, b0), Vector3(half, top, b1), Vector3(-half, top, b1), Vector3.UP, tarp)
	MeshKit.cylinder(st, 0.1, b1 - b0 - 0.13, Vector3(half - 0.1, top + 0.1, (b0 + 0.08 + b1 - 0.05) / 2.0), tarp.darkened(0.3), DARK, 6, Vector3.BACK)
	MeshKit.box(st, Vector3(half * 2.0 - 0.2, 0.4, 0.08), Vector3(0, top + 0.2, b0 + 0.04), rib)  # the front wall over the cab
	# The tailgate: a grain door low in the middle, hinged along the top.
	var back := Vector3(-half, floor_y, b1)
	_strip(st, back, Vector3.RIGHT, Vector3(0, 0.45, 0), Vector3.BACK, [[0.1, rib], [0.95, red], [0.4, Color(0.55, 0.55, 0.55)], [0.95, red], [0.1, rib]])
	_strip(st, back + Vector3(0, 0.45, 0), Vector3.RIGHT, Vector3(0, top - floor_y - 0.45, 0), Vector3.BACK, [[0.1, rib], [half * 2.0 - 0.2, red], [0.1, rib]])
	MeshKit.cylinder(st, 0.05, half * 2.0, Vector3(0, top - 0.05, b1 + 0.05), DARK, DARK, 6)
	MeshKit.box(st, Vector3(half * 2.0, 0.2, 0.12), Vector3(0, 1.15, b1 - 0.06), DARK)  # the lamp bar
	_flaps(st, b1 - 0.32)
	_wheels(st, 1.0, [front + 1.1], 0.5, 0.35)
	_wheels(st, 0.95, [b1 - 2.2, b1 - 0.95], 0.5, 0.55)


## A county plow truck: the semi's nose and day cab in orange, a curved plow blade angled
## across on its push frame (the plow lights raised over it), a ribbed dump box of salt
## with a shield over the cab, the spreader's spinner under the tailgate, a wing plow down
## the right side, a tandem.
static func _snowplow(st: SurfaceTool) -> void:
	var orange := Color(0.95, 0.45, 0.06)
	var rib := orange.darkened(0.3)
	var steel := Color(0.35, 0.36, 0.38)
	var front := PLOW_FRONT
	_truck_front(st, orange, front)
	var cab_back := front + TRUCK_NOSE + TRUCK_CAB
	var b0 := cab_back + 0.3
	var b1 := PLOW_BACK
	var floor_y := 1.25
	var top := 2.65
	var half := 1.25
	MeshKit.box(st, Vector3(0.9, 0.28, b1 - 0.4 - front - 0.25), Vector3(0, 0.8, (front + 0.25 + b1 - 0.4) / 2.0), DARK)  # frame
	MeshKit.box(st, Vector3(1.0, 0.3, b1 - b0 - 0.22), Vector3(0, 1.1, (b0 + 0.1 + b1 - 0.12) / 2.0), DARK)
	# The dump box: ribbed sides, the front wall with its shield out over the cab, the tailgate.
	var ribs := []
	var n := 8
	var bay := (b1 - b0 - (n + 1) * 0.07) / n
	for i in n:
		ribs.append_array([[0.07, rib], [bay, orange]])
	ribs.append([0.07, rib])
	for side: float in [-1.0, 1.0]:
		_strip(st, Vector3(side * half, floor_y, b0), Vector3.BACK, Vector3(0, top - floor_y, 0), Vector3(side, 0, 0), ribs)
	MeshKit.quad(st, Vector3(-half, floor_y, b0), Vector3(half, floor_y, b0), Vector3(half, top, b0), Vector3(-half, top, b0), Vector3.FORWARD, orange)
	MeshKit.quad(st, Vector3(-half, floor_y, b0), Vector3(half, floor_y, b0), Vector3(half, floor_y, b1), Vector3(-half, floor_y, b1), Vector3.DOWN, DARK)
	MeshKit.quad(st, Vector3(-half, top, b0), Vector3(half, top, b0), Vector3(half, top, b1), Vector3(-half, top, b1), Vector3.UP, Color(0.78, 0.78, 0.76))  # (salt)
	MeshKit.quad(st, Vector3(-half, floor_y, b1), Vector3(half, floor_y, b1), Vector3(half, top, b1), Vector3(-half, top, b1), Vector3.BACK, orange)
	MeshKit.box(st, Vector3(half * 2.0, 0.08, 0.9), Vector3(0, CAB_ROOF + 0.22, b0 - 0.4), rib)  # the cab shield
	MeshKit.box(st, Vector3(half * 2.0 - 0.2, 0.3, 0.08), Vector3(0, top + 0.15, b0 + 0.04), rib)
	# The spreader under the tailgate: its chute and the spinner.
	MeshKit.box(st, Vector3(0.6, 0.5, 0.35), Vector3(0, 0.95, b1 + 0.18), DARK)
	MeshKit.cylinder(st, 0.32, 0.05, Vector3(0, 0.62, b1 + 0.3), steel, steel, 10, Vector3.UP)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.22, 0.12, 0.02), Vector3(side * 1.05, 1.4, b1 + 0.006), RED_LENS)
	# The plow: a curved moldboard angled across, its cutting edge, the push frame and the ram.
	var basis := Basis(Vector3.UP, 0.3)
	var center := Vector3(0, 0, front - 0.85)
	var curve := [Vector2(0.0, 0.05), Vector2(-0.08, 0.2), Vector2(-0.14, 0.5), Vector2(-0.13, 0.8), Vector2(-0.04, 1.05), Vector2(0.1, 1.2)]
	for i in curve.size() - 1:
		var p0: Vector2 = curve[i]
		var p1: Vector2 = curve[i + 1]
		var corners: Array[Vector3] = []
		for c: Array in [[-1.7, p0], [1.7, p0], [1.7, p1], [-1.7, p1]]:
			var q: Vector2 = c[1]
			corners.append(center + basis * Vector3(float(c[0]), q.y, -q.x))
		MeshKit.quad(st, corners[0], corners[1], corners[2], corners[3], basis * Vector3(0, 0.2, -1), DARK if i == 0 else orange)
		MeshKit.quad(st, corners[0], corners[1], corners[2], corners[3], basis * Vector3(0, -0.2, 1), steel)
	for x: float in [-0.55, 0.55]:
		var at := center + basis * Vector3(x, 0.55, 0.2)
		var to := Vector3(x * 0.9, 0.62, front + 0.05)
		MeshKit.cylinder(st, 0.07, at.distance_to(to), (at + to) / 2.0, DARK, DARK, 4, to - at)
	var ram_a := center + basis * Vector3(0, 0.95, 0.12)
	var ram_b := Vector3(0, 1.05, front + 0.05)
	MeshKit.cylinder(st, 0.06, ram_a.distance_to(ram_b), (ram_a + ram_b) / 2.0, CHROME, CHROME, 6, ram_b - ram_a)
	# The plow lights, raised on posts at the hood's front corners to shine over the blade.
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.05, 0.3, 0.05), Vector3(side * 0.9, 1.95, front + 0.45), DARK)
		MeshKit.box(st, Vector3(0.3, 0.2, 0.15), Vector3(side * 0.9, 2.2, front + 0.4), DARK)
		MeshKit.box(st, Vector3(0.24, 0.12, 0.02), Vector3(side * 0.9, 2.2, front + 0.32), Color(0.92, 0.9, 0.82))
	# The wing plow down the right side, out from the frame on two arms.
	var w0 := Vector3(1.75, 0.3, -2.0)
	var w1 := Vector3(1.95, 0.3, 1.4)
	var up := Vector3(-0.1, 0.75, 0)
	MeshKit.quad(st, w0, w1, w1 + up, w0 + up, Vector3(1, 0.1, 0), orange)
	MeshKit.quad(st, w0, w1, w1 + up, w0 + up, Vector3(-1, -0.1, 0), steel)
	for z: float in [-1.4, 0.8]:
		MeshKit.box(st, Vector3(1.2, 0.1, 0.1), Vector3(1.2, 0.75, z), DARK)
	_wheels(st, 1.0, [front + 1.1], 0.5, 0.35)
	_wheels(st, 0.95, [b1 - 1.7, b1 - 0.6], 0.5, 0.55)


## A row-crop tractor (green, yellow wheels) pulling a hay rack of small square bales: a hood
## lofted narrow to its grille with the weights under its nose, a glass cab on four posts
## under a roof with its beacon, curved fenders over the big lugged back tires, an exhaust
## stack; the wagon's rack, tongue and running gear, the bales stacked crossways on top.
static func _tractor(st: SurfaceTool) -> void:
	var green := Color(0.13, 0.42, 0.14)
	var yellow := Color(0.9, 0.74, 0.1)
	var front := TRACTOR_FRONT
	MeshKit.loft(st, [
		[front, MeshKit.rounded(0.40, 0.95, 1.62, 0.06)],
		[front + 0.2, MeshKit.rounded(0.44, 0.92, 1.70, 0.08)],
		[-2.95, MeshKit.rounded(0.46, 0.92, 1.80, 0.08)],
	], [DARK, green, green, green, green], [green, green])
	MeshKit.box(st, Vector3(0.5, 0.42, 0.02), Vector3(0, 1.2, front - 0.01), Color(0.06, 0.06, 0.07))  # the grille
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.2, 0.12, 0.02), Vector3(side * 0.24, 1.5, front - 0.011), Color(0.92, 0.9, 0.82))
	MeshKit.box(st, Vector3(0.9, 0.32, 0.3), Vector3(0, 0.75, front + 0.15), DARK)  # the weights
	MeshKit.box(st, Vector3(0.6, 0.42, 1.5), Vector3(0, 0.74, -3.6), DARK)  # the engine, under the hood
	MeshKit.box(st, Vector3(1.45, 0.12, 0.14), Vector3(0, 0.5, -3.9), DARK)  # the front axle
	MeshKit.cylinder(st, 0.065, 0.9, Vector3(0.22, 2.2, -3.45), DARK, DARK, 6, Vector3.UP)  # the stack
	# The cab: a platform and the fuel tank under it, four posts, glass all round, the roof.
	var cab := Vector2(-2.95, -1.45)
	MeshKit.box(st, Vector3(1.3, 0.5, cab.y - cab.x), Vector3(0, 1.3, (cab.x + cab.y) / 2.0), green)
	for x: float in [-0.74, 0.74]:
		for z: float in [cab.x + 0.04, cab.y - 0.04]:
			MeshKit.box(st, Vector3(0.07, 1.45, 0.07), Vector3(x, 2.28, z), DARK)
	MeshKit.box(st, Vector3(1.42, 1.4, cab.y - cab.x - 0.06), Vector3(0, 2.25, (cab.x + cab.y) / 2.0), GLASS)
	MeshKit.box(st, Vector3(1.75, 0.12, 1.75), Vector3(0, 3.04, -2.2), Color(0.88, 0.88, 0.85))
	# The back wheels under their fenders, the front ones.
	for side: float in [-1.0, 1.0]:
		_farm_wheel(st, side * 0.98, -2.1, 0.85, 0.5, yellow, 14)
		_fender(st, side * 0.98, -2.1, 0.85, 0.58, green)
		_farm_wheel(st, side * 0.8, -3.9, 0.5, 0.3, yellow, 9)
	# The hitch and the wagon: tongue, frame, a rack with a ladder at the front, the bales.
	MeshKit.box(st, Vector3(0.16, 0.12, 0.7), Vector3(0, 0.62, -1.2), DARK)
	var wood := Color(0.45, 0.33, 0.2)
	var a := Vector3(0, 0.62, -0.9)
	var b := Vector3(0, 0.8, 0.2)
	MeshKit.cylinder(st, 0.05, a.distance_to(b), (a + b) / 2.0, DARK, DARK, 4, b - a)
	MeshKit.box(st, Vector3(1.0, 0.16, 4.3), Vector3(0, 0.82, 2.35), DARK)
	MeshKit.box(st, Vector3(2.3, 0.12, 4.6), Vector3(0, 0.96, 2.3), wood)
	MeshKit.box(st, Vector3(2.3, 0.2, 0.06), Vector3(0, 0.9, 4.57), DARK)  # (the tail lamps' bar)
	for x: float in [-1.1, 1.1]:
		MeshKit.box(st, Vector3(0.08, 1.7, 0.08), Vector3(x, 1.87, 0.06), wood)
		for z: float in [1.2, 2.4, 3.6]:
			MeshKit.box(st, Vector3(0.06, 0.4, 0.06), Vector3(x, 1.22, z), wood)
	for y: float in [1.45, 1.95, 2.45]:
		MeshKit.box(st, Vector3(2.2, 0.08, 0.06), Vector3(0, y, 0.06), wood)
	var straw := Color(0.82, 0.72, 0.42)
	for row in 3:
		var crossways := row % 2 == 1
		for i in 4:
			for j in 2:
				if row == 2 and i == 3:
					continue  # (the top row's short of the back)
				var z := 0.75 + i * 1.05 + (0.25 if crossways else 0.0)
				var size := Vector3(1.0, 0.4, 1.0) if crossways else Vector3(1.05, 0.4, 0.98)
				MeshKit.box(st, size, Vector3(-0.55 + j * 1.1, 1.24 + row * 0.42, z), straw.darkened(0.05 * ((row + i + j) % 3)))
	_wheels(st, 0.95, [0.8, 3.8], 0.4, 0.25)
	var emblem := Vector3(0, 1.35, 4.62)  # (the wagon's slow-moving-vehicle triangle)
	MeshKit.tri(st, emblem + Vector3(-0.3, -0.22, 0), emblem + Vector3(0.3, -0.22, 0), emblem + Vector3(0, 0.3, 0), Vector3.BACK, Color(0.85, 0.08, 0.05))
	emblem.z += 0.01
	MeshKit.tri(st, emblem + Vector3(-0.2, -0.15, 0), emblem + Vector3(0.2, -0.15, 0), emblem + Vector3(0, 0.2, 0), Vector3.BACK, Color(1.0, 0.45, 0.05))


## A farm tire on its axle at `x`, `z`: black, `radius` round and `width` wide, lugs across
## its tread, a rim the `rim` color on its outer face round a dark hub.
static func _farm_wheel(st: SurfaceTool, x: float, z: float, radius: float, width: float, rim: Color, lugs: int) -> void:
	var c := Vector3(x, radius, z)
	var out := signf(x)
	MeshKit.cylinder(st, radius - 0.04, width, c, TIRE, TIRE, 12)
	for i in lugs:  # (ridges across the tread, three-sided)
		var a := TAU * i / lugs
		MeshKit.cylinder(st, 0.05, width * 0.92, c + Vector3(0, cos(a), sin(a)) * (radius - 0.03), TIRE, TIRE, 3)
	MeshKit.cylinder(st, radius * 0.6, 0.04, c + Vector3(out * width / 2.0, 0, 0), rim, rim, 12)
	MeshKit.cylinder(st, radius * 0.18, 0.08, c + Vector3(out * (width / 2.0 + 0.02), 0, 0), DARK, DARK, 8)


## A fender arching over a wheel at `x`, `z`: a curved shell `width` wide from just behind
## the top of the tire round over it, a little clear of its tread.
static func _fender(st: SurfaceTool, x: float, z: float, radius: float, width: float, color: Color) -> void:
	var r := radius + 0.08
	var c := Vector3(x, radius, z)
	var n := 7
	for i in n:
		var a0 := lerpf(0.25, PI - 0.55, float(i) / n)
		var a1 := lerpf(0.25, PI - 0.55, float(i + 1) / n)
		var p0 := c + Vector3(0, sin(a0), cos(a0)) * r
		var p1 := c + Vector3(0, sin(a1), cos(a1)) * r
		var half := Vector3(width / 2.0, 0, 0)
		var mid := (p0 + p1) / 2.0 - c
		MeshKit.quad(st, p0 - half, p0 + half, p1 + half, p1 - half, mid, color)
		MeshKit.quad(st, p0 - half, p0 + half, p1 + half, p1 - half, -mid, color.darkened(0.4))
