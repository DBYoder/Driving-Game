class_name Auction
extends RefCounted
## One lot through the ring, the way the auctioneer sells it.
##
## He opens above what they're worth and comes down an ask a beat until somebody starts
## them. Then he climbs, an ask a beat: whoever takes an ask has the bid and he asks the
## next step up. An ask nobody takes brings the step down ($5, $2, $1, 50¢ a hundred for
## feeders), and once nobody takes the smallest step: going once, going twice, sold. If
## nobody starts them before he's down to the floor (FLOOR), they don't sell; nor do they if
## the bidding stops under the seller's own floor.
##
## Pure logic: tick() it along (the ring screen does, every frame; tests do, quickly).

enum State { OPENING, BIDDING, SOLD, NO_SALE }

const BEAT := 0.9  ## seconds an ask stands while he's climbing: the chant's rhythm
const OPEN_BEAT := 0.6  ## and while he's coming down to a start
const OPEN_AT := 1.15  ## he opens at this share of what they're worth...
const OPEN_DROP := 0.05  ## ...comes down this share of it an ask...
const FLOOR := 0.6  ## ...and no lower than this share: then it's no sale
const GOING := 3  ## unanswered asks at the smallest step: going once, going twice, sold
## The steps he climbs in, biggest first, $/cwt (or $/head for bred cows and pairs).
const STEPS := {
	CattleMarket.FEEDER: [5.0, 2.0, 1.0, 0.5],
	CattleMarket.FAT: [1.0, 0.5, 0.25],
	CattleMarket.COW: [2.0, 1.0, 0.5],
	CattleMarket.BULL: [2.0, 1.0, 0.5],
	CattleMarket.BRED: [100.0, 50.0, 25.0],
	CattleMarket.HAY: [5.0, 2.0, 1.0],
}

var lot: Lot
var bidders: Array[Bidder] = []  ## everyone in the seats, you included
var state := State.OPENING
var ask := 0.0  ## what he's asking
var bid := 0.0  ## the standing bid (once somebody's started them)
var high: Bidder  ## who has it
var step := 0  ## which of STEPS he's climbing in
var going := 0  ## asks at the smallest step nobody's taken (1: going once, 2: going twice)
var time := 0.0  ## since the lot came in
var took_after := 0.0  ## how long the last bid took, after its ask (seconds: a tell)
var worth := 0.0  ## what the auctioneer reckons they're worth (the market's middle for them)
var floor := 0.0  ## the seller's (Lot.floor): bidding that stops under it is no sale
var rng := RandomNumberGenerator.new()
var _held := 0.0  ## how long the ask has stood
var _answers := {}  ## Bidder -> how long after the ask they'll take it


## `worth`: what the auctioneer reckons they'll bring ($/cwt or $/head), which he opens above.
func _init(the_lot: Lot, the_bidders: Array[Bidder], the_worth: float, seed_value := 1) -> void:
	lot = the_lot
	bidders = the_bidders
	worth = the_worth
	rng.seed = seed_value
	_set_ask(_snap(worth * OPEN_AT))


func over() -> bool:
	return state == State.SOLD or state == State.NO_SALE


func steps() -> Array:
	return STEPS[lot.kind]


## How long an ask stands now.
func beat() -> float:
	return OPEN_BEAT if state == State.OPENING else BEAT


## The bidder takes the ask (you: the nod, from the button). False if they can't: it's over,
## or it's already theirs (nobody bids against themselves, but the crowd's many: one of them
## takes it off another, under a new number).
func take(b: Bidder) -> bool:
	if over() or (high == b and not b.many):
		return false
	if high == b:
		b.number = 100 + rng.randi() % 300
	var was := high
	took_after = _held
	bid = ask
	high = b
	b.took(self)
	if was:
		was.outbid(b)
	if state == State.OPENING:
		state = State.BIDDING
		step = 0
	going = 0
	_set_ask(_snap(bid + steps()[step]))
	return true


func tick(delta: float) -> void:
	if over():
		return
	time += delta
	_held += delta
	# The first to answer gets it (the ringman takes the first bid he sees).
	var first: Bidder = null
	for b: Bidder in _answers:
		if _answers[b] <= _held and (first == null or _answers[b] < _answers[first]):
			first = b
	if first:
		take(first)
	elif _held >= beat():
		_unanswered()


## Nobody took the ask.
func _unanswered() -> void:
	if state == State.OPENING:
		var lower := _snap(ask - worth * OPEN_DROP)
		if lower < worth * FLOOR:
			state = State.NO_SALE
			_answers.clear()
		else:
			_set_ask(lower)
	elif step < steps().size() - 1:
		step += 1
		_set_ask(_snap(bid + steps()[step]))
	else:
		going += 1
		if going >= GOING:
			state = State.SOLD if bid >= floor - 0.001 else State.NO_SALE
			_answers.clear()
		else:
			_set_ask(ask)


func _set_ask(price: float) -> void:
	ask = price
	_held = 0.0
	_answers.clear()
	for b: Bidder in bidders:
		var t := b.answer(self, rng)
		if t < INF:
			_answers[b] = t


## Prices go in the smallest step: a quarter a hundred, $5 a head, or a dollar a bale.
func _snap(price: float) -> float:
	if lot.kind == CattleMarket.HAY:
		return snappedf(price, 1.0)
	return snappedf(price, 5.0 if CattleMarket.per_head(lot.kind) else 0.25)
