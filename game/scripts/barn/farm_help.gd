class_name FarmHelp
extends RefCounted
## Help for a new farmer (docs/BACKLOG.md A4): a note from a neighbor on the farm's screen
## each of the first weeks, one thing at a time, and the "How it works" pages off the farm's
## menu. The numbers in them are the game's own, so they stay right when it's tuned.

const NEIGHBOR := "Arlen"  ## (made up) farms down the road
## The first weeks' notes, a week each from the start: [the page it's about, what he says].
const NOTES := [
	["rations", "Welcome! Those calves eat what's on Feed and care. Hay & corn grows them without fleshing them; corn & distillers puts weight on fastest and cheapest a pound, all the way to fat cattle. How it works, on this screen, has the rest."],
	["sale", "Thursday's the sale. Your notebook works out what each lot's worth to you on your rations: its top bid still leaves you %s a head. The regulars have their own orders and limits, and they show it."],
	["selling", "When a pen's done (its plan in the notebook says when), mark it on Cattle to sell. Weights all over? Sell it sorted: buyers dock an uneven lot. Under your floor they come home, for %s a head and the trucking."],
	["health", "Calves off the sale get sick: fresh weaned, no shots, or off several farms most. Give them their shots as they come home (Feed and care), and fewer will need the vet."],
	["hay", "Run out of hay and it's bought in, at %s a bale over the sale's price, delivered. Come spring, cut your hay ground at its best, on a week the rain won't catch it down."],
	["bank", "%s at the bank lends up to %d times what you're worth. Stay under your line: over it %d weeks running, and he sends your cattle to the sale."],
	["grass", "The pastures green up in April. Cattle on grass gain for next to nothing but their keep: light calves bought in the spring and run on it come off heavy feeders in the fall."],
]
## The pages: [id, title].
const PAGES := [["week", "Your week"], ["rations", "Feed and care"], ["sale", "The sale and your notebook"],
	["selling", "Selling your own"], ["fat", "Fat cattle"], ["health", "Health"], ["hay", "Hay"], ["grass", "Grass"],
	["bank", "The bank"], ["cows", "Cows and calves"]]


## The neighbor's note for a farm `weeks` old (Farm.weeks): [page, text], or empty once they've
## all been left.
static func note(weeks: int) -> Array:
	if weeks < 0 or weeks >= NOTES.size():
		return []
	var n: Array = NOTES[weeks]
	var text: String = n[1]
	match String(n[0]):
		"sale":
			text = text % SaleRingScreen._money(Notebook.PROFIT)
		"selling":
			text = text % SaleRingScreen._money(Farm.NO_SALE_FEE)
		"hay":
			text = text % SaleRingScreen._money(Farm.DELIVERY)
		"bank":
			text = text % [Bank.BANKER, int(Bank.LEVERAGE), Bank.CALL_WEEKS]
	return [n[0], text]


## A page's title.
static func title(id: String) -> String:
	for p: Array in PAGES:
		if p[0] == id:
			return p[1]
	return ""


## A page's text.
static func page(id: String) -> String:
	var m := SaleRingScreen._money
	match id:
		"week":
			return ("Each Thursday there's the sale at the barn (the cattle from 9, the hay at 11), and then you feed them on to "
				+ "next Thursday. The feed, the rent (%s an acre a year on the pastures, %s on the hay ground) and the interest "
				+ "on the loan come out each week, and what happened is on the farm's screen. What you're worth is your money, "
				+ "your cattle and your hay at this week's prices, less the loan: get it past %s, then %s, and on.") % [
				m.call(Pasture.RENT), m.call(HayField.RENT), m.call(Farm.GOALS[0]), m.call(Farm.GOALS[1])]
		"rations":
			return ("Grass hay holds them, and takes flesh off. Hay & corn grows a calf without fleshing it: for cattle you'll "
				+ "sell again as feeders. Corn & distillers puts weight on fastest and cheapest a pound, but fleshes them, and "
				+ "feeder buyers dock a fleshy calf: it's for finishing them as fat cattle. Dear corn costs the rations more. "
				+ "The cold costs them gain, and mud more: extra straw ($%.2f a head a day) helps with both. Their shots as they "
				+ "come home are on this screen too.") % Farm.BEDDING
		"sale":
			return ("The barn sells in its order: fat cattle at 9, then bred cows and pairs, the feeders, and the market bulls "
				+ "and cows. For each lot your notebook works out a plan on your rations from how they look: how long, what "
				+ "they'd sell at, and its top bid, what you can pay and still make %s a head. The regulars each have an "
				+ "order to fill and a limit, and some show it; the crowd's bidding too. What you buy is trucked home "
				+ "(%s a head) to an empty pen if there is one.") % [m.call(Notebook.PROFIT), m.call(Farm.TRUCKING)]
		"selling":
			return ("On Cattle to sell, each pen's kept home, sold as they are, or sold sorted: the heavier half apart from the "
				+ "lighter. Buyers pay more for an even lot, and for numbers: fewer than %d feeders bring less, and a truckload "
				+ "brings more. The barn takes %s of what they bring, %s a head yardage and the %s checkoff; the trucking "
				+ "there's %s a head. Set a floor, a share of what they're worth that week: under it they come home, for %s a "
				+ "head and the trucking back.") % [Lot.SMALL, Notebook.commission(), m.call(Farm.YARDAGE), m.call(Notebook.CHECKOFF),
				m.call(Farm.TRUCKING), m.call(Farm.NO_SALE_FEE)]
		"fat":
			return ("A steer past %s lb (a heifer, %s) sells with the fat cattle, to the packers, on a grid: more of them grade "
				+ "Choice the longer they've been on corn (and some breeds more than others), and they're docked for too much "
				+ "fat (a yield grade over 3) and for weighing over %s lb. So every week past finished costs more and adds "
				+ "less. The packers buy only from a farm that's Beef Quality Assurance certified: take the quiz on Feed and "
				+ "care.") % [Hud._fmt(int(Grading.FAT_FROM.steer)), Hud._fmt(int(Grading.FAT_FROM.heifer)), Hud._fmt(int(Grading.HEAVY))]
		"health":
			return ("Cattle off the sale can come down with shipping fever in their first %d weeks: more of them if they're fresh "
				+ "weaned, haven't had their shots, are light, or were put together off several farms, and more in a cold snap. "
				+ "Shots as they come home (%s a head) cut that. A sick one's pulled and treated (%s), and some die anyway or "
				+ "never do well after. Pinkeye comes in the summer, and foot rot in the mud.") % [Health.WEEKS,
				m.call(Health.PROCESS), m.call(Health.VET)]
		"hay":
			return ("Your hay ground (%d acres) grows from April. Cut it when there's enough: it's at its best at early bloom, "
				+ "and coarser past that. Rain on hay that's down takes the best of it, so look at the week's forecast on the Hay "
				+ "screen. The mowing's hired (%s an acre) and the baling (%s a bale). Short of hay, it's bought in, at %s a "
				+ "bale over the sale's price, delivered; or buy it at the 11 o'clock hay sale. Hay you won't feed can go through "
				+ "that sale too, at your floor: the barn takes %s and the hauling's %s a bale.") % [int(HayField.new().acres),
				m.call(HayField.MOW), m.call(HayField.BALING), m.call(Farm.DELIVERY), "%d%%" % roundi(HaySale.COMMISSION * 100.0),
				m.call(Farm.HAY_HAUL)]
		"grass":
			return ("Your two pastures grow from April to October, most in May. Cattle on grass gain slower than in the pens, "
				+ "but for next to nothing: just their keep, $%.2f a head a day. A pasture carries about a head an acre; with too "
				+ "many on it the grass runs short, and grazed too far down it grows less next year. In the winter, what's left "
				+ "standing is poor feed. Thistles take their share and spread every summer: spray them as rosettes, in the "
				+ "spring or fall. Clover frost seeded in February or March grows more grass for two summers (both on Move "
				+ "cattle).") % Growth.GRASS_KEEP
		"bank":
			return ("%s lends up to %d times what you're worth (up to %s), at %d%% a year on what you owe, and %d%% more on "
				+ "anything over your line. Over it, nothing more's bought till you're back under; %d weeks running, and he "
				+ "sends everything you've got to the sale, no floor. Still over with nothing left to sell, and the bank takes "
				+ "the farm. He looks it over each February.") % [Bank.BANKER, int(Bank.LEVERAGE),
				m.call(Bank.MOST), roundi(Bank.RATE * 100.0), roundi(Bank.PENALTY * 100.0), Bank.CALL_WEEKS]
		"cows":
			return ("Bred cows bought at the sale calve in the spring, from February. The bull's leased in July (%s for each "
				+ "cow or heifer he's in with). In October the calves are weaned and the cows checked: the ones that didn't "
				+ "settle are market cows now. A heifer in with the cows is bred too, once she's %s lb.") % [
				m.call(Herd.BULL_LEASE), Hud._fmt(int(Herd.HEIFER_WEIGHT))]
	return ""
