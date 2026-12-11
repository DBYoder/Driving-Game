class_name ThistlePatches
extends Node3D
## Your pasture's thistle patches on the ground (docs/BACKLOG.md A22: ThistleJob's), a plant
## every PER m² or so over each: flat grey-green rosettes in the spring and the fall, and in
## the summer bolted, a stalk with a purple head (a musk thistle's, nodding).

const PER := 5.0  ## m² of patch a plant
const LEAF := Color(0.26, 0.34, 0.22)
const HEAD := Color(0.58, 0.2, 0.52)

var plants := 0  ## drawn


## The patches `spots` ([center x/z, radius] each) on `terrain`, as they are on `day` of the year.
func setup(spots: Array, terrain: TerrainTiles, day: int) -> void:
	var bolted := day >= Pasture.BOLT and day < Pasture.ROSETTES
	var rng := RandomNumberGenerator.new()
	rng.seed = 4243
	var at: Array[Transform3D] = []
	for s: Array in spots:
		var c: Vector2 = s[0]
		var rr: float = s[1]
		var n := int(PI * rr * rr / PER)
		for k in n:
			var p := c + Vector2.from_angle(rng.randf() * TAU) * rr * sqrt(rng.randf())
			var h := terrain.height_at(p.x, p.y)
			if is_nan(h):
				continue
			var size := rng.randf_range(0.7, 1.2)
			at.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(p.x, h, p.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = plant(bolted)
	mm.instance_count = at.size()
	for k in at.size():
		mm.set_instance_transform(k, at[k])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	plants = at.size()


## A thistle (its base at the origin): a rosette flat on the ground, or `bolted`, a stalk
## (1.1 m) with three leaves up it and a purple head on top.
static func plant(bolted: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if bolted:
		MeshKit.box(st, Vector3(0.05, 1.1, 0.05), Vector3(0, 0.55, 0), LEAF)
		for leaf in 3:
			MeshKit.box(st, Vector3(0.5, 0.03, 0.09), Vector3(0, 0.25 + leaf * 0.25, 0), LEAF, leaf * 1.1)
		MeshKit.box(st, Vector3(0.12, 0.08, 0.12), Vector3(0, 1.08, 0), LEAF)
		MeshKit.box(st, Vector3(0.2, 0.14, 0.2), Vector3(0, 1.18, 0), HEAD)
	else:
		for leaf in 4:
			MeshKit.box(st, Vector3(0.7, 0.04, 0.16), Vector3(0, 0.03, 0), LEAF, leaf * PI / 4.0)
	var mesh := MeshKit.finish(st)
	(mesh.surface_get_material(0) as StandardMaterial3D).vertex_color_is_srgb = true
	return mesh
