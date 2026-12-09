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

### A2. A balance harness for the farm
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

### A3. Tune the farm's pace
- **Targets** (a first guess, for the owner to change):
  - A sensible feeder plan makes money in most years (7 seeds in 10).
  - It passes the first goal ($100,000) in the farm's second year.
  - Doing nothing loses money slowly.
  - A bad plan can go broke, but the banker warns first.
- **Do:** run the harness and move what's least sure first: the costs, then growth, then
  prices. The prices are anchored to the real Kalona report, so they move last. Say what
  changed and why.
- **Done when:** the harness meets the targets, and its test pins them.

### A4. The first weeks, guided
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

### A5. Split `menus.gd` by game
- **Why:** one file of about 1,400 lines holds every screen of every game, and the crop
  duster would add more.
- **Do:** the hub's, the driving game's and the farm's menus go in their own files. `Menus`
  keeps the routing between them. Nothing changes on screen.
- **Done when:** the unit tests and `--qa-menus` on both routes pass.

### A6. What the graphics cost, measured as well as can be here
- **Why:** `GRAPHICS_NEXT.md` A2 needs a real device. Until then: the software renderer runs
  the shaders on the processor, so its frame time rises and falls with what they cost. That
  makes it a rough stand-in.
- **Do:** run `--benchmark` under the software renderer on `v0.9.8` and on the branch, at
  the same preset. Where the branch is slower, put each shader back in turn to find the cost.
- **Done when:** a table goes in `GRAPHICS_NEXT.md` A2. Anything that costs a lot and shows
  little is cut or made a setting.

### A7. Sound that's recorded, not made up
- **Why:** every sound in the game is made by code: the engine, the tires, rain, the sirens,
  the chant and the ringmen's "Yep!". The only music is the player's own MP3s, and the web
  version has none.
- **Do:** first find out whether free recordings (public domain or CC0) can be fetched from
  here: a car engine, tires on gravel, rain, cattle, a gate, the murmur of a crowd in the
  barn. If they can, bring them in beside the made-up sounds. If not, this item moves to the
  owner's list.
- **Done when:** the sounds that have recordings use them, each with its source and license
  noted, or the item's on the owner's list with what's needed.

### A8. The haul: drive your cattle to the barn
- **Why:** the driving game and the farm don't touch yet. This is the first thing that ties
  them together (in `COLLECTION_PLAN.md` under Later).
- **Do:** on sale day you can drive the pickup and stock trailer from the farm to the barn,
  through the town that's already built. Hard braking and fast corners stress the cattle and
  cost weight, and weight is money. Hiring the trucker stays the easy way.
- **Done when:** it can be played from the farm's screen and back, with tests and a QA walk.
  It needs A9.

### A9. The sale barn built in town
- **Why:** the haul needs somewhere to go, and the town has an empty lot where the barn is.
- **Do:** the barn's outside, the pens and the unloading chute at its real place.
- **Done when:** it's in the town bake, with pictures.

### A10. The crop duster
- **Do:** start with flying one field from the airpark (`COLLECTION_PLAN.md` §5).

### A11. One bank across the games
- **Do:** money earned in one game can be spent in another (`COLLECTION_PLAN.md`, Later).

---

## B. Waiting for the owner

- **Play the farm game** for a few weeks of game time, then say whether it's fun, too slow, or
  too fiddly. The Windows zip is on pull request #20's latest checks.
- **Run the benchmark** on your weakest computer and phone, once on `v0.9.8` and once on the
  branch (`GRAPHICS_NEXT.md` A2).
- **Listen** to the chant, the engine and any new recordings (A7).
- **Decide on a way to try the Kalona games** without building them. For example, a preview
  page beside the web site, with the site itself staying the driving game.
- **Decide on the farm's pace** (the targets in A3).
- **Say "merge"** for pull request #20 into `kalona`, and later `kalona` into `main`.

---

## Done
(Newest first.)
- **A1. Tests fail on script errors.** The runner hears errors through a Godot `Logger` and
  fails the test that was running. It also checks itself first, with one error on purpose
  (in the log as "this one's on purpose"), and fails the run if it didn't hear it. The full
  suite had no hidden errors: 439 passed.
