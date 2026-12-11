class_name BarnRecords
extends RefCounted
## The sale barn's records (docs/COLLECTION_PLAN.md §8, item 8): your best sale day, how many
## sales you've been to and the head you've bought. Kept in the same file as the driving
## game's (RunTracker.SAVE_PATH), in a section of their own.

const SECTION := "sale_barn"


## Counts a sale day you've finished: `score`, SaleRingScreen's. Returns whether it's your best
## yet. (`path` "": nothing's kept: tests.)
static func add_sale(path: String, date: String, score: float, head: int) -> bool:
	if path == "":
		return false
	var cfg := ConfigFile.new()
	cfg.load(path)  # (none yet: a fresh one)
	var sales := int(cfg.get_value(SECTION, "sales", 0))
	var best := sales == 0 or score > float(cfg.get_value(SECTION, "best_score", 0.0))
	cfg.set_value(SECTION, "sales", sales + 1)
	cfg.set_value(SECTION, "head", int(cfg.get_value(SECTION, "head", 0)) + head)
	if best:
		cfg.set_value(SECTION, "best_score", score)
		cfg.set_value(SECTION, "best_date", date)
	cfg.save(path)
	return best


## {sales, head, best_score, best_date}: all 0 and "" before your first sale.
static func read(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if path != "":
		cfg.load(path)
	return {"sales": int(cfg.get_value(SECTION, "sales", 0)), "head": int(cfg.get_value(SECTION, "head", 0)),
		"best_score": float(cfg.get_value(SECTION, "best_score", 0.0)), "best_date": String(cfg.get_value(SECTION, "best_date", ""))}


## For the records screen: "Best day: +$3,366 (Thursday, December 10)\n4 sales, 220 head bought"
static func describe(path: String) -> String:
	var r := read(path)
	if r.sales == 0:
		return "No sales yet: Sale day at the barn's off Your farm's start screen"
	return "Best day: %s (%s)\n%d %s, %s head bought" % [SaleRingScreen._signed(r.best_score), Challenge.describe_date(r.best_date),
		r.sales, "sale" if r.sales == 1 else "sales", Hud._fmt(r.head)]
