class_name DusterRecords
extends RefCounted
## The crop duster's records (docs/BACKLOG.md A10): the jobs flown, the acres sprayed, what
## they've paid, and your best job. Kept in the same file as the driving game's
## (RunTracker.SAVE_PATH), in a section of their own.

const SECTION := "crop_duster"


## Counts a finished job (WorkOrder): returns whether it paid the best yet. (`path` "":
## nothing's kept: tests.)
static func add_job(path: String, order: WorkOrder) -> bool:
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
	cfg.save(path)
	return best


## {jobs, acres, earned, best_pay, best_field}: 0 and "" before your first job.
static func read(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if path != "":
		cfg.load(path)
	return {"jobs": int(cfg.get_value(SECTION, "jobs", 0)), "acres": float(cfg.get_value(SECTION, "acres", 0.0)),
		"earned": float(cfg.get_value(SECTION, "earned", 0.0)), "best_pay": float(cfg.get_value(SECTION, "best_pay", 0.0)),
		"best_field": String(cfg.get_value(SECTION, "best_field", ""))}


## For the records screen: "Best job: $512 (Kesselring's east 20)\n3 jobs, 59 acres sprayed, $1,240 earned"
static func describe(path: String) -> String:
	var r := read(path)
	if r.jobs == 0:
		return "No jobs yet: Crop dusting's on the hub"
	return "Best job: %s (%s)\n%d %s, %d acres sprayed, %s earned" % [money(r.best_pay), r.best_field, r.jobs,
		"job" if r.jobs == 1 else "jobs", roundi(r.acres), money(r.earned)]


## "$1,240", "−$86"
static func money(amount: float) -> String:
	return ("−" if amount < -0.5 else "") + "$" + Hud._fmt(roundi(absf(amount)))
