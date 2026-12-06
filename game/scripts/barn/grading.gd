class_name Grading
extends RefCounted
## Fat cattle (docs/COLLECTION_PLAN.md §4.4, item 24): when a feeder's done, how it'd grade,
## and where the packers put it in the week's fat cattle range.
##
## A feeder that's heavy enough (FAT_FROM) sells with the fat cattle at 9, to the packers.
## They buy on a grid:
## - the grade: how many would grade Choice, not Select. That comes with days on corn (the
##   finisher ration; the grower's half as good) and the breed's knack for marbling (Angus
##   most, Charolais least), and each has a little of its own.
## - the yield grade (1 lean to 5 wasty): how much fat's trimmed off. It goes up the longer
##   they're on corn, and over 3 the packers dock them.
## - the weight: too heavy (over HEAVY) for the boxes, and they're docked again.
## So every week past finished costs more and adds less: the gain slows, the grade's about as
## good as it'll get, and the yield grade and the weight go against you.
##
## The packers buy fat cattle only from BQA-certified producers (Beef Quality Assurance: Bqa,
## a short quiz). Without it, the packer buyers stay out of your fat cattle, and the rest pay
## less for them (NO_BQA).

const FAT_FROM := {"steer": 1150.0, "heifer": 1050.0}  ## lb: a feeder this heavy's a fat (a bull's a steer's)
const FINISH := 150.0  ## lb past that the notebook's plans take them to
const MARBLING := {"Angus": 0.6, "red Angus": 0.5, "Simm-Angus": 0.3, "black white-face": 0.3, "Hereford": 0.0,
	"Charolais-cross": -0.4, "Holstein": 0.2, "mixed": 0.2}  ## the breed's knack, in log-odds of Choice
const KNACK := 0.35  ## each one's own on top, a standard deviation
const CHOICE_DAYS := 120.0  ## on the finisher, an average one's even odds for Choice...
const CHOICE_SLOPE := 45.0  ## ...and the odds go up e times for each this many days more
const GROWER := 0.5  ## a day on the grower ration counts this much of one on the finisher
const YIELD_DAYS := 100.0  ## a yield grade for each this many days on corn, from 1
const HEIFER_FAT := 1.1  ## (a heifer fattens sooner)
const GRADE := [0.25, 0.55]  ## where the packers put them in the week's range: so far, plus so far for each share Choice...
const YIELD_DOCK := 0.15  ## ...less this for each yield grade over 3...
const HEAVY := 1550.0  ## ...and over this many lb...
const HEAVY_DOCK := 0.002  ## ...this for each lb over
const NO_BQA := 0.9  ## without BQA, what the buyers who aren't packers give for fat cattle, of what they'd give


## The chance one with `marbling` (its knack, log-odds) grades Choice after `days` on corn.
static func choice(days: float, marbling: float) -> float:
	return 1.0 / (1.0 + exp(-((days - CHOICE_DAYS) / CHOICE_SLOPE + marbling)))


## The yield grade after `days` on corn (1 lean, 5 wasty).
static func yield_grade(days: float, sex := "steer") -> float:
	return clampf(1.0 + days / YIELD_DAYS * (HEIFER_FAT if sex == "heifer" else 1.0), 1.0, 5.0)


## Where the packers put one in the week's fat cattle range (CattleMarket's quality): its
## `choice` (chance), its yield grade `yg` and `weight`.
static func grid(choice_: float, yg: float, weight: float) -> float:
	return clampf(GRADE[0] + GRADE[1] * choice_ - YIELD_DOCK * maxf(yg - 3.0, 0.0) - HEAVY_DOCK * maxf(weight - HEAVY, 0.0), 0.0, 1.0)


## Whether a feeder at `weight` (a `sex`) sells as fat cattle.
static func fat(weight: float, sex: String) -> bool:
	return weight >= FAT_FROM["heifer" if sex == "heifer" else "steer"]


## The breed's knack for marbling.
static func marbling(breed: String) -> float:
	return MARBLING.get(breed, 0.0)


## "72% Choice, yield grade 2.9"
static func describe(choice_: float, yg: float) -> String:
	return "%d%% Choice, yield grade %.1f" % [roundi(choice_ * 100.0), yg]
