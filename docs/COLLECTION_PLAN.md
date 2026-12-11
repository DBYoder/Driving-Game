# Kalona: a collection of games — Plan

The driving game becomes one of three games set in and around Kalona, Iowa. You pick a game
inside **the Kalona Casey's**. The second game is a cattle-farming game built around
Thursday's sale at **the Kalona Sales Barn**. The third is a crop duster flying out of the
old **Kalona airpark**. It's all one Godot project, and it reuses as much of the driving game
as it can: the real ground, fields, buildings and roads, the cattle, the weather, the menus
and the tests.

**For now it's built on its own branch, `kalona`.** `main` (and so the `web` branch and the
web site, which CI builds from `main`) stays the driving game alone. The collection's pull
requests go into `kalona`, not `main`, and `main` is merged into `kalona` now and then to bring
in the driving game's own work. Releases and the web site come only from `main`.

**This is a direction, not a spec.** It gets built one small item at a time (§8), each one
tested and playable, and the design below will change as we play it.

---

## 1. Decisions so far

| Question | Decision | What it implies |
|---|---|---|
| Real names | **The real Casey's and the real Kalona Sales Barn.** It's a free fan game, not for sale. | All brand names and wording live in one data file, so a name could be changed in one place if anyone ever asked. **The people are made up.** The barn staff, the consignors and the buyers in the game are fictional, even where the real market reports name real farms. |
| The hub | **Inside the Kalona Casey's, 601 E Ave (IA 22)** | The store is built from the chain's current look (§3). The windows look out on the real E Ave. |
| The sale barn | **A real farm simulation with fairly deep systems, with the focus on the bidding** | The farm decides what each lot is worth to *you*, and the ring is where that gets tested (§4). |
| The crop duster | **Flies out of the Kalona airpark (closed), restored as a grass strip** | The strip is already inside the Highway 22 data (§5). |
| Order | **One small item at a time: the bidding first, then the hub, then the farm, then the duster** | The bidding is the heart of the sale barn, so it's playable before anything else is built around it (§8). |
| Where it's built | **On the `kalona` branch, for now** | The web site and the releases stay the driving game alone until the collection's ready to go out. |

---

## 2. Where everything is

Both driving routes start at the IA 1 / IA 22 four-way, at 1st St and E Ave on the west side
of town. Positions below are in the Highway 22 route's game frame: x is metres east of
UTM 15N E 602197, z is metres south of N 4592402.

| Place | Real address / code | Game position (Highway 22 frame) | In the baked data today? |
|---|---|---|---|
| The four-way (both routes' start) | 1st St & E Ave | (5121, −1093) | Yes |
| **Casey's** | 601 E Ave: the 6th St corner of E Ave | ≈ (5960, −1140), 840 m east of the four-way | Ground and lidar buildings yes. E Ave east of the route's end isn't a road in the data. |
| **Kalona Sales Barn** | 121 9th St | ≈ (6290, −775), 9th St between A and B Ave | Yes: built at its spot by hand since BACKLOG A9 (`sale_barn.gd`): the sale building, its pens and two unloading chutes. |
| **Kalona airpark** (closed) | F7R6+MW → 41.4917 N, 91.7377 W | (3174, −1708), 650 m south of IA 22, about 2 km west of the four-way | Yes, well inside |

The Casey's and the barn positions come from the street grid and the address numbers. I'll
check both against aerial imagery before building on them. A small cluster of low sheds and
lean-tos at the barn's spot fits a sale barn's pens.

**One shared frame for the town:** I'll bake a **Kalona town area**: ground, lidar
buildings and streets for about 3 km × 3 km around the four-way, in the Highway 22 frame.
That covers the Casey's, the barn and the airpark with room to spare, and **neither driving
route's road changes**. The Highway 1 corridor joins that frame with a fixed offset (its origin is
6,247 m east and 12,799 m north of Highway 22's), which the duster's larger map uses later.

---

## 3. The hub: inside Casey's

### 3.1 What it looks like (from the research)
- **Outside.** This is the post-2020 look in the Wikipedia photo of a current store:
  - cream stucco walls over a dark brown base
  - a red standing-seam metal roof
  - a curved, barrel-topped parapet over the door, with the red sign box and the white
    script "Casey's" logo with a black drop shadow
  - a black awning over the glass doors
  - small blue squares with red centres, like quilt blocks, on the walls
  - an ice chest by the door, black bollards and a yellow curb
  - a canopy over the pumps out front, with red edging

  The Kalona store may be an older building in the pre-2020 colours. A photo of it from
  you would let me match it, but the current look is the default until then.
- **Inside.** This is the standard Casey's layout:
  - the counter, with the **pizza kitchen** behind it
  - a heated case of pizza slices and breakfast pizza
  - the **donut case**
  - the coffee and fountain-drink bar
  - a back wall of lit cooler doors
  - low aisles of snacks
  - a checkout with the lottery case

  It's all built in code from the same box, cylinder and quad helpers as the town, so it
  costs no art pipeline and stays small for the web build.

### 3.2 How the menu works
- **The camera stands behind the counter, looking out through the front windows.** You see
  the pumps, E Ave (IA 22) with traffic and the odd buggy going by, and the houses across
  the street, all from the streamed world in the current weather and time of day.
- **The menu is the existing Menu panel on the left**: ▲ ▼, Enter, touch and gamepad all
  work as they do now. **When you move between lines, the camera turns to frame that
  line's object:**

| Line | What the camera looks at |
|---|---|
| **Highways 1 & 22** (the driving game) | The Iowa road-map rack by the door |
| **Kalona Sales Barn** | This Thursday's **sale bill** pinned to the community board. It shows the early consignments, generated by the sale barn game itself. |
| **Crop dusting** | An "Ag pilot wanted — Kalona airpark" flyer on the same board. It says "coming soon" until the game exists. |
| Records / Leaderboard | The board's corner, where the top scores are pinned |
| Settings, Quit | The counter |

- Sounds: the door chime, the cooler hum and the fountain machine, made in code like the
  engine sounds.
- Choosing a game fades into it. Quitting a game brings you back through the door.

---

## 4. The sale barn game

### 4.1 The idea
You run a small cattle operation outside Kalona. **Every Thursday is sale day.** The whole
farm (grass, hay, feed, health, the weather and the bank) exists to answer one question
before a lot walks into the ring: **"what's the most I can pay for these?"** Then you have to
win them at a price below that, against buyers who've done their own sums. Selling works the
same way in reverse: when your calves come through the ring, you watch the bids and decide
whether to let them go.

### 4.2 The real sale, as the game uses it
All of this is from kalonasalesbarn.com and its market reports. It sets the calendar, the
order of the day and the prices.

- **Weekly cattle sale: Thursdays at 9:00 AM.** The order is fat cattle first, then baby
  calves, bred cows, pairs, feeder cattle, and market bulls & cows.
- **Receiving:** the drive-through unloading chute is open Wednesday until 9 PM and
  Thursday from 6:30 AM. Cattle should be checked in by 11 AM. **In the game, your cattle
  have to be there by then or they don't sell this week.**
- **Hay & bedding sale: Thursdays at 11:00 AM**, priced per bale (receiving Wednesday 8 AM
  to 9 PM, load-out through Saturday noon).
- **Special sales:** the **Day-After-Thanksgiving Feeder Sale** (1,104 head on Nov 27,
  2026) and special bred-cow and feeder sales "as announced".
- **Early consignments** are posted ahead, e.g. *"60 Angus Simm x Steers & Heifers. Double
  Vacc. LTW. 600–800#"*. In the game they're your reason to show up on a given Thursday.
- **Buyers** register for a buyer number with a driver's licence, plus a bank letter to pay
  by cheque. Online bidding runs through DVAuction.
- **Fed cattle:** the packers buy only from **BQA-certified** producers (Beef Quality
  Assurance; free, done online). In the game, a short BQA quiz unlocks top prices for your
  fat cattle.
- **The Lunchroom**, just outside the ring, is open Wednesday and Thursday from 8 AM through
  the sale. It serves pancakes, cinnamon rolls, sandwiches, the daily special, and
  homemade pie with ice cream.

**The price anchors** come from the Thursday, Dec 3, 2026 report (1,328 head) and the
Thanksgiving sale. Prices are $/cwt (per 100 lb) unless noted:

| Class | Real range | Notes for the game |
|---|---|---|
| Feeder steers 300–400# | $430–450 | The **price slide**: the lighter the calf, the more per pound. Heifers bring $20–80 less. |
| Feeder steers 500–600# | $290–380 | |
| Feeder steers 700–800# | $255–337.50 | |
| Feeders 800–1,000# (Thanksgiving) | $245–349.75 | |
| Fat cattle, Choice / Select | $210–220.50 / $205–210 | Holsteins $175–200 |
| Market cows | $40–255 (most $100–149) | Price depends on flesh and how much meat they'll yield |
| Market bulls | $130–224 | |
| Bred cows & pairs | **$2,050–3,100 per head** | Bid per head, not per cwt |
| Hay, large round alfalfa / grass / cornstalks | $45–140 / $45–105 / $30–70 **per bale** | The Thursday 11 AM hay sale, also an auction |

The barn's commission and yardage rates aren't published. I'll use typical Midwest
numbers from one tunable file, plus the real federal **$1/head beef checkoff**.

### 4.3 The ring: the heart of the game
- **The view:** you sit in the tiered seats around the ring, built from your photos.
  - The gate opens and a lot walks in (the existing Angus and Hereford cows, plus new
    shapes for calves, bulls and a Holstein).
  - Above the auctioneer's block, the **board** shows head count, average weight and the
    current bid.
  - The **chant** appears as a caption ticker ("two-eighty-five, now ninety, ninety, will ya
    give ninety…") over a rhythmic babble made in code from vowel-shaped noise. If you or a
    friend can record a real chant, I'll cut it into numbers and fillers.
  - **Ringmen** shout "Yep!" and point when they take a bid.
- **How the bidding works:**
  - The auctioneer opens high ("who'll give three hundred?") and drops until someone starts.
  - Then he climbs in steps ($5, then $2, then $1 per cwt). He drops to half-steps as the
    bidding slows, just as real auctioneers do.
  - **You bid with one button, the nod, timed to the chant.** If nobody answers the ask,
    it's "going… going…", then **SOLD**.
  - Per-head classes (bred cows, pairs, baby calves) climb in $25–$100 steps.
- **Your notebook** sits over the ring. For the lot in front of you, it shows:
  - **your break-even price and your top bid**, worked out by your farm (§4.4) from the
    lot's weight and type, what's in your barn and pasture right now, and what cattle like
    these should sell for when they're done
  - what you can see of the cattle, in clues you learn to read: uniform or mixed, fleshy or
    thin, a dull eye or a cough (sick), "double vacc, LTW" from a consignor you've had good
    luck with
- **The other buyers** are the real game. Each is a made-up regular with their own needs,
  money and habits:

| Buyer | Buys | How they bid |
|---|---|---|
| **Order buyers** for feedlots | Loads of uniform feeders, 120 head at a time | Deep pockets but a fixed price limit from their order. They stop when the order's filled, so late in the sale they get **hungrier or vanish**. |
| **Packer buyers** | Fat cattle, market cows and bulls | Bid to a grid (grade, yield, weight). Steady and hard to push. |
| **Local backgrounders** | Light calves, small lots | Sometimes bid on feel. One of them **remembers you outbidding them** and runs you up. |
| **Dairy-beef buyer** | Holsteins and bottle calves | Owns that corner of the market. |
| **The online bidder** (DVAuction screen) | Anything | Shows on a screen by the block, with a lag: slow to answer, but sometimes doesn't quit. |

  - Each buyer values a lot with the same market model as you, but with their own costs and
    guesses plus some noise. Their limit moves with how badly they still need cattle today.
  - **Tells:** a buyer near their limit takes longer to answer, and some have a habit (a
    pen tap, a look at the phone). Bluffers answer fast right up until they stop.
  - Over the weeks you get to know the regulars, and your notebook keeps what you've
    learned about each one.
- **Selling your own cattle:**
  - You choose how to sort them into lots: uniform lots bring more, and steers and heifers
    sell apart.
  - You can set a **floor**. If the bidding stops short, they're "no sale" and go home with
    you, at a fee.
  - Fewer cattle on offer that week, or a bigger crowd, means better prices.
- **Sale-day time:**
  - The sale runs as a timeline in the real order. Lots you don't care about sell on
    **fast-forward**: about two seconds each, prices flashing on the board. Press to slow
    any lot down to live.
  - You can **step out to the Lunchroom** between segments, where you overhear gossip
    (a buyer's order filled, a drought out west, corn going up).
  - The **11 AM hay sale** runs in a smaller ring with the same bidding, per bale.

### 4.4 The farm: the deep systems
Everything below runs as plain data with no scenes, so tests can simulate decades in
seconds. The weekly farm turn is a single screen: alerts, pens, fields, the bank, and
"Go to the sale".

| System | What's simulated | What you decide | How it reaches the ring |
|---|---|---|---|
| **The cattle** | Each animal: breed (Angus, Simm-Angus, Hereford, Charolais-cross, Holstein), sex (steer, heifer, bull, cow), weight, frame, flesh (body condition 1–9), age, vaccinations, weaned or not, temperament, and a hidden **gain potential** | Sort, group, cull, keep heifers | Weight and type set the price and the slide. The hidden gain potential is the gamble. |
| **Growth** | A simplified energy model. Upkeep rises with weight and in the cold, the rest goes to gain, and the ration and health cap it. A typical feeder gains 2–4 lb/day on a good ration, but only 1 lb/day on poor hay in January. | The ration for each pen: pasture, hay, corn, distillers grains, mineral | **Cost of gain**, the biggest term in your break-even |
| **Grass** | Pasture growth by month: the spring flush, the summer slump, regrowth in the fall. Rain and drought change it. Overgrazing this year means less grass next year. | Head per pasture, rotating pastures, renting more | How many calves you can carry, and so how many you need to buy, and when |
| **Hay** | Make your own (cut in June, July and August, rain risk, bale count and quality), or buy it at the Thursday hay sale | Cut, buy, how much to keep for winter | Winter cost of gain. A short hay year pushes everyone to sell, and feeder prices fall. |
| **Health** | Shipping fever after the sale, worse for calves that are unvaccinated, unweaned, light or mixed from many farms. Plus pinkeye in summer, foot rot in mud, poor doers and death loss. | Vaccinate, treat (vet bills), pull sick ones, cull poor doers | Cheap, risky calves vs dear, "double vacc, LTW" ones: **a real bidding trade-off** |
| **Weather** | A seasonal Iowa year: cold snaps, mud in spring, heat in summer, and drought years. It reuses the driving game's conditions for the look. | Shelter, bedding, when to haul | Gain, health and grass all move with it |
| **Cow-calf** | Bred cows calve in Feb–April, calf survival in the cold, weaning in the fall, breeding back | Buy bred cows and pairs, keep heifers, sell old cows | The bred cow, pairs and market cow parts of the sale |
| **Fat cattle** | Finish to 1,300–1,500 lb. The Choice vs Select grade depends on days on feed and genetics. Needs the BQA certificate. | When to sell (every extra week costs more and adds less) | The 9 AM fat cattle segment, against the packer buyers |
| **The market** | A multi-year cattle cycle, **seasonal patterns** for each class (cheap calves in the fall run, dear grass cattle in spring), weekly noise, and supply (a big Thanksgiving run softens prices). Plus events: a drought sells off cows; dear corn pushes feeder prices down. | When to buy, when to sell, what kind | Each week's prices in the ring, and every buyer's limits |
| **Money** | Cash, an operating loan from the bank with interest, a yearly review with the banker, commission, yardage, checkoff, trucking | Borrow, pay down, spend on facilities | Your budget on sale day: overspend and the banker calls |
| **Hauling** (built: `BACKLOG.md` A8) | Your pickup and gooseneck stock trailer (14,000 lb a load: about 25 calves or 10 fats) or hired trucking. Weight lost on the way, and bruising. | Haul it yourself or hire it | Cattle that arrive gaunt or bruised bring less. And see §4.6. |

**The weekly market report** comes out in the same layout as the barn's real one: receipts,
the top steer and heifer, and ranges by class and weight. It also shows the early
consignments for next week. It's your main research tool, and the board in Casey's shows the
current one.

### 4.5 Modes
- **Career:** start with a rented pasture, a few acres of hay, a pickup and trailer, some
  cash and a loan. Play week by week for as many years as you like, with net-worth goals and
  a saved game.
- **Sale day:** one Thursday with no farm. You're an order buyer with an order to fill
  ("40 head of 500–600# black steers, average under $X") or a load to sell well. Quick to
  play and good for learning the ring.
- **Daily sale:** the same seeded Thursday for everyone, with a leaderboard on margin. It
  works like the driving game's daily challenge.

### 4.6 Ties to the rest of the collection
- **Haul your cattle in the driving game** (built: `BACKLOG.md` A8): drive the pickup and
  stock trailer over the real roads from your farm to the barn. Rough driving costs weight
  and bruises, and so money.
- The barn and its pens are built at their real spot, so they show up in Kalona in every
  game.
- Your pastures are real fields in the patchwork. The duster flies over them, and your cows
  graze there in the driving game too.

---

## 5. The crop duster (after the sale barn)
- **Base: the Kalona airpark** (closed), restored as a grass strip with a windsock, a
  hangar, and a tender truck (the existing grain truck) to reload. The strip's line comes
  from the ground data and imagery.
- **Map:**
  - First, the Highway 22 corridor: about 13 km long and 2.4 km wide, plus the town area.
  - Then the Highway 1 corridor joined on through the shared frame, for an L-shaped map
    about 37 km long.
  - An "edge of the map" turn-back keeps you on the detailed ground.
- **Loop:** take a work order, spray the marked fields (coverage tracked field by field,
  shown as a wet tint), land to reload. Score coverage, time and clean flying, minus drift
  onto houses, pastures and the creek, plus a bonus for flying under the wires.
- **New:**
  - a single-seat ag plane (a low-wing Pawnee-style to start)
  - an arcade flight model with stalls and ground effect
  - collisions with tree crowns and wires
  - spray coverage tracking
  - an altitude, airspeed and hopper HUD
  - a radial engine sound
  - a flying QA bot
- **Reused:** the ground, fields and crops, trees, power lines (wires to fly under), the bird
  flock (bird strikes), weather and wind, the spray shader, cows that scatter when you buzz
  them, traffic below, and the cameras.

---

## 6. What's reused

| Already built | Hub | Sale barn | Crop duster |
|---|---|---|---|
| Ground, fields, buildings, trees, streaming, both corridors | The view out the windows | Your farm and pastures, the barn in town | The whole map |
| Field patchwork, one crop per quarter-quarter | | Your pastures, hay and corn ground | Which fields to spray |
| Cows (Angus and Hereford, grazing or standing) | | The herd, and the cattle in the ring | They scatter when buzzed |
| Weather and the five conditions | Day and night outside | The seasons' look, cold and mud | Wind and gusty storm days |
| Menus, settings, touch and gamepad, records, leaderboard, daily challenge | All | All, plus a saved career | All |
| Procedural sound | Store hum, door chime | The chant babble, cattle, the gate | Radial engine |
| Car physics, traffic and the pickup model, roads | Traffic on E Ave | The cattle haul | Traffic below |
| The grain truck | | Hauling grain from the co-op | The tender truck |
| Power lines and birds | | | Wires and bird strikes |
| QA bots, budget checks, headless tests | Menu QA | Simulated seasons and auctions | Flying autopilot |

---

## 7. Architecture
- **Item 10 split `main.gd`** (1,103 lines, now about 900), which built the world and ran the
  drive.
  - **`WorldBuilder`** (`scripts/world/world_builder.gd`) builds the world around any focus
    point: the car, the hub's camera, the farm, or the plane. It owns:
    - the sky, the sun and the haze
    - the ground, the road and its streets, streamed in around the focus
    - the fields' patchwork
    - the buildings and the trees, the landmarks, the roadside, the lots, the junctions, the
      crossroads, the bridges, the power lines and the night's lamps
    - the graphics settings and the condition's look and light, the towns' glow, and the
      world clock
  - `main.gd` keeps the drive itself: the car, the run, the HUD, the cops, the deer and the
    menus. It also keeps what follows the car: the corn, the props, the livestock, the
    traffic and the weather. Those take the car today. They get a focus of their own when a
    scene needs them (the farm's livestock, the view from Casey's).
- **Item 11 baked Kalona in full** (`tools/bake_town.py`, config.py's `"town"` on Highway 22):
  a 3 km square round the four-way, with its ground, streets, buildings and trees all the way
  across, not just the 1 km either side of the road the drive needs.
  - It adds to the Highway 22 data in place: 36 more ground tiles, every street in the square
    (E Ave carries on east past where the drive starts, to the Casey's and on out of town),
    and 396 more buildings and 9,355 trees from the lidar (less the radio mast it read as a
    77 m tree: none taller than 55 m now).
  - Outside the square nothing changed, building for building, tree for tree, street for
    street; the road, the start and the finish are as they were. The bakes that read the
    2015 photos (roof colors, farm lanes, parking lots) take `--town` to redo the square
    alone, since a fresh copy of the photos reads a hair differently.
  - The airpark sits just west of the square, already inside the corridor.
- **Item 12 built the Casey's outside** (`scripts/world/caseys.gd`, a landmark in Highway 22's
  `landmarks.json`), where the lidar had its store and canopy, 840 m east of the four-way.
  - It's in the current look of §3.1: the store, the canopy over three pump islands, the
    price sign on the corner, and the concrete lot with its drives out to E Ave and 6th St.
  - The name is on the store's sign, all four sides of the canopy and the price sign. The
    windows, the canopy's lights and the signs light up at night.
  - The store, the pumps, the posts and the bollards are solid. The lidar's boxes and any
    trees on the lot make way, as for the other landmarks.
  - The name is one constant for now (`CaseysLandmark.NAME`). The strings file comes with
    the hub in item 13, which uses the names on its menu.
- **Item 13 moved the hub into the Casey's** (`scripts/world/caseys_inside.gd`, built in the
  store's own space from the landmark's floor, `Landmarks.caseys`).
  - Inside: the counter with the pizza and donut cases, the register and the lottery case,
    the kitchen and its menu board; the coffee and fountain wall; the lit cooler doors; the
    snack aisles; the map rack by the door; and the community board west of it. The store's
    outside walls face out only, so you see E Ave, the pumps and the houses through the
    glass, in the world's weather and time of day. The inside is lit the same day and night.
  - The hub's menu is on the left as before. Each line turns the camera to its thing: the map
    rack and the pumps (the driving game), the sale bill (this Thursday's early
    consignments, from the daily sale), the "Ag pilot wanted" flyer, the top scores in the
    board's corner (the best run on each route and the best sale day), and the counter.
  - The hub stays in the main scene rather than a scene of its own: the game starts on Highway
    22, the town's world, unless a dev option says otherwise. Highways 1 & 22 goes to the
    driving title on the route last picked in the garage (reloading for it if it's another
    world), and Back to Kalona reloads on Highway 22 if needed. Tests stay on their route; on
    one without the Casey's the hub is over the title's car as before.
  - The store's floor now sits on the highest ground under it, sampled every meter. Its
    corners alone missed a hump in the middle, where the lot's concrete came up through the
    floor.
  - Left for later: the door chime, the cooler hum and the fountain; traffic and buggies on E
    Ave past the window (the traffic follows the parked car, 840 m west); and fading into a
    game.
  - No strings file: the names are in two places (the landmark's sign and the hub's lines).
    It comes when a third place needs them.
- **Item 14 started the farm** (`scripts/barn/`: `growth.gd`, `bovine.gd`, `pen.gd`,
  `farm.gd`; the barn's menu has **Your farm**).
  - **Growth** is the NRC's growing-cattle energy model, simplified. They eat so much of their
    weight a day; upkeep comes off the top (more below 32°F, by the months' Iowa averages
    until item 20's weather); what's left goes to gain. A 600# steer puts on about 2.3 lb a
    day on hay & corn, 3 on corn & distillers, under 1 on grass hay in January. Heifers put
    on less, and each one has a hidden knack for it.
  - **Flesh** (body condition, 1–9) is what makes the ration a choice. The richer ration
    gains cheaper but puts flesh on, and feeder buyers dock a fleshy calf. So hay & corn
    is for cattle going back through the ring as feeders, and corn & distillers waits for
    fat cattle (item 24).
  - **Four pens of 60.** A lot you buy goes into an empty pen if there is one. Bull calves are
    cut on the way home and set back two weeks.
  - **The week:** the farm screen shows each pen's average weight, gain, flesh, what they'd
    bring this week and what's in them, plus the week's news. ◀ ▶ sets a pen's ration.
    **Go to the sale** takes you to this Thursday's ring with your bank and your pens:
    lots you could feed come in live, and you can't bid past your room or your cash.
    **Feed to next Thursday** feeds and pays for the week.
  - **The notebook plans on your rations** when you buy for the farm. It uses how long they'd
    take and what they'd cost in this season, and the flesh they'd come back with. Buying
    for an order (a sale day, the daily sale) still uses the feedlot's set costs, so the
    daily sale's scores don't move.
  - **The farm lasts while the game runs:** it starts each time with 32 calves and $150,000.
    The save is item 22.
- **Item 15 sells your own** (`Farm.consign()`, `Lot.of_cattle()`; the farm has **Cattle to
  sell**).
  - **Each pen:** keep them, sell them as they are, or sell them sorted. Steers and heifers
    always sell apart, and cows apart from calves. Sorted, each group splits again: the
    lighter half (the bottoms) from the heavier (the tops).
  - **What buyers make of a lot** is its cattle's average looks (a fleshy feeder still
    docked), moved for how it's put together:
    - an uneven lot is marked down, by how far its weights span past 12% of their average
    - fewer than 5 feeders bring less
    - a bigger lot brings a little more, up to 40 head
    So a pen of mixed weights sells better sorted, and an even one as it is. The screen shows
    the lots a pen would make, their weights, whether they're even, what they're worth and
    your floor.
  - **Your floor** is none, or 90%, 95% or 100% of what they're worth that week. If the bidding
    stops under it, it's no sale. They come home and the barn charges $5 a head.
  - **In the ring,** your lots come in among the others of their kind and go at the
    auctioneer's pace. You can't bid on your own. The notebook shows what's in them, the
    price that breaks even after the commission (2.5%) and the checkoff ($1 a head), and
    your floor. Sold, they leave your pens and the money's in the bank, less the commission
    and the checkoff.
  - **Fixed along the way:** since item 9, the order buyer (Merle) and the backgrounder
    (Jolene) had never been given their orders, so they never bid. Now they start each sale
    with them.
- **Item 16 is the weekly market report** (`MarketReport`; **Market report** on the barn's
  menu).
  - **It's laid out like the barn's:**
    - the receipts
    - fat cattle, Holsteins, market cows and bulls in rows by price, with the head in each
    - bred cows and pairs a head
    - feeder steers & bulls and feeder heifers by 100 lb weight band
    - the top steers and heifers
    - the next Thursday's early consignments (its six biggest lots)
  - **It reports your farm's part of the world.** Before this Thursday's sale, it's last
    Thursday's. Once the sale's over, it's this one's, as it went if you were there.
  - **A sale you weren't at is worked out lot by lot:** the regulars and the crowd bid it
    just as the ring would with you sitting on your hands. A test checks the two agree lot
    for lot. A whole sale takes well under a second.
  - **The Casey's board** still shows the daily sale's bill. It'll carry the report once the
    farm is saved (item 22) and outlasts a session.
  - **Fixed along the way:**
    - With four full pens, the farm screen ran off the top and bottom. Its lines are smaller
      now, and the week's notes are just the news: a pen barely gaining, losing weight or
      getting fleshy, the bill, an overdraft. How each pen's doing (with its cost a lb) is
      in the table.
    - Money below zero reads −$4,667, not $-4,667.
- **Item 17 is grass and pastures** (`Pasture`; **Move cattle** on the farm's screen).
  - **Two rented pastures,** 40 acres each at $45 an acre a year, besides the four pens.
    What you buy comes home to a pen, and you move cattle out to grass and back. A pasture
    carries a head an acre at the most, and may run short before that.
  - **The grass grows by the month,** Iowa's cool-season pasture (about 5,500 lb an acre a
    year): nothing till April, the flush in May, the summer slump, the fall's regrowth. From
    November what's standing weathers away. The weather's rain and drought come with item 20.
  - **What it's worth to them goes with the month too:** lush in May (about what hay & corn
    does), stemmy in the summer, better in the fall, poor dead stuff in the winter. On grass
    there's no feed bill, just their keep ($0.20 a head a day: mineral, the fence, checking
    them); the rent is paid every week, cattle or not.
  - **Short of grass, they eat less and gain less.** Grazed under 1,200 lb an acre it's
    overgrazed and grows less (down to 60%) till it's rested in a growing season. The week's
    notes say when one's running short or overgrazed.
  - **The screens:** the farm's screen is shorter now. **Rations** has the pens' rations,
    with what each would put on each pen this time of year and what a lb would cost.
    **Move cattle** picks from and to, shows each pasture's grass, how it's growing and how
    long it'll last them, and what the move would do. **Cattle to sell** takes cattle off
    grass too.
  - **The notebook** plans on grass as well while it's growing and a pasture has room.
- **Item 18 is hay and the 11 AM hay sale** (`Hay`, `HayField`, `HaySale`, `HaySaleScreen`;
  **Hay** on the farm's screen).
  - **The rations eat hay out of your barn.** Grass hay's all hay, hay & corn about half,
    corn & distillers an eighth. Each stack is fed in turn, and what it's worth to them goes
    with its kind and grade: good alfalfa-grass puts on more than average grass hay, and
    cornstalks a lot less. Your own hay costs what you paid for it or what it cost to make;
    out of hay, it's bought in at the week's price plus $15 a bale delivered.
  - **Hay prices come from the Dec 3 report's hay sale** ($45–140 a bale for alfalfa, $45–105
    for grass hay, $30–70 for cornstalks), cheapest at haying and dearest by March.
  - **Your hay ground:** 30 rented acres of alfalfa-grass ($180 an acre a year) that grows
    like the pastures, only more. You cut it when you choose, from about late May: young
    it's good hay but less of it, and past its bloom it's coarser. Three cuttings at their
    best make about 200 bales a year. Mowing and raking are $28 an acre and baling $14 a
    bale, hired.
  - **The week's forecast** gives the chance that rain catches hay that's down: about 30%
    in June, 20% in July. Rain costs an eighth of the bales and drops it a grade or so. The
    weather itself (item 20) will replace the forecast's dice.
  - **The 11 AM hay sale** has 6 to 16 lots of large rounds (more after the haying, fewer by
    spring), sold by the bale with the same auction as the cattle. You bid against two hay
    buyers and the crowd, and what you buy goes into your barn. It's a panel over the barn
    for now, not a ring of its own.
  - **The notes** say when you're out of hay or running low, and when the hay ground's ready
    or getting past its best. They come first on the farm's screen, which now shows four
    notes.
  - **Selling your own hay** (added later, `docs/BACKLOG.md` A3b): on the Hay screen, mark
    none, what the pens won't eat by the hay ground's next cutting, or all of it. It goes
    through the hay sale on the end, newest stacks first, in lots of up to 36 bales, at your
    floor (the cattle's). The barn takes 6% (a guess) and the hauling's $4 a bale; what
    doesn't sell comes home at $1 a bale and the hauling back.
  - **Still to come:** a short hay year pushing feeder prices down (with the weather, item
    20).
- **Item 19 is health** (`Health`; **Feed and care** on the farm's screen, which was
  Rations).
  - **The sale bill says how each feeder lot's been looked after:** its shots (no shots,
    vaccinated or double vacc), whether it's weaned or fresh off the cow (more of those in the
    October and November run), and how many farms it was put together from. The ring shows
    it under how they look ("Double vacc, weaned, one farm.").
  - **Buyers pay for it, on calves:** about 1% a round of shots and 1% for weaned, 1.5% off
    for fresh weaned and 0.5% for each farm more, against the average lot. It fades out by
    800 lb, where they've all had their shots.
  - **Shipping fever** comes in their first 4 weeks home: 5% of the clean ones, over half of
    the worst (no shots, fresh weaned, light, off four farms). Each sick one's pulled and
    treated ($40) and is off its gain 10 days; 7% of them die anyway and 12% never get over
    it: poor doers that gain three-quarters as well and look it. The odd one dies of
    something else.
  - **Shots as they come home** ($12 a head, on unless you turn it off) take some of the risk
    off (the more, the less they'd had) and add a round, so they sell as better calves.
    Cattle 30 days on your farm count as weaned.
  - **The seasons' own:** pinkeye on summer grass and foot rot in the spring mud of the pens,
    treated a few dollars a head.
  - **The notebook** reckons in the death loss and the vet by how risky a lot is, the shots,
    and what they'll bring sold again. Bought at what they bring, the cheap, risky calves
    leave a little more room than the clean ones: that's what the risk is worth.
  - **The week's notes** say when shipping fever's in a pen, how many were treated, died or
    turned poor doers, and when pinkeye or foot rot comes through.
  - **Still to come:** the weather (item 20) making it worse in the cold and wet, and pulling
    poor doers out to sell on their own.
- **Item 20 is the weather and the seasons** (`FarmWeather`; the week's weather on the
  farm's screen and Feed and care).
  - **Each week has its own weather,** off the farm's seed and the year, so it's the same
    whenever you look. Its temperature strays from Iowa's usual for the week (by 9°F in the
    winter, 3.5°F in July) and carries on from the week before, so cold and hot spells last.
    Its rain is the month's usual (about 36 inches a year) more or less: about one week in
    five next to dry, now and then a soaker. Under freezing it's snow.
  - **One year in eight is a drought:** May through September get under half their rain and
    the summer runs 3°F hotter. One in eight is wet: April through July get half again more.
  - **The cold puts their upkeep up** (it always did, on the months' averages; now it's the
    week's), and **over 75°F they eat less**, down to 30% less.
  - **Rain on the pens when it isn't frozen makes mud** (0.8 in or more in a week): they gain
    15% less, and foot rot comes in any month. **Extra straw** ($0.20 a head a day, on unless
    you turn it off on Feed and care) goes down in a week under 20°F or in the mud. It's as
    good as 10°F warmer to them and halves what the mud costs.
  - **A cold snap** (12°F or more under the usual) brings on half again as much shipping fever
    in calves just home. **The heat** brings more pinkeye.
  - **The grass and the hay ground grow with the rain soaked into the ground** (its moisture
    a running share of the usual), and slump in a week over 85°F. A drought summer's grass
    grows about half what it would.
  - **The hay forecast is the coming week's rain** as a forecast sees it: the month's chance,
    more for a wet week, give or take.
  - **The week's notes:** a cold snap or a cold week, the heat, mud in the pens, and the
    ground drying out in the growing season. The bill says what the straw cost.
  - **Still to come:** the driving game's conditions showing the week outside the Casey's
    windows, and hauling in the weather. (A drought's prices came with item 23.)
- **Item 21 is money** (`Bank`; **The bank** on the farm's screen).
  - **Your own money and an operating loan:** you start with $50,000 of your own (it was
    $150,000) and a line from the bank of three times that. What you spend comes out of your
    money first, then off the line; what comes in pays the loan down first. The loan's 8% a
    year, charged weekly.
  - **The sale's budget is what's left on the line.** The ring and the hay sale let you bid up
    to your money and the line; in the ring that counts the trucking and the shots on what
    you'd bring home.
  - **Over the line, the banker calls** (Roger, made up). He charges 4% more on what's over,
    and nothing more is bought till you're under. After four weeks over, he sends everything
    you've got to the sale with no floor.
  - **The yearly review, the first Thursday in February:**
    - He adds up what you're worth: your money less the loan, plus the cattle and the hay at
      that week's prices.
    - He says how the year went.
    - He sets the next year's line: three times what you're worth, in $5,000 steps, up to
      $500,000.
    - If you're worth less than nothing, he calls the loan.
  - **The fees.** Besides the commission (2.5%) and the checkoff ($1 a head):
    - the barn takes $2 a head yardage on what it sells for you (a typical rate)
    - hired trucking is $5 a head each way, till you haul your own
    - a no-sale costs the $5 fee plus the trucking there and back
    - the notebook's plans for your farm count the trucking and the yardage, and your own
      lots' break-even in the ring counts them all
  - **The bank's screen** shows your money or the loan, the line and what's left on it, the
    cattle and hay at this week's prices, and what you're worth now and at the last review.
    It also shows the year's interest and the fees by kind.
  - **Still to come:** spending on facilities (a shed against the cold, more pens).
- **Item 22 is the career save** (`FarmSave`; **Start a new farm** on the barn's menu).
  - **Your farm's saved** whenever the farm's screen shows, beside the records file. It's
    read back the next time you open Your farm (or the market report), so the career
    outlasts the game. Tests and screenshots don't touch it.
  - **What's kept:**
    - the farm's own data: each pen and pasture with every head in it, the hay in the barn,
      the hay ground, the bank and the latest market report
    - the random number generator's state, and the weather's and the market's seeds (the
      weeks come off them)
    - read back, a farm carries on exactly as it would have (a test runs both six weeks on)
  - **It's binary** (Godot's own variant format): the numbers come back exactly, and it never
    makes objects out of the file. A save from another version, or one it can't read, is
    ignored, and you get a new farm.
  - **A sale left midway isn't kept.** Read back, the sale went on without you; whatever you'd
    bought or sold by then stays. (Otherwise the ring would start over and sell you the same
    lots again.) The same goes for the hay sale.
  - **Start a new farm** asks once ("Press again…") and then starts over; the old one's gone.
  - **The milestones:** what you're worth passing $100,000, $250,000, $500,000, $1 million and
    $2 million is news, once each. The farm keeps your best.
  - **Losing the farm:** if the banker's sold everything and you're still over your line,
    the farm's over. Only the bank's screen still works; start a new one off the barn's
    menu.
  - **The records screen** shows your farm under the sale barn's records: how many weeks since
    it started, what it's worth and your best (or that it was lost to the bank).
  - **The Casey's board** now has your farm's next sale bill when you've a farm saved, and the
    daily sale's otherwise.
- **Item 23 is the cattle cycle and market events** (`MarketCycle`). Each week's market on
  your farm comes off its seed and its weather, so it's the same whenever you look, and the
  save only needs the seed.
  - **The cattle cycle:** about ten years round (give or take one, per farm), up and down 15%
    of its middle. Late 2026, where the reports' prices are, is still on its way up (the
    herd's the smallest in decades, and rebuilding it takes years): it tops out about two
    years on, then the next five or six run down most of a third before herds are rebuilt and
    prices climb again. (It was near its top at first, but then a new farm's first two years
    were mostly a falling market: A3 in `docs/BACKLOG.md`.) Prices also wander a little week
    to week, carrying on from the week before.
  - **Corn** wanders round $4.30 a bushel (within half and twice that). It moves the rations'
    grain: 80% of what isn't hay in a ration's cost goes with it, so dear corn costs corn &
    distillers most, hay & corn less and grass hay nothing. The notebook's plans count it, so
    a regular pays less for calves to feed dear corn. **Feeder prices go down 4% for each $1
    corn's over its usual,** and up when it's under.
  - **A drought year** on your farm (item 20's weather) is news from July. Through the next
    March, market cows are 15% off, bulls 10%, bred cows 12% and feeders 5%, while hay's 35%
    up and corn 25%. The sale has four more lots of market cows (herds sold down), and the
    calves come lighter.
  - **The news,** a few times in ten years:
    - the border closed to Mexican feeders (16 weeks, feeders 8% up)
    - a packing plant burned (8 weeks, fat cattle 10% down, cows 5%)
    - a trade deal opening exports (20 weeks, fat cattle 6% up, cows 3%)
    None come the first year; each is in the week's notes as it starts.
  - **Where it shows:** your Thursday's prices and every buyer's limits, the hay sale and the
    hay bought in, the rations' costs, what your cattle and hay are worth, and corn's price
    on Feed and care and the market report. The daily sale's prices stay as they were, so
    everyone's daily sale is the same.
  - The Lunchroom's gossip ahead of the news came with item 26, and the special sales with
    item 27.
- **Item 24 is fat cattle, grading and BQA** (`Grading`, `Bqa`; **Beef Quality Assurance**
  on Feed and care).
  - **A feeder fed to 1,150# (a heifer, 1,050#) is fat cattle.** It sells with the fat cattle
    at 9, and the farm's news says so once per pen. (Before, a 1,300# steer was still priced
    as a 900–1,000# feeder.)
  - **The packers buy on a grid:**
    - **The grade:** the chance each one grades Choice, not Select. That comes with days on
      corn (the finisher ration; the grower counts half) and the breed's knack for marbling
      (Angus most, then red Angus, Simm-Angus and black white-face, Hereford, and Charolais
      least), plus a hidden knack of their own. An average one's even odds at 120 days.
    - **The yield grade:** one grade for every 100 days on corn, from 1 (a heifer sooner).
      Over 3, they're docked.
    - **The weight:** over 1,550#, they're docked too.
    - So each week past finished costs more and adds less. The news says when a pen's past
      it.
  - **The farm screen** shows a finished pen's share of Choice. In the ring, your fat lot
    shows its grade and yield grade.
  - **BQA:** the packers buy fat cattle only from BQA-certified producers.
    - The quiz is 5 of 10 questions on the real BQA practices:
      - shots in the neck, and under the skin where the label allows
      - withdrawal times
      - 10 mL a site
      - bent needles
      - off-label use only with a vet
      - treatment records
      - quiet handling
      - the feed ban
      - not hauling a downer
    - 4 right certifies you for three years. Each answer says why.
    - Without it, the packer buyer stays out of your fat cattle, and the rest pay 10% less.
  - **The notebook** can plan to finish a feeder on your farm: on corn & distillers to
    1,300# (1,200# for heifers), sold as fat cattle at the grid it'd likely make. It picks
    that plan when it pays best. At late 2026's prices, feeders are dear against fat cattle,
    so it seldom does, but the cycle and the seasons can turn that round.
  - **Still to come:** selling on the grid straight to the packer (not through the ring),
    and the Holsteins' own grid.
- **Item 25 is cow-calf** (`Herd`). Bred cows bought at the sale are a herd of your own.
  - **They come 3 to 8 years old,** due next spring, and go into an empty pen on hay. A
    grown cow puts on only half what a feeder would, a lb a day at most, and none past 1,500#.
  - **Calving, February to April.** Each calf's born into its mother's pen and nurses: about
    1.9 lb a day on her milk (more on spring grass), with no feed bill of its own. She eats
    30% more on hay while she's milking and loses a little. 3% of calves are lost at birth,
    9% in a week under 15°F; the extra straw saves half of that. A pair's one head in a pen,
    and a calf goes with its mother when she's moved.
  - **The bull, the first Thursday in July.** The cows that have calved and any heifer of
    650# or more in a pen with them are turned in with him, at $45 a head for his lease.
  - **Weaning and the preg check, the first Thursday in October.** The calves (about 500#)
    come off into an empty pen, with their shots if you give them. 92% of the cows are bred
    back (75% past 10 years old, and 85% of the heifers); the open ones are market cows now.
    Everyone's a year older, and the news says when cows are past 10.
  - **Pairs sell together,** a head: what she'd bring bred, plus what her calf's worth.
  - **The notebook** plans a bred cow on your farm for her calf: her keep and the bull to
    weaning, what the calf brings then, and what she'd bring bred back. At late 2026's calf
    prices that pays, so the ring now stops at bred cows too ("You could keep these for their
    calves").
  - **Still to come:** buying pairs (the sale's bred lots are cows only), and a bull of your
    own.
- **Item 26 is the Lunchroom** (`Lunchroom`). From the ring, ◀ (or the Lunchroom button) steps
  out to it, unless you've the bid. The rest of that part of the sale sells without you, and the
  next part's first lot is in the ring when you're back.
  - **The board:** pancakes, a cinnamon roll, the day's special and the day's pie (in season:
    rhubarb in May and June, pumpkin from October), at made-up prices. You overhear two
    things sitting down, and one more for each thing you have; on your farm it comes out of
    your cash.
  - **What's said:**
    - **Ahead of the news,** on your farm's sale: the border closing, a packing plant in
      trouble or a trade deal, up to three weeks before it's in the week's notes. A dry spring
      before a drought sells the cows off in July. Corn going up or down over the next month,
      and the cattle cycle over the next half year.
    - **Today's sale:** which regular's filled an order and won't bid again, who's still got
      most of one to buy, and who's about spent out.
    - **The seasons:** when calves, cows and hay are cheap and dear.
    - **Small talk.**
  - What matters is said first, then small talk: the pie's worth having.
- **Item 27 is the special sales** (`SaleDay.SPECIALS`).
  - **The Day-After-Thanksgiving Feeder Sale,** on Thanksgiving week (the fourth Thursday in
    November), held on the Friday:
    - Feeders only: 30 big lots (10 to 80 head; about 1,200 head in all, against the real
      sale's 1,104), every one weaned and vaccinated (most twice) and off one farm.
    - Buyers from all over: the crowd goes 96–108% of what a lot's worth (a Thursday's,
      92–104%), and Merle's buying 300 head for more feedlots.
    - No hay sale that week. Your cattle to sell that aren't feeders stay marked for the
      next Thursday's.
    - The ring, the market report, the store's board and the farm's screens say which sale
      it is; the news says so the week before and the week of it. In the Lunchroom, it's
      turkey sandwiches and pumpkin pie.
  - **A load of feeders brings 4% more** at any sale: 48,000 lb or more all told (60 head of
    800#), a truck's worth for a feedlot's buyer. The real sale's big, even lots brought
    more than a Thursday's.
  - **The Fall Bred Cow Sale,** the second Thursday in November (made up: the barn holds
    special bred cow and feeder sales "as announced"): 12 lots of bred cows instead of 3,
    with the usual sale. A herd-builder's chance to buy (item 25).
  - **Still to come:** more sales "as announced", such as a spring sale of grass cattle.
- **Item 28 gave the farm game a home of its own** (`scripts/barn/farm_yard.gd`,
  `farm_view.gd`). The Casey's is now just the game picker: **Highways 1 & 22**, **Your
  farm** and **Crop dusting**, then the records, the settings and Quit. Each game has its own
  start screen and menus.
  - **Your farm's start screen** is over the farm in 3D: Continue (or Start your farm),
    Sale day at the barn (a sale with no farm, just the bidding), the Daily sale, the Market
    report, Records, Settings, Start a new farm and Back to Kalona. With a farm, it shows the
    farm's week, money and head.
  - **The farm:** a white two-story farmhouse with a porch, a red gambrel barn with its big
    door and haymow door, a steel machine shed, three grain bins, four drylot pens with
    fence-line bunks, an open-front shed and waterers, two wire-fenced pastures with a creek,
    the hay stack, the pickup and stock trailer at pen 1's gate, the tractor, the spruce
    windbreak and shade trees, the mailbox at the gravel road and its power line, and a mile
    of corn, beans and hay out to the horizon.
  - **It's your farm's week:** the season by the month (snow on the ground and the roofs in
    the winter, bare trees, a low sun; the corn planted, standing, then picked; the fall's
    colors), your cattle where they are (up to 12 a pen and 16 a pasture, each by its breed
    and weight, some eating at the bunk, the rest milling about), and your bales in the stack.
    Before you've a farm, it's the one you'd start with.
  - **Each line has its shot,** framed right of the menu: the whole farmstead, the pickup and
    trailer (the sale), the mailbox (the market report), the house (the records and the
    bank), the pens (feed and care), the pastures (moving cattle), the hay, the fields (a new
    farm), and the farm from the road (back to town). The week's screens sit on the left now,
    beside it.
  - It's drawn in a world of its own, like the sale ring, and the main world isn't drawn
    under it.
- **A new collection scene** boots into the hub. Each game is its own scene, entered from the
  hub and returning to it.
- **Records and leaderboards are keyed by game.**
  - The driving records file and the server's existing boards stay exactly as they are.
  - New games get their own records and their own leaderboard keys (`barn-daily`,
    `duster-daily`, …).
  - The server gains a game column that defaults to the drive, so old clients keep working.
- **The sale barn sim** is a set of plain GDScript classes with no nodes, so headless tests
  can run years of it in seconds:
  - the animals and pens, growth, health, grass and hay
  - the market, the bidders and the auction state machine
  - the career save
  - every tunable number in one data file
- **Names and wording** (Casey's, Kalona Sales Barn, Lunchroom menu) live in one strings file.
- **Budgets:** the store and the ring are small rooms, held to the same draw-call and
  triangle limits as the drive.

### How I verify it (since I can't play it)
- **The auction:**
  - a bot sits through thousands of seeded lots, checking that:
    - every auction ends
    - no buyer goes over their limit
    - prices land near the market model
    - the order buyers drop out once their orders are filled
- **Simulated seasons:** an autopilot farmer plays 10 years each with several strategies
  (follow the break-even, buy cheap and risky, buy at random, never feed hay). The checks:
  - gains stay within real bounds
  - prices stay inside real ranges
  - there are **no money exploits** (buying and reselling the same day must lose money)
  - the careful farmer profits modestly in an average year, and the reckless one goes broke
- **The real reports as tests:** a seeded Thursday in early December has to produce a
  report whose ranges overlap the real Dec 3, 2026 one.
- **Screenshots** of the hub, the ring, the board and the farm screen in each condition,
  like the current menu QA.

---

## 8. The work, one item at a time
Each item is small: one commit with its tests, something you can try or see. They go onto
one open pull request until you say merge. The bidding comes first, because it's the heart
of the sale barn and the quickest way to find out whether the game's fun. Until the hub
exists, the sale barn gets a temporary line on the driving game's title screen. Items
further down are rougher and will be re-planned once we get there.

**The bidding**
- [x] 1. **The market model:** a price for any class, sex and weight in any week of the
  year, anchored to the real Dec 3, 2026 report. Tests only; nothing to see yet.
- [x] 2. **One auction, bare:**
  - the auctioneer's ask ladder: open high, drop, climb, then half-steps
  - one-button bidding against one simple rival
  - on a plain 2D screen, reached from a temporary "Kalona Sales Barn" line on the title
    screen
- [x] 3. **Rival buyers:** a few made-up regulars, each with needs, money, a limit and a tell.
- [x] 4. **The notebook:** your break-even and top bid for the lot in the ring. It uses a
  fixed cost of gain until the farm exists.
- [x] 5. **Sale day:** a run of lots in the real order of sale, with a buy order, a budget,
  fast-forward and a result at the end.
- [x] 6. **The ring in 3D:** the seats, the board, the gate, and cattle walking in.
- [x] 7. **The chant:** the caption ticker, the babble sound and the ringmen's "Yep!".

**The hub**
- [x] 8. **The collection shell:** the game starts at a hub menu with the driving game and the
  sale barn inside it, and records are kept by game.
- [x] 9. **The daily sale** with its leaderboard (a game key on the server).
- [x] 10. **The world builder** split out of `main.gd`, so other scenes can show the real
  world. Full QA drives, since the drive's world-building moves.
- [x] 11. **The Kalona town bake:** ground, buildings and streets around the four-way, the
  Casey's, the barn and the airpark.
- [x] 12. **Casey's outside**, at 601 E Ave.
- [x] 13. **Casey's inside**, with the counter view, the menu camera and the board. The hub
  moves in here.

**The farm** (each item adds one system to a weekly turn)
- [x] 14. Your pens and cattle, growth on a ration, and the weekly turn between sales
- [x] 15. Selling your own: sorting into lots, a floor, no-sale
- [x] 16. The weekly market report in the barn's layout, with the early consignments
- [x] 17. Grass and pastures
- [x] 18. Hay, and the 11 AM hay sale
- [x] 19. Health
- [x] 20. Weather and the seasons
- [x] 21. Money: the loan, the banker, the fees
- [x] 22. The career save
- [x] 23. The cattle cycle and market events
- [x] 24. Fat cattle, grading and BQA
- [x] 25. Cow-calf
- [x] 26. The Lunchroom and its gossip
- [x] 27. Special sales, starting with the Thanksgiving feeder sale
- [x] 28. Your farm: the farm game's own start screen and menus over the farm in 3D, and the
  Casey's as the game picker

**Later**
- [ ] The sale barn built in town, and the cattle haul in the pickup and trailer
- [ ] The crop duster, starting with flying one field from the airpark (§5)
- [ ] One shared bank across the games

---

## 9. Sources
- **kalonasalesbarn.com:**
  - the Cattle, Hay, Lunchroom, Contact and event pages
  - the Dec 3, 2026 cattle and hay market reports
  - the Nov 12, 2026 cattle report
  - the Day-After-Thanksgiving Feeder Sale report (Nov 27, 2026)
- **Casey's:** Wikipedia's article on Casey's General Stores (history, the October 2020
  rebrand, the current logo) and its photo of a current store. The Kalona store is
  Casey's at 601 E Ave.
- **The airpark:** the plus code F7R6+MW, Kalona.
- **Positions:** the game's own baked Highway 22 and Highway 1 data (streets and lidar
  buildings).
- Your four photos of the ring, the barn's outside and the Lunchroom.
