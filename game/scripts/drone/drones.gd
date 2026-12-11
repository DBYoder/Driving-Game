class_name Drones
extends RefCounted
## The spray drones the hangar sells (docs/DRONE_PLAN.md, docs/BACKLOG.md A21), by their real
## names and at their real prices, financed on your farm's line (the bank's operating loan: an
## ag drone's bought like any other machine). A drone's pilot needs the FAA's Part 107
## certificate first (Part107). What's bought is kept in the records beside the crop duster's
## (DusterRecords.SECTION).

## id → its name, its price ($, ready to fly: the drone, its batteries and a charger), and
## what it is, in short (the hangar's line) and in full. The T50's (A24) is a US dealer's
## complete bundle: the drone, three DB1560 batteries, the C10000 fast charger (run off the
## trailer's generator), the RC Plus controller and its spreading system.
const LINE := {
	"t25": {"name": "the DJI Agras T25", "price": 18989.0, "short": "a 20 L spray drone ready to fly",
		"what": "a 20 L spray drone, ready to fly with spare batteries and a charger"},
	"t50": {"name": "the DJI Agras T50", "price": 28693.0, "short": "a 40 L drone for whole fields, its spreader too",
		"what": "a 40 L spray drone, ready to fly with three batteries, the fast charger and its spreading system (50 kg of seed)"},
}


## A drone's parts (id → its name, its price, which drone it's for, what it is in short and in
## full): the T25's spreading system, the hopper and spinner it carries in place of its spray
## tank to spread seed (A22: frost seeding the pastures' clover). Bought once, for a drone you
## have; kept in the records as the drones are.
const PARTS := {
	"t25_spreader": {"name": "the T25's spreading system", "price": 999.0, "drone": "t25",
		"short": "a 35 L hopper and spinner, for seed",
		"what": "a 35 L hopper and spinner disc in place of the spray tank, for seed and granules (25 kg a load)"},
}


## Which of the drones `have` (owned()) flies a job of `kind`: "strip" (Drone jobs, the small
## ones: the T25 if you've one), "field" (Whole fields: the T50's), or "farm" (your pastures: the
## bigger if you've both). With none (tests), the one the job's made for.
static func flies(have: Dictionary, kind: String) -> String:
	if kind == "field":
		return "t50"
	if kind == "farm":
		return "t50" if have.has("t50") else "t25"
	return "t25" if have.has("t25") or not have.has("t50") else "t50"


## Whether a drone `have` (owned()) and `parts_` (parts()) spreads seed: the T25 with its
## spreading system, or the T50 (it comes with its own).
static func spreads(have: Dictionary, parts_: Dictionary) -> bool:
	return have.has("t50") or (have.has("t25") and parts_.has("t25_spreader"))


## The drones bought, in the records at `path`: id → true ("": none, as in tests).
static func owned(path: String) -> Dictionary:
	var out := {}
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK:
		return out
	for id: String in LINE:
		if bool(cfg.get_value(DusterRecords.SECTION, "drone_" + id, false)):
			out[id] = true
	return out


## `id` bought: kept in the records at `path`.
static func add(path: String, id: String) -> void:
	if path == "" or not LINE.has(id):
		return
	var cfg := ConfigFile.new()
	cfg.load(path)  # (none yet: a fresh one)
	cfg.set_value(DusterRecords.SECTION, "drone_" + id, true)
	cfg.save(path)


## The drones' parts bought (PARTS), in the records at `path`: id → true.
static func parts(path: String) -> Dictionary:
	var out := {}
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK:
		return out
	for id: String in PARTS:
		if bool(cfg.get_value(DusterRecords.SECTION, "drone_part_" + id, false)):
			out[id] = true
	return out


## Part `id` (PARTS) bought: kept in the records at `path`.
static func add_part(path: String, id: String) -> void:
	if path == "" or not PARTS.has(id):
		return
	var cfg := ConfigFile.new()
	cfg.load(path)  # (none yet: a fresh one)
	cfg.set_value(DusterRecords.SECTION, "drone_part_" + id, true)
	cfg.save(path)
