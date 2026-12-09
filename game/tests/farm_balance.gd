extends SceneTree
## The farm's pace (docs/BACKLOG.md A2): plays the farm game with FarmBot's plans on several
## seeds and prints what the farm's worth as it goes. Not a test (the runner only runs
## test_*.gd); test_farm_balance.gd pins what this finds.
##   godot --headless --path game -s res://tests/farm_balance.gd
##   godot --headless --path game -s res://tests/farm_balance.gd -- --years=3 --seeds=1,2,3 --plans=feeders
## (It names no game class itself: the game's scripts compile once the autoloads are up, in
## farm_bot.gd.)


func _initialize() -> void:
	await process_frame
	var years := 2
	var seeds := [1, 2, 3, 4, 5]
	var plans := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--years="):
			years = int(arg.get_slice("=", 1))
		elif arg.begins_with("--seeds="):
			seeds = Array(arg.get_slice("=", 1).split(",")).map(func(s): return int(s))
		elif arg.begins_with("--plans="):
			plans = Array(arg.get_slice("=", 1).split(","))
	load("res://tests/farm_bot.gd").report(root, years, seeds, plans)
	quit()
