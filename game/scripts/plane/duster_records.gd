class_name DusterRecords
extends RefCounted
## The crop duster's records (docs/BACKLOG.md A10): the jobs flown, the acres sprayed, what
## they've paid, and your best job; and the daily jobs (A14): your best of them, and your
## best today. Kept in the same file as the driving game's (RunTracker.SAVE_PATH), in a
## section of their own.

const SECTION := "crop_duster"


## Counts a finished job (WorkOrder): returns whether it paid the best yet. `daily`: the day
## of the daily job it was ("" a free one), kept as your best that day and of them all.
## (`path` "": nothing's kept: tests.)
static func add_job(path: String, order: WorkOrder, daily := "") -> bool:
	if path == "":
		return false
	var cfg := ConfigFile.new()
	cfg.load(path)  # (none yet: a fresh one)
	var jobs := int(cfg.get_value(SECTION, "jobs", 0))
	var pay: float = order.pay().total
	var best := jobs == 0 or pay > float(cfg.get_value(SECTION, "best_pay", 0.0))
	cfg.set_value(SECTION, "jobs", jobs + 1)
	cfg.set_value(SECTION, "acres", float(cfg.get_value(SECTION, "acres", 0.0)) + order.acres())
	cfg.set_value(SECTION, "earned", float(cfg.get_value(SECTION, "earned", 0.0)) + pay)
	if best:
		cfg.set_value(SECTION, "best_pay", pay)
		cfg.set_value(SECTION, "best_field", order.title)
	if daily != "":
		var dailies := int(cfg.get_value(SECTION, "dailies", 0))
		cfg.set_value(SECTION, "dailies", dailies + 1)
		if dailies == 0 or pay > float(cfg.get_value(SECTION, "best_daily_pay", 0.0)):
			cfg.set_value(SECTION, "best_daily_pay", pay)
			cfg.set_value(SECTION, "best_daily_day", daily)
		if String(cfg.get_value(SECTION, "today", "")) != daily or pay > float(cfg.get_value(SECTION, "today_pay", 0.0)):
			cfg.set_value(SECTION, "today", daily)
			cfg.set_value(SECTION, "today_pay", pay)
	cfg.save(path)
	return best


## {jobs, acres, earned, best_pay, best_field, dailies, best_daily_pay, best_daily_day, today,
## today_pay}: 0 and "" before your first job (`today`: the last day you flew its daily job,
## `today_pay` your best that day).
static func read(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if path != "":
		cfg.load(path)
	return {"jobs": int(cfg.get_value(SECTION, "jobs", 0)), "acres": float(cfg.get_value(SECTION, "acres", 0.0)),
		"earned": float(cfg.get_value(SECTION, "earned", 0.0)), "best_pay": float(cfg.get_value(SECTION, "best_pay", 0.0)),
		"best_field": String(cfg.get_value(SECTION, "best_field", "")), "dailies": int(cfg.get_value(SECTION, "dailies", 0)),
		"best_daily_pay": float(cfg.get_value(SECTION, "best_daily_pay", 0.0)),
		"best_daily_day": String(cfg.get_value(SECTION, "best_daily_day", "")), "today": String(cfg.get_value(SECTION, "today", "")),
		"today_pay": float(cfg.get_value(SECTION, "today_pay", 0.0))}


## Your best pay on `day`'s daily job (NAN: you haven't flown it).
static func best_on(path: String, day: String) -> float:
	var r := read(path)
	return r.today_pay if r.today == day and day != "" else NAN


## For the records screen: "Best job: $512 (Kesselring's east 20)\n3 jobs, 59 acres sprayed,
## $1,240 earned\nBest daily job: $498 (Thursday, December 10), of 2"
static func describe(path: String) -> String:
	var r := read(path)
	if r.jobs == 0:
		return "No jobs yet: Crop dusting's on the hub"
	var text := "Best job: %s (%s)\n%d %s, %d acres sprayed, %s earned" % [money(r.best_pay), r.best_field, r.jobs,
		"job" if r.jobs == 1 else "jobs", roundi(r.acres), money(r.earned)]
	if r.dailies > 0:
		text += "\nBest daily job: %s (%s), of %d" % [money(r.best_daily_pay), Challenge.describe_date(r.best_daily_day), r.dailies]
	return text


## "$1,240", "−$86"
static func money(amount: float) -> String:
	return ("−" if amount < -0.5 else "") + "$" + Hud._fmt(roundi(absf(amount)))
