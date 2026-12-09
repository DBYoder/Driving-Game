class_name PlanePilot
extends RefCounted
## Reads the keyboard / gamepad into the plane's controls: the stick (W/S or the left stick
## pitches, A/D or the stick rolls), the throttle (Shift and Ctrl, E and Q, or the triggers)
## and the spray (Space or A, held).


func update(plane: CropDuster, _delta: float) -> void:
	if PlayerDriver.typing(plane):
		plane.pitch_in = 0.0
		plane.roll_in = 0.0
		plane.throttle_in = 0.0
		plane.spray = false
		return
	plane.pitch_in = Input.get_axis("pitch_down", "pitch_up")
	plane.roll_in = Input.get_axis("steer_left", "steer_right")
	plane.throttle_in = Input.get_axis("throttle_down", "throttle_up")
	plane.spray = Input.is_action_pressed("handbrake")
