class_name FarmSave
extends RefCounted
## Your farm, saved (docs/COLLECTION_PLAN.md §4.5, item 22): the career outlasts the game. It's
## written whenever the farm's screen shows, next to the records (RunTracker.SAVE_PATH), and
## read back the next time you go to Your farm.
##
## What's kept is the farm's own data: its scalars, each pen and pasture with its cattle, the
## hay in the barn, the hay ground, the bank, the latest market report, the random number
## generator's state and the weather's and the market cycle's seeds (their weeks come off them). A sale left midway isn't:
## read back, the sale went on without you (what you'd bought or sold by then stays).

const VERSION := 1
const FILE := "barn_farm.sav"


## Where the farm's kept, beside the records file at `records_path` ("" for none: tests).
static func path_for(records_path: String) -> String:
	return "" if records_path == "" else records_path.get_base_dir().path_join(FILE)


static func exists(path: String) -> bool:
	return path != "" and FileAccess.file_exists(path)


## Writes `farm` to `path` (by way of a temporary file, so a crash can't leave half a save).
static func save(farm: Farm, path: String) -> bool:
	if path == "":
		return false
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(pack(farm))  # (binary: the numbers exactly as they are, and no objects)
	file.close()
	if DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	return true


## The farm at `path` (null: none, or one this version can't read), on `market`.
static func load_farm(path: String, market: CattleMarket) -> Farm:
	if not exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var data = null
	if file.get_length() >= 8 and file.get_32() == file.get_length() - 4:  # (store_var()'s length, then the data)
		file.seek(0)
		data = file.get_var()
	file.close()
	if not data is Dictionary or int(data.get("version", 0)) != VERSION:
		return null
	return unpack(data, market)


static func erase(path: String) -> void:
	if exists(path):
		DirAccess.remove_absolute(path)


## `farm` as plain data.
static func pack(farm: Farm) -> Dictionary:
	var pens := []
	for pen: Pen in farm.pens:
		pens.append({"pasture": pen is Pasture, "vars": _vars(pen), "cattle": pen.cattle.map(func(a: Bovine): return _vars(a))})
	return {"version": VERSION, "farm": _vars(farm), "pens": pens, "hay": farm.hay.map(func(h: Hay): return _vars(h)),
		"hay_field": _vars(farm.hay_field), "bank": _vars(farm.bank), "weather": _vars(farm.weather),
		"report": _vars(farm.report) if farm.report else {}, "market": _vars(farm.market), "cycle": _vars(farm.cycle),
		"rng": {"seed": farm.rng.seed, "state": farm.rng.state}}


## The farm `data` (pack()) on `market`. A sale left midway is over (see the top).
static func unpack(data: Dictionary, market: CattleMarket) -> Farm:
	var farm := Farm.new()
	_set_vars(farm, data.farm)
	_set_vars(market, data.get("market", {}))
	farm.market = market
	farm.pens.clear()
	for p: Dictionary in data.pens:
		var pen: Pen = Pasture.new() if p.pasture else Pen.new()
		_set_vars(pen, p.vars)
		for v: Dictionary in p.cattle:
			var a := Bovine.new()
			_set_vars(a, v)
			pen.cattle.append(a)
		farm.pens.append(pen)
	farm.hay.clear()
	for v: Dictionary in data.hay:
		var h := Hay.new()
		_set_vars(h, v)
		farm.hay.append(h)
	_set_vars(farm.hay_field, data.hay_field)
	_set_vars(farm.bank, data.bank)
	_set_vars(farm.weather, data.weather)
	farm.cycle.seed_value = farm.seed_value  # (a save from before item 23)
	_set_vars(farm.cycle, data.get("cycle", {}))
	farm.cycle.weather = farm.weather
	market.set_week(farm.cycle.week(farm.date))
	if not data.report.is_empty():
		farm.report = MarketReport.new()
		_set_vars(farm.report, data.report)
	farm.rng.seed = int(data.rng.seed)
	farm.rng.state = int(data.rng.state)
	if farm.to_sale and farm.sale_lot > 0:
		farm.sale_over(farm.sale_on(farm.date, market))
	if farm.hay_to_sale and farm.hay_lot > 0:
		farm.hay_to_sale = false
	return farm


## An object's script variables that are plain data (not objects, nor arrays of them; not
## the ones starting "_", which are worked out again).
static func _vars(o: Object) -> Dictionary:
	var out := {}
	for p: Dictionary in o.get_property_list():
		var name := String(p.name)
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or name.begins_with("_"):
			continue
		var v = o.get(name)
		if v is Object or (v is Array and (v as Array).get_typed_builtin() == TYPE_OBJECT):
			continue
		out[name] = v.duplicate(true) if v is Array or v is Dictionary else v
	return out


## Sets `o`'s script variables from `values` (_vars()), those it has.
static func _set_vars(o: Object, values: Dictionary) -> void:
	var names := {}
	for p: Dictionary in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names[String(p.name)] = true
	for name: String in values:
		if names.has(name):
			var now = o.get(name)
			if now is Array and now.is_typed():
				(now as Array).assign(values[name])
			else:
				o.set(name, values[name])
