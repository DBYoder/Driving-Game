class_name Benchmark
extends Node
## --benchmark: the autopilot drives at 70 mph for a while, rendering normally, then this
## prints frames per second (average and the slowest 1% of frames), draw calls and
## triangles per frame, and quits. For checking a change against the potato budget, or
## how well a friend's computer copes.
##
## Frames are timed on the wall clock, not by the `delta` _process gets: the engine caps
## a frame's delta at 8 physics ticks (133 ms), so anything slower than 7.5 fps (a
## software renderer at High) read as exactly 7.5 fps whatever it did, and the benchmark
## couldn't tell one shader from another. It runs for SECONDS of real time now.

const SECONDS := 40.0
const WARM_UP := 3.0  ## skip the first frames (shader compiles, streaming settling)

## A budget (--budget-draw-calls=<n> --budget-triangles=<thousands>): over either, on
## average, and the benchmark says so and exits 1. 0: none. (CI holds Low and High to theirs
## with --gallery instead, over fixed places: Main._gallery says why.)
var max_draw_calls := 0.0
var max_triangles_k := 0.0

var _started := 0
var _last := 0
var _frame_times: Array[float] = []
var _draw_calls := 0.0
var _triangles := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _started == 0:
		_started = now
	var elapsed := (now - _started) / 1.0e6
	var frame := (now - _last) / 1.0e6
	_last = now
	if elapsed < WARM_UP:
		return
	_frame_times.append(frame)
	_draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	if elapsed >= SECONDS:
		_report()


func _report() -> void:
	set_process(false)
	var n := _frame_times.size()
	var total := 0.0
	for t in _frame_times:
		total += t
	var sorted := _frame_times.duplicate()
	sorted.sort()
	var worst_1pct: float = sorted[mini(n - 1, floori(n * 0.99))]
	# (To two places, and in milliseconds: on a software renderer at 7 fps, whole frames per
	# second can't tell one shader from another.)
	print("BENCHMARK: %.2f fps average (%.1f ms a frame), %.1f fps 1%% low, %.0f draw calls, %.0fk triangles per frame (%d frames, %s)" % [
		n / total, total / n * 1000.0, 1.0 / worst_1pct, _draw_calls / n, _triangles / n / 1000.0, n,
		RenderingServer.get_video_adapter_name()])
	var over := over_budget(_draw_calls / n, _triangles / n / 1000.0, max_draw_calls, max_triangles_k)
	if not over.is_empty():
		print("BENCHMARK OVER BUDGET: " + ", ".join(over))
	get_tree().quit(1 if not over.is_empty() else 0)


## What's over a budget (0: none), as words; empty if nothing.
static func over_budget(draw_calls: float, triangles_k: float, max_draw_calls: float, max_triangles_k: float) -> Array[String]:
	var over: Array[String] = []
	if max_draw_calls > 0.0 and draw_calls > max_draw_calls:
		over.append("%.0f draw calls a frame, the budget %.0f" % [draw_calls, max_draw_calls])
	if max_triangles_k > 0.0 and triangles_k > max_triangles_k:
		over.append("%.0fk triangles a frame, the budget %.0fk" % [triangles_k, max_triangles_k])
	return over
