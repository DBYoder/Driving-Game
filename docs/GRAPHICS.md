# Graphics: the plan and the loop

How the game's look gets better, one fix at a time. **The plan** is the backlog, biggest
problems first. **The loop** is how each fix gets made and checked. **The log** records
what each iteration changed and showed.

## The plan

Ordered by how much each problem breaks the picture for someone driving the road. Each
item names where the fix lives. Done items move to the log.

### 1. Buildings (from the lidar, so they're where the real ones are)

1. **Shapes that can't be real.** *Iteration 1.* Roofs read off the lidar come out wrong in
   several ways:
   - A gable cut along its ridge becomes two single-slope halves, or one when the other
     half went to a neighbor. The game draws it as one wall standing up to the ridge, with
     a huge slope behind it.
   - A house or barn reads as one slope.
   - Strips are left over from cutting joined roofs apart.
   - A silo becomes a 22 m red box, and a co-op's bins and elevator become 30 m "barns".
   - A row of buildings becomes one 75 m "house".

   Fix: `tools/buildings.py`, called from the bake's `tidy()`.
2. **Roof forms.** Every barn is a plain gable today. Add a gambrel roof for the classic
   Iowa barn, hip roofs on some houses, round-roofed quonsets, and low hog barns with
   curtain sides and a ridge vent. Pick by kind, size and how near town, until the bake
   can read gambrels off the lidar profile. Fix: `scenery_meshes.gd`,
   `shaders/scenery.gdshader`.
3. **Walls that look built.** Long walls are blank or carry a few stretched windows. Space
   windows and doors to the wall's length, give machine sheds sliding doors, steel sheds
   their panel lines, houses a porch and a foundation line. Fix: `scenery.gdshader`.
4. **Bins and silos.**
   - Bins: corrugated steel with cone roofs.
   - Silos: concrete stave with a dome.
   - Co-ops: bins in groups, with legs and catwalks.

   Fix: `scenery_meshes.gd`.
5. **Footprints.** Add attached garages and L-shaped houses as joined boxes, and turn a
   building's pieces to the main building's yaw. Fix: `tools/bake_lidar.py` (the split).

### 2. Trees and the green

6. **Tree variety.** Every tree is the same round blob in about the same green. Add three
   or four crown shapes (round, a tall cottonwood, columnar), vary their size and color,
   plant windbreak rows of conifers, and give winter bare branches. Fix:
   `scenery_meshes.gd`, `scenery.gdshader`, `condition.gd`.
7. **Field edges and ditches.** Add taller ditch grass and the odd volunteer tree. Fix:
   `shaders/terrain.gdshader`, `roadside.gd`.

### 3. The ground and the road in weather

8. **Wet roads in the storm.** Give the asphalt a sheen and spray off traffic. **Snow in
   winter:** cover the shoulders and drifts in the furrows. Fix: `road.gdshader`,
   `terrain.gdshader`, `weather.gd`.
9. **Fields to the horizon.** The far patchwork is uniform; vary it like the near fields.
   Fix: `terrain.gdshader`, `horizon_terrain.gd`.

### 4. Water, cars and effects

10. **Water that ripples** and reflects the sky on the creeks and the English River.
11. **Car paint that catches the sky**, and better wheels.
12. **Rain on the windshield** in the in-car view, and rounder smoke and dust.

### 5. Rendering

13. **Anti-aliasing on Medium** (FXAA or 2x MSAA in the Compatibility renderer). Watch the
    pop-in distances (the QA drive reports them).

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
_(Being written: the before and after captures, and the audit counts.)_
