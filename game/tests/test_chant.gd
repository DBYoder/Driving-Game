extends "res://tests/test_case.gd"
## The chant (Chant): prices said the way an auctioneer says them, the phrases, the pace, the
## ticker; and the voice that says it (BarnVoice).


static func _auction(kind := CattleMarket.FEEDER, worth := 300.0) -> Auction:
	var lot := Lot.new()
	lot.kind = kind
	lot.head = 10
	lot.weight = 550.0
	var them := Bidder.new()
	them.number = 233
	them.limit = worth * 1.02
	var you := Bidder.new()
	you.you = true
	you.number = 52
	var bidders: Array[Bidder] = [you, them]
	return Auction.new(lot, bidders, worth, 3)


func test_prices_said() -> void:
	var cases := [[285.0, -1.0, false, "two-eighty-five"], [300.0, -1.0, false, "three hundred"], [305.0, -1.0, false, "three-oh-five"],
		[312.25, -1.0, false, "three-twelve and a quarter"], [190.5, -1.0, false, "one-ninety and a half"],
		[45.0, -1.0, false, "forty-five"], [219.75, -1.0, false, "two-nineteen and three-quarters"],
		[290.0, 285.0, false, "ninety"], [300.0, 295.0, false, "three hundred"], [305.5, 300.0, false, "five and a half"],
		[2650.0, -1.0, true, "twenty-six fifty"], [2600.0, -1.0, true, "twenty-six hundred"], [3000.0, -1.0, true, "three thousand"],
		[950.0, -1.0, true, "nine-fifty"], [2700.0, 2650.0, true, "twenty-seven hundred"], [2675.0, 2650.0, true, "seventy-five"]]
	for c: Array in cases:
		var said := Chant.say(c[0], c[2], c[1]).replace(Chant.BOUND, " ")
		check(said == c[3], "$%s%s: \"%s\" (said \"%s\")" % [c[0], " after %s" % c[1] if c[1] >= 0.0 else "", c[3], said])


func test_syllables() -> void:
	for c: Array in [["who'll", 1], ["give", 1], ["twenty-six", 3], ["quarter", 2], ["eighty-five", 3], ["ya", 1], ["SOLD!", 1], ["hundred", 2]]:
		check(Chant.syllables(c[0]) == c[1], "\"%s\": %d syllables (counted %d)" % [c[0], c[1], Chant.syllables(c[0])])


func test_the_phrases() -> void:
	var a := _auction()
	var you: Bidder = a.bidders[0]
	var rng := RandomNumberGenerator.new()
	var opening := " ".join(Chant.phrase(a, you, rng))
	check(opening.contains(Chant.say(a.ask, false)), "he asks for a start: %s" % opening)
	a.take(a.bidders[1])
	var bidding := " ".join(Chant.phrase(a, you, rng))
	check(bidding.begins_with(Chant.say(a.bid, false)) and bidding.contains(Chant.say(a.ask, false, a.bid)), "the bid, then the ask: %s" % bidding)
	a.going = 1
	check(" ".join(Chant.phrase(a, you, rng)).contains("going once"), "going once")
	a.take(you)
	a.state = Auction.State.SOLD
	var sold := " ".join(Chant.phrase(a, you, rng))
	check(sold.begins_with("SOLD!") and sold.contains("to you, number fifty-two"), "sold to you: %s" % sold)
	var head := _auction(CattleMarket.BRED, 2650.0)
	var by_head := " ".join(Chant.phrase(head, you, rng))
	check(by_head.contains(Chant.say(head.ask, true)) and Chant.say(head.ask, true).contains(Chant.BOUND), "bred cows, by the head: %s" % by_head)
	check(Chant.phrase(_auction(CattleMarket.FEEDER, 312.6), you, rng).any(func(w): return w.contains("and" + Chant.BOUND + "a")),
		"a price's words stay together (\"three-twelve and a half\", one word of the chant)")


func test_the_pace_and_the_ticker() -> void:
	var a := _auction()
	var you: Bidder = a.bidders[0]
	var chant := Chant.new(5)
	var syllables := 0
	var words := 0
	var t := 0.0
	var dt := 1.0 / 60.0
	var asks := 0
	var last_ask := a.ask
	while t < 8.0 and not a.over():
		a.tick(dt)
		var word := chant.step(dt, a, you)
		if word != "":
			words += 1
			syllables += Chant.syllables(word)
			check(chant.ticker().ends_with(word) and chant.ticker().length() <= 64, "the ticker ends with what he just said")
		if a.ask != last_ask:
			asks += 1
			last_ask = a.ask
		t += dt
	check(syllables / t > 5.5 and syllables / t < 9.5, "about eight syllables a second (%.1f)" % (syllables / t))
	check(chant.said.size() <= Chant.KEEP, "he keeps the last few words")
	# A new ask: he starts on it with the next word.
	var b := _auction()
	var c := Chant.new(2)
	var w := ""
	for i in 3:
		w = c.step(1.0, b, you)
	b.take(b.bidders[1])
	var first := c.step(1.0, b, you)
	check(first.begins_with(Chant.say(b.bid, false).split(" ")[0]), "a bid: straight on to it (\"%s\")" % first)
	b.state = Auction.State.SOLD
	b.high = b.bidders[1]
	var sold := ""
	for i in 12:
		sold += c.step(1.0, b, you) + " "
	check(sold.begins_with("SOLD!") and c.step(1.0, b, you) == "", "sold: he says so, then he's quiet (%s)" % sold.strip_edges())
	c.reset()
	check(c.said.is_empty() and c.ticker() == "", "a new lot: a clean slate")


## Root-mean-square of the left channel.
static func _rms(frames: PackedVector2Array) -> float:
	var sum := 0.0
	for f in frames:
		sum += f.x * f.x
	return sqrt(sum / maxf(frames.size(), 1.0))


## How bright a sound is: the energy in its sample-to-sample changes against its energy.
static func _brightness(frames: PackedVector2Array) -> float:
	var change := 0.0
	var energy := 0.0
	for i in range(1, frames.size()):
		change += pow(frames[i].x - frames[i - 1].x, 2.0)
		energy += frames[i].x * frames[i].x
	return change / maxf(energy, 1e-9)


func test_the_voice() -> void:
	var v := BarnVoice.new()
	check(_rms(v.synth(2205)) == 0.0 and not v.busy(), "quiet till he says something")
	v.say("two-eighty-five", Chant.word_time("two-eighty-five"))
	check(v.busy(), "talking")
	var word := v.synth(int(Chant.word_time("two-eighty-five") * BarnVoice.MIX_RATE))
	var peak := 0.0
	for f in word:
		peak = maxf(peak, absf(f.x))
	check(_rms(word) > 0.04 and peak <= 1.0, "he says it, out loud but no louder than full scale (rms %.3f, peak %.2f)" % [_rms(word), peak])
	v.synth(2205)
	check(_rms(v.synth(2205)) < 0.002 and not v.busy(), "and stops")
	var brightness := {}
	for sound: String in ["o", "i", "s"]:
		var each := BarnVoice.new()
		each.say(sound + sound + sound, 0.5)
		var frames := each.synth(int(0.5 * BarnVoice.MIX_RATE))
		brightness[sound] = _brightness(frames.slice(2000))
	check(brightness.i > brightness.o * 1.2 and brightness.s > brightness.i, "an \"ee\" is brighter than an \"oh\", and an s brighter still (%s)" % brightness)
	v.say("yep", 0.25)
	v.hush()
	check(not v.busy(), "hush: he stops")
	v.free()
