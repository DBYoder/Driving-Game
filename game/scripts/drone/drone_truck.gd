class_name DroneTruck
extends Node3D
## The drone's truck at the field's edge (docs/DRONE_PLAN.md, "How they look"; BACKLOG A21):
## the farm's pickup with a flatbed trailer behind it carrying a nurse tank of the mix and its
## pump, a generator, the batteries charging in a rack, and a folding table. The pilot stands
## by the tailgate; the drone lands on the pad beside the trailer to be filled and get a fresh
## battery. Built facing -z, the pad on the side `side` says (+1: its right). The pilot stands
## up on a step stand by the tailgate, eyes over the corn's top (CornCanopy.HEIGHT), so the
## drone over it stays in sight.
##
## Its batteries (BACKLOG A24): the one in the drone and the `spares` on the chargers, run off
## the generator, as the drone's kit has them (SprayDrone.MODELS): the DJI drones' three with
## one charger, flat to full in CHARGE (DJI's 9 to 12 minutes for the T50's on its fast
## charger; the T25's taken as the same); the AG-272's four pairs with four chargers, a pair
## in about 30 minutes (A25). Each charger fills one, the fullest that isn't full first. At the
## pad the drone gets the fullest (swap), and while it waits there, a spare that's charged full.

const PAD := Vector3(5.5, 0.0, 6.0)  ## the landing pad, off the trailer's side (x mirrored by `side`)
const CHARGE := 600.0  ## s for the charger to fill a flat battery
const SPARES := 2  ## batteries on the charger, beside the one in the drone
const STAND := 1.2  ## m: the step stand's top
const PILOT := Vector3(2.0, STAND + 1.65, 3.6)  ## the pilot's eye, up on the stand by the tailgate
const WHITE := Color(0.9, 0.9, 0.86)
const STEEL := Color(0.3, 0.31, 0.32)
const DECK := Color(0.42, 0.33, 0.24)
const RED := Color(0.72, 0.12, 0.1)
const YELLOW := Color(0.92, 0.72, 0.1)
const PAD_GREEN := Color(0.25, 0.4, 0.27)

var side := 1.0
var spares: Array[float] = [1.0, 1.0]  ## the batteries on the chargers, 0..1 each
var charge_time := CHARGE  ## s for a charger to fill a flat one (the drone's kit)
var chargers := 1  ## how many charge at once


## A new day's job for drone `model` (SprayDrone.MODELS): its kit's spares, charged overnight.
func fresh(model := "t25") -> void:
	var s := SprayDrone.spec(model)
	charge_time = float(s.charge)
	chargers = int(s.chargers)
	spares.clear()
	for i in int(s.spares):
		spares.append(1.0)


## `delta` s of the chargers: each fills the fullest spare that isn't full yet and isn't on
## another.
func charge(delta: float) -> void:
	var on: Array[int] = []
	for n in chargers:
		var at := -1
		for i in spares.size():
			if spares[i] < 1.0 and not on.has(i) and (at < 0 or spares[i] > spares[at]):
				at = i
		if at < 0:
			break
		on.append(at)
	for i: int in on:
		spares[i] = minf(spares[i] + delta / charge_time, 1.0)


## The fullest spare (0..1; 0 with none).
func best() -> float:
	var out := 0.0
	for b: float in spares:
		out = maxf(out, b)
	return out


## The drone's battery `had` out, the fullest of them all back in (it's returned); the rest
## on the charger.
func swap(had: float) -> float:
	var at := -1
	for i in spares.size():
		if spares[i] > had and (at < 0 or spares[i] > spares[at]):
			at = i
	if at < 0:
		return had
	var out := spares[at]
	spares[at] = had
	return out


## Built (again), with the pad on `side_` (+1 right, -1 left).
func setup(side_: float) -> void:
	for c in get_children():
		c.free()
	side = side_
	var rng := RandomNumberGenerator.new()
	rng.seed = 2  # (the farm's dark red pickup: FarmYard's)
	var pickup := MeshInstance3D.new()
	pickup.mesh = TrafficModels.build("pickup", rng)
	add_child(pickup)
	var st := MeshKit.begin(true)
	# The trailer: a hitch, a steel frame and a wood deck on two axles.
	MeshKit.box(st, Vector3(0.12, 0.12, 1.6), Vector3(0.0, 0.5, 3.4), STEEL)
	MeshKit.box(st, Vector3(2.1, 0.16, 4.8), Vector3(0.0, 0.62, 6.5), STEEL)
	MeshKit.box(st, Vector3(2.1, 0.05, 4.8), Vector3(0.0, 0.725, 6.5), DECK)
	for z: float in [6.0, 7.0]:
		for x: float in [-1.12, 1.12]:
			MeshKit.cylinder(st, 0.36, 0.22, Vector3(x, 0.36, z), Color(0.08, 0.08, 0.08), STEEL, 12)
	MeshKit.box(st, Vector3(0.1, 0.6, 4.8), Vector3(-1.05, 1.05, 6.5), STEEL)  # a rail down one side
	# The nurse tank, on its cradle, with the pump and its hose reel.
	MeshKit.cylinder(st, 0.62, 1.9, Vector3(0.0, 1.4, 7.6), WHITE, WHITE, 16, Vector3.BACK)
	MeshKit.box(st, Vector3(1.3, 0.2, 1.8), Vector3(0.0, 0.85, 7.6), STEEL)
	MeshKit.box(st, Vector3(0.45, 0.35, 0.4), Vector3(0.55 * side, 0.95, 6.3), RED)
	MeshKit.cylinder(st, 0.28, 0.25, Vector3(0.85 * side, 1.1, 5.9), Color(0.1, 0.1, 0.1), STEEL, 12)
	# The generator.
	MeshKit.box(st, Vector3(0.75, 0.6, 0.55), Vector3(-0.45 * side, 1.05, 5.0), YELLOW)
	MeshKit.box(st, Vector3(0.8, 0.08, 0.6), Vector3(-0.45 * side, 1.39, 5.0), Color(0.12, 0.12, 0.12))
	# The battery rack, charging, and the folding table off the trailer's side.
	MeshKit.box(st, Vector3(0.5, 0.7, 0.45), Vector3(0.6 * side, 1.1, 4.7), STEEL)
	for i in 3:
		MeshKit.box(st, Vector3(0.36, 0.14, 0.32), Vector3(0.6 * side, 0.9 + i * 0.2, 4.7), SprayDrone.GRAY)
	var table := Vector3(2.0 * side, 0.0, 5.4)
	MeshKit.box(st, Vector3(0.8, 0.04, 1.8), table + Vector3(0.0, 0.76, 0.0), WHITE)
	for corner: Vector2 in [Vector2(-0.35, -0.8), Vector2(0.35, -0.8), Vector2(-0.35, 0.8), Vector2(0.35, 0.8)]:
		MeshKit.box(st, Vector3(0.03, 0.74, 0.03), table + Vector3(corner.x, 0.37, corner.y), STEEL)
	# The pilot's step stand: a steel platform on four legs, steps up the back, a rail round it.
	var stand := Vector3(PILOT.x * side, 0.0, PILOT.z)
	MeshKit.box(st, Vector3(0.9, 0.06, 0.9), stand + Vector3(0.0, STAND - 0.03, 0.0), STEEL)
	for corner: Vector2 in [Vector2(-0.42, -0.42), Vector2(0.42, -0.42), Vector2(-0.42, 0.42), Vector2(0.42, 0.42)]:
		MeshKit.box(st, Vector3(0.05, STAND + 1.0, 0.05), stand + Vector3(corner.x, (STAND + 1.0) / 2.0, corner.y), STEEL)
	for step in 3:
		MeshKit.box(st, Vector3(0.8, 0.04, 0.25), stand + Vector3(0.0, (step + 1) * STAND / 4.0, 0.45 + (3 - step) * 0.25), STEEL)
	MeshKit.box(st, Vector3(0.9, 0.04, 0.04), stand + Vector3(0.0, STAND + 1.0, -0.42), STEEL)
	MeshKit.box(st, Vector3(0.04, 0.04, 0.9), stand + Vector3(-0.42, STAND + 1.0, 0.0), STEEL)
	MeshKit.box(st, Vector3(0.04, 0.04, 0.9), stand + Vector3(0.42, STAND + 1.0, 0.0), STEEL)
	# The pad: a square of green matting on the ground.
	MeshKit.box(st, Vector3(3.0, 0.04, 3.0), pad_local() + Vector3(0.0, 0.02, 0.0), PAD_GREEN)
	MeshKit.box(st, Vector3(1.6, 0.045, 0.2), pad_local() + Vector3(0.0, 0.025, 0.0), WHITE)
	MeshKit.box(st, Vector3(0.2, 0.045, 1.6), pad_local() + Vector3(0.0, 0.025, 0.0), WHITE)
	var rig := MeshInstance3D.new()
	rig.mesh = MeshKit.finish(st)
	add_child(rig)


## The pad, in the truck's own frame.
func pad_local() -> Vector3:
	return Vector3(PAD.x * side, 0.0, PAD.z)


## The pad in the world.
func pad() -> Vector3:
	return global_transform * pad_local()


## The pilot's eye in the world.
func pilot_eye() -> Vector3:
	return global_transform * Vector3(PILOT.x * side, PILOT.y, PILOT.z)
