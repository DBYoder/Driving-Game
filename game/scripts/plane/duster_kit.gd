class_name DusterKit
extends RefCounted
## What the farm can buy the crop duster (docs/BACKLOG.md A18): a bigger hopper (a third more
## to a load: fewer reloads) and a wider boom (a wider swath: fewer passes). Each is bought
## once, from your farm's bank (FarmMenus), and kept in the records beside the duster's
## (DusterRecords.SECTION). Free jobs fly with what you've bought; the daily job's always
## flown with the stock plane, so its board stays fair (Flight).

const PARTS := {
	"hopper": {"name": "a bigger hopper", "price": 6000.0, "what": "200 gallons, not 150"},
	"boom": {"name": "a wider boom", "price": 4000.0, "what": "a 22 m swath, not 18"},
}
const HOPPER := 4.0 / 3.0  ## the bigger hopper holds this many of the stock one
const SWATH := 22.0  ## m: the wider boom's swath (WorkOrder.SWATH's the stock one)


## What's been bought, in the records at `path`: part → true ("": none, as in tests).
static func owned(path: String) -> Dictionary:
	var out := {}
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK:
		return out
	for id: String in PARTS:
		if bool(cfg.get_value(DusterRecords.SECTION, "kit_" + id, false)):
			out[id] = true
	return out


## `id` bought: kept in the records at `path`.
static func add(path: String, id: String) -> void:
	if path == "" or not PARTS.has(id):
		return
	var cfg := ConfigFile.new()
	cfg.load(path)  # (none yet: a fresh one)
	cfg.set_value(DusterRecords.SECTION, "kit_" + id, true)
	cfg.save(path)


## "a bigger hopper and a wider boom" for what's in `kit` ("" none).
static func describe(kit: Dictionary) -> String:
	var names := []
	for id: String in PARTS:
		if kit.get(id, false):
			names.append(PARTS[id].name)
	return " and ".join(names)
