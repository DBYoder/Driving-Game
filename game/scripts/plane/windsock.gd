class_name Windsock
extends MeshInstance3D
## The airpark's windsock (docs/BACKLOG.md A12), at the top of its pole (AirparkLandmark):
## orange and white bands, turned to blow the way the day's wind does (Wind), and hanging
## limp in a calm, straight out by FULL.

const FULL := 7.7  ## m/s (15 knots): straight out
const LIMP := 1.35  ## rad down from level, in a calm
const BANDS := 5

var wind := Vector2.ZERO


func _init() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # (open at both ends: its inside shows)
	mat.roughness = 0.9
	material_override = mat
	set_wind(Vector2.ZERO)


## Blowing with `w` (m/s on the ground's x/z, the way the air moves).
func set_wind(w: Vector2) -> void:
	wind = w
	var out := clampf(w.length() / FULL, 0.0, 1.0)
	var droop := lerpf(LIMP, 0.08, sqrt(out))
	var flat := w.normalized() if w.length() > 0.05 else Vector2(0.0, -1.0)
	var dir := Vector3(flat.x * cos(droop), -sin(droop), flat.y * cos(droop))
	var st := MeshKit.begin(true)
	MeshKit.cylinder(st, AirparkLandmark.SOCK_RING, 0.06, Vector3.ZERO, AirparkLandmark.POLE, AirparkLandmark.POLE, 12, dir)
	for i in BANDS:
		var r0 := lerpf(AirparkLandmark.SOCK_RING, 0.18, float(i) / BANDS)
		var r1 := lerpf(AirparkLandmark.SOCK_RING, 0.18, float(i + 1) / BANDS)
		AirparkLandmark._frustum(st, dir * AirparkLandmark.SOCK_LENGTH * i / BANDS, dir * AirparkLandmark.SOCK_LENGTH * (i + 1) / BANDS,
			r0, r1, AirparkLandmark.SOCK_ORANGE if i % 2 == 0 else AirparkLandmark.SOCK_WHITE)
	st.generate_normals()
	mesh = st.commit()


## Which way it points, level (unit, x/z).
func points() -> Vector2:
	return wind.normalized() if wind.length() > 0.05 else Vector2(0.0, -1.0)
