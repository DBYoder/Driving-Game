class_name Bank
extends RefCounted
## Your bank (docs/COLLECTION_PLAN.md §4.4, item 21): an operating loan, a line of credit that
## what you spend draws on once your own money's gone, and that what comes in pays down first
## (so it's all in Farm.cash: under zero, that's the loan). Interest on it every week. Over the
## line, the banker calls: more interest on what's over, nothing more bought till you're back
## under it, and CALL_WEEKS running over, he sends all your cattle to the sale.
##
## Once a year, the first Thursday in February, the yearly review: what you're worth (your
## money, the cattle and the hay at this week's prices, less the loan), how the year went, and
## the line for the year to come: he'll lend LEVERAGE dollars on each one of yours.
##
## It keeps the year's interest and what the barn and the trucking took (Farm), for the bank's
## screen; and what's come in from off the farm, the other games' pay (BACKLOG A11: one bank).

const BANKER := "Roger"  ## (made up)
const RATE := Notebook.INTEREST  ## a year, on the loan (the notebook's plans count it on what you pay)
const PENALTY := 0.04  ## a year more, on what's over the line
const LEVERAGE := 3.0  ## the line: this times what you're worth (a quarter down on what you buy)...
const MOST := 500000.0  ## ...up to this...
const STEP := 5000.0  ## ...in steps of this
const CALL_WEEKS := 4  ## over the line this many weeks running, and he sends your cattle to the sale
const REVIEW_MONTH := 2  ## the yearly review: the first Thursday of this month
const FEES := ["commission", "yardage", "checkoff", "trucking", "no-sale"]
const FEE_NAMES := {"commission": "The commission", "yardage": "Yardage", "checkoff": "The checkoff",
	"trucking": "Trucking", "no-sale": "No-sale fees"}
const EARNED := ["dusting"]  ## pay from off the farm: the other games (BACKLOG A11)
const EARNED_NAMES := {"dusting": "Crop dusting"}

var line := 0.0  ## $ you can be on the loan
var worth_then := 0.0  ## what you were worth at the last review (or to start with)
var reviewed := ""  ## the last review's date ("": none yet)
var interest := 0.0  ## $ paid since the last review (or the start)
var last_interest := 0.0  ## $ the week just fed
var fees := {}  ## $ the barn and the trucking have taken since then: FEES → $
var earned := {}  ## $ come in from off the farm since then: EARNED → $ (under zero: it cost you)
var over_weeks := 0  ## weeks running you've been over the line


## A bank for someone starting with `worth` of their own.
static func opened(worth: float) -> Bank:
	var bank := Bank.new()
	bank.worth_then = worth
	bank.line = line_for(worth)
	return bank


## The line for someone worth `worth`.
static func line_for(worth: float) -> float:
	return clampf(floorf(LEVERAGE * worth / STEP) * STEP, 0.0, MOST)


## $ on the loan, with `cash` (under zero: borrowed).
static func loan(cash: float) -> float:
	return maxf(-cash, 0.0)


## $ over the line, with `cash`.
func over(cash: float) -> float:
	return maxf(loan(cash) - line, 0.0)


## A week's interest on the loan, with `cash`, charged (kept; returned).
func charge(cash: float) -> float:
	last_interest = (loan(cash) * RATE + over(cash) * PENALTY) * 7.0 / 365.0
	interest += last_interest
	return last_interest


## `dollars` to `fee` (FEES), kept for the year.
func pay(fee: String, dollars: float) -> void:
	fees[fee] = fees.get(fee, 0.0) + dollars


## `dollars` come in from off the farm, `what` (EARNED), kept for the year.
func earn(what: String, dollars: float) -> void:
	earned[what] = earned.get(what, 0.0) + dollars


func fees_total() -> float:
	var total := 0.0
	for fee: String in fees:
		total += fees[fee]
	return total


## Whether `date` ("2027-02-04") is the yearly review: the first Thursday in February.
static func review_on(date: String) -> bool:
	return int(date.substr(5, 2)) == REVIEW_MONTH and int(date.substr(8, 2)) <= 7


## The next review after `date` (a Thursday).
static func next_review(date: String) -> String:
	var d := Farm.shift(date, 7)
	while not review_on(d):
		d = Farm.shift(d, 7)
	return d


## The yearly review on `date`, you being worth `worth`: the line for the year to come, and the
## year started over. Returns what the banker said.
func review(worth: float, date: String) -> String:
	var was := line
	var change := worth - worth_then
	line = line_for(worth)
	worth_then = worth
	reviewed = date
	interest = 0.0
	fees = {}
	earned = {}
	var said := "Your yearly review with %s at the bank: " % BANKER
	if worth <= 0.0:
		return said + "you owe more than you've got (%s). He won't carry you any further: he's calling the loan." % SaleRingScreen._money(worth)
	said += "you're worth %s, %s %s on the year. " % [SaleRingScreen._money(worth), "up" if change >= 0.0 else "down",
		SaleRingScreen._money(absf(change))]
	if line > was:
		return said + "He's raised your line to %s." % SaleRingScreen._money(line)
	if line < was:
		return said + "He's cut your line to %s." % SaleRingScreen._money(line)
	return said + "He's kept your line at %s." % SaleRingScreen._money(line)


## Whether he's had enough: over the line CALL_WEEKS running (or the loan's called).
func calling() -> bool:
	return over_weeks >= CALL_WEEKS
