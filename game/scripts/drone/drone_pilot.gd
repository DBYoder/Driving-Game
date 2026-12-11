class_name DronePilot
extends RefCounted
## Reads the keyboard / gamepad into the drone's controller (SprayDrone), Mode 2 like the
## real one's: the right stick (W A S D) moves it forward, back and sideways; the left stick
## climbs and sinks it (or nudges the height it holds over the crop: Shift / Ctrl, the arrow
## keys up and down) and turns it (Q / E, the arrow keys left and right); Space or A holds
## the spray on; V or X switches between M+ and Manual.


func update(drone: SprayDrone, _delta: float) -> void:
	if PlayerDriver.typing(drone):
		drone.forward_in = 0.0
		drone.side_in = 0.0
		drone.climb_in = 0.0
		drone.yaw_in = 0.0
		drone.spray = false
		return
	drone.forward_in = Input.get_axis("drone_back", "drone_forward")
	drone.side_in = Input.get_axis("drone_left", "drone_right")
	drone.climb_in = Input.get_axis("drone_down", "drone_up")
	drone.yaw_in = Input.get_axis("drone_turn_left", "drone_turn_right")
	drone.spray = Input.is_action_pressed("handbrake")
	if Input.is_action_just_pressed("drone_mode"):
		drone.mode = "Manual" if drone.mode == "M+" else "M+"
		drone.altitude = drone.global_position.y
		drone.hold = maxf(drone.height(), 0.0)
