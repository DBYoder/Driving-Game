class_name Bqa
extends RefCounted
## Beef Quality Assurance (docs/COLLECTION_PLAN.md §4.4, item 24): the packers buy fat cattle
## only from BQA-certified producers. The real certification's free and done online; here
## it's a short quiz on Feed and care: ASK questions of QUESTIONS, PASS of them right, and
## you're certified for YEARS. Each answer says why.

const ASK := 5
const PASS := 4
const YEARS := 3
## [the question, the right answer, two wrong ones, why].
const QUESTIONS := [
	["Where do shots given in the muscle go?", "In the neck, ahead of the shoulder", "In the rump", "In the back of the leg",
		"A shot leaves a blemish in the meat around it: the neck's a cheap cut, the rump and the leg aren't."],
	["The label says the shot can go under the skin or in the muscle. Which?", "Under the skin", "In the muscle",
		"Whichever's quicker", "Under the skin leaves no blemish in the meat."],
	["You've treated a steer with an antibiotic. When can he go to slaughter?", "Once the label's withdrawal time is past",
		"As soon as he's well", "A week after, whatever the label says", "The withdrawal time keeps drug residue out of the beef."],
	["The most to give in one place in the muscle?", "10 mL", "25 mL", "The whole dose, however much",
		"No more than 10 mL a site: split a bigger dose."],
	["A needle's bent. What do you do?", "Throw it away and take a new one", "Straighten it and carry on",
		"Use it to the end of the pen", "A straightened needle can break off in them, and end up in the beef."],
	["Using a drug in a way its label doesn't say (another dose, or for something else)?", "Only on your vet's say-so",
		"Fine, if it worked before", "Fine, if they aren't sick", "Off-label use needs a vet who knows your cattle."],
	["What do you write down when you treat one?", "The animal, the date, the product, the dose, where it went and the withdrawal",
		"Nothing: the vet keeps that", "Just what the product cost", "The records show the withdrawal's past before they sell."],
	["Moving cattle up the alley?", "Quietly, working their flight zone and point of balance", "With a hot shot on every one",
		"Fast, with plenty of noise", "Calm cattle bruise less, and stressed cattle make dark-cutting beef."],
	["Can cattle feed have meat and bone meal from cattle in it?", "No: it's against the law", "Yes, if it's cooked",
		"Yes, a little", "It's been banned since 1997, to keep mad cow disease out."],
	["A cow's down and can't get up. Send her to the sale?", "No: call the vet, and don't haul her", "Yes, if she'll load",
		"Yes, with the first load out", "Only cattle fit to travel go on the trailer."],
]

var bank: Array = QUESTIONS  ## where the questions come from ([the question, the right answer, two wrong ones, why])
var pass_at := PASS  ## how many right to pass
var picked: Array[int] = []  ## the questions asked, in order
var orders: Array = []  ## each one's answers, shuffled: [indexes into the question]
var at := 0  ## the one being asked
var right := 0
var said := ""  ## what was said about the last answer


## A quiz: `ask` of `questions` (QUESTIONS: BQA's), in an order off `seed_`, their answers
## shuffled; `pass_` of them right passes (another quiz the same way: Part107).
static func quiz(seed_: int, questions: Array = QUESTIONS, ask := ASK, pass_ := PASS) -> Bqa:
	var q := Bqa.new()
	q.bank = questions
	q.pass_at = pass_
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var all := range(questions.size())
	for i in range(all.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var swap: int = all[i]
		all[i] = all[j]
		all[j] = swap
	for i in ask:
		q.picked.append(all[i])
		var order := [1, 2, 3]
		for k in range(2, 0, -1):
			var j := rng.randi() % (k + 1)
			var swap: int = order[k]
			order[k] = order[j]
			order[j] = swap
		q.orders.append(order)
	return q


func done() -> bool:
	return at >= picked.size()


func passed() -> bool:
	return done() and right >= pass_at


## "Question 2 of 5: ..."
func question() -> String:
	return "Question %d of %d: %s" % [at + 1, picked.size(), bank[picked[at]][0]]


func answers() -> Array[String]:
	var out: Array[String] = []
	for i: int in orders[at]:
		out.append(bank[picked[at]][i])
	return out


## Which of answers() is right.
func right_one() -> int:
	return orders[at].find(1)


## Answer `i` (of answers()): counted, said why, and on to the next.
func answer(i: int) -> bool:
	var q: Array = bank[picked[at]]
	var ok := i == right_one()
	if ok:
		right += 1
	said = ("Right: %s" % q[4]) if ok else ("Not quite: %s. %s" % [q[1], q[4]])
	at += 1
	return ok


## The day a certificate from `date` runs out.
static func until(date: String) -> String:
	return "%d%s" % [int(date.substr(0, 4)) + YEARS, date.substr(4)]


## "December 2029": when a certificate from `date` runs out.
static func until_text(date: String) -> String:
	var end := until(date)
	return "%s %s" % [Challenge.MONTHS[int(end.substr(5, 2)) - 1], end.substr(0, 4)]


## Whether one certified on `certified` ("": never) still is on `date`.
static func current(certified: String, date: String) -> bool:
	return certified != "" and date < until(certified)
