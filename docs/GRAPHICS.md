# Graphics: the plan and the loop

How the game's look gets better, one fix at a time. **Done** and **open** say where it stands,
**the loop** is how each fix gets made and checked, and **the log** records what each iteration
changed, how it was shown and what it cost, as measured.

## Done

By what it's of, with the iteration in the log:
- **Buildings' shapes and spacing:** roofs that can't be real, fixed at the bake (1); room between
  the trees and the buildings (2) and between the buildings (12).
- **Roofs:** hip roofs on some houses (11), plain gables on the steel barns (15), Quonsets (28),
  of their own model (34), silos' domes (27).
- **Walls:** siding by the meter and the hog barns' curtains (10), corrugated bins (13), windows
  by the meter (26), concrete-stave and blue steel silos (27), contact shading (6).
- **Trees:** each its own color through the year, bare in winter, snow on the conifers (4);
  columnar and spreading forms (29); bare crowns thinning to the haze at their edges (30).
- **The ground:** snow on the lawns (3); the woods' floor (7); the corn from above (9); summer's
  greens (14); the ditch's grass (17); fields that differ, to the horizon (19); muddy creek banks (25).
- **Roads and towns:** asphalt up close (6), wet roads and paving (5, 6), plowed roads (16), curbs
  and sidewalks in town (31), the side streets' lights (34).
- **Water:** muddy, rippling, the sky in it (6).
- **Vehicles and animals:** glossy paint (3), round engine smoke (20), semis and grain trucks and
  every vehicle's lamps on it (23), the deer (24).
- **Light and weather:** color per condition, the moon and the towns' glow (3), paint and signs
  that shine in the headlights (5), rain on the windshield and the wipers (8), rain and snow unseen
  at the lens (22).
- **Things through each other:** signs, poles, fences and bales (18).
- **Cost:** the weather and the terrain's rare layers cost nothing where they don't show, and the
  benchmark times real frames (21).
- **Looked at, nothing to fix:** every condition again (22), the horizon's ground and the sky (30).

## Open

**`docs/GRAPHICS_NEXT.md`** is the work list, written to be handed to the next session: what to
verify (A2, a real device's frame rate), what still looks plain (houses' porches, the towns'
parked cars and mailboxes, wheels), the owner's calls (C1 to C4: what would cost
draw calls or change the game; C5 declined, C6 and C7 done) and what needs the lidar again (D1).

## The loop

One iteration fixes one problem, at its source, and proves it. The steps are in
`.claude/skills/graphics-loop/SKILL.md`, so any session can run one (`/graphics-loop`, or
`/loop /graphics-loop` to keep going). The tools:

- **`game --gallery=<shots.json>`** (`main.gd` `_gallery`): one launch takes a whole list
  of pictures from anywhere along a route, with the HUD off. A shot is either a station and
  a camera view, or an eye and a target, as `[x, z]` plus meters above the ground there.
- **`tools/gfx_loop.py audit`**: checks every baked building against how real ones are
  built (`tools/buildings.py` `problems()`). It lists the worst first, weighted by how near
  the road each one is.
- **`tools/gfx_loop.py capture <label>`**: the same pictures every run, in
  `build/gfx/<label>/` with a contact sheet per route and condition:
  - a tour of each route (`tools/gfx_shots.json`);
  - pinned shots of everything fixed so far, framed on the nearest building, so they keep
    being watched after a re-bake;
  - the audit's worst buildings now.
- **`tools/gfx_loop.py compare <before> <after>`**: the two side by side for every shot,
  the most changed first, in `build/gfx/<before>-vs-<after>/`.

The rules:
- Fix where the problem comes from (the bake's rules, a model, a shader), never by hand in
  the data.
- Pin what you fix.
- Check the tour for changes you didn't mean.
- Keep Low and phones working.
- Don't regenerate `docs/screenshots/`.

## The log

### Iteration 1 (2026-11-30): buildings shaped as real ones are built

**What was wrong.** The owner said "some of the structures can stray outside of a logical
structure shape, i.e. one massive flat side." The audit agreed: 1,010 of Highway 1's 4,937
buildings and 254 of Highway 22's 2,587.

| Problem | Highway 1 | Highway 22 |
|---|---|---|
| House or barn under one slope | 496 | 141 |
| One slope wider than 12 m | 316 | 64 |
| Strip left over from cutting roofs apart | 175 | 37 |
| "House" longer than 32 m | 60 | 13 |
| Silo, co-op bin or co-op leg read as a shed or barn | 17 | 13 |
| Ridge taller than any barn's | 6 | 0 |

A gable the lidar read in two halves is drawn with one wall standing up to the ridge and
one huge slope behind it. That's the "massive flat side" in the pinned shots
`barn-one-slope-mile-3` and `shed-one-slope-40m`. Other cases: a 75 m strip of "house"
(`house-strip-75m`), a 22 m red box for a silo (`silo-read-as-shed`), and the Wellman co-op's
bins, leg and headhouse as 25 to 31 m barns and a 27 m brick store (`co-op-*`).

**What changed.**
- `tools/buildings.py`, run at the start of the bake's `tidy()` and re-applied with
  `bake_lidar.py --tidy` on both routes:
  - two halves of a gable are made one again;
  - a house or barn under one slope, or any one-slope roof wider than 12 m, becomes a
    gable of the same pitch, unless it's built onto something taller;
  - strips narrower than 4.5 m and five times as long are left out;
  - a tower on a small footprint becomes a bin (square) or an elevator (not);
  - a 32 m+ "house" becomes a shed;
  - a ridge over 16 m (barn) or 13 m (shed) is lowered;
  - roofs steeper than 54 degrees are flattened.
- **Changes from the re-tidy:**
  - Trees moved: 221 on Highway 1, 73 on Highway 22, because higher eaves meet their
    crowns.
  - Stores: 239 on Highway 1, down from 250, and 103 on Highway 22, down from 108. The
    ones lost were 2 to 4 m wide strips, plus one 27 m headhouse, now an elevator.
  - Yard lights: 2,709 on Highway 1, down from 2,844, and 1,536 on Highway 22, down from
    1,580. That follows the houses that are now sheds, plus 11 yard lights an earlier
    driveway change had left without room.
- **Colors:** `Scenery.building_seed` picks a building's colors from where it stands, not
  its place in the list, so a reshaped bake doesn't repaint the farms around it. It
  repainted them once, here.
- **Gallery mode and the loop tools,** as above.

**Shown.**
- Captures: `build/gfx/it1-before` (the old buildings with the new colors) and
  `build/gfx/it1-after`, compared in `build/gfx/it1-before-vs-it1-after/`.
- Audit after: 0 and 0.
- Tests: `tools/tests/test_buildings.py`.

**Left for later** (in the plan): roof forms (2), walls that look built (3), and bins and
silos with cone roofs and domes (4). The co-op's elevators are still plain boxes.

### Iteration 2 (2026-11-30): room between the trees and the buildings

**What was wrong.** The owner: "there are still some collisions with the trees and housing
objects... often too close together... even if no collision is present, a logical amount of
space [should be] present between housing and trees."

The bake moved a tree out of a building only as far as its old rules asked:
- a trunk 0.6 m from a wall;
- a crown allowed a quarter of its radius over the roof.

It also judged the crown by the lidar's size, not the size the game draws it.

Measured against the drawn trees (the game's models: a broadleaf's crown from 38% of its
height, a conifer's from 10%, as wide as the lidar's crown but no wider than 0.625 × the
height):

| | Highway 1 | Highway 22 |
|---|---|---|
| Trees near a building | 10,046 | 4,606 |
| Crown into a building | 3,277 | 1,189 |
| Crown within 1 m | 958 | 357 |
| Trunk within 3 m of a wall | 2,282 | 1,007 |

The audit, which now counts trees crowding a building, flagged 2,322 buildings on
Highway 1 and 657 on Highway 22.

**What changed.**
- `tools/buildings.py` `tree_room`: a trunk at least 3 m (a yard's width) from every wall,
  and the crown a meter clear of the walls unless it's all at least 0.5 m over the ridge.
  A tall shade tree may still spread over a low shed's roof.
- `bake_lidar.tidy()`, re-applied to both routes, handles a tree that's too close:
  - moves it out from the building, 6 m at most;
  - or makes it smaller where it stood, crown and height together (at least 4 m tall with
    a 1.5 m crown);
  - or leaves it out.

  The same crown gap now keeps trees off the landmarks.

| | Highway 1 | Highway 22 |
|---|---|---|
| Trees moved | 4,629 | 1,837 |
| Trees made smaller | 68 | 20 |
| Trees left out | 131 (0.1%) | 73 |

- A tree is never moved onto a street or a parking lot: the first pass put one on a
  Kalona lot and one on a Wellman lot, and `test_models` caught both. Where the move
  would land there, the tree is made smaller where it stood, or left out.
- No trunk ends up on a driveway, before or after.
- Five yard lights on Highway 1 lost their spots to moved trees.

**Shown.**
- Captures: `build/gfx/it2-before` and `build/gfx/it2-after` (the same cameras), compared
  in `build/gfx/it2-before-vs-it2-after/`.
- Pinned shots: `trees-against-barn-*`, `trees-at-farmhouse-*`, `trees-at-house-kalona`.
- Audit after: 0 and 0.
- Tests: `test_trees_keep_a_yards_width_from_the_buildings`, and the tidy test checks the new
  rule.

**Left for later:** trees against each other. A moved tree can now crowd its neighbors in a
grove, which reads as one canopy and is fine for now.

### Iteration 3 (2026-11-30): snow on the lawns, color per condition, glossy paint, moonlight

**What was wrong** (the review):
- In winter the lawns around farms and in town stayed mint green.
- The storm's fields were sunny green under a black sky.
- The car paint was flat.
- Night was murky past the headlights, with no glow from the towns.

**What changed.**
- **Snow on the lawns** (`terrain.gdshader`): a lawn is the verge's color tinted greener,
  and a snowy verge tinted green is mint. The tint now goes with how colorful the verge is,
  so it's none at all under snow.
- **Color per condition** (`Condition.GRADES`, applied as the Environment's adjustments in
  `apply_condition`):

  | Condition | Saturation | Contrast | Brightness |
  |---|---|---|---|
  | Storm | 0.66 | 1.05 | 0.96 |
  | Night | 0.85 | 1.0 | 1.03 |
  | Winter | 0.88 | 1.03 | 1.0 |
  | Summer | 1.04 | 1.03 | 1.0 |
  | Harvest | 1.06 | 1.04 | 1.0 |

  An extra contrast at night (1.06) was tried and dropped: it crushed the dash to black.
- **Paint that catches the sky** (`car_model.gd`):
  - The player's paint: roughness 0.42 → 0.12, metallic 0.15 → 0.45, specular 0.7. It goes
    dull (0.65) as the car's beaten up.
  - Glass: roughness 0.2 → 0.06.
  - Traffic's cars and trucks: 0.3 and 0.2 (`TrafficModels.GLOSSY`).
- **Night:**
  - The moon: 0.12 → 0.28.
  - The towns' glow on the haze (`sky.gdshader` `town_glow`, aimed by `WorldBuilder`
    `aim_town_glow`): a sodium-orange glow low on the horizon toward each end of the route.
    Iowa City is brightest; it fades as you drive into a town.
  - It's aimed again only every 400 m, and only at night, since the sky's reflection is
    redrawn when it changes.

**Shown:** `build/gfx/it3-before` and `it3-after`, compared in
`it3-before-vs-it3-after/`. That's 112 shots of Highway 1 in summer, night, storm and
winter, the tour now including the in-car view, the hood over the corn, the car up close
and the creek under the Old Mans Creek bridge. The most changed are the storm's (the grade)
and the night's (the moon and the glow).

**Cost:** none. No draw calls, models or textures; the grade rides on the tonemap pass.

**Tests:** `test_each_condition_has_its_own_grade` and
`test_the_paint_catches_the_sky_till_its_scuffed`.

### Iteration 4 (2026-11-30): each tree its own, through the year

**What was wrong** (the review):
- Every broadleaf tree was the same round crown in the same color.
- At harvest every tree was the same orange.
- In winter the trees were brown mushrooms: a full, round canopy under a cap of snow.
- The conifers went brown with the rest and took the same snow.

**What changed** (all in `scenery.gdshader`; the crowns are shaped where they're drawn, so
the meshes and the bake are the same):
- **Each crown its own shape.** Hashed from where the tree stands: a little narrower or
  rounder, taller or shorter (0.88–1.2), with a lumpy outline. It's never wider than the
  crown the bake keeps the buildings clear of (`tools/buildings.py`).
- **Each tree its own green**, a few percent either way.
- **Fall colors** (`Condition.fall`, at harvest): about a fifth of the trees still green, a
  third yellow, a third the season's orange, and the rest red.
- **Bare in winter** (`Condition.bare`):
  - The broadleaf crowns are narrower (a vase of branches, not a canopy).
  - Their color is a gray-brown tangle of twigs, from two crossing sets of streaks. A single
    set read as ribs, like a pinecone.
  - Snow sits lightly on them.
- **Conifers stay green** with their needles and take the snow on their boughs. The scenery
  marks them in the instance's custom data (`_place_tree`).

**Shown:** `build/gfx/it4-before` (summer, harvest and winter) and `it4-after` (all five
conditions; the next pass's before), compared in `it4-before-vs-it4-after/`. The most
changed are the harvest's tree lines and the winter's.

**Cost:** none. A few more shader instructions on the trees; no draw calls or meshes.

**Test:** `test_the_trees_through_the_year`.

### Iteration 5 (2026-11-30): a wet road, and paint and signs that shine back at night

**What was wrong** (the review):
- In the storm the road was as dry as in summer under the rain.
- At night the lane lines past the headlights' pool were as dim as the asphalt, and the
  signs were dark. Real road paint has glass beads in it, and signs are sheeting: both
  send a headlight's light back toward it, so from the driver's seat they shine.

**What changed:**
- **A wet road** (`road.gdshader` `wet`, from `Condition.rain`):
  - The paved part is darker, in patches where the water lies. The gravel soaks it up, and
    ice stays ice.
  - At a glancing look the haze is mirrored in it, so the road ahead shines gray-white
    toward the horizon.
- **Retroreflection** (`sun.gdshaderinc`, for a shader that `#define`s RETROREFLECTIVE):
  - A headlight's light comes back toward it: up to 7 times as bright where you look along
    the beam. In the chase view the camera's just behind the lights.
  - It's for the road's lines (center and edge; not under ice) and for the signs' faces,
    which now have their own shader (`sign.gdshader`; `Roadside._material(color, true)`).
  - The sun and the moon don't do it: it's only for the lights that aren't directional.

**Shown:** `build/gfx/it4-after` and `it5-after`, compared in `it4-after-vs-it5-after/`.
The most changed are the storm's (the road) and the night's (the lines far up the beam).

**Cost:** none. A few instructions on the road; the signs' shader is as plain as their old
material.

**Test:** the sign faces are reflective and the posts aren't (`test_routes`,
`test_highway_22_starts_in_the_4_way_stop_pointed_west`).

### Iteration 6 (2026-11-30): asphalt up close, walls on the ground, water, all the paving wet

**What was wrong:**
- From the review:
  - Up close the asphalt was a checkerboard: its grain was hashed squares 11 cm across,
    which read as tiles at a low look.
  - The buildings floated: a wall was as light at the ground as up under the eaves.
  - The creeks were a flat gray strip.
- Seen in pass 5's storm: only the highway got wet. The town's streets, the 4-way stop's
  concrete and the parking lots stayed dry under the rain.

**What changed:**
- **The asphalt's grain** (`g_asphalt` in `ground.gdshaderinc`) is two layers of smooth
  noise, and so is the concrete's at the junction.
- **Contact shading** (`scenery.gdshader`), worked out per pixel:
  - The walls are darker at the foot, to 0.64 at the ground and full by 1.5 m. It's by the
    meter, so a barn and a shed get the same foot.
  - They're also a little darker just under the eaves.
  - A wall is one quad from the ground to the eaves, so the old vertex shade was a gradient
    up the whole wall, not a foot.
- **Water** (`water.gdshader`, on the creeks under the bridges):
  - Muddy, with two layers of ripples drifting their own ways.
  - Smooth enough to mirror the sky at a glancing look; looking down, you see the water's
    own color.
  - Frozen over in winter.
- **All the paving wet** in the rain:
  - One global, `ground_wet` (`Condition.rain`), and two helpers in `ground.gdshaderinc`:
    `g_soaked` (where the water lies) and `g_wet_shine` (the haze mirrored in it).
  - Used by the road (in place of pass 5's own uniform), the streets, the junction's
    concrete and the lots.

**Shown:** `build/gfx/it5-after` and `it6-after`, compared in `it5-after-vs-it6-after/`.

**Cost:** none. A few more instructions in shaders that were already drawing; the water's
is one small mesh per bridge.

**Test:** the water's shader and its freezing (`test_bridges`, `test_the_bridge_is_built`).

### Iteration 7 (2026-11-30): the woods' floor, and no corn in the woods

**What was wrong** (the review):
- Under a woodlot or along a wooded creek, the ground was whatever field the grid put
  there: soybean rows, stubble, hay swaths or a mown lawn.
- The 3D corn grew right in among the trees.

**What changed:**
- **The woods, baked** (`tools/bake_lidar.py` `woods_cover`, written as `woods.bin` with
  the yards by `--yards`):
  - For each terrain vertex, the share of the ground around it (24 m across) that's under
    the trees' crowns, as the game draws them.
  - A lone tree in a field is a little shade (about 0.15); a woodlot is most of it (0.8 and
    up).
  - Highway 1 has 72,004 vertices mostly under trees, and Highway 22 has 59,814.
- **The woods' floor** (`terrain.gdshader`, from the mesh's UV2, which was unused):
  - It's drawn from a sixth under the crowns, and fully from a third. It's shaded: last
    year's leaves, with the odd patch of grass, and snow a little shaded in winter.
  - A yard's lawn is still drawn over it (it's mown, trees or not).
  - The creeks' banks were all lawn. Now they're lawn only where they're open, and the
    woods' floor where they're wooded.
- **No corn in the woods:** `CornField.clearance` stops the corn (its clumps, its canopy and
  its walls) where a third of the ground is under the trees (`WOODS_EDGE`). The hay bales
  stay out too.

**Item 13** (shading baked into the models): there was nothing left to bake.
- The trees' crowns already shade themselves in their vertex colors: lighter on top,
  darker underneath (`SceneryMeshes._crown`, `_blob`).
- A building's wall is one quad from the ground to the eaves, so a vertex color can only
  be a gradient up the whole wall. The contact shading pass 6 added is per pixel instead.

**Shown:** `build/gfx/it6-after` and `it7-after`, compared in `it6-after-vs-it7-after/`.
The creek under the Old Mans Creek bridge shows it best.

**Cost:**
- Drawing: none. The terrain already had a UV2 to fill, and its shader does a few more
  instructions.
- Data: `woods.bin` is a byte per terrain vertex (1.3 MB for Highway 1, 0.7 MB for
  Highway 22), loaded with the terrain.

**Tests:**
- `test_the_woods_floor_is_where_the_crowns_are` (the bake).
- `test_no_crops_in_the_woods`: a vertex deep in a woods has no corn and is drawn as the
  woods' floor.

**Left for later:** muddy creek banks. They need the distance to the water, which only the
bridges' creek courses know.

### Iteration 8 (2026-11-30): rain on the windshield, and the wipers

**What was wrong:** in the storm the in-car view had the world's rain streaks but a dry,
clear windshield and no wipers.

**What changed** (`windshield_rain.gdshader`, on the Cockpit's `_windshield`):
- **Where it's drawn:** on the windshield's own glass (the car model's glass facing
  forward, ahead of the roof), 1.2 cm inside it. It's only drawn in the rain
  (`Cockpit.rain`, set from `Condition.rain`).
- **The drops:**
  - At most one drop to each 2.8 cm square of glass, 2–5 mm across, three in four squares
    in a downpour.
  - Each is a little lens: the sky upside down in it (bright at the bottom, dark at the
    top) and a darker rim.
- **The wipers:**
  - Two blades in tandem, sweeping up and back over 1.5 s, easing at the ends.
  - Each is pivoted at the bottom edge, sized to the car's windshield.
  - Where a blade has passed, the drops are gone, and they bead back over the next 3 s, each
    in its own time. The top corners they don't reach stay beaded.
  - The blades are drawn in the same shader: one mesh in all.

**Shown:** `build/gfx/it7-after` and `it8-after` (the storm), compared in
`it7-after-vs-it8-after/`. Only the in-car view changes.

**Cost:**
- In the in-car view in the storm only: one more draw call and a short shader on the
  windshield's pixels.
- Anywhere else: nothing; the mesh is hidden.

**Test:** `test_rain_on_the_windshield`. For each car:
- the glass is there, all the way across, and only the windshield;
- nothing's drawn when it's dry;
- the wipers run in the rain.

### Iteration 9 (2026-11-30): the corn's top from above

**What was wrong:** seen from up high (the farmyard and drone shots, and any time the road
crests a rise over a field), the top of the corn was a checkerboard.
- Near, it was 0.8 m squares, each all leaf or all tassel.
- Further out, it was 5 m squares a quarter lighter or darker.
- Both were hashed with `sin()`, which goes coarse far from the origin.

**What changed** (`corn_canopy.gdshader`, the top):
- **The rows:** 76 cm apart, running each field's own way, as the terrain has them.
- **The leaves:** two layers of smooth noise over the rows.
- **The tassels:** fine tan flecks where a third layer of noise peaks, mostly on the rows.
- **Fading out:** each fades to its average as it gets too small to see (rows by 0.35 m a
  pixel, leaves by 0.6 m), so the top doesn't shimmer.
- **Patches:** 7 m smooth noise instead of squares, and an integer hash all through.
- **From afar:** the same color as before, a little less tassel.

**Shown:** `build/gfx/it8-after` (the storm) and `it7-after` before, and `it9-after`
(summer, harvest, night and the storm; winter has no corn). The farmhouse at mile 4 shows
it best.

**Cost:** none. A few more instructions on the corn's top, a mesh that was drawn anyway.

### Iteration 10 (2026-11-30): walls that look built

**What was wrong:** the owner's first complaint was buildings with "one massive flat side".
Their shapes were fixed in iteration 1, but every wall was still one flat color, and a
hog barn's 90 m long side was a blank band.

**What changed** (plan item 3, in the shader: no new meshes):
- **Each kind's siding.** `SceneryMeshes.SIDING` marks a wall's kind in its UV2, which the
  walls didn't use. `siding_shade` in `scenery.gdshader` draws it, by the meter:
  - a house's lap boards: a shadow line under each 20 cm board;
  - a barn's vertical boards and battens, every 40 cm;
  - a steel shed's ribs, every 23 cm, each with a light and a dark edge;
  - a store's brick courses, the bricks staggered.

  Each fades out as it gets too fine to see, so a far-off wall is its plain color, not a
  shimmer. Bins and the co-ops' elevators have none.
- **Hog barns.** A long (over 36 m), low (ridge under 6.6 m), gable-roofed steel shed
  9–22 m wide is a confinement barn:
  - Its long walls get curtain sides: a band of pale tarp from a meter up to under the
    eaves, sagging a little between posts every 3 m.
  - It's picked by its shape, not its eaves, because the lidar reads eaves high.
  - Highway 1 has 25 of them and Highway 22 has 24.
- **Gable ends:** they no longer get the shade under the eaves (pass 6). They're up under
  the roof, with no eaves over them.
- **A new tour shot,** `hog-barn-side`: the 95 m hog barn at mile 4, from its side. A
  pinned shot frames a building from its own angle, and these two came out end-on
  (and one of them a machine shed).

**Shown:** `build/gfx/it10-after`, all five conditions. Compared with `it9-after` for
summer, harvest, night and the storm, and with `it7-after` for winter.

**Cost:** none. A few instructions on the walls.

**Test:** `test_each_kind_has_its_siding`.

### Iteration 11 (2026-11-30): hip roofs on some houses

**What was wrong:** every house had a gable roof. In Iowa a ranch house often has a hip
roof, and so does a foursquare (the square two-story farmhouse).

**What changed** (plan item 2):
- **Which houses** (`Scenery.hipped`):
  - 40% of one-story houses, 12% of two-story ones, and 30% more of either if it's near
    square.
  - Picked per house from where it stands: 837 of Highway 1's 2,189 gable-roofed houses.
  - Reading hips off the lidar would need the point clouds again; the plan allows a pick
    "by kind, size and how near town" until then.
- **The flag:** a hip roof is +8 on the instance's eaves value (the custom data's alpha,
  which already carries +2 or +4 for a lean-to).
- **How it's drawn** (`scenery.gdshader`): from the gable model, with no new meshes.
  - The model marks its gable ends (`SceneryMeshes.GABLE_END` in their UV2).
  - On a hip roof the gable ends come down to the eaves and out over the end walls, as far
    as the sides' eaves are. Their apex comes in to where the ridge now ends: half the
    house's width in from each end, the same pitch all round, or a pyramid on a square
    house.
  - Those ends are colored and lit as roofing at their own pitch.
  - The barge boards and the attic windows in the gables go.
  - The shader and the model share the house's overhangs (`HOUSE_EAVES`, `HOUSE_ENDS`;
    a test checks they agree).
- **A new tour shot:** `hip-roof-house`.

**Shown:** `build/gfx/it10-after` and `it11-after`, compared in
`it10-after-vs-it11-after/`.

**Cost:** none. The same meshes, and a few more instructions on the houses' vertices.

**Test:** `test_some_houses_have_hip_roofs`:
- a fair share of the houses have them, and no barns or sheds;
- a hip roof keeps its own eaves;
- the gable ends are marked;
- the shader's overhangs are the model's.

### Iteration 12 (2026-12-01): room between the buildings

**What was wrong** (the owner: "there are some buildings that collide as well. Buildings
should not touch, and should also have logical separation as some are grouped closer
together than buildings normally are"):
- **How it happens:** the lidar's roof patches are cut into rectangles. A house with its
  garage, a barn with its sheds, or a row of hog barns comes out as boxes jammed
  together, each with its own roof and color.
- **The fit:** the rectangles fit loosely, so neighbors overlap a little or stand a meter
  apart where the real ones have a yard between them.
- **The audit:** it now counts these (`buildings.building_crowding`). Highway 1 had 1,122
  buildings crowded:
  - 53 into another;
  - 617 touching another;
  - 452 closer than buildings are built.

**The rule** (`tools/buildings.py` `building_gap`):

| Between | Gap |
|---|---|
| Farm buildings | 4 m between their walls (room to drive a tractor between) |
| A house and anything | 3 m (a town's side yards, a farmhouse and its garage) |
| A bin and a shed or a barn | 2 m |
| Two bins | 1 m |
| A co-op's bins and its elevator | 0.5 m |

Built to touch, and still never overlapping:
- a lean-to's high side against the wall it's built onto (`built_onto`);
- a town's shops, which share their side walls.

**The fix** (the bake's `tidy()`, re-applied to both routes with `--tidy`):
- Biggest first: the big buildings stay where the lidar has them.
- A smaller one crowding a bigger one is cut back from it: its near wall comes in until
  they're far enough apart, and its far walls stay where the lidar has them. That's only
  if each side keeps 3 m and the building keeps 60% of its footprint, and it doesn't
  leave a strip or a tower.
- Otherwise it's moved straight out from the bigger one, 6 m at most. It's not moved onto
  a street, a lot or a landmark, nor nearer the road, and a lean-to stays built onto its
  wall.
- Otherwise a big one (100 m² and up) is cut back further, to 35% of its footprint.
- Otherwise it's left out.
- Tidying twice changes nothing.

| Route | Cut back | Moved apart | Left out |
|---|---|---|---|
| Highway 1 (of 4,727) | 531 | 463 | 118 (mostly sheds and garages of 25–100 m²) |
| Highway 22 (of 2,519) | 222 | 203 | 53 |

The trees are tidied after, around the new footprints.

**Shown:** `build/gfx/it12-before` and `it12-after` (summer), compared in
`it12-before-vs-it12-after/`. There are six new pinned shots of the worst ones: barns
into each other at mile 1, houses into each other in Iowa City, a house into a shed at
mile 12, sheds too close in Kalona, a garage against a house at mile 3, and sheds against
a house in Iowa City.

**Cost:** none. The same buildings, a few fewer.

**Tests:**
- `test_buildings_are_built_apart`;
- `test_a_building_too_close_is_cut_back_or_moved`;
- `test_buildings_are_given_room_in_the_bake`: a farmstead with a garage against the
  house, a shed run into the barn and a lean-to on it. All are kept, none crowded, the
  lean-to still on its barn, and tidying again changes nothing.

### Iteration 13 (2026-12-01): grain bins of corrugated steel

**What was wrong:** a bin was a smooth white cylinder, banded only by its model's facets.

**What changed** (plan item 4, in `siding_shade`, as pass 10's siding):
- Bins have siding too (`SceneryMeshes.SIDING.bin`): corrugated steel.
- A darker seam between each ring of sheets, every 0.82 m, fading out by 0.12 m a pixel.
- The ripples of the corrugation, every 6.8 cm, close up.
- Not on the cone roof: a bin's siding is only where its faces stand up.

**Shown:** the bin beside the hog barn (`tour-hog-barn-side`): rings of sheets where it was
smooth.

**Cost:** none.

**Test:** `test_each_kind_has_its_siding` (now with bins).

### Iteration 14 (2026-12-01): a July afternoon's greens

**What was wrong:** the summer fields were a pale yellow-lime. The corn and the soybeans
were nearly the same green, the grass along the road and in the yards was almost straw,
and the corn far off (drawn on the ground past the 3D corn) was much lighter than the 3D
corn's own top. A field changed color where the clumps ended.

**What changed** (`Condition`'s summer colors, which the storm and night use too):

| | Was | Now |
|---|---|---|
| Corn from afar | 0.32, 0.43, 0.18 | 0.21, 0.35, 0.12: as dark as the corn's own top |
| Soybeans | 0.34, 0.50, 0.17 | 0.26, 0.43, 0.13 |
| Pasture | 0.42, 0.50, 0.24 | 0.33, 0.46, 0.18 |
| Grass (verge, yards, fence rows) | 0.47, 0.57, 0.29 | 0.36, 0.50, 0.20 |
| The road's grass | 0.40, 0.48, 0.24 | 0.34, 0.45, 0.19 |

The corn's top from afar (`corn_canopy.gdshader`) has a little less tassel in it (0.2 to
0.12 of the tassels' color).

A first try, about half as far, hardly showed: the summer's bright sun and sky light the
fields up. The lawns, the woods' floor and the fence rows follow the grass's color.

**Shown:** `build/gfx/it12-after` and `it14-after` (summer), compared in
`it12-after-vs-it14-after/`. The yards and the verges are where it shows most.

**Cost:** none. Only colors.

**Test:** `test_the_summer_fields_are_deep_green`:
- corn darker than beans, and beans than the grass;
- all green, not lime or straw.

### Iteration 15 (2026-12-01): steel barns under plain gables

**What was wrong:** every barn had the old red barn's gambrel, even the white and gray
ones. Those are machine-built steel barns, which have plain gable roofs (plan item 2).

**What changed:**
- **Which barns** (`Scenery.steel_barn`): a barn painted white or gray is steel. That's
  two of the five barn colors: 87 of Highway 1's gable-roofed barns.
- **The flag:** +16 on the instance's eaves value (beside a house's hip roof, +8).
- **How it's drawn** (`scenery.gdshader`): the gambrel is straightened to a gable.
  - Every vertex on the roof (the roof, its trim, the gable ends, the hay door and the
    cupola) moves by how far the gable's line is from the gambrel's at that point. The
    shader has the knee (0.37 across, 1.6 up) from `SceneryMeshes.GAMBREL`, and a test
    checks they agree.
  - The roof is lit at the gable's pitch.

**Shown:** `build/gfx/it15-steel-barns/`: two steel barns up close, one white and one
gray with a red roof, under plain gables with the cupola on the ridge. The red barns keep
their gambrels.

**Cost:** none. The same mesh, and a few instructions on the barns' vertices.

**Test:** `test_steel_barns_have_plain_gables`: the steel barns' and only theirs, some
of the barns, each keeping its own eaves; and the shader's knee is the model's.

### Iteration 16 (2026-12-01): plowed roads in winter

**What was wrong:** in winter the road ran through snowy fields as clean as in July. It
had crisp black edges, bare gravel shoulders and bright edge lines, and the same went for
the town's streets.

**What changed** (one global, `ground_snow`, from `Condition.snow`, and `g_plowed` in
`ground.gdshaderinc`):
- **The shoulders:** snow plowed off the lanes in a ridge, from just past the edge line
  out over the gravel.
- **The lane edges:** wisps of snow drifted back over them, more where it drifts. The
  wisps come in long streaks along the road, and the edge line shows through between
  them.
- **The lanes:** salted pale, but for the wheel tracks, which stay dark.
- **The streets in town:** plowed to the curbs.
- **At night:** a line under the snow doesn't shine back in the headlights.

**Shown:** `build/gfx/it16-plowed/before-and-after.png`: the road at mile 5, past the
Kalona creamery, and from the driver's seat.

**Cost:** none. A few instructions on the road and the streets.

**Test:** `test_winter_roads_are_plowed`.

### Iteration 17 (2026-12-01): the ditch's grass

**What was wrong:** past the road's mown foreslope (`RoadMesher.DITCH_EDGE`, 10 m out),
the ditch and its back slope up to the field were the same smooth, even grass as a lawn.

**What changed** (`terrain.gdshader`, the verge band; plan item 7):
- **Taller grass:** rougher and darker in tufts, from two layers of noise at 0.8 and 2.6 m.
- **Seed heads:** going tan in flecks, fading out when too fine to see.
- **Under snow:** the tufts are only a slight unevenness, like drifted snow.
- **Tuning:** a first try had the seed heads as yellow blotches; they're smaller and
  fewer now.

**Shown:** `build/gfx/it17-ditch/before-and-after.png`: mile 5 and mile 9 in summer, and
mile 9 in the storm.

**Cost:** none. A few instructions on the verge band.


### Iteration 18 (2026-12-01): things clipping through each other

**What was wrong** (the owner, from a screenshot: "the sign post clips through both sides
of the sign... check for that, and other objects that may be inappropriately clipping"):
- **Every sign's post went through its face.** A sign's post was a box centered on the same
  plane as its face (the post 8 cm deep, the face 4), so it stood out 2 cm from the front
  and the back. That's the speed limit sign, the street-name signs, the mile markers and
  the route markers. The speed limit plate's black border also stood out the back.
- **The sweep found more.** A detector recorded every box each prop builder makes and
  flagged pairs that cross each other so that each pokes out of the other. A second check
  put every sign, mailbox, pole, fence and bale on both routes and both ways back against
  the trees, buildings, streets and each other.

**What changed:**
- **Signs** (`roadside.gd`):
  - The post stands flush behind the face, and a sign wider than 1.6 m is on two posts.
  - The border and inset on the plates are on the front only, 2 and 4 mm proud.
- **Stop signs** (`intersections.gd`): the post stops under the street-name blade. It used
  to go up through it and stick out 5 cm above. The yield sign's post ends behind the
  triangle.
- **The signal mast:** its street-name sign moved up on the arm, clear of the signal heads
  (it cut 9 cm into their tops). The arm ends in the pole's middle, not 1 cm out its far
  side. The ALL WAY plate's red inset is on its front only.
- **Where signs stand** (`Roadside._room_for_a_sign`): off every street and driveway
  (1.4 m from its surface) and 3 m from the next sign. They look back along the road
  first, then on past. Before:
  - On Highway 1, Hazelwood Ave SW's street-name sign and the JOHNSON-WASHINGTON county
    line sign stood on the gravel roads they named, and the Ruppert Rd and Hawk Ridge Dr
    signs stood in one place.
  - On Highway 22, the first mile marker stood on Larch Ave.
  - On the way back, the KALONA city limits sign stood on 110th St.
- **The street lookup** (`Streets.street_at`) only looked in the one 256 m cell holding the
  point, so a street just across a cell's border, its edge reaching over, was missed: the
  Kalona sign's street was exactly that. It checks the next cell when the point is within a
  street's width of the border.
- **Poles** (`PowerLines.crown_over`): they step aside for a tree's crown (and 0.6 m of
  room), as they do for a building. Under a crown, with that room, were 29 of Highway 1's
  562 poles and 15 of Highway 22's 273. Now none of 555 and 269 are.
- **Fences and bales** (`PropField`): none runs through a trunk or sits on one. That was 3
  cases in all.
- **The shared lookup:** `RouteData.trees_near` (a grid built the first time, 34 ms), with
  `Scenery.crown_radius` and `trunk_radius` saying how big a tree is drawn.

**Checked and fine:**
- Nothing stands inside a building or a trunk.
- The cars, the landmark buildings, the fences' boards and the welcome sign's frame overlap
  only where parts are meant to join: a rod's end in a signal head, a crossarm in a pole, a
  board nailed to a post.
- A mailbox 30 cm from a driveway's edge, by the driveway's mouth, is where it should be.

**Shown:** `build/gfx/it18-clipping/signs-1.png` and `signs-2.png` (before | after): the
speed limit sign from the front and the back, a street-name sign on two posts with the
county sign off the road, the stop sign's blade, and the signal mast's sign over the heads.

**Cost:** one more post on the wide signs, and a tree lookup built once when the world
loads (34 ms). Nothing is drawn that wasn't.

**Tests:**
- `test_highway_22_starts_in_the_4_way_stop_pointed_west`: every post flush behind its
  face, nothing out the back, two posts on wide signs.
- `test_signs_stand_clear_of_the_streets_and_each_other` (all four ways).
- `test_street_name_blades_and_signs_are_not_skewered`.
- `test_a_street_is_found_across_a_cell_border`.
- `test_poles_stand_aside_for_the_trees`: a pole's crown test with eight trees in a cell
  (the first version kept only the first tree of each cell).
- `test_fences_and_bales_stand_clear_of_the_trunks`.

Each of these fails on the old code and passes on the new.

### Iteration 19 (2026-12-01): fields that differ from one to the next

**What was wrong:** from a rise or from the air, the fields were nearly one green: each had
the same tone, give or take 6%, and no variation inside it but fine noise.

**What changed** (`terrain.gdshader`, for every crop):
- **Each field its own tone and its own warmth:** 10% either way instead of 6%, and cooler
  or warmer (a different hybrid, planted earlier or later).
- **Drift across the ground,** at two scales (170 m and 61 m): the low ground wetter and
  darker, the knolls drier and yellower. The same pattern runs on across field borders,
  as the land does. Where a crop has color, the knolls shift toward yellow; under snow, or
  in the dusk's brown, only the tone drifts.

**Shown:** `build/gfx/it19-far-fields/`: the drone view, the long view and the farmsteads in
summer (before | after), and the drone view at harvest and in winter.

**Left for later:** the horizon's own chunks (`horizon_terrain.gd`, the coarse ground past
the detailed tiles: 64 m between vertices and no shader detail) are as they were.

**Cost:**
- **Draw calls and triangles:** none added.
- **The drift is worked out per vertex.** It's smooth against the terrain's 8 m grid, so
  the vertex shader does it and the pixels read an interpolated value. Per pixel there's
  a few multiplies and one read, and the field's tone and warmth are two integer hashes.
- **Measured:** the benchmark (`--benchmark`, Highway 1, High, on the software renderer)
  gave 7 or 8 fps for the old and the new shader alike, in either order. It can't see a
  difference this small, and that goes for the shader changes in the earlier iterations too:
  a software renderer says little about a real GPU's per-pixel cost. They're a few
  instructions each; check the frame rate on a real device (Low preset first).
- **A first version** did the drift per pixel, four noise lookups at about 10 pixel-hashes.
  The benchmark read 7 against 8 fps in two runs of each. That's inside the noise as well,
  but it's why the drift moved to the vertices.

### Iteration 20 (2026-12-01): engine smoke that's round

**What was wrong:** a car beaten past 60% health smokes from under the hood, and the smoke
was a stack of hard-edged flat gray squares (a plain quad with no texture). It showed in
every view: from behind, from the side, from the front.

**What changed** (`CarModel._make_smoke`):
- **The soft round puff** the tire dust already used (`TireMarks._puff_texture`), with each
  particle keeping its own size and color.
- **A life:** in at once and out slowly, black at the hood and gray higher up, each puff
  swelling about 5 times over its 1.8 s as it rises and slows, turning as it goes.
- **More of them** (40 for 24), since each is softer.

**Shown:** `build/gfx/it20-smoke/before-and-after.png`: the damaged Legend (`--damage=0.9`)
from the front, from behind and from the side.

**Cost:** 16 more particles (CPU particles, one draw call as before), only while the car
is smoking.

**Test:** `test_engine_smoke_is_soft_round_puffs`.

**Tooling added in the same push:**
- `gfx_loop.py capture --shots=a,b`: with `--like=<earlier>`, retakes only the shots whose
  names contain one of those. A before and after of a couple of shots takes 16 seconds:
  `capture <after> --like=<before> --shots=mile-5,in-car --routes=highway1 --conditions=summer`,
  then `compare <before> <after>`.
- `run_tests.gd` takes file names after `--`: `-- test_models test_routes`.

### Iteration 21 (2026-12-01): no work for weather that isn't on, and a benchmark that measures

**What was wrong:** writing iteration 19's cost note, I looked again at my own shader
additions and found work done for nothing:
- `g_plowed` (snow) and `g_soaked` (rain) ran their noise lookups on every road, street and
  lot pixel in summer, when there's no snow or rain to show.
- The terrain computed the ditch's grass, the woods' floor, the yards' lawn and the fence
  row's grass for every pixel, though each is mixed in with a weight that's exactly 0 over most
  of the ground (a field's middle, away from the road, the woods and the yards).

**What changed:**
- `ground_wet` and `ground_snow` are globals, the same for every pixel, so `g_soaked`,
  `g_plowed` and the road's salt and snow block return at once when they're 0.
- `terrain.gdshader` does each of the four only where its weight isn't 0 (`px`, which needs
  the screen's derivatives, is taken once at the top, outside every branch).

**The picture is the same.** 31 pictures (8 shots in summer, storm, night and winter),
rendered with the old and new shaders. The renders are not pixel-repeatable (the corn and the
wind move with real time), so each version was rendered twice and every pixel that changed
within either pair was masked out (grown by 2 pixels). Outside the mask, 302 of 22,118,400
pixels differ by more than 2/255 (0.0014%), scattered singles: a changed band would be
thousands.

**The benchmark was measuring nothing,** and this is why earlier iterations' "7 or 8 fps" was
no answer. It timed frames by the `delta` the engine hands `_process`, and the engine caps that at 8
physics ticks (133 ms). On a software renderer at High every frame is slower than that, so it
read exactly 7.50 fps, 133.3 ms, 278 frames, run after run (the "7 or 8" was `%.0f` rounding
7.5). On the wall clock the same drive is **about 2.2 fps (430 ms a frame)**. `--benchmark` times
real frames now, and prints two decimals and milliseconds. A related option: `--gallery=... --time=<n>`
times n frames of each picture held still, a steadier comparison than a moving drive.

**Measured, as far as this can be:** three alternating pairs, committed shaders against the new
(High preset, software renderer, Highway 1):

| Run | Before | After | Difference |
|---|---|---|---|
| 1 | 470.4 ms | 462.9 ms | -7.5 ms |
| 2 | 430.2 ms | 417.6 ms | -12.6 ms |
| 3 | 415.0 ms | 397.5 ms | -17.5 ms |

The new is faster in all three, by 2.9% on average. That's suggestive, not proof: identical code
varies by about 10% between runs (470, 430 and 415 ms on one build), and the pairs aren't quite
like for like (the drive covers more road when it runs faster). It isn't a measure of a real GPU.

**Cost:** it's a saving: the weather and the terrain's rare layers cost nothing where they're
not showing.

**Tests:** none new. The change keeps behavior exactly, so the pixel comparison above is the test,
and the existing 78 tests that load these shaders pass. (A GDScript test can't read a shader's
branches; a golden-image test needs deterministic renders, item E1 of `docs/GRAPHICS_NEXT.md`.)

### Iteration 22 (2026-12-01): all five conditions looked at again, and rain at the lens

Item A1 of `docs/GRAPHICS_NEXT.md`: harvest and winter hadn't been captured since iteration 11, storm
and night since 14, and most changes since touch every condition.

**How it was looked at:** `capture it22-before` of both routes in all five conditions (250 pictures),
every contact sheet opened, and side-by-sides against the last capture of each condition
(it11-after for harvest and winter, it14-after for night and storm) of the shots the changes since
would show in: the yards and the towns at night, the plowed edge, the creek and the woods in
winter, the fields from above at harvest, the car close up in the storm.

**What it found:**
- **Nothing the shader changes made worse.** Night is iteration 14's night (the yard lights' pools,
  lit windows, the lines and signs shining); winter has its snow on the new ditch and the woods'
  floor, and the plowed edge reads as slush against the snow-covered shoulder; harvest's fields
  differ from one to the next a little more (iteration 19), as meant.
- **Rain at the lens (fixed here).** In the storm, three of 36 pictures had a white bar a fifth of
  the screen wide straight down the middle: one raindrop falling about a meter from the camera.
  The rain's streaks are 2.5 cm by 80 cm billboards; that close one fills the screen. Nothing had
  changed (it14's capture just didn't catch one; about 5% of frames do, so in play it flickers past
  every second or two), and in the in-car view the drops fall straight through the roof into the
  cab. Rain and snow now fade out by distance from the camera (`distance_fade`, pixel alpha):
  unseen within 1.2 m, whole beyond 4 m (`Weather.NEAR_FADE`). A render of the game's own
  streak at 0.8, 2.5 and 8 m shows the near bar gone and the others as they were.
- **Bare winter trees are solid brown pods** (seen, not fixed: new item B13). Up close, a winter
  tree is the summer crown's shape drawn in striped brown, opaque, where a real one is a see-through
  tangle of twigs with the sky through it. Unchanged since iteration 4; it's the plainest thing in
  winter.

**Cost:** the fade is a few instructions per rain or snow pixel, only when they fall.

**Test:** `test_rain_and_snow_are_unseen_at_the_lens`.

### Iteration 23 (2026-12-01): semis and grain trucks, and lamps on the vehicles

Items B1 and B2. **What was wrong:** the semi was a box of a cab with a dark box sitting on its
roof for a windshield, and a white slab of a trailer standing apart from it, joined by nothing. The
grain truck was the same cab and a red box. Built of boxes that went through each other (the
glass box through the cab, the hood through it). And at night, checking the lamps against the new
models found that half the traffic's lamps hung in the air: the grain truck's headlights 0.6 m ahead
of its bumper, the semi's tail lights under its trailer, the combine's 1.5 m behind it and 0.4 m out
to each side, the plow's 0.4 m behind, every beacon a meter in front of its cab. They were placed by
each vehicle's footprint, not on its model.

**What changed** (`traffic_models.gd`, still one mesh and one draw call each):
- **The semi:** a long-hood tractor: chrome bumper and grille, a sloping hood between the fenders,
  headlights on the fenders, a cab with a raked windshield and mirrors on arms, chrome fuel tanks
  under the doors, a sleeper with its roof faired up to it, five amber lamps across the roof, twin
  stacks, the frame, and a fifth wheel under the trailer's kingpin with the drive tandem under that.
  The trailer is a 50-foot dry van: posts every 1.2 m down white sides over a dark bottom rail with
  red and white reflective tape, amber side markers, two rear doors with their lock rods in a frame,
  the sill and the red and white underride bar, mud flaps, landing gear wound up, the tandem on
  its slider.
- **The grain truck:** the same nose and day cab (no sleeper), a ribbed grain box with the tarp
  pulled over the load and its roll bar along the far edge, a front wall standing over the cab, the
  hoist in the gap, a tailgate hinged along its top with a grain door low in the middle, a lamp
  bar, flaps and a tandem.
- **Every lamp on its vehicle:** `LAMPS` puts each kind's head and tail lamps on its own model (the
  semi's on its fenders and the trailer's sill, the combine's high on its cab, the plow's over its
  blade), `BEACONS` puts the beacon on the roof. The semi adds its trailer's amber side markers, its
  roof lamps and the red clearance lamps across the back at night.
- Helpers for the next models: `_truck_front` (a nose and day cab), `_slab` (a box with a sloped top),
  `_strip` (panels side by side in one plane, so a stripe never flickers against what it's on).
- **The trucks are pinned:** a gallery shot can put vehicles in view
  (`"vehicles": [[kind, 1 or -1, meters ahead]]`; with `--no-traffic` they stand still), and the
  tour has `semi-from-behind`, `semi-oncoming` and `grain-truck-from-behind`.

**How it was shown:** four views of each (front, side, back, from above) and both at night, from
a scratch lineup scene; then the pinned tour shots in all five conditions.

**Cost, as measured:** the semi is 1,572 triangles (it was 560), the grain truck 912 (444). Still one
draw call each. A semi adds about 1,000 triangles to a frame that draws about 460,000 at High
(0.2%) and 135,000 at Low (0.75%), with at most a few in view. The handoff list said "not more
than about 2x"; the semi is 2.8x, and the detail is what makes it read as a semi from behind.

**Tests** (`test_traffic_models.gd`, each checked to fail on the old models):
`test_the_semi_is_a_tractor_coupled_to_its_trailer` (the trailer's floor sits on the fifth wheel,
with a gap behind the sleeper), `test_the_trucks_parts_meet_and_none_goes_through_another` (every
box pair of both trucks, the way iteration 18 checked the props; `MeshKit.boxes_made` records
them), `test_every_lamp_sits_on_its_vehicle` (rays from each lamp find the model within 3 cm; on
the old models it found the 16 lamps above).

### Iteration 24 (2026-12-01): a deer that looks like one

Item B3. **What was wrong** (looked at up close for the first time, from a scratch scene with the
game's own deer standing and mid-stride, and then in the game): a box of a body with a white
plank under it, a neck standing straight up from its front like a llama's, a box head, two stubs for
ears, four sticks for legs, all shaded soft so the boxes went to blobs. No bucks, and the same
summer red all year.

**What changed** (`deer.gd`; still a body and four swinging legs, five draw calls a deer):
- Flat-shaded, and lofted from sections (`_loft`: rectangles along the body joined by flat faces):
  a deep chest tapering to the rump, the back darker, white under the belly and on the rump; the
  neck reaching up and forward; a head narrowing to a dark nose, with eyes, white under the jaw;
  big ears turned out, their hollows facing forward; the tail up as a white flag (they're seen
  running).
- Legs: a hind leg's broad ham, a slim foreleg, both narrowing to the cannon bone and a dark hoof.
- About one deer in three is a buck with antlers: a beam each side sweeping up, out and forward,
  two tines off it. Picked from the crossing's station, not the deer's dice, so the deer do just
  what they did before.
- The coat follows the season (`Condition.deer_coat`, `Deer.set_coat`): the summer's red-brown,
  gray-brown at harvest and in winter.
- Gallery shots can stage a herd (`"deer": [m ahead, m right of the centerline]`, held
  mid-crossing); the tour has `deer-crossing`.

**How it was shown:** side, front, back and close views of a doe and a buck in both coats, and the
`deer-crossing` shot in summer, harvest, winter and night.

**Cost, as measured:** a doe is 264 triangles with her legs and a buck 424 (the box deer was 144);
the same five draw calls. A herd is three, and only while one's crossing.

**Test:** `test_a_deer_looks_like_one` (legs reach the ground, the hams, the antlers, the head
forward of the chest, the white, both coats).

### Iteration 25 (2026-12-01): muddy creek banks

Item B4. **What was wrong:** where a creek or river met the ground, the grass ran right to the
water's edge, green into the water, as if the water were laid on a lawn.

**What changed:**
- **The bake** (`tools/bake_lidar.py creek_banks`, run by `--yards`): for every terrain vertex,
  how far it is from the edge of a creek's or river's water (the places.json streams, the water
  as `Bridges` draws it: 8 m wide for a creek, 24 for a river), a byte per vertex in `banks.bin`
  like `woods.bin`, counting down from 20.5 m in tenths. 0 means far, so the horizon's own ground,
  which has no such data, reads as far too. Highway 1 has 5,291 vertices within 3 m of the water,
  Highway 22 6,725. `yard_dist.bin` and `woods.bin` came out of the same run unchanged.
- **The game:** `TerrainTiles.banks` and `bank_smooth`, and the terrain mesh's free `UV2.y`.
- **The shader** (`terrain.gdshader`, only where the band is: `if (bank < BANK_GRASS)`): bare wet
  mud from the water to about a meter up (`BANK_MUD`, a ragged edge), then grass damp and darker
  to 9 m (`BANK_GRASS`). Both take their color from the season's verge, as the woods' floor does:
  brown mud in summer and at harvest, snow a little shaded in winter.

**How it was shown:** `tour-creek-bridge`, Highway 22's English River from the road and the air,
in summer, harvest and winter, and a new low view along Old Mans Creek, pinned as
`creek-banks-low`. A false-color render (mud red, damp grass blue) checked the band's widths
against the baked distances. The first try had 2.5 m of mud, which looked like a mudflat from a
low camera; it's a meter now.

**Cost, as measured:** with and without the band, `--gallery --time`, alternating: the creek view
194 against 187 ms a frame (three pairs, mixed), a field from the chase camera 137 against 141 ms
(seven pairs, from -2 to +17 ms, no steady sign), the drone view faster with the band in three of
four pairs. Nothing that stands out of this renderer's noise. It's one more varying and one
comparison per terrain pixel, and the band's noise lookups only within 9 m of a creek. Data: 1.3 MB
(Highway 1) and 0.6 MB (Highway 22) more in the build, like `woods.bin`.

**Tests:** `test_the_creeks_banks_are_by_the_water` (Python: the distances, rivers wider, none
far off) and `test_the_creeks_have_muddy_banks` (Godot: loaded on both routes, the bank's edge
within 3 m of the water's edge at every 5th point of every creek under a bridge, the shader
draws it, the shader and data agree on the scale).

### Iteration 26 (2026-12-01): windows by the meter

Item B5 (plan item 3's other half). **What was wrong:** a house's windows were patches in the model
at fixed shares of each wall (x at -0.34, -0.1, 0.12 and 0.34 of its length), so they stretched with
the house: a 30 m house had 4 m-wide windows, a 9 m one slits, an end wall one off-center window, and
a one-story house had its lower row moved and stretched by the shader. The far model (LOD 1) had none
at all, so windows popped in as you drove up.

**What changed:**
- `scenery.gdshader` draws a house's windows on its walls by the meter (`siding`, meters along and up
  each wall, which the siding already used): 1 by 1.3 m, 3 m apart and centered on each wall, none
  within 1.1 m of a corner or 1.4 m of the front door; the ground floor's sill 0.9 m up, and on a
  two-story house (eaves 4.4 m up or more) a row 0.45 m under the eaves. White frames, two sashes of
  dark glass with a little sky in their tops, the edges smoothed by how much a pixel covers so a far
  window goes soft, not jagged. At night about three in four are lit, each window its own (by the
  house's place, the window and the floor), where every window used to glow.
- The patches are gone from the model: a house is 86 triangles, not 126. The gables' attic windows
  stay (they ride the roof's pitch, and a hip roof drops them).
- The far houses get their windows too (it's the same shader), so nothing pops in.
- `SceneryMeshes.window_centers` does the shader's arithmetic, for the tests; the constants are in
  both, and a test checks they agree.

**How it was shown:** `tour-hip-roof-house`, the farmhouses at mile 4 and mile 12 and the Kalona
house, in summer, night and winter.

**Cost, as measured:** the first version took `fwidth` of the wall's coordinates again on every
scenery pixel, though the siding already had them: four alternating pairs of the hip-roof house
close up came out 4.5 ms (4%) slower every time. Taken once and shared, five more pairs: 115.7 ms
a frame before, 115.6 after, and Kalona's street mixed (116.7 and 118.7, either way round). The
windows' own work is only on houses' walls. 40 fewer triangles a house.

**Test:** `test_houses_windows_are_drawn_by_the_meter` (more windows on a longer wall, not wider;
centered, clear of the corners and the door, evenly apart; no patches left on the walls; the shader
and `SceneryMeshes` agree).

### Iteration 27 (2026-12-01): silos

Item B6, its silo half. **What was wrong:** a farm's silo was drawn as a grain bin stretched
tall: corrugated steel rings, a steep cone roof and the bin's vent on top
(`pinned-silo-read-as-shed`).

**What changed** (no new kind, no new draw call):
- A bin at least `SILO_RATIO` (1.6) times as tall as it's wide, and no wider than `SILO_MAX_SIDE`
  (9 m), is a silo: the same rule as `tools/buildings.py tower_kind` (a test checks the three files
  agree). 17 on Highway 1, 2 on Highway 22. The co-op's 16 m bin stays a bin.
- `scenery.gdshader` brings the wall up to a dome as round as the silo is wide, from a ring of
  vertices up the bin's cone (`SceneryMeshes.BIN_ROOF_RING`), in line with the cone on every other
  bin so they look as they did; the vent folds away; the dome's lit as a dome.
- Two in three are concrete-stave silos (courses, steel hoops every 0.55 m, the concrete streaked),
  one in three a dark blue glass-lined steel one under an aluminum dome, picked by where it stands.
- The co-op's leg, headhouse and catwalks are still the plain boxes: left open.

**How it was shown:** the pinned silo, a close view of it and of a blue one at mile 4, in summer and
winter (snow on the dome); the co-ops and a grain bin unchanged.

**Cost:** the silo test per scenery vertex is a few comparisons; the hash and the reshaping only on a
silo's vertices. A bin's roof has 14 more triangles (a quad where there was a triangle).

**Tests:** `test_silos_are_silos_not_tall_bins` (the ring's on the cone's line, the shader and model
agree, both routes have silos) and `test_the_game_reads_silos_as_the_bake_does` (Python).

### Iteration 28 (2026-12-01): Quonsets

Item B7. **What was wrong:** every shed had a pitched roof; the round-roofed Quonset, common on
Iowa farms, wasn't there.

**What changed:**
- `Scenery.quonset` picks about one in seven of the sheds that could be one: 8 to 18 m across, no
  longer than 36 m (longer is a hog barn's shape) and gable-roofed; 5 on Highway 1, 9 on Highway 22.
  Flagged +32 on the instance's eaves value.
- A shed's near model has a point part way down each slope of its gable (`SceneryMeshes.SHED_GABLE`),
  in line with it, so every other shed looks as it did; `scenery.gdshader` lifts it onto an arch for
  a Quonset (the roof round from the eaves over the top, the gable ends and barge boards with it), lit
  as an arch, not as two slopes. The far model keeps its plain gable.
- Pinned: `quonset-mile-4` (Highway 1, by the pinned silo) and `quonset-near-kalona` (Highway 22).

**Cost, as measured, and a choice to make:** the first try put three points down each slope of every
shed's near and far models: the benchmark's triangles a frame went up 3.4% at High and 4% at Medium,
and Medium ran slower in all three pairs. A thousand sheds are in view at a time, nearly all far off,
for 14 Quonsets. With one point, near models only: Low 134k triangles a frame both ways, Medium 300k
against 301k (three pairs, frame times either way round), High 506k against 515k (+1.9%: near models
reach 800 m there and four shadow splits draw them again), frame times the same. Draw calls unchanged.
The way to make it free everywhere but at a Quonset is a model of its own: one more draw call (and its
shadow's) in the blocks that have one. That's item C4's call for the owner, so it's written down, not
done.

**Tests:** `test_some_sheds_are_quonsets` (the profile's in line with the gable; only sheds, never a
hog barn's length, picked by `Scenery.quonset`, a share of the ones that could be; the shader reads the
flag); `test_steel_barns_have_plain_gables` allows the Quonset's own flag.

### Iteration 29 (2026-12-01): trees of their own forms

Item B8 (plan item 6's other half). **What was wrong:** every broadleaf was the same rounded crown,
varied only a little in width and height.

**What changed:**
- About one broadleaf in ten is columnar (narrowed to 0.55 and taller, its crown starting lower) and
  one in ten spreading (as wide as it's drawn, its top flattened); the rest round as before. A crown
  is only ever narrowed, never widened past what's drawn, which the bake keeps buildings clear of
  (`tools/buildings.py tree_room`).
- Each tree's form and its own share of width and height are worked out once, by `Scenery.crown_form`,
  and handed over in the instance's spare custom green and blue. They used to be hashed from the
  tree's position at every vertex of its crown.

**How it was shown:** the trees behind the car and in the woods by the creek, in summer, harvest
and winter (the shapes show most in the bare woods).

**Cost, as measured:** the first version hashed the form at every leaf vertex like the rest: the woods
view came out slower in all three alternating pairs (+1, +12 and +26 ms on about 220). With the forms
handed over per tree (two hashes a leaf vertex fewer than before this iteration): the woods 204 against
193 ms a frame, faster in two of three pairs, the drone view mixed.

**Test:** `test_trees_take_their_own_forms` (about a tenth each, in range, the shader and Scenery
agree, read once per tree, never wider than drawn).

### Iteration 30 (2026-12-01): the horizon and the sky looked at; bare crowns softened

**Looked at, nothing to fix:**
- **B9, the horizon's ground.** From the drone at mile 7 and over Highway 22's prairie in summer,
  harvest and winter there's no seam where the detailed ground gives way to the coarse: the far chunks
  use the same terrain shader, and the field tones and the drift (iteration 19) are worked out per
  vertex, so they carry out to the horizon.
- **B11, the sky.** Every condition's sky was in iteration 22's 250 pictures: summer's clouds,
  harvest's dusk, the storm's overcast, winter's white sky and night's stars. Nothing stood out. (The
  lightning is a flash of a second every 7 to 18, so a still seldom catches one.)

**B13, bare winter trees, partly:** a bare broadleaf is the summer crown's shape in brown, so up close it
reads as a solid pod. What this iteration does, with no transparency: toward a bare crown's outline (its
faces turned edge-on to the eye) the twigs thin and the season's haze shows through (`behind`, set from
`Condition.haze`), and its facets are lit flatter, as a tangle of twigs is. Far rows read lighter and
softer; up close they're still pods with soft edges. The real fix is to break the outline, an
alpha-tested twig pattern in winter (`discard`), and that costs: a shader with `discard` loses early depth
rejection, on every crown and, since trees share the buildings' material, possibly on every building.
Trees could get a material of their own in winter (no more draw calls: each tree MultiMesh is its own
already), but it's still overdraw on every bare crown. That's the owner's call (`docs/GRAPHICS_NEXT.md`
C5), so it's written down, not done. A first try made the rims bright frosted halos (the haze emitted
brighter than the lit scene around it); toned down to a faint, narrow rim at three-quarter strength.

**Cost, as measured:** only on bare crowns (`if (twiggy > 0.0)`: summer's leaves skip it). Winter, woods
and drone views, three alternating pairs: -14, +27 and -7 ms on about 205 (woods), -3, +1, +5 ms on 142
(drone): no steady difference.

**Test:** `test_bare_crowns_let_the_sky_through_at_their_edges`.

### Iteration 31 (2026-12-01): the towns' sidewalks

Item B10. **Looked at** (Kalona's streets at eye level and from above, day and night: C, E and 4th, the
corners, where C Avenue meets IA 1), against the item's list:
- **No sidewalks or curbs** (fixed here): the asphalt ran straight into the lawn, so a town's streets
  looked like country roads.
- **The side streets are dark at night**: only the main streets have lights (`Landmarks._street_lights`),
  so away from them there's the odd yard light. Street lights at the side streets' corners need their
  poles and halos drawn: more draw calls in town, so it's the owner's call (`docs/GRAPHICS_NEXT.md` C7).
- No parked cars, mailboxes or driveways along the town streets (the driveways are the highway's):
  written down, not done.

**What changed:**
- **The bake** (`tools/bake_lidar.py sidewalks`, run by `--yards`, written to `walks.json`): for each
  paved street (not a driveway) whose middle is in a town, per side, per point: whether a sidewalk's row
  there (its inner edge, middle and outer edge, 2 m of grass past the street's edge, 1.5 m wide) is on the
  terrain, off every street and driveway, at least 0.4 m from every building and 8 m from IA 1's
  centerline. 132 town streets on Highway 1, 108 on Highway 22.
- **The game** (`Streets`): a town street's ribbon carries a concrete gutter (kind 0.25), and its
  sidewalks are laid from the baked flags in the same surface (kind 3): no new draw call. The street
  shader draws the gutter and the sidewalk's concrete with a joint every 1.5 m; they're plowed in winter
  and wet in the rain like the street. They're solid, as the street is (its cell's collision is built from
  the same triangles): 6 cm up, a small bump to drive onto, with an asphalt surface's grip. None is nearer
  than 8 m to IA 1's centerline, so a drive down the highway never meets one.
- `Streets.street_at` tests each street run's bounding box before its segments (it was every segment of
  every street in the cell): the same answers, several times faster for everything that asks.

**Why baked:** the first version checked each sidewalk row against the streets, buildings and IA 1 as
the cell was built: all of Highway 1's street cells took 3.5 s instead of 0.16 s, the worst single cell
38 ms, and cells are built as they stream in, within a 4 ms budget a frame. With the run boxes, 0.83 s
and 38 ms. Baked, the game only lays them: 0.23 s for every cell, the worst cell 4.5 ms after the first
(it was 2.2). The baked flags give exactly the same 24,448 sidewalk triangles as the in-game checks did.

**Cost, as measured:** 24,448 more street triangles over all of Highway 1's cells (13%), 17,746 on
Highway 22; the benchmark, which starts in Kalona: Low 135k against 139k triangles a frame and 83 against
85 ms (one pair), Medium 309/294k against 307/300k and either way round in time (two pairs). Draw calls
unchanged.

**Tests:** `test_town_streets_get_sidewalks_where_there_is_room` (Python: both sides on a plain stretch,
none across a crossing street, none on a shop's side, none onto IA 1's shoulder, none without a town)
and `test_town_streets_have_curbs_and_sidewalks` (every sidewalk vertex the game lays, on both routes,
checked with the game's own lookups: off every street, clear of buildings and IA 1, on the ground).
Pinned: `kalona-c-ave`, `kalona-4th-st`.

### Iteration 32 (2026-12-01): the co-ops' elevators

Item B6, its other half. **What was wrong:** a co-op's concrete elevator (Kalona's, Wellman's) was a
plain white box with a smaller box on top, seams and all: nothing said it held grain.

**What changed** (no new kind or draw call):
- Its walls have their own siding (`SceneryMeshes.SIDING.elevator`, 8): `scenery.gdshader` flutes
  each wall into the round bins a slip-formed elevator is, about 7 m across, darker where they join,
  with the slip-form's faint rings.
- Its leg, the bucket elevator's casing, rises past the roof at the far end, inside the footprint
  (a co-op's buildings stand 0.5 m apart).
- Still open: the catwalks and spouts between the elevator and its steel bins.

**How it was shown:** Wellman's co-op from above (`pinned-co-op-leg-read-as-barn`,
`pinned-co-op-bin-read-as-barn`) and from the road, summer and winter.

**Cost:** one more branch in the siding's shading, only on an elevator's walls; 12 triangles an
elevator (15 of them on both routes).

**Test:** `test_a_coop_elevator_is_its_bins_and_its_leg`.

### Iteration 33 (2026-12-01): foundations

Item B5's other half, in part. A house's and a barn's siding ran straight into the grass; now 0.45 m of
concrete foundation shows under it (`scenery.gdshader`, `FOUNDATION_M`, its top edge smoothed by how
much a pixel covers). Taken `--still` against iteration 26's capture: the band and nothing else.
Cost: a comparison and a mix on house and barn walls. A porch on more sides is still open.
`test_houses_windows_are_drawn_by_the_meter` checks the shader has it.

### Iteration 34 (2026-12-01): Quonsets of their own, and the side streets lit

The owner: "Give quonsets their own model. ignore the see through twigs for winter. add the street
lights." (C6, C5 and C7.)

**Quonsets:** a kind of their own (`Scenery.kind_of`: a shed `Scenery.quonset` picks), drawn from
their own model: the near one with three points down each slope of the gable, the far one with one
(`SceneryMeshes.QUONSET_GABLE`, `QUONSET_GABLE_FAR`), which `scenery.gdshader` bends into the arch
as before (+32 flag). Every other shed is back to a plain gable: 78 triangles near, 18 far. Quonsets
count as buildings for QA's clip probe (`Scenery.BUILDING_KINDS`).

**The side streets' lights:** only the main streets had lights, so a block off IA 1 the towns went
dark at night. `bake_lidar.py --yards` places them (`street_lights`, into `walks.json`'s `"lights"`):
one at a corner of each crossing of two town streets, and along each block one wherever the last is
75 m behind, alternating sides; each 1 m past the curb (before the sidewalk), clear of every street and
driveway, the buildings (1.5 m), the trees' crowns (0.6 m past their edge) and IA 1 (20 m: its main
street has its own), and its head out over a street (at a T, over the street that goes on), or none
there. 348 on Highway 1 (109 in Kalona), 231 on Highway 22. `Landmarks._side_street_lights` builds
them: a galvanized pole 7.5 m tall, an arm and a cobra head, one mesh a town (`side_light_groups`: lights
within 200 m of each other; no shadows, gone once its farthest light is 1,200 m off), solid like the
main streets'; their halos join the street lights' `Glow` batch and their pools are `NightLamps`'.

**Winter twigs (C5):** the owner said to leave them.

**Cost, as measured:** held pictures (`--gallery --still --time`, which now prints the draw calls and
triangles too) on High at night against the last commit: in Kalona 3 draw calls and 3-5k triangles more
(307 against 304 behind the car at the start, 341 against 338 from above), by the Quonset at mile 4 2
more; frame times the same within the software renderer's noise (C Ave, five alternating pairs: either
way round). A mesh a 400 m square first was 8 more in Kalona, so it's one a town. Held on Low by
day, the same: 3 draw calls and 5-6k triangles more in and leaving Kalona (a town's lights are one mesh, drawn whole while any of it is near), frame times
either way round in nine pairs. The benchmark, three alternating pairs each: Low 254-262 draw calls and
141-144k triangles a frame against 259 and 137-138k; High 478-481 and 526-529k against 460-478 and
527-531k (the Quonsets' savings and the lights about even); frame times either way round. All inside
the old CI budgets.

**CI's budget, fixed:** the budget step (E3) failed on CI the first time it ran, with nothing changed:
`--benchmark` averages wherever the drive had got to, and CI's runner draws High at 2 s a frame, so
in its 40 s it never left the start line, Kalona's busiest spot (626 draw calls; 604 held there here,
by the last commit). The budget's measured with `--gallery` over eight fixed places on Highway 1 now
(`tools/budget_shots.json`): the same frames on any machine, to a draw call run to run, 12 s on Low
and 30 s on High here. Low 207 draw calls and 139k triangles (206 and 135k before this iteration),
High 345 and 384k (342 and 382k); the budgets 235 and 160k, 390 and 440k.

**Shown:** `it34-quonset` against iteration 28's capture: the same Quonsets, the near arch a little
rounder (three points a slope, not one). `it34-lights`, Kalona at night: the pool on the crossing and
the poles, arms and halos down 4th St (`tour-kalona-4th-st-north`, pinned), lights along C Ave.

**Tests:** `test_some_sheds_are_quonsets` (a kind of its own, a building; the shed model has no points
down its slopes at either distance; the +32 flag only where `kind_of` says Quonset);
`test_side_streets_have_lights` (with the game's own lookups: never on a street, by a building, under
a crown or by IA 1; every head out over a street; Landmarks builds every one, without shadows, and
lights it; one mesh a town, `test_side_street_lights_group_by_town`);
`test_side_streets_get_lights_at_corners_and_along_blocks` in `tools/tests` (one a corner,
on the grass past the curb, the arm over the street, a gap for a crown, a light a block; at a T,
never over the grass past it).
