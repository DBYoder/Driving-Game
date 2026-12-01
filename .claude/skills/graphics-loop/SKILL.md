---
name: graphics-loop
description: Run one iteration of the Highway 1 game's graphics loop. Capture the same in-game pictures as last time, audit the baked buildings, pick the single most visible problem, fix it where it comes from, show it before and after, and log it in docs/GRAPHICS.md. Use when asked to improve the game's graphics, continue or run another graphics pass, or work through the graphics plan (also as `/loop /graphics-loop`, one iteration per run).
---

# One iteration of the graphics loop

What's done and the log of every iteration so far are in `docs/GRAPHICS.md`; what's open is
`docs/GRAPHICS_NEXT.md`, the work list.
Read them first. Each iteration fixes one problem properly: one you can see in the game,
fixed at its source, shown fixed, with nothing else looking worse.

## 1. Look

Pick a label: `it<N>-before`, where N is the next iteration number in the log.
Godot 4.6.3 has to be on PATH or in `GODOT`. `xvfb-run` renders it in software.

```sh
python tools/gfx_loop.py audit --route=highway1        # and --route=highway22
python tools/gfx_loop.py capture it<N>-before --conditions=summer
```

- The capture writes to `build/gfx/it<N>-before/`. It takes about 5 minutes per route and
  condition.
- It contains each route's tour, the pinned shots, the audit's worst buildings, a contact
  sheet per route and condition (`sheet-*.png`), and `audit.json`.
- Add `--conditions=summer,night,winter,storm,harvest` when the problem depends on the
  light or the weather.
- Open the contact sheets and the worst shots, and look at them yourself.
- Compare against the previous iteration's "after" capture, if it's still in `build/gfx/`.

## 2. Pick

Choose the one thing that most breaks the picture for someone driving the road. Use the
work list in `docs/GRAPHICS_NEXT.md`, the audit's top scores, and what you saw. Prefer:

- what's seen up close from the road over what's far off;
- what's wrong over what's plain (a misshapen building before a missing window);
- what's everywhere over a one-off.

Write down which shots show the problem. Pin them in `tools/gfx_shots.json` (`building_at`
for a building, a station and view for anything else) so every later run keeps watching
them.

## 3. Fix it where it comes from

- **Building shapes, kinds and heights:** `tools/buildings.py`, called by
  `bake_lidar.tidy()`.
  - Re-apply to the baked data with `python tools/bake_lidar.py --tidy --route=<id>` and then
    `--yards --route=<id>`, for highway1 and highway22. The ways back share their data.
  - Never edit `structures.json` by hand.
  - Add a rule to `problems()` for whatever you fix, so the audit counts it.
- **How things are drawn:**
  - Models: `game/scripts/world/scenery_meshes.gd`, `landmarks.gd`, `traffic_models.gd`,
    `car_model.gd`.
  - Shaders: `game/shaders/`.
  - Lighting and weather: `condition.gd`, `weather.gd`, `main.gd`'s `_apply_light`.
- Keep it working on the Low preset and on phones. Check draw calls and frame time with
  `--benchmark` when you add geometry or shader work.

## 4. Show it

```sh
python tools/gfx_loop.py capture it<N>-after --conditions=summer --like=it<N>-before
python tools/gfx_loop.py compare it<N>-before it<N>-after
```

`--like` retakes exactly the "before" shots, with the same cameras, so the worst buildings
from before are pictured again even after the audit stops listing them.

- Look at `most-changed.png` and every pinned shot's side-by-side.
- The problem should be visibly gone, and nothing should be newly wrong. Check the tour
  shots for changes you didn't mean.
- Re-run the audit; the count for what you fixed should drop.

## 5. Check and log

- Run the tests: `godot --headless --path game -s res://tests/run_tests.gd`,
  `python -m pytest tools/tests`, and `python -m pytest server/tests`.
- Add tests for the rule or the model you changed.
- Under **Log** in `docs/GRAPHICS.md`, add the iteration:
  - what was wrong, with numbers from the audit;
  - what changed and where;
  - the before and after captures;
  - the audit counts before and after;
  - the cost, as measured (alternating `--gallery --time` pairs or `--benchmark` runs);
  - anything left for later, written into `docs/GRAPHICS_NEXT.md`.
- Don't regenerate `docs/screenshots/`; CI takes its own.
- Commit with the log entry in the message. Push only if the user's workflow says to.
- Send the user one before/after image of the main change: the side-by-side from the
  compare folder.
