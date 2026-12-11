class_name DronePilot
extends RefCounted
## Reads the keyboard / gamepad into the drone's controller (SprayDrone), Mode 2 like the
## real one's: the right stick (W A S D) moves it forward, back and sideways; the left stick
## climbs and sinks it (or nudges the height it holds over the crop: Shift / Ctrl, the arrow
## keys up and down) and turns it (Q / E, the arrow keys left and right); Space or A holds
## the spray on; V or X steps through the modes (MODES). In Route and A-B (DroneRoute, BACKLOG
## A23), T or B is go: it flies the job's route, marks A and B, goes on from where it
## stopped, or stops it; a touch of a stick stops it too, and it's yours to fly.

const MODES := ["M+", "Manual", "Route", "A-B"]
const TOUCH := 0.3  ## of a stick: touched (it stops a Route or A-B)

var route: DroneRoute  ## the job's Route and A-B (DroneFlight's; null: none)
var said := ""  ## what the controller last said, for the gauges (DroneFlight takes it)
var _held := {}  ## the buttons down last tick (a press is one that wasn't)


func update(drone: SprayDrone, delta: float) -> void:
	if PlayerDriver.typing(drone):
		drone.forward_in = 0.0
		drone.side_in = 0.0
		drone.climb_in = 0.0
		drone.yaw_in = 0.0
		drone.spray = false
		return
	var forward := Input.get_axis("drone_back", "drone_forward")
	var side := Input.get_axis("drone_left", "drone_right")
	var climb := Input.get_axis("drone_down", "drone_up")
	var yaw := Input.get_axis("drone_turn_left", "drone_turn_right")
	if _pressed("drone_mode"):
		drone.mode = MODES[(MODES.find(drone.mode) + 1) % MODES.size()]
		drone.altitude = drone.global_position.y
		drone.hold = maxf(drone.height(), 0.0)
		if route != null:
			route.pause(drone)
	if _pressed("drone_go"):
		if route != null and drone.mode in ["Route", "A-B"]:
			said = route.go(drone, drone.mode)
		else:
			said = "Go (T or B) flies Route or A-B: V or X for the mode"
	if route != null and route.running:
		if maxf(maxf(absf(forward), absf(side)), maxf(absf(climb), absf(yaw))) > TOUCH:
			route.pause(drone)
			said = "Stopped: it hovers there, its breakpoint kept"
		else:
			route.update(drone, delta)
			return
	drone.forward_in = forward
	drone.side_in = side
	drone.climb_in = climb
	drone.yaw_in = yaw
	drone.spray = Input.is_action_pressed("handbrake")


## Is `action`'s button down now, and wasn't it last tick?
func _pressed(action: String) -> bool:
	var down := Input.is_action_pressed(action)
	var was: bool = _held.get(action, false)
	_held[action] = down
	return down and not was
