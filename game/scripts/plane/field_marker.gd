class_name FieldMarker
extends Node3D
## A work order's field on the ground (WorkOrder, Flight): draped over its crop, faint yellow
## where it's dry and wet-dark where it's been sprayed (field_marker.gdshader), with an orange
## line round it and a flag on a tall pole at each corner, so it shows from the air.
## refresh() redraws the wet squares. Spot work (WorkOrder.targets: a pasture's thistle
## patches) shows just its patches.

const LIFT := 0.35  ## m over the crop's top
const POLE := 7.0  ## m, the flags' poles
const FLAG := Color(1.0, 0.45, 0.05)
const WHITE := Color(0.95, 0.95, 0.93)

var order: WorkOrder
var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial
var _cover: MeshInstance3D
var _flags: MeshInstance3D


## Mark `o`'s field, draped on `terrain`.
func setup(o: WorkOrder, terrain: TerrainTiles) -> void:
	order = o
	_image = Image.create(o.cols, o.rows, false, Image.FORMAT_L8)
	_texture = ImageTexture.create_from_image(_image)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/field_marker.gdshader")
	_material.set_shader_parameter("wet", _texture)
	_material.set_shader_parameter("size", o.rect.size)
	_material.set_shader_parameter("spots", not o.targets.is_empty())
	_cover = MeshInstance3D.new()
	_cover.mesh = drape(o.rect, terrain, o.top + LIFT)
	_cover.material_override = _material
	_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cover)
	_flags = MeshInstance3D.new()
	_flags.mesh = _build_flags(o.rect, terrain)
	add_child(_flags)
	refresh()


## Redraw the wet squares (when the order says they've changed).
func refresh() -> void:
	var bytes := PackedByteArray()
	bytes.resize(order.cols * order.rows)
	var spots := not order.targets.is_empty()
	for k in bytes.size():
		bytes[k] = 255 if order.sprayed[k] >= 0.0 else (128 if spots and order.targets[k] > 0 else 0)
	_image.set_data(order.cols, order.rows, false, Image.FORMAT_L8, bytes)
	_texture.update(_image)
	order.changed = false


## A sheet over `r` (world x/z) `lift` m over the ground, its corners on the terrain's own grid
## and its triangles split the way the terrain's are, so it follows the ground exactly.
static func drape(r: Rect2, terrain: TerrainTiles, lift: float) -> ArrayMesh:
	var xs := _lattice(r.position.x, r.end.x, terrain.step)
	var zs := _lattice(r.position.y, r.end.y, terrain.step)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(i: int, j: int) -> void:
		var x: float = xs[i]
		var z: float = zs[j]
		var h := terrain.height_at(x, z)
		st.set_uv(Vector2((x - r.position.x) / r.size.x, (z - r.position.y) / r.size.y))
		st.add_vertex(Vector3(x, (0.0 if is_nan(h) else h) + lift, z))
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			# (the terrain's split: (row, col) to (row + 1, col + 1))
			for v: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				at.call(i + v.x, j + v.y)
	return st.commit()


## from, the multiples of `step` between, and to.
static func _lattice(from: float, to: float, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([from])
	var k := floorf(from / step) + 1.0
	while k * step < to - 0.01:
		if k * step > from + 0.01:
			out.append(k * step)
		k += 1.0
	out.append(to)
	return out


func _build_flags(r: Rect2, terrain: TerrainTiles) -> ArrayMesh:
	var st := MeshKit.begin()
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var h := terrain.height_at(corner.x, corner.y)
		var foot := Vector3(corner.x, 0.0 if is_nan(h) else h, corner.y)
		MeshKit.box(st, Vector3(0.14, POLE, 0.14), foot + Vector3(0, POLE / 2.0, 0), WHITE)
		# The flag, flying north in the south breeze.
		var top := foot + Vector3(0, POLE - 0.1, 0)
		var a := top
		var b := top + Vector3(0.25, 0, -1.8)
		var c := b + Vector3(0, -1.1, 0)
		var d := a + Vector3(0, -1.1, 0)
		MeshKit.quad(st, a, b, c, d, Vector3(1, 0, 0.14).normalized(), FLAG)
		MeshKit.quad(st, a, d, c, b, Vector3(-1, 0, -0.14).normalized(), FLAG)
	return MeshKit.finish(st)
