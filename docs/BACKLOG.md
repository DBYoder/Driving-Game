# Backlog

What's left to do on the game, in the order to do it. Started on 2026-12-09, when the owner
said they couldn't test for a while. So the work is in two lists: what can be done without
them, and what has to wait for them (to play it, listen to it, run something on their own
machines, or decide). Each item says why it matters, what to do, and when it's done. It's
kept up to date as items are done.

The bigger plans have their own documents. This list points into them, and doesn't repeat
them:
- `docs/COLLECTION_PLAN.md`: the Kalona games (the hub, the sale barn and farm, the crop duster)
- `docs/GRAPHICS_NEXT.md`: the driving game's graphics
- `docs/DRONE_PLAN.md`: the crop duster's store, from the plane to spray drones

Where the work goes: the Kalona work is on the `kalona` branch (pull request #20). `main`, the
`web` branch and the web site stay the driving game alone until the owner says otherwise.

---

## A. Without the owner

### A1. Tests fail on script errors (done)
- **Why:** a script error stops the function it's in, so a test whose checks never ran passed,
  and nothing in CI looked for the error in the log.
- **Do:** `tests/run_tests.gd` listens for errors (a Godot `Logger`) while each test runs, and
  fails the test on a script error or an error raised from script. Fix whatever the full suite
  turns up.
- **Done when:** the runner fails a test that hits a script error, and the whole suite passes
  with it.

### A2. A balance harness for the farm (mostly done)
- **Why:** nobody's played the farm game, and its money has only been checked by hand once.
  The starting calves (32 head, $50,000) were kept and fed for 40 weeks, selling nothing:
  - On corn and distillers, the farm's worth went from about $52,600 to $64,000 by week 24
    at best. In one of three runs it was down $4,000 at that point.
  - On grass hay alone it lost about $10,000.
  - The first goal is $100,000. At that pace with one pen, it's years away.
- **Do:** a headless tool that plays the farm with simple plans through three years on many
  seeds, buying and selling through the real ring and its rival buyers. The plans:
  - do nothing
  - keep the starting calves and sell them when they're finished
  - keep the pens full of feeders: buy, feed, sell, buy again
  - put cattle on grass in summer
  - cow-calf

  It prints the farm's worth by quarter, each year's profit, and how often the farm goes
  broke.
- **Done when:** one command prints the table, and a test pins the broad ranges so a later
  change can't quietly break the farm's pace.
- **So far:**
  - `tests/farm_bot.gd` plays the farm week by week through the real sale ring and weekly
    turn. It keeps a book on each pen: what the notebook's plan said it would make, and what
    it made. The plans: idle, start (the calves sold when finished), feeders (bidding up to
    the notebook's top) and choosy (bidding to $100 a head under it). It buys a feeders
    plan onto grass only when there's an empty pasture for it.
  - `tests/farm_balance.gd` prints the table:
    `godot --headless --path game -s res://tests/farm_balance.gd -- --years=2 --seeds=1,2,3,4,5 --plans=start,feeders,choosy`
  - `tests/test_farm_balance.gd` checks that the bot still buys, feeds and sells in half a
    year, and that the pens made about what their plans said. It doesn't pin the pace yet:
    that's A3's, once the pace is where it should be.
  - Left: the grass-in-summer and cow-calf plans.
- **What it found, and fixed** (all in the barn, so they change the sale day and the daily
  sale too):
  - **The crowd never bid against itself.** It's one bidder standing for the many buyers in
    the seats. Once it held the bid, nobody else in it could raise it, so a lot that only the
    crowd wanted sold at the crowd's first bid: about 81% of what it was worth. Now one of
    the crowd can take it off another, under a new number.
  - **The ring paid about 92% of what lots were worth,** while the notebook plans the sale at
    100%. So every pen sold lost about 8% on top of the fees. The crowd now goes 92–104% of
    a lot's worth (it was 85–97%; at a special sale 96–108%, was 90–100%), and the regulars
    reckon a lot's worth at 102% of the market's middle, less their margin. The ring now
    pays about 99%.
  - **Heavy feeders fell off a cliff.** Past the reports' heaviest feeders (950# steers,
    850# heifers) the price stayed flat, then dropped to the fat cattle's at 1,150#: about
    $590 a head less for a few pounds more. They're priced now as the reports' "back to
    feed" cattle (935–1,320#, $218–250, over the fat cattle's $200–220): sliding from the
    heaviest feeders' price to the fat cattle's 200 lb past where they'd sell as fat. Fat
    cattle in that range get the better of the two.
  - **Plans on grass ran through the winter,** when the pasture's only what's left standing.
    A plan on grass now ends when the grass stops growing.
- **The table now** (the farm's worth in $1,000s, from $52,600, the median of 5 seeds):

  | plan | week 26 | week 52 | week 78 | week 104 | $100k by week 104 |
  |---|---|---|---|---|---|
  | start | 48.0 | 43.6 | 39.0 | 34.6 | none |
  | feeders | 58.8 | 52.0 | 45.4 | 48.2 | none |
  | choosy | 66.3 | 67.3 | 66.0 | 61.5 | 2 of 5 (weeks 62, 82) |

  Idle keeps the starting calves on the finisher forever. Too heavy to sell well by the
  second year, it's down to about −$16,000 by week 104.

### A3. Tune the farm's pace (mostly done)
- **Targets** (a first guess, for the owner to change):
  - A sensible feeder plan makes money in most years (7 seeds in 10).
  - It passes the first goal ($100,000) in the farm's second year.
  - Doing nothing loses money slowly.
  - A bad plan can go broke, but the banker warns first.
- **Do:** run the harness and move what's least sure first: the costs, then growth, then
  prices. The prices are anchored to the real Kalona report, so they move last. Say what
  changed and why.
- **Done when:** the harness meets the targets, and its test pins them.
- **What it found:**
  - Feeding cattle at the report's prices about breaks even: over the bot's pens, the most
    you could pay and break even (the notebook's break-even) was 98.5% of what they were
    worth that day. That's true to life. The money's in buying well, selling right and the market moving.
  - So the plan that bids to the notebook's top (which leaves $40 a head) makes little, and
    the one that bids to $100 a head under it (choosy) does well. That's the game working:
    the notebook's top is a ceiling, not a price to pay.
  - The cattle cycle decided most seeds. It was near its top at the start, so a new farm's
    first two years were mostly a falling market.
  - The bot sold pens whose weights had spread as one lot, docked about $190 a head as
    uneven. Sorted, the dock's about $90, roughly the fees.
  - The bot never cut its hay ground, so the hay ground's rent ($5,400 a year) bought nothing.
- **What changed:**
  - The cycle tops out two years after the start, not one (`MarketCycle.TOP`). The herd's
    the smallest in decades late in 2026, and rebuilding it takes years, so prices have a
    while to climb yet. A new farm's first years can be learned on; then it falls.
  - The bot plays as a careful player would: it fills a pen from more than one lot when
    they'd go on the same ration and sell about when and at about the weight the pen does,
    sells an uneven pen sorted, and cuts its hay ground at its best on a dry week.
- **The table now** (the farm's worth in $1,000s, from $52,600, the median of 8 seeds):

  | plan | week 26 | week 52 | week 78 | week 104 | $100k by week 104 |
  |---|---|---|---|---|---|
  | idle | 54.4 | 50.9 | 9.8 | −4.7 | none |
  | start | 54.5 | 60.5 | 57.4 | 67.3 | none |
  | feeders | 66.2 | 73.0 | 65.0 | 84.7 | 2 of 8 (weeks 91, 101) |
  | choosy | 77.9 | 98.7 | 113.5 | 121.8 | 8 of 8 (weeks 41–80) |

  - Choosy makes money on every seed and passes $100,000 at about a year (median week 50):
    a little ahead of the target. Feeders makes money on 6 of 8 seeds over two years.
  - Over three years (feeders), the third year's the cycle turning down: 3 of 8 seeds
    passed $100,000 (weeks 91, 101, 116), and the median at week 156 is about $68,000.
  - Idle loses slowly the first year (about $1,700). Then its cattle, kept on corn past
    fat, are too heavy to sell well, and it's under water by week 104.
  - `tests/test_farm_balance.gd` now pins it broadly: choosy on one seed makes more than
    $15,000 its first year.
- **Left:**
  - The start plan's worth climbed after its calves were sold, with empty pens. That was its
    hay: cut each summer, counted at the week's price, with no way to sell it. You can now
    (A3b).
  - The daily sale: a bot bidding to the notebook's top fills only about a tenth of its
    order. Check that a sensible player can fill most of an order and still make money.
  - The bot doesn't go to the sale when the banker calls the loan, so "the banker warns
    first" isn't checked yet.

### A3b. Sell your own hay (done)
- **Why:** the hay you cut and don't feed piles up in the barn. It counts in what you're
  worth at the week's price, but the hay sale only lets you buy. The balance runs ended with
  150 to 280 bales nobody could sell.
- **Do:** at the 11 AM hay sale, put your stacks through the ring as you do your cattle:
  sorted by cutting and quality, a floor, the barn's commission.
- **Done when:** a test sells a stack through the hay ring, and the farm bot sells what it
  won't feed before the next cutting.
- **What's in:**
  - The Hay screen has "Sell at the hay sale": none, what the pens won't eat by the hay
    ground's next cutting (on their rations as they are), or all of it. And "Your floor",
    the same floor as the cattle's.
  - Your hay goes through the hay sale on the end, the newest stacks first (the oldest are
    fed first), in lots of up to 36 bales (a semi-load), each stack apart. You can't bid on
    your own. The barn takes 6% (a guess: hay sales take 5 to 7%) and the hauling's $4 a
    bale; under your floor it comes home, at $1 a bale and the hauling back. What's marked
    is cleared when the hay sale's over.
  - The hay screen's lines are tight now, so a barn of many stacks still fits 720 high.
  - The farm bot sells a load or more of what its pens won't eat, but only with them most
    of the way full (or, for the start plan, once it's buying no more). Selling on what the
    pens eat with them half empty sold the winter's hay in the summer and bought it back
    dearer: it cost the feeders plan money on most seeds.
  - What it did to the table: feeders and choosy don't fill their pens enough to sell any,
    so their rows stand. The start plan sells 230 to 420 bales over two years, and its
    worth (median) is 54.6, 55.6, 55.2 and 62.4 at weeks 26, 52, 78 and 104, down from 54.5,
    60.5, 57.4 and 67.3. That's right: the hay counted at the week's full price before, and
    sold it nets about 88% of that, at summer prices.
  - Tests: `test_hay.gd` consigns, sells and no-sales hay, and sells your hay through the
    screen; `test_farm_balance.gd` checks the start plan sells its hay. `--qa-menus` marks
    all the hay to sell and lets it go through the ring.

### A4. The first weeks, guided (done)
- **Why:** the first week puts every system in front of a new player at once: rations, hay,
  pastures, health, the certification, the loan, floors and sorting. There's no help in the
  game.
- **Do:**
  - Each of the first six or so weeks, a neighbor (a made-up name) leaves a note about one
    thing: the feed, the sale and your notebook, hay, selling your own, the bank, grass.
  - A "How it works" page for each system, off the farm's menu.
  - A setting to turn the notes off.
- **Done when:** a test walks the first weeks and sees each note once, and the menu QA walk
  opens a help page.
- **What's in:**
  - `barn/farm_help.gd`: Arlen's seven notes, one a week (the feed, the sale and your
    notebook, selling your own, health, hay, the bank, grass), and ten "How it works" pages:
    your week, feed and care, the sale and your notebook, selling your own, fat cattle,
    health, hay, grass, the bank, cows and calves. The numbers in them are the game's own
    constants, so they stay right when the farm's tuned.
  - The note's pinned top right beside the farm's week, over the yard's sky. It was on the
    week's panel first, but a full farm's panel was already taller than a 720p screen.
  - "How it works" is on the farm's week menu (the camera turns to the house). It opens on
    the page this week's note is about; ▲ ▼ turns the pages.
  - Settings: "Notes on the farm", on to start.
  - The farm's week now shows as many lines of the week's news as fit on a 720p screen (up
    to four). A farm with all six pens full has room for one or two.
  - `tests/test_farm_help.gd` feeds the first weeks through the menu and sees each note
    once; checks every page and the setting; and checks the help pages, the settings and a
    full farm's week fit 720 high. `--qa-menus` opens How it works and turns a page.

### A5. Split `menus.gd` by game (done)
- **Why:** one file of about 1,500 lines held every screen of every game, and the crop
  duster would add more.
- **Do:** the hub's, the driving game's and the farm's menus go in their own files. `Menus`
  keeps the routing between them. Nothing changes on screen.
- **Done when:** the unit tests and `--qa-menus` on both routes pass.
- **What's in:**
  - `ui/menus.gd` (`Menus`, about 170 lines): the hub, the settings and the records, the
    signals main listens to, and getting between screens (`leave` and `go_back`: the
    settings, the records, the leaderboard and the daily cards go back to what opened them).
  - `ui/driving_menus.gd` (`DrivingMenus`, `menus.driving`): the driving game's title, the
    pause menu, the leaderboard and the daily challenge, with their cards and the records
    table.
  - `ui/farm_menus.gd` (`FarmMenus`, `menus.farm_game`): your farm's screens over the farm,
    the sale ring, the Lunchroom, the hay sale, the daily sale and the market report.
  - `ui/farm_cards.gd` (`FarmCards`): the bodies of the farm's screens (the week, the pens
    to the sale, the rations, the pastures, the hay, the bank, the report, the note, the
    daily sale's).
  - A crop duster gets a file of its own the same way, and a line in `Menus.setup`.
  - One fix on the way: the bank and How it works screens didn't count as a menu being up
    (`any_open`), so the pause key opened the pause menu over them, and `close_all` left How
    it works up. Each game now lists its screens once (`screens()`), and both use the list.

### A6. What the graphics cost, measured as well as can be here (done)
- **Why:** `GRAPHICS_NEXT.md` A2 needs a real device. Until then: the software renderer runs
  the shaders on the processor, so its frame time rises and falls with what they cost. That
  makes it a rough stand-in.
- **Do:** run `--benchmark` under the software renderer on `v0.9.8` and on the branch, at
  the same preset. Where the branch is slower, put each shader back in turn to find the cost.
- **Done when:** a table goes in `GRAPHICS_NEXT.md` A2. Anything that costs a lot and shows
  little is cut or made a setting.
- **What it found** (the tables are in `GRAPHICS_NEXT.md` A2):
  - In software the branch is 10 to 22% slower than `v0.9.8` on Low and Medium, in every
    condition. It's the shaders' work per pixel: the draw calls and triangles barely moved,
    and with the old shaders put back the branch is as fast as `v0.9.8`.
  - The clouds' shadows were the dearest single thing (4.7 ms of Low's 8.5 ms more), then the
    ground's shader (2.4) and the buildings' and trees' (2.2).
  - Software charges for code a frame doesn't use (both sides of a branch), so these are the
    most it could cost. Only a real device can say what it does cost (still on the owner's
    list).
- **Done about it:** Low has no clouds' shadows now, as it has no sun shadows. On a GPU it
  skips their code. Medium and High are unchanged.

### A7. Sound that's recorded, not made up (on the owner's list)
- **Why:** every sound in the game is made by code: the engine, the tires, rain, the sirens,
  the chant and the ringmen's "Yep!". The only music is the player's own MP3s, and the web
  version has none.
- **Do:** first find out whether free recordings (public domain or CC0) can be fetched from
  here: a car engine, tires on gravel, rain, cattle, a gate, the murmur of a crowd in the
  barn. If they can, bring them in beside the made-up sounds. If not, this item moves to the
  owner's list.
- **Done when:** the sounds that have recordings use them, each with its source and license
  noted, or the item's on the owner's list with what's needed.
- **Found (December 2026): not from here.** This environment's network refuses
  freesound.org, opengameart.org, kenney.nl, archive.org, soundbible.com and
  bigsoundbank.com. Wikimedia Commons answers, but its API turns this container away as
  "too many requests" (HTTP 429), every time, a minute apart. So it's on the owner's list
  (B): allow one of those hosts in the environment's network settings, or put the
  recordings in the repository. Then it's a day's work here: each one converted to Ogg
  Vorbis, looped where it plays on, mixed in beside the made-up sound it goes with, and its
  source and license noted in a `CREDITS` file.

### A8. The haul: drive your cattle to the barn (done)
- **Why:** the driving game and the farm don't touch yet. This is the first thing that ties
  them together (in `COLLECTION_PLAN.md` under Later).
- **Do:** on sale day you can drive the pickup and stock trailer from the farm to the barn,
  through the town that's already built. Hard braking and fast corners stress the cattle and
  cost weight, and weight is money. Hiring the trucker stays the easy way.
- **Done when:** it can be played from the farm's screen and back, with tests and a QA walk.
  It needs A9.
- **What's in:**
  - **Choosing it.** On the farm's To the sale screen, How they get there: the trucker, or
    your pickup and trailer (one load, 14,000 lb: whole lots in order while they fit; the
    trucker brings the rest). Go to the sale then says "(hauling them yourself)".
  - **The rig.** A 1996 Chevrolet K2500 (red, steel wheels, its own gauges) with a
    two-axle aluminum stock trailer on a ball in the bed, the cattle in sight through the
    slats. The trailer follows the ball the way a real one does: it cuts inside on corners,
    swings when you back up, and jackknifes only so far. It sits on the ground, and it
    knocks into things along its sides and back.
  - **The drive** (`HaulRun`). From the farm's lane on Highway 22 west of town, east through
    the 4-way, along E Ave to 9th St, and up 9th St to the barn's yard. The HUD says where
    to next, how far and which way, how the ride's been, and how the cattle are riding
    (easy, shifting, thrown around). In the yard you back the trailer up to a chute and
    hold it there. If you can't, the yard hand backs it in after two and a half minutes.
    The weather is the farm's season, with no speed traps and no scoring.
  - **What it costs them** (`Haul`, A8.1). How hard they're thrown about (braking,
    cornering, bumps) and what the rig hits add up to stress. A gentle ride brings them in
    fresh: no shrink, and no trucking to pay. A rough one costs weight and, past a point,
    bruises that lower their quality. A wreck ends it, and the trucker brings them in,
    shaken. It's all in the farm's news and the ring's notes.
  - **The pause menu** while hauling: Start the haul over, Let the trucker take them, and
    Back to your farm. The tow truck puts the rig back at the last place it passed.
  - **Tests:** `test_haul.gd`, `test_stock_trailer.gd` and `test_haul_run.gd`, and
    `--qa-haul`, a walk through all of it that CI runs too. `--haul` (with `--haul-at=<n>`
    for a chute) starts one for pictures.

### A9. The sale barn built in town (done)
- **Why:** the haul needs somewhere to go. The town had the lidar's plain boxes where the
  barn is.
- **Do:** the barn's outside, the pens and the unloading chute at its real place.
- **Done when:** it's in the town bake, with pictures.
- **What's in** (`scripts/world/sale_barn.gd`, Highway 22's `landmarks.json`): at 121 9th
  St, the lidar's boxes there make way for:
  - **The sale building**, built to the owner's photo of its north side. It's white-painted
    block, two stories, under a parapet that steps up toward 9th St. KALONA SALES BARN runs
    across it in black, over two roll-up doors. It has a man door, windows in dark frames, the
    exhaust fan and a floodlight, and a low wing on the east end under a dark steel roof.
  - **The pen barn** behind it, south to the yard. A tall middle under a galvanized gable
    covers the alley, with lean-tos each side over pipe-fenced pens.
  - **The covered pens** east of that, and two steel sheds.
  - **About 70 head of cattle** in most of the pens.
  - **Two unloading chutes** at the pen barn's south end, off the gravel yard. Each has solid
    sides and a floor at a trailer's height that slopes down into the barn. Yellow bumper
    posts stand at the mouth, with the chute's number and a light over it.
  - The windows and lights come on at night.
- **For A8:** `Landmarks.sale_barn.docks` gives each chute's mouth, at a trailer's floor
  height and facing the yard. A trailer backs north into it. The tests check that the chutes
  and 20 m of yard in front of them are clear.
- **Left as the lidar has them:** the big shed north-east of the barn and the small building
  at its north-west corner. Nothing says what they are.

### A10. The crop duster
- **Do:** start with flying one field from the airpark (`COLLECTION_PLAN.md` §5), in three
  parts.
  1. **The plane and how it flies** (done). `scripts/plane/crop_duster.gd` (`CropDuster`):
     - **The model:** a yellow low-wing Pawnee-style duster:
       - the hopper ahead of a high cockpit, the wire cutter, struts and the spray boom;
       - a taildragger, so it sits on its tailwheel about 7° nose up.
     - **Pitch is a real plane's:**
       - Hands off, the nose follows the air at a trim angle, so it holds about 100 mph loaded.
       - The throttle climbs or sinks it.
       - The stick moves the nose off the trim angle.
     - **Roll is an arcade's:** the stick sets a bank up to 60° and it holds it. The nose
       comes round with the turn and comes up enough to hold its height. Off the stick, it
       rolls level.
     - **Stall and drag:** past 15° the wing stalls and the nose drops. Loaded, it stalls
       at about 60 mph; empty, at about 45. Drag grows with lift.
     - **Ground effect** under one wingspan.
     - **Takeoff:** the tail comes up rolling. Eased back, a loaded plane flies off a
       200 m roll at about 66 mph.
     - **Crashes:** "Landed too hard" (sinking over 4 m/s), "Caught a wingtip", "Nosed into
       the ground", "Flew into a tree / a building".
     - **Spray:** a 150 gal (570 kg) hopper empties in 75 s of spraying, and the plane
       gets lighter as it does.
     - **Controls:** W/S or the left stick pitch, A/D roll, Shift/Ctrl, E/Q or the triggers
       work the throttle, Space sprays (`PlanePilot`).
     - **Tests:** `test_crop_duster.gd`.
  2. **The airpark and a free flight from the hub** (done):
     - **The airpark** (`scripts/world/airpark.gd`, Highway 22's landmarks):
       - a 520 m grass strip at the real spot, mown into the terrain in mower passes, its
         edges marked with white tires;
       - the fields it crosses are hay;
       - the hangar (white steel, red trim, door open to the strip) and a gravel apron by
         the north end, and an orange windsock.
       - The map ends 400 m north of the strip, so the plane starts at the north end and
         takes off south.
     - **The flight** (`scripts/plane/flight.gd`): the hub's Crop dusting line starts it, on
       Highway 22 (other routes reload for it).
       - Nothing is scored or saved; no speed traps or deer.
       - The pause menu: Start over on the strip, Drive a car instead, Back to Kalona.
     - **The gauges** (`flight_hud.gd`): mph, feet up, the throttle and the hopper, a
       flashing STALL near the stall.
     - **The camera** (`plane_camera.gd`): chase, far chase and cockpit (C or Y).
     - **The engine** (`plane_sound.gd`): a synthesized flat six with the prop beat and wind.
     - **Crashes:** what it hit ("Flew into a tree", "a power pole", "a building", "the
       ground"), then back on the strip 3.5 s later. Flying off the map warns first, then
       resets.
     - **Touch:** the same buttons fly it (POWER, IDLE, PULL UP, DIVE, SPRAY, STRIP; the
       wheel banks).
     - **QA:** `--qa-fly` (in CI): a bot (`flight_bot.gd`) takes off, flies a circuit at
       about 350 ft and lands back on the strip; then a crash into the hangar, off the map,
       and the pause menu's lines.
     - **Not yet:** the tree crowns and the wires aren't solid (only the trunks and the
       poles); a crash has no wreck or smoke, only the message.
  3. **One field's work order** (done): Crop dusting now gives you a job.
     - **The job** (`scripts/plane/work_order.gd`): half a quarter-quarter (18 acres) of corn
       or soybeans 0.5 to 2.6 km from the strip, on the map with room to turn at its ends,
       clear of the road, buildings and trees; a fungicide or an insecticide. Each job is a
       different field, the farmer a made-up name.
     - **Marked** (`field_marker.gd`): draped over the crop, faint yellow where it's dry, an
       orange line round it and a flag on a 7 m pole at each corner. The HUD gives the field,
       which way it is (a pointer), how much is wet and how much has drifted off.
     - **The spray:** an 18 m swath under the boom, a mist off it (`crop_spray.gdshader`). In
       the south breeze it lands wind × height ÷ 2.5 m/s downwind: about 5 m from 15 ft over the crop, and
       above 50 ft it all blows away. What's wet shows as a dark wet tint, square by 4 m
       square. A square sprayed on a later pass counts twice (wasted).
     - **Reload:** stopped on the strip, the tender truck (a grain truck by the hangar) fills
       the hopper in 10 s.
     - **Done** at 95% wet: stop on the strip and the job card shows the pay: the acres at $28,
       less the product wasted (twice or off the field, $300 a hopper) and $1,500 a crash.
       Take the next job, or back to Kalona. The records keep the jobs, acres, earnings and
       the best job.
     - **QA:** `--qa-fly` now flies the job too: the bot's passes up and down the field 18 m
       apart (`FlightBot.fly_line`), a landing to reload when the hopper runs dry, and the pay.
     - **Next:** a daily job with a leaderboard, a bonus for flying under the wires, the
       neighbors' complaints for drift onto houses, pastures and the creek, and the wind
       changing day to day.

### A11. One bank across the games (done)
- **Do:** money earned in one game can be spent in another (`COLLECTION_PLAN.md`, Later).
- **What's in:** the crop duster's pay goes into your farm's bank, and the farm spends it on
  cattle and hay like any other money.
  - **A job's pay** (`FarmMenus.deposit`, `Farm.paid_in`): into the bank and the farm saved,
    with a line in the farm's week ("Crop dusting, Rensberg's west 20: $210 into the
    bank."). On the loan, it pays the loan down first. A job that cost more than it paid
    (crashes, product wasted) comes out of the bank.
  - **No farm yet, or one the bank's taken:** the pay's held in the records, adding up, and
    a new farm starts with it. The farm's start screen says how much is waiting.
  - **The job card** says where the pay went ("Paid into your farm's bank: $16,262 on the
    loan", or "Held for your farm till you start one: $210").
  - **The bank's screen** has a line for it, "Crop dusting pay, off the farm", for the year
    since the last review.
  - Tests, pictures and the haul demo use a farm of their own, so their pay never touches
    the player's records.
- **Next:** something in the other direction: the farm's money paying for something in
  another game (the plane's fuel and product, a bigger hopper).

### A12. The wind, and drift that matters (done)
- **Why:** the duster's score is about flying clean, but the wind was always the same south
  breeze, and spray that drifted off the field only cost product. The plan (§5) docks drift
  onto houses, pastures and the creek.
- **What's in:**
  - **The day's wind** (`scripts/plane/wind.gd`): its direction and strength from the day's
    date, the same for everyone. Mostly out of the south and south-west (in a year's days,
    about 45%), some north-west behind a front, a calm day in ten; 6 mph on average and
    never over 12. The HUD gives it beside the field ("Wind: SW 7 mph"), and the job card.
  - **The windsock turns with it** (`windsock.gd`): its own mesh now, on the baked pole,
    pointing the way the wind blows and drooping by how hard: straight out at 15 knots,
    hanging nearly straight down in a calm.
  - **Drift onto what it shouldn't** (`WorkOrder.land`, `lookup`): spray that lands off the
    field is checked against what's there: the creek (within 4 m of its water, from the
    terrain's banks), a farmyard (within 25 m of a building) or a pasture. Past 2% of a
    hopper on one, the neighbors complain, and there's a fine: $1,000 for the creek, $500 a
    farmyard, $250 a pasture. They're on the job card ("The Oberlins' yard got some") and off
    the pay.
  - **The HUD warns** while it happens: "Drifting into the creek!", "Drifting onto a
    farmyard!", "Drifting onto a pasture!".
  - **The QA walk** flies a fixed day's wind (south-west at 7 mph, a crosswind on the
    passes), and its bot lays the passes upwind by the drift, as a pilot would: 98% wet, 2%
    drifted off, no complaints.
- **Next:** the plane drifting in the wind too (a crab on the passes), and a crosswind on
  landing.

### A13. Wires and tree crowns, and flying under the wires (done)
- **Why:** the power lines and the trees' crowns are what make flying low hard, and the plan
  has a bonus for flying under the wires. Only the trunks and poles were solid.
- **What's in:**
  - **The wires** (`PowerLines.spans_near`, `crossing`, `wires_at`): each span between two
    poles is checked where the plane's path crosses it, at the wires' height there, sagging
    to the middle. A wing reaches up or down by how far the plane's banked. Into them is its
    own crash, "Flew into the wires".
  - **The crowns** (`scripts/plane/airspace.gd`): each tree's crown is solid as a rough egg,
    a bit inside the one that's drawn, from about a third of the way up the tree to its
    top. The plane's middle and both wingtips are checked, so a wingtip clipping one
    crashes ("Flew into a tree") and flying under a tall tree's crown clear of the trunk
    doesn't.
  - **Under the wires:** "Under the wires!" on the gauges, and $50 a span on the job's pay,
    counted once a span, and only flown (not rolled under on the wheels). The job card has a
    line for it ("Under the wires: 2 at $50").
  - **The QA walk** flies low under the span nearest the strip with open ground across it
    (3 m up, the bonus counted) and then into the same span at the wires' height. Its
    circuit and passes fly clean with the wires and crowns solid.
- **Next:** the bonus could want more: a span over the field you're working, or a run of
  them along a road.

### A14. The daily crop dusting job (done)
- **Why:** like the daily sale, one job a day the same for everyone gives the duster a
  reason to come back and a board to beat.
- **What's in:**
  - **Crop dusting's start screen** (off the hub): Today's job, Free jobs, Back to Kalona.
    It gives today's date and wind, what scores, your best today, and the day's ten best.
  - **Today's job** (`Flight.daily_job`): its field picked from the date, so it's the same
    field (and the same wind) for everyone that day. The gauges say "Today's job". Flying it
    is the same as a free job: reloads, crashes and all.
  - **Its pay goes on that day's board** (`duster-daily` on the server, as the daily sale's
    `barn-daily`): from the job card, under your leaderboard name. The first time, the card
    asks for the name (on a phone in the browser, the page's own box). Where it placed shows
    on the card ("2nd today!"). The pay goes into your farm's bank as any job's does. Free
    jobs follow it.
  - **The server** takes a day's pay between −$25,000 and $25,000, only while that day's on
    (as the daily sale's), and keeps the two games' boards apart.
  - **The records** keep your best daily job (its pay and day), how many you've flown, and
    your best today (on the start screen).
- **Next:** a look at the field from the start screen before you fly it (a small map), and
  the week's best daily job.

### A15. Cattle that scatter, and bird strikes (done)
- **Why:** the plan (§5) reuses the pastures' cattle and the blackbird flock: buzzing the
  cattle should scatter them, and a flock is something to fly round.
- **What's in:**
  - **In the plane, the herds and the flock follow it**, not the parked car: the herds along
    the road nearest the plane, and the flock put up 450 to 900 m ahead of it (again once
    it's 1,200 m off).
  - **Cattle spook** (`Livestock.scare`): a plane under 25 m (82 ft) up, within 45 m of a
    cow, sends it trotting straight away from the plane at 3.5 m/s for 6 s, or till it comes
    to the edge of its pasture. They never leave it. Taxiing past doesn't bother them. The
    gauges say "Spooked the cattle!"
  - **A complaint if you keep at it:** on a job, 12 head spooked (a cow spooked twice
    counts twice) and the neighbors complain: "The Brucklins' cattle got spooked", $250 on
    the job card.
  - **Bird strikes:** a bird of the flock within reach of the nose (the propeller and the
    windshield) is a bird strike: "Bird strike!", the engine coughs for 4 s at about a third
    of its power, sputtering (you hear it), and the windshield's cracked. That shows in the
    cockpit view, a smear and a star of cracks, until you're back on the strip. Not a crash,
    but low and slow it can become one.
- **Checked:** unit tests buzz a herd (only the ones close under it trot off, away from the
  plane, and stay in the pasture), follow the plane with the herds and the flock, strike a
  bird (the cough, the lost speed, the engine back), fly the plane into the flock and over a
  herd through `Flight`, the complaint and its fine, and the crack in the cockpit only. The
  QA walk's circuit and passes still fly clean, with the herds and the flock following the
  plane and back with the car after.
- **Next:** a grazing cow trots with its head down (its mesh isn't swapped for the standing
  one); a few birds scattering from the strike; the flock lifting off as the plane comes.

### A16. The plane in the wind (done)
- **Why:** the day's wind (A12) moves the spray but not the plane. Crabbing into a
  crosswind on the passes, and landing in one, is the skill of the job.
- **What's in:**
  - **It flies in the air, and the air moves** (`CropDuster.wind`, the day's): the lift, the
    drag, the propeller and the controls go by the airspeed, so the plane's carried along
    with the wind. Hands off across an 11 mph wind it drifts 50 m sideways in 10 s; to fly a
    line across it you crab, the nose turned into the wind (6° at 100 mph). Into a headwind
    it's off the ground in a shorter roll. On its wheels the tires hold it straight, and
    stopped at idle the brakes hold it, wind or no wind.
  - **The gauges show the airspeed**, and the engine's note and the wind noise go by it.
    The chase camera looks the way the plane's going, so a crab shows.
  - **The bot crabs:** it steers by the way it's going over the ground, so on the passes and
    on final it holds its line with the nose into the wind. Calm days fly as before.
- **Checked:** unit tests fly hands off across a wind (carried by it, the airspeed, the
  height and the heading as in a calm), a stopped plane in the wind (held), the bot down a
  line across it (never 3 m off, the nose crabbed by what the wind takes), a takeoff into a
  headwind (a shorter roll) and the whole circuit in a south-west wind (crabbed on final,
  landed and stopped on the strip). The QA walk flies the circuit, lands and flies its
  passes in its south-west 7 mph wind: the passes' lines held (never 1.4 m off), the nose
  crabbed 2.3° into the wind.
- **Next:** stronger wind higher up, gusts and turbulence near the trees; a sideways
  touchdown (not straightened out before the wheels touch) as a hard landing.

### A17. Time in the score (done)
- **Why:** the plan scores coverage, time and clean flying; the pay has no time in it, so
  the daily job's board doesn't reward a quick, clean job over a slow one.
- **What's in:**
  - **A par time for each job** (`WorkOrder.par`), from the field's size and how far it is
    from the strip: the passes up and down it a swath apart at 100 mph with a 30 s turn at
    each end, the loads it takes (a hopper sprays about 15 acres), each out and back with a
    takeoff and a landing, and the reloads between. The Kalona jobs' pars run about 11 to
    14 minutes.
  - **Up to $100 for the time:** all of it done in the par, less and less to nothing at
    twice the par, so a careful pilot still earns some. Only once the job's done.
  - **The gauges keep the time** against the par ("Time: 3:12 of 12:08"), and the job card
    has a line for it ("Done in 6:40, par 12:08", and its pay). Crop dusting's start screen
    says beating the par counts.
- **Checked:** unit tests work out the par (more for a field further out, nearly twice for
  twice the field, the real jobs out of the airpark in range), pay a quick job more than
  the same job done slowly (all in the par, half at half again over it, nothing past twice
  it, nothing till it's done), and show it on the gauges, the job card and the start
  screen, and that the job card with every line it can have still fits 720 high (it was
  781 px: the rows are a little smaller and closer now). The QA walk's job is done in 5:16
  against a par of 11:52: $100 for the time.
- **Next:** the par could know the wind (a crosswind's slower passes) and the board could
  show each job's time.

### A18. The farm pays for a bigger hopper (done)
- **Why:** money goes from the duster to the farm (A11); something should go the other way.
- **What's in:**
  - **The crop duster's kit** (`DusterKit`), sold in the hangar off Crop dusting's screen
    (A19; at first it was off the farm's bank screen): a bigger hopper ($6,000: 200 gallons,
    not 150, a third more to a load, so fewer trips back to reload) and a wider boom
    ($4,000: a 22 m swath, not 18, so about a fifth fewer passes).
  - **Bought once, out of the bank:** not on the loan, and not on a farm that's gone under.
    It comes off the year's crop dusting pay on the bank's card, goes in the farm's news,
    and the farm's saved. What's bought is kept in the records beside the duster's.
  - **Free jobs fly with it** (`CropDuster.fit`): the heavier full hopper, a longer spray,
    a longer reload, the wider swath wetting the field. The par stays the job's, so the kit
    beats it more easily.
  - **The daily job's flown with the stock plane**, so its board stays fair; Crop dusting's
    start screen says so when you've bought something.
  - The bank's screen with every fee and pay on it was over 720 high, so its blank row is a
    small gap now.
- **Checked:** unit tests buy each part off the bank's screen and its kit screen (not
  without the money in the bank, not on the loan, not twice), see it come out of the bank
  and the records keep it, the bank and kit screens fit 720 high with everything on them,
  the plane with it (a third more in the hopper, still spraying when the stock one's dry,
  the wider swath, back to stock with none), free jobs with it and today's job without,
  and a pass with the wider boom wetting more of the field. Screenshots of both screens
  checked.
- **Next:** the prices might want tuning once someone's played: a free job pays about
  $215 to $315, so the kit's a long payback. More parts (a faster plane, a GPS light bar
  for the passes) would go in `DusterKit.PARTS`.

### A19. The hangar: the crop duster's store (done)
- **Why:** the owner's plan for the store (`docs/DRONE_PLAN.md`): one place at the airpark
  that sells the plane's kit now and the drones later, from the plane up to a fleet.
- **What's in:**
  - **The hangar** (`HangarMenus`), a line on Crop dusting's start screen ("The hangar"),
    Esc or Done back to it on the same line. It opens on the first thing that isn't yours
    yet, and says what pays: "Paid from your farm: $12,000 in the bank · its line: $150,000
    left" (or that there's no farm yet, or the bank's taken it).
  - **The plane's kit moved here** from the farm's bank screen (A18), which is back to
    just the bank's card. Bought once with the money in the bank, as before.
  - **Its lines say what's yours:** "A bigger hopper for the crop duster: bought", and the
    Part 107 test (A20) or the certificate with the day you passed it.
  - `--menu=hangar` opens it (pictures).
- **Checked:** unit tests walk Crop dusting's screen into the hangar and out (Esc and Done,
  both back on the hangar's line, and Back to Kalona from there still to the hub), buy each
  part (not with no farm, not without the money, not twice), see it come out of the farm's
  bank and show on the bank's card, and the hangar fits 720 high. A screenshot checked.
- **Next:** the drones (A21) go on its list.

### A20. The Part 107 test (done)
- **Why:** a drone's pilot needs the FAA's remote pilot certificate (Part 107) before flying
  for pay, so the plan puts it ahead of the first drone, as the real thing does.
- **What's in:**
  - **The test** (`Part107`): 10 questions of 22, 7 right to pass (70%, as the real one's
    60 questions). The rules (400 ft, 100 mph, line of sight, 3 miles' visibility, the
    clouds, night lights, alcohol, accident reports, registration, recurrent training, not
    over people, giving way to manned aircraft), the airspace (Class G round Kalona needs
    nothing, Class D needs the tower), a METAR at Iowa City, density altitude, and what a
    spray drone needs besides (Part 137, the 55 lb exemption). Each answer says why.
  - **$175 a try** (the real fee) out of the farm's bank, and it can go on the farm's line
    (not past it). Leaving partway spends the fee. The real 14-day wait after a fail is
    skipped: try again straight away for another $175.
  - **Passing's kept in the records** with the day, and the hangar shows "Your remote pilot
    certificate (Part 107): passed December 11, 2026".
  - The BQA quiz (`Bqa`) takes another set of questions now, so the two share their code.
- **Checked:** unit tests check every question (three different answers and a why, none
  asked twice), that a test's the same off a seed, 7 right passes and 6 doesn't, and take
  it in the hangar: no farm, on the line, fail it (the why after each answer, and the
  retake), leave one partway, pass it (recorded, the line changes, the farm saved), not
  again once passed, and not over the line. The test's screen fits 720 high with the why.
- **Next:** the first drone (A21) needs the certificate.

### A21. The first drone, the DJI Agras T25 (done)
- **Why:** the owner's answers to the drone plan: real names, real prices financed, real
  time, and a drone you own works your own farm too.
- **What's in:**
  - **In the hangar** at its ready-to-fly price, $18,989 (the drone, spare batteries and a
    charger), on the farm's line, once you've passed Part 107 (A20). Bought once; kept in
    the records.
  - **Drone jobs**, a line on Crop dusting's start screen (it says the hangar sells one
    until you have it). A strip 70 m by 220 m (3.8 acres) of a corn or bean field the plane
    does badly: by a farmyard, along the creek, or along the road and its wires, out of the
    airpark. The strip starts where the crop does (past the grass along the road or a
    yard's lawn), with no tree or building in it.
  - **The truck** parked off the crop by the strip: the farm's pickup and a trailer with the
    nurse tank and its pump, a generator, the batteries charging, a table, the pilot's
    step stand (eyes over the corn) and the landing pad. Landed on the pad with the motors
    off, it gets a fresh battery in 15 s and the tank filled in 50 s from empty.
  - **How it flies** (`SprayDrone`), in real time: Mode 2 sticks (left: up and down, turn;
    right: forward, back and sideways; W A S D, Shift and Ctrl, Q and E on the keys). M+ holds
    it 3 m over the crop on its radar and brakes short of a tree, pole or building ahead;
    Manual holds a height on the barometer and doesn't brake (V or X). 7 m/s in M+, 10 in
    Manual. A 20 L tank sprays a 7 m swath at 2 gallons an acre (about 2.6 acres a tank),
    the swath across the way it's going whichever way the nose points; the battery lasts
    about 8 minutes full, longer as the tank empties, and low it says to come back, then
    lands where it is. Too much wind carries it.
  - **The views** (C or Y): from the truck (the pilot on the stand), the drone's camera, and
    behind it. The gauges are the controller's screen: a map of the strip with what's wet,
    the truck and the drone, the tank, the battery and the time it has left, the speed, the
    height, the mode and the spray; and the job's lines as the plane's.
  - **The pay** is the plane's work order's: $28 an acre, the product wasted, fines for
    drift onto the yard, the creek or a pasture, up to $100 for beating the par (the drone's
    own: the passes at 7 m/s, the turns, the trips from the truck). A crash costs $2,500 in
    parts, and a new drone's on the pad a few seconds later. Past 450 m from the pilot, the
    gauges say to keep it in sight.
  - The pause menu's Start over at the truck; Back to Kalona puts it all away.
  - `--drone` starts a drone job (`--drone-air` a few passes in, `--drone-view=<n>`, for
    pictures). `--qa-drone` walks a job end to end.
- **Checked:** unit tests for the flight model (hands off it hovers, the sticks, the height
  held over the crop, takeoff and landing, the tank and the battery, what it flies into),
  the jobs (each strip all crop with no tree in it and the truck off the crop beside it, the
  same job each time, the par), the job itself (by its truck, the radar reading the crop,
  the truck's battery and tank, paid on the pad once, a crash and back, out of sight, the
  next job, the swath flown sideways), and the hangar and Drone jobs lines. `--qa-drone`:
  the bot flies a whole job from the Drone jobs line (100% wet, back to the truck once,
  paid, in 8:15 against a par of 8:40), the next job, the views, a crash, the pause menu.
  Pictures from each view checked.
- **Found on the way:** Crop dusting's start screen ran past 720 high with a full board,
  the kit and your best (865); its ten best are in two columns now, and it fits.
- **Not yet:** touch controls for the drone (it's keys and a pad only), and the drone's own
  sound. A drone job pays about $180, so paying the T25 off takes about a hundred; whole
  fields come with the route modes and the bigger drone (the plan's steps 4 and 5).
- **Next (A22):** the drone on your own farm: spraying the pastures' weeds, seeding cover.

### A22. The drone on your own farm (done: all three pieces)
- **Why:** the owner: "If you have a drone, then you should be able to use it on the farm."
- **What a cattle farm round Kalona uses one for:** the thistles in its pastures (musk and
  Canada thistle), sprayed in the spring or the fall, mostly spot by spot; and frost
  seeding clover into a pasture in late winter (that's the drone's spreader, a part to buy).
- **The plan, in pieces:**
  1. **Weeds in the pastures** (the farm's model): a pasture's thistles spread through the
     growing season, faster where it's overgrazed and thin, and take their share of what it
     grows (the cattle graze round them). The pasture's line says how bad they are. Getting
     them sprayed: hire it done (a ground rig, by the acre), or, with a drone, do it
     yourself for just the product.
  2. **Spraying your own pasture with the drone:** a drone job at your farm (its lane on
     Highway 22, where the haul starts), the truck in the yard, the thistle patches marked
     on the controller's map: fly to each and spray it. Real time, so it's patches, not the
     whole 40 acres. What you got kills that share of them; the farm pays only the product.
  3. **Frost seeding clover**, hired or with the drone's spreader (the T25's spreading
     system: $999): better grass for two summers.
- **Piece 1 is in** (the thistles, and hiring them sprayed):
  - **The model** (Pasture): a pasture's thistles are a share of it the cattle graze round,
    so it grows that much less grass. A new farm's are 5%. They spread on each growing day,
    logistically, 0.8% a day on healthy grass and up to twice that overgrazed, to 60% at the
    worst: let be, about 19% after one summer, 41% after two, 55% after three.
  - **Spraying:** 2,4-D kills 90% of them as rosettes (April to the end of May, and from
    September till they stop growing) and 50% bolted and in flower (June to August); in the
    winter there's nothing to spray. What's left, and 1% at the least (the seed in the
    ground), comes back. Hired: $10.50 an acre, the median in Iowa State's 2026 custom rate
    survey for a self-propelled broadcast rig (its range is $6 to $20), and the product,
    2,4-D amine at 2 pints an acre, about $3.85 an acre (about $15 a gallon; county weed
    departments' 2024–25 prices run $9 to $23). So $574 a 40-acre pasture hired, and $154
    of product yourself.
  - **The spray timings** follow the extension advice (Nebraska's and Missouri's musk
    thistle pages: rosettes best, in flower worst); the 90% and 50% kills are round numbers
    from that advice, not one study's.
  - **The week's news:** past each tenth of a pasture, "The thistles are spreading in ...";
    past 30%, a notice from the county weed commissioner (Iowa Code chapter 317: Canada
    thistle and the other thistles are primary noxious weeds); and in September's first
    week, "rosettes again: the fall's a good time to spray them".
  - **Where it shows:** Move cattle's table has a Thistles column and a new line, "The
    pastures' thistles", opening the Pastures screen: each pasture's grass, how much of a
    healthy one's it grows, its thistles and when it was last sprayed, and a Hire ... sprayed
    line for each. (Not on the farm's week: one more line there leaves a full farm no room
    for its news.) The farm's screen says a pasture's thistles on its grass line past 10%.
    Your farmyard shows them in its pastures: rosettes in the spring and fall, purple heads
    in the summer, as many as there are.
  - **The farm bot** (the balance runs) has them sprayed as rosettes past 8%. Its pace over
    three years on three seeds barely moved: the median at week 156 is $99.8k against
    $103.9k before.
- **Piece 2 is in** (your drone over your own pasture):
  - **The pastures on the map:** the farm's two are real 40-acre pastures on Highway 22's
    map: the North pasture, a mile and a quarter north-east of the farm, and the Creek
    pasture, with the creek through it, half a mile south-east.
  - **The Pastures screen** has a How line (◀ ▶): hired, or your drone, patch by patch, just
    the 2,4-D. With a drone, a pasture's line reads "Fly your drone over the North pasture:
    about $25 of 2,4-D" (a sixth of it in thistles). Without one, it says the hangar sells one once you've passed
    Part 107. From any other route, Highway 22 loads first.
  - **The job:** the truck parked in the pasture 20 m in from the edge nearest the road, on
    level ground off the creek. The thistles are in patches, 6 to 22 m across and at least
    6 m apart, never on the creek's bank. There are as many patches as the pasture's share
    in thistles fills, each about 900 m², 2 to 24 of them. They're in the same spots every
    time, with more as the thistles spread, and none within 40 m of the truck. In 3D they're
    the thistles themselves: rosettes in the spring and fall, purple heads from June to
    August. The controller's map shows them as purple circles, and the field's tint marks
    only the patches. Spray off a patch is product wasted. Spray onto the creek still brings
    its fine. Your own grass is no neighbor's, and your own cattle make no complaints.
  - **What it costs and gets:** you pay the 2,4-D you sprayed ($3.85 an acre's worth), any
    crash's parts and any fine. There's no fee and no time bonus: it's your own work. The
    share of the patches wet kills that share of what the season kills: 90% of them as
    rosettes, 50% in flower. It's real time: the par is about 20 minutes at a tenth of the
    pasture in thistles, and half an hour at a sixth, so it pays to spray before they
    spread. Past a quarter of the pasture, the job only marks a quarter's worth of patches,
    and hiring is the way to do the rest.
  - **Back to the farm:** after the drone lands with the job done, or after the pause menu's
    Back to your farm, the Pastures screen comes back with what it got. For example, "Creek
    pasture, with your drone: 100% of the patches, for $4: about 3% of it was thistles,
    about 1% now."
  - `--pasture=<i>` puts your drone over pasture i in July (with `--drone-air` and
    `--drone-view`, for pictures).
- **Checked:** unit tests (the pastures on the map, each patch clear of the truck, the creek
  and trees, the order's targets, the bot's plan and the bot flying a job to done, the
  Pastures screen with and without a drone). `--qa-drone` now goes on to your farm. The bot
  sprays the Creek pasture from the Pastures screen (5 patches, $4 of 2,4-D, the thistles
  down to the seed in the ground), lands, and the farm's screen is back. Then it flies the
  North pasture and leaves from the pause menu with nothing sprayed or paid. The walk takes
  84 s. Pictures from each view were checked.
- **Piece 3, first half** (clover, frost seeded, hired):
  - **The model** (Pasture): red clover frost seeded from February 1 to about March 21.
    Iowa State puts frost seeding from mid-February into March, on the freeze and thaw.
    80% of what's seeded takes. It comes up in April and is a stand by July. It holds
    through the next summer, thins from that fall, and is gone by the summer after: red
    clover is short lived, and Michigan State's frost seeding bulletin says to frost seed it
    every other year. A full stand grows 35% more grass, about a ton of dry matter an acre
    a year on the farm's 5,500 lb. Michigan State's bulletin gives 1.5 to 2 tons on the
    run-down pastures it was measured on, so the game takes less on pasture that already
    grows well.
  - **2,4-D and clover:** red clover takes 2,4-D badly. A University of Kentucky team
    breeding a tolerant line calls its tolerance poor, and Arkansas's extension guide says
    2,4-D severely damages most clovers but white. So a broadcast spray kills 80% of the
    stand, and a spot spray kills only where it lands. That gives the drone's patch
    spraying a real edge on a seeded pasture.
  - **Prices:** 6 lb of seed an acre (Iowa State says 4 to 10) at $3.55 a lb (medium red
    clover, inoculated, from a seed company's 2025 price list) is $21.30 an acre. Hired,
    it's flown on for $13.60 an acre, the average in Iowa State's 2025 custom rate survey
    for aerial seeding a cover crop. So $1,396 for a 40-acre pasture.
  - **Where it shows:** at frost seeding time, the Pastures screen's lines frost seed instead
    of spray ("Hire North pasture frost seeded with clover: $1,396"). Its card has a Clover
    column ("none", "seeded, coming up", "a stand, 80%", "thinning"), and Growing counts the
    clover. Spraying a pasture with clover says it lost most of it. The week frost seeding
    starts, the news names the pastures with a thin stand or none. The help's Grass page
    says it too.
  - **The farm bot** frost seeds a pasture whose stand is under 30%. Its pace over three
    years on three seeds didn't move: a median of $99.5k at week 156, against $99.8k.
- **Piece 3, second half** (clover seeded with your own drone):
  - **The spreader:** the hangar sells the T25's spreading system for $999, on the farm's
    line, once you have the drone. That's its price at a US drone dealer: a 35 L hopper
    that holds 25 kg, and a spinner under it that throws the seed out a swath wide. It's
    the hangar's last line ("The T25's spreading system, a 35 L hopper and spinner, for
    seed: $999 on the farm's line").
  - **The job** (CloverJob): at frost seeding time, with the spreader, the Pastures
    screen's How has "your drone and its spreader: just the seed". A pasture's line flies
    it: "Fly your drone over North pasture with clover seed: about $852 of seed". The job is
    the whole pasture, from the truck parked in it, on a late winter day (a new look: the
    snow gone, the grass brown, a gray sky, frost in the ground). The drone carries 25 kg of
    seed in place of its 20 L tank, so it's heavier and its battery runs down sooner. A
    hopper does about 9 acres at 6 lb an acre. Seed falls fast and hardly drifts, and none
    of it is anyone's complaint.
  - **Real time:** all 37 acres take about 80 minutes: 56 passes a swath apart, and the
    trips back to the truck for a battery or the hopper. So it can be flown in pieces.
    Leave from the pause menu's Back to your farm and what's seeded is kept, its seed paid
    for. The next flight that winter starts with it seeded (dark on the map and the ground)
    and the gauges say so. The bot skips the passes that are done. Hiring the rest pays for
    just the rest.
  - **The screens:** back on the Pastures screen, for example "Creek pasture, with your
    drone: 49% of it seeded, for $396: 49% of it all told. Fly it again for the rest (it'll
    come up in April)." The line then shows "(49% of it seeded)", and once it's all done,
    "Creek pasture: all frost seeded this winter". The gauges say SEED and SPREAD, and how to
    fly it: "spread the seed 3 m over the ground, a swath (7 m) apart".
  - **2,4-D on clover, by the drone:** spot spraying a pasture's thistles now hurts its
    clover only where the spray landed. Before, the drone's spray was counted as none.
  - **Fixed on the way:** the drone's thistle jobs lost their own "what's round it" (your
    own pasture isn't a neighbor's) when the flight set up the field's. And a new flight
    started with the last flight's last tick of spray, a puff on the pad.
  - `--pasture-day=<date>` puts the `--pasture` picture on another day (2027-02-11 for
    seeding it).
- **Checked:** unit tests (the order, its par, cost and what's kept; the seeder drone; the
  bot seeding 2½ minutes of it and the next flight's plan; the hangar's line; the Pastures
  screen through a flight, hiring the rest and the save; the late winter look). `--qa-drone`
  goes on to February: the bot seeds 2 minutes of the North pasture (3%, $21 of seed), Back
  to your farm keeps it, and the next flight starts with it seeded and leaves with nothing
  more paid. The walk takes 104 s. Pictures of the seeding and the hangar were checked.
- **Next (A23):** the drone plan's step 4, route and A-B modes: whole fields planned and
  flown by the drone itself, with the pilot watching.
- **Not decided here:** nothing the owner needs to answer yet.

### A23. Route and A-B modes (done)
- **Why:** the drone plan's step 4. A real T25 flies most of a field by itself: the pilot
  plans it on the controller and watches. The owner's "real time" stays: it flies at the
  T25's own pace, and nothing's sped up.
- **How DJI's work** (the Agras manuals and DJI's own pages): Route plans the field on the
  controller's map and flies it all; A-B has the pilot hover at one end of a pass and mark
  A, fly to its other end and mark B, then flies passes parallel to that line, to the right
  of it unless told left, with the nose pointing from A to B the whole way. Either way, a
  touch of a stick stops it: it hovers, records a breakpoint, and is the pilot's to fly.
  Going on flies it back to the breakpoint and on. Obstacle bypass is off by default.
- **What's in:**
  - **The modes:** V or X goes round M+, Manual, Route and A-B; the controller's screen says
    which. Go is T or B: it starts it, and while it flies, stops it.
  - **Route:** the job's planned from its work order: the passes a swath apart along the
    field (or, on a pasture, the thistle patches), past what's already sprayed or seeded.
    The map shows the passes still to fly. Go flies it: up off the pad, along each pass, its
    nose along it, spraying (or spreading) on the pass and off between them.
  - **A-B:** hover at one end of a pass and go marks A; fly down the pass (spraying it, if
    you like) and hover at its other end, and go marks B (at least 10 m from A). It picks
    the side the field's on, flies the passes parallel to A-B a swath apart, nose from A to
    B, and ends when the next would miss the field. The map shows A, B, the line and the
    passes. Once it's flown, go marks a new A.
  - **The truck:** with the tank or hopper empty or the battery low, it flies itself back to
    the truck and lands. Once the truck's done, go sends it back to where it stopped and on.
  - **Stopping:** go, or any stick past a touch, stops it where it is: it hovers, and if it
    was on a pass, that's its breakpoint (an X on the map). It's then yours to fly as M+.
    Changing the mode, a crash or Start over stops it too, the breakpoint kept.
  - **The screen's lines:** "Flying the route: pass 3 of 12 (a stick or go stops it)", "back
    to the truck", "Stopped at its breakpoint: go (T or B) to fly back to it and on", and
    what each A-B press did ("A marked: fly down the pass ...") for a few seconds.
  - Route and A-B fly at M+'s 7 m/s with M+'s height held over the crop, and the radar
    brakes short of a tree or pole as in M+. The poles and wires aren't planned round: the
    job's strips have none in them.
  - `--drone-mode=Route` (with `--drone-air`) puts the drone partway through a job flying
    the route, for pictures.
- **Fixed on the way:** the pad's X (the mode, since A21) and now T are also the car's
  Recover, and pressing them in a drone sent it back to its pad. And the next drone job after a QA walk had no pilot on the
  sticks.
- **Checked:** unit tests (the modes going round, Route flying a job by itself to the truck
  and back on, a stick stopping it at its breakpoint and go flying back to it, A-B's marks
  and passes toward the field and its end). `--qa-drone` goes on to a Route leg: V twice to
  Route, go, 45 s of it flying by itself and spraying with no crash, then a stick stops it at
  its breakpoint. Pictures of a route flying checked.
- **Not yet:** touch controls and the drone's own sound, as before. A-B's left or right is
  the side the field's on; there's no key to swap it.
- **Next (A24):** the drone plan's step 5, the 40 L drone and the trailer: whole fields,
  three batteries to keep charged.

### A24. The 40 L drone, whole fields and the batteries (done)
- **Why:** the drone plan's step 5: the drone an operator buys to do whole fields.
- **The real thing:** the DJI Agras T50. Dealers' spec sheets give 39.9 kg without its
  battery and 52 kg with it; a 40 L tank (40 kg) and 92 kg at takeoff spraying; about 7
  minutes hovering on a battery at that weight and 18 empty; up to 10 m/s; two rotors on each
  of its four arms, one over the other (54-inch propellers), 2.8 m by 3.1 m unfolded; its
  spreading system's 75 L hopper takes 50 kg. Its DB1560 battery charges in 9 to 12 minutes on
  the C10000 fast charger. A US dealer's complete bundle (the drone, three batteries, the
  C10000, the RC Plus controller and the spreading system) is $28,693. Its swath is DJI's corn
  case's: 8.5 m at 10 ft.
- **What's in:**
  - **In the hangar** at $28,693 on the farm's line, with Part 107, beside the T25: "The DJI
    Agras T50, a 40 L drone for whole fields, its spreader too".
  - **The drone** (`SprayDrone.set_model`): the T50 flies by its own figures (its weight, its
    40 L tank doing 5.3 acres, its 8.5 m swath, its battery), and looks it: a body 30%
    bigger and eight rotors, two to an arm. The controller's screen says which drone it is.
  - **Whole fields by drone**, a new line on Crop dusting's screen (with no T50, it says the
    hangar sells one): a farmer's half of a field, about 18 acres ("Ammerdahl's west 20"),
    all crop with no tree in it, out to 2 miles from the airpark, the truck parked off the
    crop beside it. Nine such fields on Highway 22. (Crop dusting's six lines are a size
    smaller, so its screen with the day's ten best still fits.) The pay's the work order's, as a plane
    job's; the par's the drone's own, about 30 minutes in real time (about 34 acres an hour,
    the trips to the truck counted), so it's a job for Route mode (A23). A crash costs $3,800
    in parts (the T25's $2,500 scaled by their prices: an estimate).
  - **The truck's batteries:** three to a drone, the one in it and two on the charger, run
    off the trailer's generator. The charger fills one at a time, flat to full in 10 minutes
    (DJI's 9 to 12), the fullest first. Landed on the pad, the drone gets the fullest battery
    after 15 s, and while it waits there, a spare that's charged full; a crash or Start over
    keeps its battery's charge. The controller's screen shows the spares ("SPARES 100% 62%
    (charging)"), and with none charged, "At the truck: the batteries charging (the best's
    85%)". The T25's batteries work the same way (its kit's spares taken as two).
  - **The tank fills by its size:** the T25's 20 L in 50 s and the T50's 40 L in 100 s, the
    same 6 gallon-a-minute pump.
  - **Which drone flies what:** Drone jobs (the strips) go to the T25 if you have one, else
    the T50; Whole fields to the T50; your own pastures to the bigger one you have. The T50
    frost seeds with its own spreading system (no part to buy), 50 kg a load.
  - `--drone=field` puts the T50 at a whole field for pictures, and `--drone-model=t50` flies
    the strips with it.
- **Checked:** unit tests (the T50's weights, tank, swath, battery and spreader against the
  spec sheet, its eight rotors, back to a T25; the spares charging and swapping; the whole
  fields, each all crop and the truck beside it, the same job each time, its par; a whole
  field flown by its route to the truck, the battery swapped and the 40 L tank filling, and
  waiting for a charged battery; the hangar's line, Crop dusting's Whole fields line and its
  fit, which drone flies what; the pastures with the T50). `--qa-drone` goes on to a whole
  field: the T50 at the truck, flown by its route for 45 s. Pictures of the T50 flying and on
  its pad checked.
- **Found on the way:** with its 8.5 m swath at M+'s 7 m/s, the T50 comes back on its battery
  just before its tank's empty (DJI's corn case flies it at 22 mph). That fits the plan's "a
  battery a tank".
- **Not yet:** the US-made big drone (the plan's step 6), touch controls and the drone's own
  sound. Route flies at M+'s 7 m/s, not the 10 m/s a real route can.
- **Next (A25):** the drone plan's step 6, the US-made big drone (Hylio's AG-272 class).

### A25. The US-made big drone (done)
- **Why:** the drone plan's step 6: the store's US-made line, and the drone that does a whole
  field in two tanks.
- **The real thing:** the Hylio AG-272, built in Texas. Hylio's spec sheet: 53 kg without its
  batteries, flown on two 14S 42 Ah packs together (13.5 kg each); an 18 gal (68 L) tank and
  181 kg at most at takeoff; about 8 minutes on a full tank; up to 40 ft (12.2 m) of swath
  (Hylio's "up to 50 acres an hour" at 2 gallons an acre); 120 in (3.05 m) across with its
  arms out; eight rotors; TeeJet nozzles. Hylio's manual: a charger does a pair of batteries
  in about 30 minutes. A dealer's listing: $56,000 for the drone, $72,000 with its kit, and a
  listing for one had eight batteries (four pairs) and four 3000 W chargers with it.
- **What's in:**
  - **In the hangar** at $72,000 on the farm's line, with Part 107: "The Hylio AG-272, an 18
    gal drone built in Texas, for whole fields". The hangar's eight lines still fit.
  - **The drone** (`SprayDrone.MODELS`): it flies by its own figures: 148 kg with a full tank,
    9 acres a tank, a 12.2 m swath, 8 minutes a battery full (20 empty), the tank filled at the
    truck in 170 s (the same 6 gallons a minute). It looks it: eight arms round it with a rotor
    on each (not stacked, as the T50's), a body half again the T25's, its two batteries side
    by side, a nozzle under each rotor (blue tips) with the spray coming off all eight.
  - **Its kit on the truck:** four pairs (one flying, three on the truck) and four chargers,
    all three charging at once, a pair flat to full in 30 minutes. The DJI drones' stay as they
    were, one charger at a time. The controller's screen shows the three ("SPARES 100% 100%
    100%"; single spaces now, so three charging still fit).
  - **Whole fields go to it** if you have one: the same half fields, its par about 21 minutes
    against the T50's 31 (two tanks, two stops). A crash costs $9,500 in parts (the T25's
    $2,500 scaled by price, an estimate). Crop dusting's Whole fields line needs the T50 or
    the AG-272 now.
  - **Which drone flies what:** the strips the smallest you've got; whole fields the
    AG-272, else the T50; your pastures' thistles the biggest; frost seeding the T50 or the
    T25 with its spreader (the AG-272 has no spreader here).
  - `--drone-model=ag272` (with `--drone=field` for a whole field) is for pictures.
- **Checked:** unit tests (its weights, tank, swath and battery against Hylio's sheet; its
  eight rotors at 3.05 m, clear of each other, at one height; its kit's batteries charging
  three at once, the DJI ones still one; a whole field flown all the way by Route, 23:24
  against its 20:35 par with two stops at the truck; the hangar's line and its fit; buying it
  on the farm's line; which drone flies what; the thistles). Pictures of it flying, on its pad,
  and the hangar checked.
- **Not yet:** its own sprayer's look past the nozzles (Hylio's boom and color weren't in what
  I found: the body's dark gray as the DJI drones'), bigger fields for it (both halves of a 40),
  and selling more batteries or chargers. Route still flies it at M+'s 7 m/s (Hylio's up to 30
  mph).
- **Next (A26):** the drone plan's step 7, the swarm: the FAA's 44807 exemption, three drones
  on one field, and night jobs.

---

## B. Waiting for the owner

- **Play the farm game** for a few weeks of game time, then say whether it's fun, too slow, or
  too fiddly. The Windows zip is on pull request #20's latest checks.
- **Run the benchmark** on your weakest computer and phone, once on `v0.9.8` and once on the
  branch (`GRAPHICS_NEXT.md` A2).
- **Recordings (A7):** the network here can't reach a free sound library. Either allow
  `opengameart.org` (CC0 filter) or `freesound.org` with an API key in this environment's
  network settings, or drop public domain / CC0 recordings in the repository: a car engine
  idling and revving, tires on gravel, rain on a roof and on a road, cattle, a steel gate,
  and a crowd's murmur indoors. Then listen to the chant, the engine and the new ones.
- **Haul a load (A8)** from the farm's To the sale screen and say how it feels: the
  pickup and trailer's handling, backing up to a chute, the camera, and whether a careful
  drive is rewarded enough against the trucker.
- **Fly a crop dusting job (A10)** from the hub's Crop dusting line and say how it feels:
  the takeoff and landing, how the stick and the bank feel, flying the passes low and
  turning round at the ends, whether the wet tint and the drift make sense, and the pay.
  Then buy the kit in the hangar (A18, A19) and say whether it's worth its price, and take
  the Part 107 test (A20).
- **Fly a drone job (A21)** once you've bought the T25: how the sticks feel (Mode 2 on a
  pad, or the keys), M+ against Manual, the three views, the trips back to the truck, and
  whether a job's pay against the drone's price feels right. Then spray your own pastures'
  thistles with it (A22: the farm's Move cattle, The pastures' thistles, How: your drone) and
  say whether the patches are worth the time against hiring it done. In February, with the
  spreader ($999 in the hangar), frost seed a pasture's clover with it: it's real time, about
  80 minutes for a whole pasture, flown in pieces. Say if that's too long. Then try Route
  and A-B (A23: V or X for the mode, T or B to go and stop) and say whether watching it fly
  is fun, and whether stopping it with a stick and flying a corner by hand works. Then buy
  the T50 ($28,693, A24) and fly a whole field off Crop dusting's Whole fields line: it's
  about half an hour in real time. Say if that's too long for a job. The AG-272 ($72,000,
  A25) does the same field in about 20 minutes.
- **Decide on a way to try the Kalona games** without building them. For example, a preview
  page beside the web site, with the site itself staying the driving game.
- **Decide on the farm's pace** (the targets in A3).
- **Where to start on the drones:** decided (real names, real prices financed, real time,
  drones on your farm); the plan's steps 1 to 6 are built (A19 to A21, A23 to A25), and the drone
  on your own farm (A22): the pastures' thistles, sprayed by your drone, and clover frost
  seeded with its spreader. Say if you'd rather go somewhere else.
- **Say "merge"** for pull request #20 into `kalona`, and later `kalona` into `main`.

---

## Done
(Newest first.)
- **A25. The US-made big drone.** The Hylio AG-272 in the hangar at $72,000 with its kit,
  eight rotors and an 18 gal tank, flying whole fields in two tanks, its four pairs of
  batteries charging three at once on the truck.
- **A24. The 40 L drone, whole fields and the batteries.** The DJI Agras T50 in the hangar
  at a dealer's real price ($28,693), whole 18-acre fields for it off Crop dusting's screen,
  and the truck's three batteries charging, one at a time, on the trailer's generator.
- **A23. Route and A-B modes.** The drone flies a job by itself: Route from the plan on the
  controller's map, A-B from a pass you mark. It goes back to the truck for a refill and on
  to where it stopped; a stick or go stops it at a breakpoint.
- **A22. The drone on your own farm.** The pastures' thistles: they spread and take their
  share of the grass, sprayed hired or by your drone, patch by patch for just the 2,4-D.
  And red clover frost seeded in February and March, hired or with the drone's spreading
  system ($999), in real time and in pieces: more grass for two summers.
- **A21. The first drone, the DJI Agras T25.** Sold in the hangar at its real price on
  the farm's line, flown by hand in real time on small jobs by yards, the creek and the
  road, from a truck at the field's edge that swaps its battery and fills its tank.
- **A20. The Part 107 test.** The FAA's remote pilot test in the hangar: 10 questions, 7 to
  pass, $175 a try on the farm's line; passing's kept.
- **A19. The hangar.** The crop duster's store off Crop dusting's screen, paid from your
  farm: the plane's kit is sold there now, and the drones will be.
- **A18. The farm pays for a bigger hopper.** The farm's bank sells the crop duster a bigger
  hopper and a wider boom; free jobs fly with them, the daily job with the stock plane.
- **A17. Time in the score.** Each job has a par time from its field's size and distance,
  and beating it pays up to $100 more; the gauges keep the time.
- **A16. The plane in the wind.** The plane flies in the day's wind: it's carried along
  with it, crabs into it to fly a line across it, and the gauges show the airspeed.
- **A15. Cattle that scatter, and bird strikes.** A low pass spooks a herd into a trot away
  from the plane (and a complaint if you keep at it); a bird in the flock is a bird strike:
  the engine coughs and the windshield cracks.
- **A14. The daily crop dusting job.** One job a day, the same field and wind for everyone,
  with its own leaderboard; Crop dusting's start screen picks it or free jobs.
- **A13. Wires and tree crowns.** The power lines' wires and the trees' crowns are solid
  now, and flying under a span shows on the gauges and pays $50 on the job.
- **A12. The wind, and drift that matters.** The day's wind (the same for everyone), the
  windsock turning with it, and spray that drifts onto the creek, a farmyard or a pasture
  brings a complaint and a fine.
- **A11. One bank across the games.** The crop duster's pay goes into your farm's bank (or
  is held till you start a farm), and the farm spends it like any other money.
- **A10. The crop duster.** The plane and how it flies, the Kalona airpark's strip, and a
  field's spraying job: spray it low and even, reload at the strip, and get paid.
- **A8. The haul.** On sale day, drive your own cattle to the barn in the farm's pickup and
  stock trailer: from the farm's lane through town to the barn's chutes. A gentle ride
  saves the trucking and brings them in fresh; a rough one costs weight and quality.
- **A9. The sale barn built in town.** At 121 9th St, after the owner's photo:
  - the white block sale building with its name across the north side;
  - the pen barn and covered pens, with cattle;
  - two unloading chutes off the gravel yard, ready for the haul (A8).
- **A6. The graphics' cost, in software.** 10 to 22% slower than `v0.9.8` on Low and
  Medium, all of it the shaders' work per pixel; the clouds' shadows the most, then the
  ground's and the buildings' shaders. Low leaves the clouds' shadows out now.
- **A5. Split `menus.gd` by game.** The hub, settings and records stay in `Menus`; the
  driving game's screens, the farm's and the farm's cards have files of their own. Nothing
  changes on screen.
- **A3b. Sell your own hay.** On the Hay screen: none, what they won't eat by the next
  cutting, or all of it, at your floor. It goes through the 11 AM hay sale on the end.
- **A3. The farm's pace (mostly).** The cattle cycle now tops out two years on. A careful
  plan (bidding $100 a head under the notebook's top, even pens, sorted selling, cutting
  the hay) makes money on 8 seeds of 8 and passes $100,000 at about a year. The test pins
  a year's pace. Left: the daily sale's fill.
- **A4. The first weeks, guided.** A note from Arlen down the road each of the farm's first
  seven weeks, pinned beside the week; ten "How it works" pages off the farm's menu; a
  setting to turn the notes off. Tests walk the weeks and the pages, and check they fit 720p.
- **A1. Tests fail on script errors.** The runner hears errors through a Godot `Logger` and
  fails the test that was running. It also checks itself first, with one error on purpose
  (in the log as "this one's on purpose"), and fails the run if it didn't hear it. The full
  suite had no hidden errors: 439 passed.
