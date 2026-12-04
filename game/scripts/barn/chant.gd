class_name Chant
extends RefCounted
## The auctioneer's chant (docs/COLLECTION_PLAN.md §4.3, item 7): the words he says, one at a
## time, in time, following the auction. "Two-eighty-five, now ninety, ninety, will ya give
## ninety?" Prices are said the way an auctioneer says them: the dollars a hundredweight
## ("two-eighty-five", and "and a quarter"; once he's in a hundred, just "ninety"), a head
## ("twenty-six fifty"). SaleRingScreen shows what he's said as a ticker and BarnVoice says it.

const SYLLABLE := 0.12  ## s a syllable takes: about eight a second
const GAP := 0.04  ## s between words
const KEEP := 24  ## words kept for the ticker

const ONES := ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
	"thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
const TENS := ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
const CENTS := {25: "and a quarter", 50: "and a half", 75: "and three-quarters"}
const BOUND := "\u00a0"  ## holds a price's words together, as one word of the chant

var said: Array[String] = []  ## the words so far (the last KEEP of them)
var _queue: Array[String] = []  ## the rest of the phrase he's in
var _for := ""  ## what the auction was doing when he started it (a new ask: a new phrase)
var _wait := 0.0  ## s till the next word
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 1) -> void:
	_rng.seed = seed_value


## The chant goes on: returns the word he starts saying now ("" between words), and how
## long it takes (word_time()).
func step(delta: float, a: Auction, you: Bidder) -> String:
	_wait -= delta
	if _wait > 0.0:
		return ""
	var now := _state(a)
	if now != _for or _queue.is_empty():
		if now == _for and a.over():
			return ""  # (he's said it: sold, or no sale)
		# (Something's changed mid-phrase: straight to the new numbers. Nothing has: on with the chant.)
		_queue = phrase(a, you, _rng, now != _for and _for != "")
		_for = now
	var word: String = _queue.pop_front()
	said.append(word)
	if said.size() > KEEP:
		said.pop_front()
	_wait = word_time(word)
	return word


## The last of what he's said, about `chars` long.
func ticker(chars := 64) -> String:
	var text := ""
	for i in range(said.size() - 1, -1, -1):
		var next := said[i] + (" " + text if text != "" else "")
		if next.length() > chars:
			break
		text = next
	return text


## Starts afresh: a new lot.
func reset() -> void:
	said.clear()
	_queue.clear()
	_for = ""
	_wait = 0.0


## How long a word takes to say.
static func word_time(word: String) -> float:
	return syllables(word) * SYLLABLE + GAP


## The vowel sounds in a word (at least one): "who'll" 1, "twenty-six" 3, "quarter" 2.
static func syllables(word: String) -> int:
	var n := 0
	var in_vowel := false
	var w := word.to_lower()
	for i in w.length():
		var c := w[i]
		var vowel := c in ["a", "e", "i", "o", "u", "y"]
		if vowel and not in_vowel:
			n += 1
		in_vowel = vowel
	if w.ends_with("e") and not w.ends_with("ee") and n > 1 and not w.ends_with("le"):
		n -= 1  # (a silent e: "give", "five", "nine")
	return maxi(n, 1)


## What the auction's doing, in brief: when it changes, he starts a new phrase.
static func _state(a: Auction) -> String:
	return "%d %.2f %.2f %d" % [a.state, a.ask, a.bid, a.going]


## What he says next, word by word: `quick`, just the new numbers (he's broken off a phrase
## for them); otherwise the whole of it.
static func phrase(a: Auction, you: Bidder, rng: RandomNumberGenerator, quick := false) -> Array[String]:
	var head := CattleMarket.per_head(a.lot.kind)
	var ask := say(a.ask, head)
	var words := ""
	match a.state:
		Auction.State.OPENING when quick:
			words = "%s," % ask
		Auction.State.OPENING:
			words = ["who'll give me %s, %s, who'll give %s?", "%s dollar bid, who'll start 'em at %s, %s?",
				"start 'em at %s, %s, %s, who'll give it?"][rng.randi() % 3] % [ask, ask, ask]
		Auction.State.SOLD:
			words = "SOLD! %s, %s." % [say(a.bid, head), ("to you, number " if a.high == you else "number ") + say(a.high.number, false)]
		Auction.State.NO_SALE:
			words = "no sale, pass 'em out."
		_:
			var bid := say(a.bid, head)
			var short := say(a.ask, head, a.bid)
			match a.going:
				1:
					words = "%s, going once, %s?" % [bid, short]
				2:
					words = "%s, going twice, last call, %s?" % [bid, short]
				_ when quick:
					words = "%s bid, now %s," % [bid, short]
				_:
					words = ["%s bid, now %s, %s, will ya give %s?", "%s dollar bid, now %s, %s, %s?", "%s, now %s, %s, would ya give %s?",
						"%s bid it, %s, %s, who'll give %s?"][rng.randi() % 4] % [bid, short, short, short]
	var out: Array[String] = []
	for w in words.split(" ", false):
		out.append(w)
	return out


## A price the way an auctioneer says it: $/cwt "two-eighty-five", "three hundred", "three-oh-
## five and a half"; a head "twenty-six fifty", "nine-fifty", "three thousand". With `from`
## (the bid he's got) in the same hundred, just what's past the hundred: "ninety".
static func say(price: float, per_head: bool, from := -1.0) -> String:
	var dollars := int(round(price * 4.0)) / 4
	var cents := int(round((price - dollars) * 100.0))
	var hundreds := dollars / 100
	var rest := dollars % 100
	var text := ""
	if from >= 0.0 and int(from) / 100 == hundreds and rest != 0:
		text = _rest(rest, false)
	elif per_head and hundreds >= 10:
		if rest == 0 and hundreds % 10 == 0:
			text = _number(hundreds / 10) + " thousand"
		else:
			text = _number(hundreds) + (" hundred" if rest == 0 else " " + _rest(rest, true))
	elif hundreds == 0:
		text = _number(rest)
	else:
		text = _number(hundreds) + (" hundred" if rest == 0 else "-" + _rest(rest, true))
	if cents in CENTS:
		text += " " + CENTS[cents]
	return text.replace(" ", BOUND)


## 0–99 after a hundred: "eighty-five", "twelve", "oh-five" (after the hundred, `oh`).
static func _rest(n: int, oh: bool) -> String:
	return ("oh-" if oh else "") + ONES[n] if n < 10 else _number(n)


## 1–99 in words.
static func _number(n: int) -> String:
	if n < 20:
		return ONES[n]
	return TENS[n / 10] + ("-" + ONES[n % 10] if n % 10 else "")
