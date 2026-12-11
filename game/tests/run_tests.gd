extends SceneTree
## Headless test runner:
##   godot --headless --path game -s res://tests/run_tests.gd
##   godot --headless --path game -s res://tests/run_tests.gd -- test_models test_routes
## Runs every test_* method in res://tests/test_*.gd (or only the files named after the --)
## and exits non-zero on any failure.
##
## A test also fails if the game's code hits a script error while it runs (a bad key, an index
## out of range, a call on null, a string formatting error, a push_error()). Such an error
## stops the function it's in, so without this a test whose checks never ran would pass.


## Hears the engine's errors while a test runs: script errors, and errors raised from script
## (they've a GDScript backtrace). Engine errors with no script behind them (a driver, the
## audio in a headless run) aren't the test's.
class Errors extends Logger:
	var heard: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var from_script := error_type == ERROR_TYPE_SCRIPT \
			or (error_type == ERROR_TYPE_ERROR and script_backtraces.any(func(b: ScriptBacktrace): return not b.is_empty()))
		if not from_script:
			return
		var what := rationale if rationale != "" else code
		var where := "%s:%d" % [file, line]
		for b: ScriptBacktrace in script_backtraces:
			if not b.is_empty():
				where = "%s:%d" % [b.get_frame_file(0), b.get_frame_line(0)]
				break
		_lock.lock()
		heard.append("%s (%s, in %s)" % [what, where, function])
		_lock.unlock()

	func take() -> Array[String]:
		_lock.lock()
		var out := heard.duplicate()
		heard.clear()
		_lock.unlock()
		return out


func _initialize() -> void:
	await process_frame  # the scene tree's up: a test can put nodes in it (and they're in the world)
	var errors := Errors.new()
	OS.add_logger(errors)
	var files := Array(DirAccess.get_files_at("res://tests")).filter(
		func(f: String): return f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd" \
			and (OS.get_cmdline_user_args().is_empty() or f.get_basename() in OS.get_cmdline_user_args()))
	files.sort()

	var total := 0
	var failed := 0
	_on_purpose()  # (the runner's own check: it has to hear this one)
	if errors.take().is_empty():
		total += 1
		failed += 1
		print("  FAIL  the runner can't hear script errors: a test that hits one would pass")
	for file in files:
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			total += 1
			failed += 1
			print("  FAIL  %s does not compile (see errors above)" % file)
			continue
		var suite = script.new()
		errors.take()  # (loading it: not a test's)
		for method in script.get_script_method_list():
			if not method.name.begins_with("test_"):
				continue
			total += 1
			suite.failures.clear()
			suite.call(method.name)
			for e in errors.take():
				suite.failures.append("script error: " + e)
			if suite.failures.is_empty():
				print("  ok    %s.%s" % [file.get_basename(), method.name])
			else:
				failed += 1
				print("  FAIL  %s.%s" % [file.get_basename(), method.name])
				for f in suite.failures:
					print("          " + f)

	print("%d tests, %d failed" % [total, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 else 0)


## A script error, on purpose, for the runner to check it hears them.
func _on_purpose() -> void:
	var nothing := {}
	var _x = nothing["(the test runner checking it hears script errors: this one's on purpose)"]
