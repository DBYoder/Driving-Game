class_name MarketData
extends RefCounted
## The Kalona Sales Barn's own market reports, row for row (kalonasalesbarn.com, Market
## Reports), and the seasons' shapes. CattleMarket builds its prices from these: paste in
## a new week's report and the prices follow it.
##
## Rows of the classes with head counts are [head, low $, high $]; the feeder rows are
## [the weight band's low end (lb), low $, high $]. All $/cwt, but the bred cows and pairs:
## [low $, high $] a head.

const REPORTS := [
	{
		"date": "2026-11-12",
		"head": 635,
		# (Leaving out the fat cattle sold "back to feed", 17 head, 935–1293#, $218–242.50: lighter
		# cattle that went to a feedlot, priced as heavy feeders.)
		"fat": [[122, 215.0, 218.0], [130, 212.0, 214.5], [74, 200.0, 211.5], [11, 155.0, 191.0]],
		"fat_holstein": [[5, 192.0, 201.0], [8, 150.0, 187.5]],
		"cow": [[17, 162.5, 235.0], [13, 140.0, 151.0], [65, 120.0, 139.0], [58, 100.0, 119.5], [16, 80.0, 99.0],
			[6, 10.0, 55.0]],
		"bull": [[4, 181.0, 191.0], [9, 163.0, 179.0], [4, 95.0, 145.0]],
		"bred": [2500.0, 2900.0],
		"feeders": {  # (steers and bulls are one line in the weekly reports)
			"steer": [[300, 375.0, 475.0], [400, 375.0, 420.0], [500, 330.0, 420.0], [600, 320.0, 340.0]],
			"heifer": [[300, 300.0, 460.0], [400, 330.0, 405.0], [500, 320.0, 330.0], [600, 210.0, 300.0]],
		},
	},
	{
		"date": "2026-12-03",
		"head": 1328,
		# (Back to feed: 29 head, 990–1320#, $219–250.)
		"fat": [[27, 219.0, 220.0], [121, 216.0, 218.5], [165, 214.0, 215.5], [152, 212.0, 213.5], [173, 210.0, 211.75],
			[64, 208.0, 209.5], [35, 205.0, 207.0], [17, 200.0, 204.0], [13, 170.0, 199.0]],
		"fat_holstein": [[7, 191.0, 200.0], [12, 175.0, 188.0]],
		"cow": [[8, 210.0, 255.0], [22, 150.0, 180.0], [82, 130.0, 149.0], [99, 100.0, 129.0], [19, 80.0, 99.0],
			[11, 40.0, 67.5]],
		"bull": [[7, 203.0, 224.0], [17, 181.0, 199.0], [14, 161.0, 177.0], [4, 130.0, 151.0]],
		"bred": [2050.0, 3100.0],
		"feeders": {
			"steer": [[300, 430.0, 450.0], [400, 375.0, 450.0], [500, 290.0, 380.0], [600, 255.0, 355.0],
				[700, 255.0, 337.5]],
			"heifer": [[300, 375.0, 430.0], [400, 230.0, 400.0], [500, 200.0, 360.0], [600, 255.0, 315.0]],
		},
	},
]

## The Day-After-Thanksgiving Feeder Sale: big, uniform, weaned lots that bring more than a
## Thursday's. It fills in the weights the weekly reports don't have (scaled down to a
## Thursday's prices), and its bulls against its steers set the bull discount.
const SPECIAL := {
	"date": "2026-11-27",
	"head": 1104,
	"feeders": {
		"steer": [[200, 610.0, 680.0], [300, 410.0, 600.0], [400, 395.0, 560.0], [500, 350.0, 495.0], [600, 290.0, 425.0],
			[700, 310.0, 355.0], [800, 285.0, 349.75], [900, 245.0, 300.0]],
		"heifer": [[200, 630.0, 630.0], [300, 345.0, 530.0], [400, 300.0, 475.0], [500, 300.0, 425.0], [600, 300.0, 376.0],
			[700, 275.0, 332.5], [800, 260.0, 285.0]],
		"bull": [[200, 650.0, 660.0], [300, 450.0, 650.0], [400, 420.0, 515.0], [500, 355.0, 435.0], [600, 330.0, 330.0],
			[700, 305.0, 320.0]],
	},
}

## The 11 AM hay sale's large round bales, $ a bale, from the same Dec 3 report: [low, high]
## by kind. (Alfalfa's alfalfa-grass mixed hay; grass, grass hay; stalks, cornstalk bales.)
const HAY := {"alfalfa": [45.0, 140.0], "grass": [45.0, 105.0], "stalks": [30.0, 70.0]}

## The least a feeder's extra pounds are worth, $ a lb, from one weight band to the next. A
## heavier feeder always brings more a head than a lighter one; the reports' heaviest bands
## are thin (a few head, sometimes plain ones: the Thanksgiving sale's 900–1,000# steers
## brought less a head than its 800–900#), so they're held up to this.
const GAIN_FLOOR := 1.1

## How much less a bull calf brings than a steer, by weight: none while they're light, then
## the cost and setback of cutting him. (The Thanksgiving sale's bulls: 0–8% under its
## steers from 500#.)
const BULL_DISCOUNT := [[400.0, 0.0], [800.0, 0.07]]

## The seasons, January to December: each class's price that month against its year's
## average. These are the usual Midwest shapes, rounded: calves cheapest in the fall run
## (Oct–Nov) and dearest in early spring; yearlings dearest off grass in late summer; fat
## cattle dearest in spring; cull cows cheapest after weaning (Nov–Dec), dearest in spring.
## (Each is scaled to average 1.0 when it's used.)
const SEASONS := {
	"calf": [1.02, 1.04, 1.05, 1.045, 1.03, 1.0, 0.995, 0.99, 0.975, 0.95, 0.945, 0.975],  ## feeders up to 550#
	"yearling": [0.985, 0.985, 0.995, 1.0, 1.005, 1.005, 1.015, 1.025, 1.015, 0.995, 0.99, 0.985],  ## 750# and up
	"fat": [1.0, 1.01, 1.025, 1.03, 1.005, 0.985, 0.98, 0.98, 0.985, 0.995, 1.005, 1.01],
	"cow": [0.97, 0.99, 1.02, 1.04, 1.06, 1.05, 1.03, 1.01, 0.99, 0.96, 0.94, 0.94],
	"bull": [0.98, 0.99, 1.01, 1.03, 1.04, 1.04, 1.02, 1.01, 0.99, 0.97, 0.96, 0.96],
	"bred": [1.02, 1.03, 1.02, 1.0, 0.98, 0.97, 0.97, 0.98, 1.0, 1.01, 1.02, 1.02],
	"hay": [1.05, 1.09, 1.12, 1.1, 1.02, 0.94, 0.9, 0.9, 0.93, 0.96, 0.99, 1.02],  ## cheapest at haying, dearest late winter
}
