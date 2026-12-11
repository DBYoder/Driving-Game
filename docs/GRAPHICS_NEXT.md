# Graphics: the work list for the next session

Written at the end of iteration 21 (2026-12-01), to be handed to another model or person
and read cold. **Done since:** A1 (iteration 22), B1 and B2 (iteration 23), B3 (24), B4 (25), B5 (26), B6's silos (27), B7 (28), B8 (29); B9 and B11 looked at, nothing to fix (30); B13 partly (30); B10's sidewalks (31); B6's co-ops (32); B5's foundations (33); each item says so
where it stands. **`docs/GRAPHICS.md`** is the history (the plan, the loop, a log of every
iteration and why). This is what's left, in the order to do it, with enough to start each
item without asking. Where an item needs the owner to decide, it says so: ask, don't guess.

## 0. Read first

1. `CLAUDE.md`: the testing and update rules for this repo.
2. `docs/GRAPHICS.md`: skim the plan and the log. Each iteration says what was wrong, where
   the fix lives and how it was checked.
3. `.claude/skills/graphics-loop/SKILL.md`: the steps of one iteration.

What the game is: a Godot 4.6.3 (GL Compatibility) arcade driving game on real Iowa
highways: Highway 1 from Kalona to Iowa City, Highway 22 from Kalona to Wellman, and the
ways back. The buildings and trees are where the real ones are, read off the lidar by
`tools/bake_lidar.py` and committed as data in `game/data/routes/<id>/`. It has to run on
potato PCs and phones, so the owner's standing brief for the graphics is **better looking
without costing performance**.

## 1. Rules

The first group is the owner's (from `CLAUDE.md` and what they've said over the project).
The second is practice that has paid off here, not an instruction.

**The owner's:**

- **Work on the branch you're given, never push to `main`, never merge without the owner
  saying "merge".** After a merge, bring `main` back into the branch with a merge (not a
  rebase) and open the next draft PR from it. Never force-push or rewrite history.
- **Run the GDScript tests and `python -m pytest tools/tests server/tests` for every change.**
- **Full QA drives** (`--qa-drive` and the rest, in `README.md`) only when a change alters a
  route itself: a re-bake of the road or terrain, a moved start or finish, new junctions.
  For anything else the unit tests and a few targeted pictures are enough. CI runs its own.
- **Don't regenerate `docs/screenshots/`.** CI takes fresh ones.
- **Don't post to the production leaderboard** without the owner's approval.
- **Updates to the owner are short:** only when their input is needed or a task is done.
  No reasoning or play-by-play.
- Leave alone any stray `/bake1.log` and `/done1` files at the filesystem root.
- Commits and pull request descriptions end with the attribution lines your session gives.
  PRs are drafts. Keep them green. Update the PR's description as the branch grows.
- Don't put anything personal about the owner in a commit, a PR, or a request to an outside service.

**Practice that has paid off:**

- **A new test should fail on the old code.** Check it: put the old code back, run the test,
  see it fail, restore. Iteration 18's tests were all checked this way.
- **Say what was measured.** Several early iterations said "cost: none" for shader changes
  nobody had timed; the log says what each was, and item A2 is the debt.

## 2. How to work, in one page

**Tools** (`tools/gfx_loop.py`, with `GODOT=<path to Godot 4.6.3>` or `--godot=`; it renders in
software under `xvfb-run`):

```sh
# Look: the same pictures every run (about 5 minutes per route and condition)
python tools/gfx_loop.py capture it22-before --routes=highway1 --conditions=summer,night,storm,winter,harvest
# A quick before and after of just a few shots: 16 seconds
python tools/gfx_loop.py capture it22-after --like=it22-before --shots=mile-5,in-car --routes=highway1 --conditions=summer
python tools/gfx_loop.py compare it22-before it22-after     # build/gfx/<before>-vs-<after>/
python tools/gfx_loop.py audit                              # buildings that look wrong
```

- Pictures go to `build/gfx/`, which is gitignored: **a fresh checkout has none**, so the
  first step is always a capture. A shot's name is `tour-...` (the fixed tour of each route)
  or `pinned-...` (one per thing fixed before, framed on the nearest building); both lists
  are in `tools/gfx_shots.json`. **Pin what you fix**: add a shot for it.
- To photograph something specific, add a shot to `tools/gfx_shots.json`: a station and
  a view, or `"eye": [x, z], "eye_up": m, "look": [x, z], "look_up": m, "fov": n`, with
  `"hide_car": true` to take the car out of it.
- **`--time=<frames>`** with `--gallery`: after each picture, times that many frames of it held
  still and prints `gallery time <shot> <ms> a frame`. A steadier A/B for a shader than the
  benchmark's moving drive.
- A damaged car: run the game with `--damage=0.9`. Another weather: `--condition=storm`
  (`summer`, `harvest`, `night`, `storm`, `winter`).

**Tests:**

```sh
godot --headless --path game -s res://tests/run_tests.gd                    # everything: ~5 minutes
godot --headless --path game -s res://tests/run_tests.gd -- test_models test_routes   # just those files
python -m pytest tools/tests server/tests -q
```

**Things that will cost you time if you don't know them:**

- **The full test run stalls** (stops at `test_car_sounds`) if it runs at the same time as a
  capture on a small machine. Kill it and run it alone. CI runs the whole suite anyway, and
  is the judge: check it before saying something's done.
- **A new shader needs its `.uid` file committed.** Run `godot --headless --path game
  --import` and `git add` the `.gdshader.uid`.
- **GDScript:** a parameter can't share a name with a local further down the function (it's a
  parse error that makes every class using it fail to load, which reads as "Could not
  resolve class"). A `PackedInt32Array` stored in a Dictionary and appended to through
  `dict[key].append` is appended to a copy: use an `Array`. Compare float box sizes with a
  tolerance (a `0.03` box reads back as `0.0299999`). Free nodes a test creates.
- **Pictures are repeatable with `--still`** (`gfx_loop.py capture --still`): take the before and
  the after both still and `compare` counts the pixels the change touched. Without it the corn and
  the wind move with real time and two renders of the same code differ in 40–80% of their pixels
  by a little.
- **Shaders:** `fwidth()` (so `g_pixel()`) must not be called inside a non-uniform branch; take
  `px` once at the top and pass it down. Anything that's weighted by a mix factor that is
  exactly 0 over most of the ground should be inside `if (weight > 0.0)`. Per-vertex
  beats per-pixel for anything smooth against the terrain's 8 m grid.
- **The benchmark** (`godot --path game -- --benchmark --preset=low|medium|high`) was broken
  until iteration 21: it timed frames by the engine's `delta`, which the engine caps at 8
  physics ticks (133 ms), so anything slower than 7.5 fps read as exactly 7.5. It's on the wall
  clock now (about 2.2 fps, 430 ms a frame, at High on the cloud's software renderer). The same
  build varies by about 10% from run to run, so compare on the same machine, alternating A and B
  (`A B A B A B`), and only believe a difference that shows in every pair. The route position
  depends on how fast it runs, so a comparison is only roughly like for like.
  **A software renderer says little about a real GPU:** treat it as a smoke alarm.
- **Re-baking building data** (never edit `structures.json` by hand): `python
  tools/bake_lidar.py --tidy --route=highway1`, then `--yards --route=highway1`, and the same
  for `highway22`. That's offline. Re-reading the lidar itself downloads about 1.5 GB (item D1).
- **Performance budget** (the benchmark's draw calls and triangles a frame, averaged over its
  drive, measured at iterations 28 to 31): Low 251-259 and 134-139k, Medium 323-331 and 287-310k,
  High 461-490 and 505-522k. CI fails a change that takes Low over 290 or 160k, or High over 540 or
  600k (E3). A new `MeshInstance3D` or a new kind of scenery is a draw call:
  be sparing.

## 3. The list

Sizes: **S** an hour or less, **M** a few hours, **L** a day or more. Do **A** before anything
else, **B** in the order given unless a picture says otherwise, ask the owner about **C**, and
leave **D** until the owner has said yes to a big download.

### A. Verify first

**A1. Look at all five conditions.** *S.* **Done (iteration 22):** nothing worse; rain at the
lens fixed; bare winter trees added as B13.
- Harvest and winter were last captured at iteration 11, and storm and night at iteration 14
  (most iterations since only photographed summer). Many shader changes since then touch every
  condition (the terrain's field tone and drift, the
  ditch grass, the woods' floor, plowed roads, wet roads, signs, the siding).
- Do: a full capture of both routes in all five conditions, open every contact sheet
  (`build/gfx/<label>/sheet-*.png`) and the most changed shots, and look at them yourself.
- Done when: each sheet's been looked at, and anything that looks worse than it did is fixed
  or written down in `docs/GRAPHICS.md`. Pay attention to night (do the lines and signs
  shine; are the yards and towns too dark or too bright?) and winter (snow on the new ditch
  and the woods' floor; the plowed edge against the field).

**A2. Performance on a real device.** *M, and needs the owner.*
- Why: every iteration since 3 added a few shader instructions and called them cheap, and none
  of that was measured on a real GPU. The benchmark in the cloud is software rendering. The
  owner's brief is "no performance cost", so it matters.
- Do: ask the owner to run `godot --path game -- --benchmark --preset=low` (and medium) on their
  weakest machine or phone build, once on `v0.9.8` (commit `3bf8fb3`) and once on the branch,
  and send the two lines. If a number is worse, bisect by shader: the additions are
  `terrain.gdshader` (field tone and warmth, ditch grass, woods' floor, fence-row grass, drift
  per vertex), `road.gdshader` (wet, plow, reflective paint), `sun.gdshaderinc` (the
  retroreflective term in `light()`), `scenery.gdshader` (siding, contact shading, hip and
  gable vertex work, tree shaping), `corn_canopy.gdshader` (the top), `ground.gdshaderinc`
  (`g_asphalt`).
- Done when: Low and Medium have numbers on a real device, and any regression is fixed or
  reported to the owner with the cost.
- **Measured in software, meanwhile** (`docs/BACKLOG.md` A6, December 2026). Highway 1's
  27-shot tour, each shot held for 20 frames (`--gallery --time=20`), 1280x720, no traffic,
  deer or cops, under Mesa's llvmpipe (`--rendering-driver opengl3` in `xvfb-run`, 4 cores).
  `v0.9.8` got `--time` patched in for this; it has no `--still`, so neither run used it. The
  average of the 27 shots' frame times held to about 1% run to run, though single shots
  moved by up to 15 ms, so only the averages below mean anything:

  | preset, condition | v0.9.8 ms | branch ms | slower | draw calls | triangles (k) |
  |---|---|---|---|---|---|
  | Low, summer | 57.5 | 66.0 | 15% | 185 → 190 | 135 → 138 |
  | Low, night | 60.8 | 67.1 | 10% | 192 → 196 | 135 → 138 |
  | Low, storm | 58.2 | 65.3 | 12% | 186 → 190 | 136 → 139 |
  | Low, winter | 47.2 | 57.7 | 22% | 160 → 165 | 110 → 123 |
  | Medium, summer | 100.6 | 114.5 | 14% | 235 → 241 | 233 → 233 |
  | Medium, night | 76.3 | 92.2 | 21% | 192 → 196 | 160 → 162 |
  | Medium, storm | 98.6 | 111.1 | 13% | 232 → 237 | 237 → 237 |
  | Medium, winter | 87.4 | 99.2 | 14% | 211 → 218 | 218 → 235 |

  (Low's summer and night are the average of three runs of the branch: 65.8, 65.9, 66.3 and
  71.6, 67.3, 67.0 ms. Its other rows are one run each.)
- **Where it goes** (Low, summer, 66.0 ms on the branch): the draw calls and triangles barely
  moved, and putting every changed shader back as it was in `v0.9.8` brings it to 56.6 ms,
  so it's the shaders' work per pixel, not new things to draw. One shader at a time:

  | put back as in v0.9.8 | ms | saved |
  |---|---|---|
  | the clouds' shadows (the block in `sun.gdshaderinc`'s `light()`) | 61.3 | 4.7 |
  | `terrain.gdshader` | 63.6 | 2.4 |
  | `scenery.gdshader` | 63.8 | 2.2 |
  | `corn.gdshader` and `corn_canopy.gdshader` | 65.0 | 1.0 |
  | `sky.gdshader` | 65.5 | 0.5 |
  | `road.gdshader`, `street.gdshader`, `junction.gdshader` | 66.1 | 0 |
  | all of them | 56.6 | 9.4 |

  `sun.gdshaderinc` and `ground.gdshaderinc` can't be put back alone (the branch's other
  shaders need what they added), so the clouds were timed by taking their block out.
- **What software can't tell you:** llvmpipe runs both sides of a branch, so it charges for
  code that a frame doesn't use. Switching the clouds' shadows off at run time (their
  uniform to 0) saved nothing there (66.5 ms), though a GPU skips that branch. So the wet
  road, the snow and the night's reflective paint are charged here in every condition, and
  these numbers are the most the branch could cost, not what it costs on a card. A cheaper
  hash for the clouds' noise saved 0.4 ms and one octave of it 1.1 ms: too little to be worth
  a different look.
- **Done about it:** the clouds' shadows were the dearest single thing, and they're the kind
  of detail Low already leaves out (it has no sun shadows or fine ground detail either). So
  Low has none now (`Settings.cloud_shadows()`, `WorldBuilder.cloud_shadows()`), and on a
  GPU Low skips their code. Medium and High are as they were.
- **Still for the owner:** the run on a real device. If it shows a cost, these are the
  places to look, in this order.

### B. Things that look wrong or plain (seen in captures)

**B1. Semi trucks.** *M.* **Done (iteration 23),** with every vehicle's lamps put on its model.
The semi came to 2.8x its triangles (1,572), not 2x: still one draw call, 0.2% of a High frame.
- Seen in a lineup render of every traffic model (iteration 21's session): the cab is a small
  stack of boxes with a dark box on top that reads as a floating hat; the trailer is one plain
  white slab with a gap to the cab, nothing coupling them, no panel lines, rear doors, side
  skirt, landing gear or marker lights. Cars, pickups, the tractor and the combine are fine.
- Where: `game/scripts/traffic/traffic_models.gd` `_semi` (line ~152) and `_cabin` (~122);
  the lamps for night are `lamps()`.
- Do: a proper tractor unit (a hood or a cab-over, a sleeper, stacks, fuel tanks, mirrors,
  a windshield in the cab's face not a box on its roof, fifth wheel and frame so the trailer is
  coupled), and a trailer with a darker lower band, vertical ribs or panel lines (the shader
  can do that: see `siding_shade` in `scenery.gdshader` for how), rear doors, a bumper, mud
  flaps, reflectors. Keep it to the same one mesh and one draw call.
- Done when: a close shot of a semi from behind, from the side and from the front reads as
  a semi; the triangle count of the model is not more than about 2x; the tests that build traffic
  still pass (`test_buggies`, `test_polish`, `test_models`); a test checks the trailer and cab
  are joined (their boxes touch or overlap through the coupling).

**B2. Grain truck.** *S–M.* **Done (iteration 23).** Same cab as the semi (so it gets B1's), and a plain red box for its
bed. A real one has a hoist, a tailgate, sloped front, ribs, a tarp roll. `_grain_truck` (~202).

**B3. The deer.** *S to look, M to fix.* **Done (iteration 24).** I haven't looked at it up close. It's boxes
(`game/scripts/hazards/deer.gd` `_body_mesh`, `_make_animal`). The capture turns deer off
(`--no-deer`), so look at one in the game (`godot --path game -- --qa-deer --no-traffic` makes
a herd cross), or build a lineup scene, as I did for the traffic: a `Node3D` script that puts
each `TrafficModels.build(kind, rng)` mesh in a row under a light and a camera, saves a PNG
and quits, about 40 lines, run with `xvfb-run`. Judge it: antlers on bucks? legs and a tail? a white
rump? color by season (winter coat is grayer)? Fix what's weak.

**B4. Muddy creek banks.** *M.* **Done (iteration 25).**
- Why: it was left out of iteration 7. Where a creek meets the ground the grass runs right
  to the water. A real bank has a strip of bare, dark mud, and often a tangle of weeds.
- Where: the terrain mesh's `UV2.y` is free (`terrain_tiles.gd` `build_mesh` sets it to 0);
  `UV2.x` is the woods' share. The creeks are `places.json`'s `"streams"` polylines
  (`bake_lidar.py along_streams` already finds the ground within 25 m of them) and
  `Bridges.water_course` (`bridges.gd:86`) draws the water.
- Do: bake a byte per terrain vertex for how near the water is, like `woods.bin` is written
  (`bake_lidar.py woods_cover` / `write_yards`: copy the pattern, add a test like
  `test_the_woods_floor_is_where_the_crowns_are` and a Godot test like
  `test_no_crops_in_the_woods`), put it in `UV2.y`, and have `terrain.gdshader` draw a dark wet
  mud band under 3 m and a damp, darker green out to about 8. Mind the water's own edge: the
  water's drawn 0.3 m over the creek bed (`Bridges.WATER_ABOVE_BED`).
- Done when: the `tour-creek-bridge` shot shows banks; winter shows them frozen or snowy; the
  Python and Godot tests pass; a pinned shot is added.

**B5. Windows that stretch on long walls, and plain house fronts.** *L.* **Done (iteration 26)**,
the windows; the foundation line in iteration 33; a porch on more sides is still open.
- Why: the house model's windows are fixed fractions along the wall (`scenery_meshes.gd`
  `_house`, x at -0.34, -0.1, 0.12 and 0.34 of its length), so a 30 m house has 4 m-wide windows and a
  9 m one has narrow ones. Houses also lack a porch on most sides, and any foundation line.
  (The siding was iteration 10.)
- Do: draw windows in the shader by the meter, the way the siding is (see `siding_shade` and
  the `siding` varying: meters along and up the wall): a repeating pattern of windows every
  ~3 m along the wall, 1.0 x 1.3 m, dark glass with a lighter frame, skipped near the door
  and corners, lit at night the way `window` is now (vertex alpha 1/3 marks a window in the
  current mesh; you'd emit the emission from the pattern instead). Remove the window
  geometry from the house mesh (fewer triangles).
- Care: the night windows (`EMISSION` with `night`) and the one- and two-story fitting in
  `vertex()` (`story`, `TWO_STORY_M`) must keep working; run `test_models` and look at night.
- Done when: a 30 m house and a 9 m house both have evenly spaced, real-sized windows; the
  contact sheets at night still show lit windows.

**B6. Silos and the co-ops.** *M–L.* **Done (iterations 27 and 32);** the co-ops' catwalks and spouts
still open. Silos were round bins with
a cone roof like every bin (the iteration 13 corrugation is on all of them). A farm silo is a
tall, narrow concrete-stave tower (horizontal hoops every 0.5 m, a dome), and a co-op is a
group of tall steel bins with a leg (a tall box), catwalks and a headhouse
(`scenery_meshes.gd` `_bin`, the `"elevator"` case in `build`). `tools/buildings.py`
`tower_kind` already tells a silo (tall and narrow) from a bin and an elevator. Add a `silo`
kind (a model; add it to `Scenery.KINDS`, which is one more multimesh per block: watch the draw
calls) or, cheaper, pick the dome and the stave siding in the shader by the bin's proportions
(height over width above about 3 means a silo), no new kind.

**B7. Quonset huts.** *M.* **Done (iterations 28 and 34):** a model of their own since 34, so the other
sheds cost what they did. Round-roofed sheds. Pick some low machine sheds by rule (like
`Scenery.hipped` picks hips: kind, size, a hash of the position), draw the roof as a half
cylinder: in `scenery.gdshader`'s `vertex()` the roof's vertices are already moved by
`y = ...` per kind of roof (the steel-barn gable is a good example: it straightens the
gambrel); for a quonset, bend the gable roof's profile into an arc. Flag it on the instance's
eaves value (it uses +2/+4 for lean-tos, +8 hip, +16 plain gable: use +32). Pin it.

**B8. Tree crown shapes.** *S.* **Done (iteration 29).** Every broadleaf was the same
rounded crown; the shader varies width and height by a hash (`scenery.gdshader`, the leaves
branch of `vertex()`). Add a columnar shape for about 10% (narrow to 0.5 and tall to 1.3) and a
broad, flat-topped one for about 10%; they must still never be wider than the crown the bake
keeps clear of buildings (`tools/buildings.py` `tree_room`, `CROWN_SPREAD`: a crown is only
ever *narrowed*, never widened).

**B9. The horizon's own ground.** *S to look, M to fix.* **Looked at (iteration 30): no seam.** Past the detailed tiles the ground is
`horizon_terrain.gd`: 64 m between vertices, no shader detail. Iteration 19 varied the near
fields but left this alone. Look at the long views (`tour-mile-7-drone`, `tour-mile-9-long-view`)
for a visible seam where the detailed ground gives way to the coarse; if there is one, give the
coarse chunks the same tone and drift (it's one more `drift` read: `terrain.gdshader`'s vertex
function) or blend toward the haze sooner.

**B10. The towns.** *M.* **Sidewalks and curbs done (iteration 31), the side streets' lights
(iteration 34);** parked cars, mailboxes and driveways along town streets still open. I never looked at Kalona's or Iowa City's streets up close. Walk them:
add shots along the streets (`tour-kalona-cheese` and `tour-mormon-trek-finish` are the only
ones in town), and look for: street trees, sidewalks and curbs, front-yard fences, mailboxes,
parked cars, driveways, power poles in the wrong place, lamps at night (`night_lamps.gd`).
Write down what's plain and fix the worst.

**B11. The sky and clouds.** *S to look.* **Looked at (iterations 22, 30): nothing stood out.** Not looked at since iteration 3. Check the haze at
dusk, the cloud shapes in each condition, the sun, the stars, lightning in the storm
(`sky.gdshader`, `weather.gd`).

**B13. Bare winter trees.** *M.* **Done as far as it goes (iteration 30):** the outline thins to the
haze, the facets flatter; the owner turned down the see-through twigs (C5). Seen in iteration 22's winter capture: a winter tree is the
summer crown's shape in striped brown, solid, so up close every one is a big brown pod
(`pinned-house-flat-strip-63m`, `tour-creek-bridge` in winter). A real one is a see-through
tangle of twigs with the sky through it. Where: `scenery.gdshader`, the leaves branch (the
`bare` share comes from `Condition`). Options, cheapest first: thin the crown toward its edge
and break its outline with a twig pattern that darkens toward the trunk (no transparency); or
`discard` a twig-shaped pattern in winter only (alpha scissor: costs early depth rejection on the
crowns, so measure, and ask the owner if it shows). Keep the trunk and a few big limbs solid.

**B12. Wheels.** *S–M.* (Looked at in iteration 23's truck lineups: fine at the distances traffic is
seen. Left.) Traffic wheels are black blobs with a flat gray disc; the player's car
has hubcaps and looks fine (`car_model.gd` `_wheel_face`). Tractor and combine tires could have
lugs. Low priority.

### C. Ask the owner first

**C1. Signs and poles have no collision.** A car drives straight through a road sign, but not
through a mailbox (it smashes) or a utility pole (solid, like a tree). Signs stand past the
gravel shoulder, so it takes leaving the road. Options: leave it; solid posts; breakable like a
mailbox for points. It's a gameplay change.

**C2. Attached garages and L-shaped houses.** They'd need buildings that touch,
and the owner has said buildings should not touch (iteration 12 gave every pair at least 3-4 m).
Don't build it unless the owner says touching is fine for these.

**C3. Anti-aliasing on Medium.** FXAA does nothing in this renderer; the only
option is 2x MSAA, which has a real cost. Left for High. Ask before changing the presets.

**C5. Alpha-tested twigs on bare winter trees** (B13). **Declined by the owner: leave it.** Breaking a bare crown's outline needs `discard`,
which costs early depth rejection on whatever material has it, and overdraw on every bare crown in
winter. Trees could take a material of their own in winter (no more draw calls), so buildings keep
theirs. Iteration 30 did what's free; ask before doing this.

**C6. A Quonset model of its own** (B7, iteration 28). **Done (iteration 34), at the owner's word.** Quonsets cost 1.9% more triangles a frame on High
(nothing measurable on Low or Medium) because every near shed carries the arch's extra points. A model
of their own would make that zero, for one more draw call in the blocks that have one. Ask.

**C7. Street lights on the towns' side streets** (B10, iteration 31). **Done (iteration 34), at the owner's word.** Only the main streets have them,
so the rest of town is dark at night. Poles and cobra heads at the corners (from `streets.json`, like
`Landmarks._street_lights`), their pools in `NightLamps` (free: it's the ground's shader) and their halos
in the street lights' existing `Glow` batch; but the poles are a new mesh: a draw call or two in town.
Ask.

**C4. Anything that adds a draw call** to every frame (a new scenery kind, a second terrain
pass, a post-processing pass): the owner's brief is no cost, so ask.

### D. Heavy: needs the lidar point clouds

**D1. Read hip roofs, quonsets and roof profiles off the lidar** instead of picking them by a
hash. Today `Scenery.hipped` and `steel_barn` choose per building. The real roof is in the
point cloud: `tools/bake_lidar.py` `roof_shape` fits a plane or two and calls it gable, lean or
flat; add a hip (four planes meeting) and a round (a cylinder) fit, store `"roof": "hip"` or
`"round"` in `structures.json` (extend `buildings.py` to keep them through `reshape`), and have
`Scenery._roof` use the stored shape when there is one.
- Needs: the point clouds, about 1.5 GB from the public Entwine copy on AWS, cached in
  `tools/.cache/ept/` (gitignored), re-read with `python tools/bake_lidar.py --route=<id>`
  (it takes hours). **Check the owner is happy with the download, and that the network
  allows it,** before starting. Re-running the bake rewrites `structures.json`, `trees.bin`,
  `yard_dist.bin` and `woods.bin`: commit them together and run the audit.

### E. Tooling and housekeeping

**E1. Gallery picture determinism.** *M.* **Done, nearly:** `--still` (the game's and `gfx_loop.py
capture --still`) holds the corn's sway and the water's ripples (both move by the `world_clock`
shader global now, which `Main` advances, not `TIME`), drops falling rain and snow, lightning, gusts,
dust and smoke, snaps the camera to where it's going and picks the night's lamps from there. Two
renders of the same code: most shots identical or within a few pixels off by 1; the chase view at
mile 5 within 0.1% (the car's lamps at night). `compare` reports the pixels changed. Not done: golden
images committed for a test (megabytes, and they'd break with the software renderer's own version). A `--still` flag for `--gallery` that stops the wind
sway and fixes every random seed (corn, particles, clouds), so two renders of the same code are
identical. Then a test can compare a set of pictures against committed pictures (golden
images), and "did this change anything else?" becomes exact. Start in `main.gd` `_gallery`.

**E2. The plan in `docs/GRAPHICS.md` is a tangle.** *S.* **Done:** its top is Done and Open now, the
log untouched. It started as a numbered backlog, grew
a "from the review" list that repeats item numbers, and then an "after the list" log. Rewrite
the top of the file as two short lists, Done (with the iteration) and Open (this file), without
losing the log below it.

**E3. Draw-call and triangle budget in CI.** *M.* **Done:** `--budget-draw-calls=<n>
--budget-triangles=<k>` exits 1 over either. CI measures them with `--gallery` over fixed places on
Highway 1 (`tools/budget_shots.json`, by day, behind the car): Low 235 and 160k, High 390 and 440k,
against 207 and 139k, 345 and 384k measured (iteration 34; the same to a draw call run to run). It
first ran `--benchmark`, but that averages wherever the drive had got to, and on CI's runner at High
(2 s a frame) it never left the start line, Kalona's busiest spot: 626 draw calls against a budget of
540 with nothing changed. `--benchmark` still takes a budget, for a machine of your own. The headroom
is about 13% on draw calls and 15% on triangles: a new scenery kind is more than that.

**E4. Add the new pictures to `tools/gfx_shots.json`.** *S.* **Done:** pinned since: the trucks (a
shot's `"vehicles"` puts traffic in view, standing still), the deer (`"deer"`), the creek's banks, the
Quonsets, a steel barn, Kalona's streets; the ditch, the plowed road and the fields' drift are in the
tour (`mile-5-corn`, `gravel-crossroad`, `mile-7-drone`) in every condition. Not pinned: a smoking
car (a shot that damages the car would leave it damaged for the shots after; `--damage=0.9` shows it). Pin a shot for each of iterations
14–21 that doesn't have one: a ditch in summer and in winter, a plowed road, a steel barn, a
hip roof (`hip-roof-house`, exists), a smoking car, a field drift view.

## 4. One iteration, the short version

1. Pick the next item. Capture a "before" (`capture it<N>-before`).
2. Look at it yourself. Write down which shots show the problem. Pin them.
3. Fix it where it comes from: the bake and its data for anything about where things are, a
   model or a shader for how they look, `condition.gd` for per-condition values.
4. A quick before and after (`capture --like --shots`), look at it, tune.
5. Tests, and show that each new one fails on the old code.
6. Log it in `docs/GRAPHICS.md` (what was wrong, what changed, how it was shown, the cost
   *as measured*, the test), and the short notes in `README.md`, `PLAN.md` and `docs/PLAYING.txt`.
7. Commit, push, update the PR, and wait for CI. Don't say it's done before CI says so.
