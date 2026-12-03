# Highway 1: Kalona → Iowa City — Game Plan

A tiny, private, chaotic arcade driving game set on one real stretch of road:
**Iowa Highway 1, from the IA-22 four-way stop in Kalona to the US-218 / IA-27
interchange on the edge of Iowa City.** It's built for fun with a few friends.
It's not for sale and not meant to be polished like a product.

---

## 1. Decisions so far

| Question | Decision | What it implies |
|---|---|---|
| Platform | **Windows download** | Godot export to a single `.exe`, zipped and sent to friends |
| Core fun | **Chaotic arcade** | Fun over realism; physics tuned for feel, not accuracy |
| Who builds | **Claude writes most of it** | Code-first, text-based engine; you playtest and supply local knowledge |
| Road accuracy | **Real layout, stylized look** | Curves, hills, and crossroads come from real map and elevation data; low-poly art |
| Endpoints | **Kalona (IA-22) → US-218/IA-27 interchange** | All rural two-lane; no city to build |
| Scale | **True 1:1** | About 15 mi / ~24 km; a full run is ~10–15 min |
| Multiplayer | **Solo only** | Local high scores; no servers or netcode |
| Chaos | **All of it**: buggies & farm traffic, cops & deer, smash-for-points, weather/time-of-day | Big content list, so strict phasing (§7) |
| Cars | **1998 Ford Windstar, Toyota Tercel, Acura Legend** | Three handling archetypes (§4.2) |
| Win condition | **Score attack** | Points for chaos, plus a finish bonus for reaching Iowa City |
| Consequences | **Wreck or bust = run over** | Car health and wreck rules matter; see the 1:1 tension in §4.4 |
| Hardware | **Must run on a potato** | Godot Compatibility renderer, low-poly, fog, aggressive streaming (§5.4) |
| Timeline | **ASAP prototype** | v0.1 is "drive the real road in a box"; chaos is layered on afterward |

---

## 2. Tech stack

| Piece | Choice | Why |
|---|---|---|
| Engine | **Godot 4.6.3** (pinned in CI) | Free (MIT). Scenes and scripts are plain text, so Claude can write and diff everything. Small one-file Windows exports. Has an OpenGL 3.3 "Compatibility" renderer that runs on old integrated graphics. |
| Language | GDScript | Built in, readable, fast iteration; no C# toolchain needed |
| Physics | Godot's built-in Jolt physics + a **custom raycast car** | Godot's stock `VehicleBody3D` is finicky. A raycast car (4 spring rays + simple tire grip) is the standard arcade approach and easy to tune per car. |
| Data pipeline | Python (`numpy`, `shapely`, `pyproj`, `rasterio`) | Runs once to turn map and elevation data into baked game files that are committed to the repo |
| 3D models | Procedural meshes in Godot for props; Blender (free) Python scripts for the 3 cars and hero landmarks; CC0 packs (Kenney, Quaternius) as placeholders | You have no assets. Boxy '90s cars are ideal for scripted low-poly modeling. |
| Builds | GitHub Actions: headless Godot export → `.zip` attached to a GitHub Release | Every push to `main` produces a downloadable build, so nobody needs Godot installed |
| Tests | A small headless GDScript test runner and pytest (pipeline), plus an **autopilot QA bot** (§6) | I can't feel the game, but I can verify a lot automatically |

**Rejected:** Unity (heavier, editor-centric, worse on potatoes) and Unreal (overkill).
A web build was rejected at first because you chose a Windows download; v0.9 added one (on Railway, with a shared leaderboard) alongside it.

---

## 3. Building the real road (the "real layout" part)

### 3.1 Data sources (all free)

| Data | Source | Used for |
|---|---|---|
| Road centerline and crossroads | **USGS National Transportation Dataset** for Iowa (public domain, TIGER-based) | Exact curve geometry of Hwy 1 and the 29 crossroads on it, with names (Johnson-Washington Rd, 540th St, 500th St, Hazelwood Ave, Sharon Center Rd, Naples Ave, …). *Used instead of OpenStreetMap: it's reachable from the cloud dev environment and needs no API.* |
| Buildings and trees | **USGS 3DEP lidar** point clouds (the 2019 eastern Iowa flight, via the public `usgs-lidar-public` Entwine copy on AWS) | Every farmhouse, barn, machine shed, grain bin and tree line along the road, where it really stands, at its real size (`tools/bake_lidar.py`). *Used instead of OpenStreetMap, which is blocked here.* |
| Creeks, city limits, county line | **USGS National Hydrography Dataset** and **Governmental Units** | The names on the creek, county-line and Iowa City signs (`tools/bake_places.py`) |
| Elevation | **USGS 3DEP**: 1/3″ (~10 m) tile `n42w092` (covers the whole route; confirmed downloadable), plus 1 m lidar from the `IA_EasternIA_2019` project for the road profile | Rolling hills, crests you get air off, ditches, creek valleys |
| What's growing where | **USDA Cropland Data Layer** (30 m) | Real corn fields vs. soybeans vs. pasture, placed where they actually are. *Not yet: its host is blocked here, so crops are still a made-up patchwork (§9).* |
| Landmarks and "vibe" | **You**: a list, photos, and ideally a passenger-shot phone video of the drive | The "hey, that's ___" moments the data can't provide |
| Eyeball reference only | Google Street View / Iowa aerial imagery | Checking sign placement, tree lines, and farm layouts. Never copied into the game (licensing). No dashcam video is coming, so Street View is the main reference for Phase 5. From the cloud environment it needs a Google Maps API key (§9). |

### 3.2 Pipeline (`tools/`, run once, outputs committed)

Built in Phase 0:

1. `sources.py`: downloads the Iowa road dataset once (~190 MB, cached), and reads just the route's window of the elevation tile over HTTP.
2. `bake_route.py`:
   - project everything to UTM 15N (meters), with the **origin at the route midpoint** so no point is more than ~12 km from the origin (avoids float jitter at the far end);
   - find IA 1 between the IA-22 four-way stop in Kalona and the stop light at Mormon Trek Blvd in Iowa City (the lines are the northbound stop lines), keeping 188 m of road before the start line and 300 m past the finish (Phase 7; it used to run to the US-218 crossing);
   - where IA 1 is divided (through the Kalona intersection and the last half mile before 218), run the road down the middle of the median;
   - resample the centerline every 2 m and smooth it;
   - **fill bridge dips and smooth the elevation profile.** The bare-earth elevation model has bridges removed, so creek crossings and the 218 overpass show up as pits; filling them gives a max grade of 6.2%, which is realistic;
   - find the crossroads (name, side) and the filled-in "bridges";
   - write `game/data/route/`: centerline + crossroads (`route.json`), plus 1,144 terrain tiles with the road bed and ditches carved in.
3. `preview_route.py`: writes a top-down map and an elevation-profile PNG to `docs/route-preview/`. **You check it: "does this look like the road?"**
4. `bake_places.py` (Phase 5): creek, county and city names; the city limits (Phase 7).
5. `bake_streets.py` (Phase 7): the side roads and town streets within 700 m, and their verges in `terrain_dist.bin`.
6. `bake_lidar.py` (Phase 5): buildings, trees and farmyards (lawns all through town); since v0.9.5 each building's roof (gable, flat or one slope, ridge and eaves) and the tidying (trees out of buildings, yard lights).
7. `bake_aerial.py` (v0.9.5): each roof's color from the 2015 aerial photos in the USGS US Topo maps (`aerial.py` reads them out of the PDFs).

Still to come: crop data (`fetch_cdl.py`, Phase 5) and passing / no-passing zones (Phase 2).

### 3.3 In-game world

- **Road**: two 12 ft lanes, shoulders, double-yellow and dashed center lines matching the real passing zones, and ditches on both sides. Ditches are a key gameplay feature (jumps and wrecks).
- **Terrain**: 256 m chunks generated from the heightmap, with the road corridor cut and filled into it.
- **Fields**: corn as instanced card rows (MultiMesh), with height and color varying by season; soybeans as low green rows; pasture with fences.
- **Farmsteads**: procedural house, barn, silo, and machine shed, placed at OSM building clusters along the road.
- **Signs**: real crossroad names and mile markers.
- **Horizon**: coarse ground (64 m grid, from the same elevation data) reaches 4.4 km past the road on every side, under the detailed corridor. Summer haze thickens from 450 m and is total at 3 km, and everything streams in where the haze already hides it.

---

## 4. Game design

### 4.1 The loop

Pick a car → pick a condition → start at the Kalona four-way stop → drive north and cause chaos for points → **reach the US-218 interchange for the finish bonus**, or wreck or get busted trying → see the results screen and your best score for that car + condition → "one more run."

### 4.2 The cars

The stats below are approximate, for flavor; tuning is for fun.

| | 1998 Ford Windstar | Toyota Tercel | Acura Legend |
|---|---|---|---|
| Real-ish specs | 3.8 L V6, ~200 hp, ~4,000 lb, FWD | 1.5 L I4, ~93 hp, ~2,000 lb, FWD | 3.2 L V6, ~200–230 hp, ~3,500 lb, FWD |
| Feel | Heavy boat. Top-heavy, so yank it and it **rolls**. Wind gusts push it around. | Slow and light. Nimble, and launches off crests. | Fastest and grippiest. Smooth. |
| Durability | High: plows through fences | Low-ish, but the engine never dies (body panels do) | Medium |
| Score multiplier | ×1.2 | **×1.5** (hardest car) | ×1.0 |
| Signature damage | Sliding door and hubcaps fly off | Bumpers and mirrors | Hood and trunk lid pop open |

### 4.3 Scoring (starting values, to be tuned)

| Event | Points |
|---|---|
| Mailbox | 50 |
| Fence section | 25 |
| Round hay bale (they roll!) | 100 |
| Plowing through corn | 5 per meter (slows you down) |
| Airtime (crest or ditch jump) | 100 per 0.5 s |
| Near-miss with oncoming traffic | 250 (and fills the boost) |
| Close pass: squeezing past something in your lane | 100 (and fills the boost) |
| Clean pass: buggy / tractor / combine | 150 / 200 / 400 |
| Escaping a cop | 1,000 |
| Crossing the county line with the Washington County deputy on you (the deputy gives up: "jurisdiction bonus") | 2,000 |
| A deer in your path that you miss | 100 |

- **Combo**: events chained within ~4 s raise a multiplier (up to ×5). Any hard hit resets it.
- **Boost**: near misses and close passes fill a meter; hold Shift (or B) to burn it for a hard shove and a higher top speed. It's how you lose a cop (§4.5).
- **Finish**: reaching the 218 interchange multiplies the whole run by ×1.5, plus a time bonus under par.

### 4.4 Wrecks, and the 1:1 problem

The run ends when:

- car health hits 0 (impact damage scales with collision force);
- the car is on its roof or side for more than 3 s;
- you're **busted** (the cop is close and you're slow for a few seconds);
- you hit a **buggy**. That's an instant run over, shown as a fade-out with no ragdolls or carnage. It keeps the game funny and tense rather than gross.

**Tension I want to flag:** with a 1:1, 12-minute road, a wreck at mile 13 would hurt if the game were "finish or nothing." My resolution: **points bank as you earn them.** A wreck ends the run, but your score stands. You only lose the unbanked combo and the ×1.5 finish multiplier, which makes "survive to Iowa City" the risk-reward call. Two more pieces:

- **Stuck in a ditch but not wrecked** → "tow truck": respawn on the road, −500 points, combo reset. This is not a run-ender.
- **Practice mode** (cheap to add): start at any mile marker; scores aren't saved. It's needed for development anyway.

### 4.5 Traffic and hazards

- **Oncoming and same-direction traffic**: cars, pickups, semis. Passing on a two-lane road with oncoming traffic is the core tension.
- **Amish buggies**: ~8–10 mph, hugging the right edge, with an orange slow-moving-vehicle triangle and lanterns at night. Densest near Kalona.
- **Farm equipment**: tractors with wagons; **combines wider than a lane** in harvest (you have to use the shoulder or the other lane); grain trucks pulling out of field entrances.
- **Cops**: the Washington County deputy at the south end and Johnson County north of the line. Speed traps sit hidden at farmsteads and crossroads. Passing one well over the 55 mph limit triggers a chase. A deputy drives a little faster than your car can, so you can't just floor it: you lose them with the boost.
- **Deer**: dusk and night, near creeks and tree lines. A collision means big damage.

### 4.6 Conditions (each has its own high-score table: 3 cars × 5 conditions)

| Condition | What changes |
|---|---|
| Summer afternoon (default) | Tall green corn, full grip |
| Harvest dusk | Brown corn and stubble fields, combines and grain trucks, more deer |
| Night | Headlights only, buggy lanterns, deer ×3 |
| Thunderstorm | Rain, wet grip, lightning, wind gusts (bad news for the Windstar) |
| Winter | Snow, black-ice patches on bridges and shaded spots, snowplows, whiteout fog |

All five run on the same road and assets. A condition is just a data file (palette, fog, grip multiplier, traffic mix, deer rate, particles), so they're cheap to add.

### 4.7 Radio

To avoid bundling copyrighted music, **drop your own `.mp3` or `.ogg` files into a `radio/` folder next to the `.exe`** and the in-game radio plays them. You can record fake local ads and DJ bits yourself. Each friend brings their own playlist.

---

## 5. Architecture

### 5.1 Repo layout
```
Driving-Game/
  PLAN.md
  tools/                  Python data pipeline (§3.2) + pytest
  game/                   Godot project
    project.godot
    data/route/           baked road, POIs, terrain/crop tiles (committed)
    data/cars/            VehicleStats resources (one per car)
    data/conditions/      Condition resources (one per weather/time variant)
    scenes/  scripts/  assets/  tests/
  .github/workflows/      build-windows.yml (export + release)
```

### 5.2 Main systems
- `RouteData`: loads the baked centerline and POIs; answers "where is mile X?" and "what's my route distance?"
- `WorldStreamer`: loads and unloads road and terrain chunks within ~1.5 km of the car.
- `RoadBuilder` / `TerrainChunk` / `PropPlacer`: procedural meshes, MultiMesh corn, fences, mailboxes.
- `Vehicle` + `VehicleStats` + `DamageModel`: raycast car, per-car tuning, health, dents, detachable parts.
- `TrafficDirector`: spawns and despawns AI ahead of and behind you along lane paths, capped at N active vehicles.
- `Cops` (traps and chases, with `Pursuit` for the rules and `CopDriver` at the wheel), `Deer`, `ScoreKeeper` (event bus), `RunManager` (start → driving → finish/wreck/bust), `HighScores` (saved to `%APPDATA%`).
- `Conditions`: applies a condition's palette, fog, grip, and traffic mix.

### 5.3 Controls
Keyboard and Xbox-style gamepad from day one, both handled natively by Godot. Steering-wheel support is a stretch goal.

### 5.4 Potato performance budget
- **Target: 60 fps at 720p on an Intel UHD 620-class laptop.**
- Compatibility (OpenGL 3.3) renderer. Flat-shaded low-poly models sharing one palette texture, so draw calls stay very low.
- No real-time shadows (blob shadows under cars). The plan was shadows on the "High" preset, but in the Compatibility renderer they wash out the lighting (Phase 6).
- MultiMesh for corn, trees, fence posts, and mailboxes. A prop only becomes a physics body when the car gets close.
- Fog hides streaming. Chunks load by route distance, not raw radius. Far-off terrain and road use lighter meshes, and signs past 1.1 km aren't drawn.
- `--benchmark` drives for 40 s and prints fps, draw calls and triangles, to check a change (or a friend's computer) against the budget.
- Low/Med/High presets plus a resolution-scale slider (Settings, v0.6; **F2** still cycles the scenery detail).
- **The v0.5 scenery's cost** (`--benchmark` on CI's software renderer, same machine, same day):

  | | v0.4 | v0.5 | v0.5, F2 half |
  |---|---|---|---|
  | Start, Kalona | 17 fps, 99k triangles | 15 fps, 144k | n/a |
  | Mid-route woods (mile 6) | 22 fps, 84k | 12 fps, 186k | 15 fps, 136k |

  A software renderer is the worst case: any real GPU draws 200k triangles without noticing. The real check is a friend's weakest PC (§9).
- **The v0.7 additions' cost** (streets, power lines, the sky, tire marks; the same software renderer, v0.6 and v0.7 side by side): Kalona 14 → 15 fps (233 → 236 draw calls), mile 6 13 → 12 fps (187 → 211 draw calls). About the same.

---

## 6. How I verify things (since I can't play it)

- **CI export on every push**: if the Windows build doesn't export, it doesn't ship.
- **Unit tests**: scoring, combo rules, wreck rules, route lookups, pipeline math.
- **Autopilot QA bot**: a headless run that drives the whole 15 miles on the centerline at speed. It fails the build if the car ever falls through the world, hits a gap between chunks, or the route breaks. It also logs worst-case frame time and active-body counts.
- **Screenshots** of key spots, rendered with software OpenGL in CI, so we can compare looks without you launching anything.
- **You** handle feel: steering, speed, how hard the Windstar rolls, whether a crest gives good air. Your playtest notes are the tuning loop.

---

## 7. Phased roadmap (ASAP prototype first)

Each phase ends with a **zip you can send to friends**. Nothing past a phase gate starts until that phase is fun.

### Phase 0: Skeleton and data ✅
- Godot project, CI Windows export, a GitHub Release with a "hello Iowa" build.
- Data pipeline fetches road and elevation data and bakes the route. **You review the preview map and elevation profile.**
- The "hello Iowa" build is a flythrough camera driving the real road at an adjustable speed, with street-name signs, mile markers, and a trip HUD.
- What the data says: the start line to the finish line is **15.14 mi**. The route climbs ~100 ft out of Kalona, rolls at 750–800 ft for 8 miles, drops into a two-mile flat creek bottom around mile 9–11, and climbs again toward Sharon Center.

### Phase 1: v0.1 "Drive the real road" ⭐ the ASAP prototype
- A real Hwy 1 road mesh on real terrain, with ditches and fog.
- One placeholder box car with the arcade raycast physics; keyboard and gamepad.
- Start at the Kalona four-way stop and finish at the 218 interchange, with a timer, speedometer, and mile markers.
- **Goal: confirm the hills and curves feel like Hwy 1 and the car is fun to throw around.**
- **Built, waiting on your playtest.**
  - What's in it: the raycast car with surface grip (asphalt, gravel shoulder, grass), front-wheel drive, a handbrake and reverse, and an automatic hold on hills. Plus chase, hood, far-chase and drone cameras, a synthesized engine sound, the clock and saved best time, and "back on the road" and restart.
  - Measured in the automated test drive: 0–60 mph in 7.7 s, a 70 mph run takes 13:10, and the 123 mph limiter is reachable.
  - The autopilot drives all 15 miles at 70, 100 and 120 mph without leaving its lane. The hooligan stress test (90–110 mph with random handbrake, full lock and panic stops) hasn't broken the physics.
  - Finding: the smoothed road profile never launches the car, even at 118 mph. Air will have to come from ditches (Phase 2) and from your "hill that gives you air" spots, which can be sharpened in the bake.

### Phase 2: v0.2 "Chaos core"
- Score and combo system, smashable mailboxes, fences, and hay bales, corn plowing, airtime.
- Health and the wreck/run-over rules, a crash cam, a results screen, local high scores.
- Basic traffic: oncoming cars, buggies, tractors, and near-misses.
- **Built:**
  - **Handbrake (from playtest feedback).** It now drifts: a quick tap slides the tail 30–45°, a longer pull about 60°, and the car straightens up 2–4 s after you do. Before, the same yank gave 6°.
  - **Scoring.** Mailboxes, pasture fences and round hay bales are placed from a seed, so they're the same every run. Fences only run along pasture and hay ground, and bales sit in hay fields. Corn (instanced, flattens where you plow) grows in the real corn fields. Airtime, near misses, and passing buggies, tractors, slow cars and semis also score. The ×5 combo and finish bonus work as in §4.3.
  - **Wrecks.** The car has health. A hit counts as damage from a 2 m/s instant speed change upward, while normal driving peaks at 0.3 and big ditch landings at 1.8. The run ends on being totaled, rolled for 3 s, hitting a buggy, or a head-on. A crash cam circles the wreck, then the results screen shows the score breakdown, best score and best time. The tow truck costs −500.
  - **Traffic.** Buggies are common near Kalona (half of the slow traffic before mile 5). Traffic brakes for you, and crashed vehicles tumble away as physics wrecks.
  - **Passing zones.** Computed from real sight distance over crests and around bends (275 m, the MUTCD figure for 55 mph). About 29% of the road is no-passing in each direction, drawn as solid or dashed lines. The autopilot only passes on a dashed line.
  - **Tests.** The autopilot now completes the whole run with traffic, passing legally (16:29 at 70 mph, because it waits behind buggies). The hooligan stress test now meets traffic and gets wrecked by it.
- **v0.2.1: sight distance and clipping (from playtest feedback).**
  - **Seeing further.** The world used to stop about 1.3 km out, with the corn ending 200 m ahead and props 800 m out, and you could watch things appear. Now:
    - Coarse horizon ground reaches 4.4 km past the road. It's baked to sit just under the detailed ground, so the two never fight.
    - Haze is total at 3 km instead of 1.15 km.
    - The road shows 2.7 km ahead. Corn lines the road 640 m either way, growing in from 560 m. Props are built 1.2 km out.
    - Traffic appears 2–2.6 km ahead and leaves 900 m behind.
    - The QA drives fail if anything pops in closer than where the haze hides it. Measured: horizon 3.6 km, road 2.7 km, detailed tiles 1.2 km, props 1.1 km, corn 625 m, traffic 1.8 km.
  - **Clipping.** A probe in the QA drives measures overlap between the car's body and wrecks, debris, standing corn and the ground. Before:
    - The car sat inside standing corn for up to 20 s per run.
    - It sat 0.8 m into debris, because smashed props weren't solid to it.
    - It sat up to 0.3 m into crashed traffic, which stayed non-solid for 0.6 s.

    Now:
    - Corn flattens wherever the body touches it.
    - Debris starts clear of the car and is solid.
    - A crashed vehicle is moved off the car before it turns into a solid wreck.
    - The collision box reaches the bottom of the bumpers.
    - Wrecks and debris no longer vanish on a timer, only once you're far away.
    - CI fails on more than 10 ticks of visible clipping. The hooligan test now also drives the mailbox and fence lines and the fields.
  - **Oncoming traffic was missing.** A sign error deleted oncoming vehicles the moment they spawned, so v0.2 only ever had the vehicles placed by `--traffic-near`. Oncoming traffic, near misses and head-ons are real now. The autopilot treats a line of slow vehicles (a car stuck behind a buggy) as one pass: it needs room for all of it and finishes past the last one. Waiting for real gaps, it now takes 19:34 at 70 mph and 18:18 at 110.
  - **Performance.** On the software renderer CI uses, it's 19 fps against v0.2's 20, with the same 1% low and fewer triangles (91k vs 97k), while seeing 2–3× further. A real GPU won't notice.

### Phase 3: v0.3 "The three cars"
- Low-poly Windstar, Tercel, and Legend models with per-car handling, durability, and multipliers.
- Visual damage: dents and flying parts. A car-select screen.
- **Built:**
  - **The cars** (`CarStats.preset()`). Springs, tire stiffness, brakes and the handbrake kick scale with each car's weight and size, so they only differ where they're meant to.

    | | Windstar | Tercel | Legend |
    |---|---|---|---|
    | Weight | 1,830 kg | 930 kg | 1,590 kg |
    | Power, top speed | 200 hp, 110 mph | 93 hp, 103 mph | 230 hp, 139 mph |
    | Feel | soft and top-heavy: leans ~6° in a swerve (others 1°), plus a cosmetic lean | light, nimble | most grip, sits low |
    | Health | 160 | 70, but can't be totaled | 110 |
    | Points | ×1.2 | ×1.5 | ×1.0 |

  - **Models.** Each car's side outline is extruded across its width, with a narrower greenhouse, glass, lights and bumpers.
  - **Damage.** Hits dent the body where they land (the outlines are split finely enough to crumple). Each car loses its signature parts, the one nearest the hit first:
    - Windstar: hubcaps, then the sliding door.
    - Tercel: mirrors, then bumpers.
    - Legend: the hood and trunk lid pop open and flap, and later the hood tears off.

    Lost parts are physics debris. Smoke at 60% damage, as before.
  - **Garage** (car-select screen). The car waits at the start line while the camera circles it. Pick the car and a paint color, with stats and best records shown. It remembers the last pick. Enter / LB goes back to it from the pause or results screen. Records are kept per car.
  - **Engine sounds** differ: the Windstar is lower, the Tercel buzzy, the Legend smooth.
  - **Defaults I picked** (tell me if they're wrong): a 1997 (5th-gen) Tercel sedan and a 1993 (2nd-gen) Legend sedan. Paint colors are from each car's real '90s palette, since I didn't know yours.
  - **Corn (playtest note: too close to the road and not deep enough).**
    - Corn starts 26 m from the centerline, behind a wider grass strip.
    - It fills whole fields. Real clumps (now with a leafy top) fill every corn field within ~100 m of the car, however deep you drive in.
    - Past them, a corn canopy covers the rest of each field to its real edges: a top of leaves and tassels plus walls of stalks. It sinks out of the way near the car.
  - **Tests.** QA drives, drift and stress runs for every car in CI. Unit tests for the car stats and the points multiplier.

### Phase 4: v0.4 "Cops & deer"
- Speed traps, chases, busted, the county-line jurisdiction bonus, deer.
- **Built:**
  - **Speed traps.** Each run hides one Washington County deputy (between Kalona and the county line at Johnson-Washington Rd, mile 1.75) and three Johnson County deputies. They park on the shoulder just past a crossroad, and the spots change every run.
  - **Radar.** Pass within 130 m of a parked cruiser above 72 mph, or hit it, and the chase is on: a banner, lights, a siren. Traffic pulls over for the siren.
  - **The cruisers** are physics cars like yours: white for Washington County, black for Johnson, with a light bar, a push bar and SHERIFF on the doors. The deputy runs you down at up to 130 mph, then sits about 10 m off your bumper. They don't ram. The HUD shows who's after you and how close.
  - **How a chase ends:**

    | What happens | Outcome | Points |
    |---|---|---|
    | You stop (under 10 mph) with the deputy within 15 m for 3 s | **Busted**: the run's over | none |
    | You get 600 m clear for 4 s, or wreck the cruiser | Lost the cop | 1,000 |
    | You cross into Johnson County with the Washington County deputy on you | Jurisdiction | 2,000 |
    | It goes on for 2½ minutes | Outlasted the cop | 1,000 |

    Calling the tow truck mid-chase counts as busted.
  - **Deer.** About 8 crossings a run (5–10), mostly at the creeks where the road bridges them and a few anywhere. They change every run.
    - Come up on one above 30 mph and a herd of one to three breaks out of the corn and bolts across. Each deer paces itself to cross ahead of you, each closer than the last.
    - Sometimes the first one stops dead in your lane and stares, then bolts at the last moment, sometimes back the way it came.
    - **It's fair** (until v0.9.13, when the owner asked for deer that are a real obstacle: they don't wait for you now): hold your speed and line and they all miss you, if only just (QA checks it from both sides at 50, 70 and 110 mph). A deer that can't get across ahead of you in time (say you sped up after passing a buggy) stops at the roadside and crosses behind you. Speed up once they're on the road, or swerve the wrong way, and you'll hit one.
    - A hit does about 1 health per m/s of closing speed (32 at 70 mph) and costs you the combo. The deer tumbles away (no gore). Traffic and cruisers can hit them too.
    - A deer in your path that you miss scores "Deer dodged" (100).
    - Deer come out in daylight for now. Dusk and night (the conditions in §4.6) come later.
  - **Tests.** New QA scenarios run in CI:
    - get busted at a Johnson County trap;
    - outrun the Washington County deputy to the county line;
    - drive through a herd (the first one freezes in the lane), then hit a deer standing in the road.

    The full drives now run with cops and deer, and fail if the autopilot hits a deer. There are unit tests for the chase rules and where deer cross.

### Phase 5: v0.5 "It's *our* Highway 1"
- Your landmarks, real crop placement, farmsteads, real signs.
- The five conditions and the radio folder.
- **Built:**
  - **Every real building and tree along the road, from lidar.** USGS flew all of eastern Iowa with lidar in spring 2019, and the point clouds are public. `tools/bake_lidar.py` reads them for 1 km either side of the road (~1.5 GB, cached) and finds:
    - **2,355 buildings**: 1,258 houses, 151 barns, 878 sheds (machine sheds, hog buildings, shops) and 68 grain bins or silos. Each sits where it really stands, at its real footprint, height and angle.
    - **82,410 trees**: the farmstead windbreaks, fence-line rows and creek woods.

    The lidar only marks ground vs. everything else, so the bake tells them apart itself:
    - A roof sends each laser pulse back once; a bare spring tree sends it back several times (twigs, branches, ground).
    - Roofs are smooth on top, so evergreens (which also return once) don't pass as roofs.
    - Power lines and fences are too thin to count, and anything on a road (bridges, overpasses) is dropped.
    - Bins are round, or small, square and tall.
  - **In the game** (`Scenery`): low-poly houses with gable roofs and windows, red gambrel barns, steel sheds, round bins with cone roofs, leafy trees and evergreens.
    - They're drawn as GPU instances in 512 m blocks that stream with the terrain, with plainer models past 450 m. Blocks are worked out on a worker thread so there's no hitch.
    - Every farmhouse gets a yard light on a pole.
    - Near the car they're solid: crash into a barn or a tree and you'll know it.
    - The corn stops 24 m short of any building, so every farmstead has a yard walled by corn, and hay bales stay out of yards. Deer don't cross where they'd have to run through a farmyard.
    - **F2** cycles the detail (everything / half the trees / none) for slow machines; it's saved.
  - **Real signs** (`tools/bake_places.py`, USGS hydrography and boundaries):
    - **DIRTY FACE CREEK** and **OLD WOMANS CREEK** at their bridges.
    - **JOHNSON COUNTY** at the real county line (mile 1.75).
    - **IOWA CITY, POP 74,828** at the real city limit (mile 14.66).
    - 55 mph signs every four miles once out of Kalona, and IOWA 1 route markers.
  - **The five conditions** (`Condition`), picked in the garage on a new row (▲ ▼ picks car / paint / conditions, ◀ ▶ changes it). Each has its own records per car (summer keeps the old ones).

    | Condition | What changes |
    |---|---|
    | Summer afternoon | As before |
    | Harvest dusk | Low orange sun. Brown corn, and about 45% of the corn fields already cut to stubble. Fall-colored trees. Combines (wider than a lane, header over the shoulder) and grain trucks. Deer ×1.6 |
    | Night | Dark; your headlights (and every other vehicle's head and tail lights, the buggies' lanterns, the cruisers'). Lit farmhouse windows and yard lights. Deer ×3 |
    | Thunderstorm | Rain, wet roads (72% grip), lightning with thunder a moment later, and side gusts that push hardest on tall cars: bad news for the Windstar |
    | Winter | Snow on the fields, roofs and trees; the corn's all in; whiteout fog. 82% grip, and **black ice** (30%) on the bridges and wherever real trees shade the road, drawn as a dark glaze you can see coming. Snowplows |

  - **The radio** (`Radio`): any `.mp3` or `.ogg` in a `radio/` folder next to the game plays, shuffled. **N** skips, **B** turns it off/on (D-pad right/left); the song's name shows at the bottom left. The zip ships with the folder and a note in it.
  - **The autopilot** (and so the QA drives) drives the conditions the way a careful driver would. It leaves more room and slows earlier on a wet or snowy road, slows to 50 mph for ice it can see, and passes a line of slow vehicles whole if there's no room to stop between them.
  - **Tests.**
    - CI runs a full QA drive in every condition: Windstar summer, Tercel harvest, Legend night at 110, Windstar storm, Tercel winter.
    - A new clip-probe category checks the car never sits inside a building.
    - Pipeline tests cover the lidar classification (roofs vs. trees, power lines, oriented footprints, bins, yards) and the creek and city crossings. Unit tests cover the conditions, harvested fields, the traffic mix and the radio.
  - **Not done:**
    - **Real crop placement:** its host is still blocked (§9 Q6).
    - **Your landmarks:** still waiting on your list (§9 Q1). *Done since: Kalona Cheese, below.*

### v0.5.1: after the v0.5 playtest
- **Playtest notes:** "a boost mechanic for near misses, a clearer way to outrun the police", and "the one clear landmark on the run, the Kalona cheese factory" (with a photo).
- **Built:**
  - **The boost** (`Boost`). Near misses fill the meter (bottom right, over the health bar):
    - an oncoming near miss fills 40% of it;
    - a close pass (squeezing past something in your lane within 1.2 m of its mirror) fills 25% and scores 100.

    Hold **Shift** (or **B** on a controller) to burn it. A full meter lasts 4 s: a 0.7 g shove on top of the engine, and the top speed goes up by 56 mph to at most 168 mph. Flat out on a level road (boosting: two boosts back to back, measured in QA):

    | Car | Usually | Boosting |
    |---|---|---|
    | Windstar | 104 mph | 163 mph |
    | Tercel | 96 mph | 156 mph |
    | Legend | 133 mph | 166 mph |

    It shows: a flame out of the tailpipe, the view widens and drops back, and the engine roars.
  - **Losing a cop is now about the boost.**
    - A chasing deputy drives 9 mph faster than your car can go flat out (up to the cruiser's 130 mph). Flooring it won't shake them; they slowly reel you in.
    - Two full boosts get you clear, in any car.
    - Lost now takes 400 m clear for 4 s (was 600 m).
    - When a chase starts, a hint says how.
  - **Kalona Cheese** (`Landmarks`, `data/routes/highway1/landmarks.json`): the Kalona Creamery since 2017, on the corner of 540th St SW, 3.9 miles up. It's built by hand from your photo, sized and placed off the lidar:
    - the red brick store a story and a half tall, KALONA CHEESE across its steep gray gable;
    - the one-story front under a gray shingled mansard, with the black KALONA CREAMERY sign over black double doors;
    - behind it, the plant: a concrete-block wing, the old plant under a tan roof, the brick smokestack, three steel silos and the big metal plant buildings.

    The windows and the sign light up at night, the roofs take the snow, and it's solid. The lidar bake had left the store out (it stands within 14 m of the road, where the bake drops what it takes for road clutter) and called the plant's tanks trees. The corn, fences and deer now keep clear of it.
  - **Tests.**
    - A new QA scenario, run for every car in CI: a deputy on your tail at your top speed, then two full boosts. Each loses the deputy 27–33 s into the chase.
    - The stress test now boosts at random.
    - Unit tests cover the meter, the boosted top speeds, the deputies' speed, close passes, and where the landmark stands (clear of the road, nothing of the lidar's left inside it).

### Phase 6: v0.6 "Polish"
- Engine and crash audio, menus, graphics presets, controller rumble, practice mode, a title screen, and anything that makes your friends laugh.
- **Built:** all of it.
  - **A title screen.** The car you drove last cruises up Highway 1 on its own, in the conditions you drove in, with the camera circling it and the radio on. The menu: Drive, Practice, Records, Settings, Quit.
  - **Menus everywhere** (`Menu`, `Menus`). Keyboard, gamepad and mouse all work: ▲ ▼ picks, ◀ ▶ changes a setting, Enter / A chooses, Esc / B goes back.
    - **Esc (or Start) opens the pause menu** instead of quitting: Resume, Restart the run, Change car, Settings, Quit to the title screen, Quit the game.
    - **The garage** goes back to the title with Esc.
  - **Settings**, saved as you change them (`Settings`, `user://settings.cfg`):

    | Setting | Choices |
    |---|---|
    | Graphics | Low (slow PCs) / Medium / High |
    | Resolution | 50–100% of the window, for the 3D |
    | Scenery | Everything / half the trees / off (still **F2** in a run) |
    | Display | Window / full screen |
    | Volume | Overall, car and effects, radio (0–100%) |
    | Controller rumble | On / off |

    The presets:
    - **Low:** 75% resolution, half the trees, plainer models past 300 m, half the rain and snow.
    - **Medium:** what every build so far has drawn.
    - **High:** 2× anti-aliasing, and detailed buildings and trees out to 800 m (not 450).

    No sun shadows after all: in the Compatibility renderer they wash the lighting out, and the cars have their blob shadows.
  - **Practice mode.** Pick a car, conditions and where to start: Kalona or any mile up the road (named for the crossroad there). The clock and scoring run as usual, but nothing's saved, and the HUD and results say PRACTICE.
  - **Records.** A table of your best score and time for every car in every condition.
  - **Sound** (`Sfx`, `CarFeel`). All synthesized, no audio files:
    - crashes (a thump, crumpling metal and bits falling, louder the harder);
    - a clang for mailboxes, a crack for fence rails, a thud for hay bales and for landing a jump;
    - a whoosh on a near miss;
    - tires squealing in a slide on the asphalt (crunching on gravel and grass);
    - a roar on the boost;
    - **a horn** (H or RB) for each car: the Windstar's low, the Legend's in between, and the Tercel's a "meep".
  - **Controller rumble:** crashes (by how hard), smashes, landings, near misses, and a buzz while boosting.
  - **For laughs:**
    - **The horn scares deer.** Lean on it and the deer up ahead spook: one frozen in the road bolts for the nearer ditch, ones on their way turn tail.
    - **Every run gets a title** on the results screen, from how it ended and what happened. "The horse saw that coming." "Minivan gymnastics: a perfect 10." "Unlicensed combine operator: 420 m of corn." "Federal mailbox offender (9 counts)." "The Dukes of Washington County." "Hauling cheese curds." "Drove it like a rental."
  - **Tests.**
    - `--qa-menus` clicks through the whole flow the way a player would, and CI runs it. The flow: title, settings, records, a practice run from mile 4 (gas, horn), the pause menu, Change car, back to the title, a real run, pause, quit to the title.
    - Unit tests cover the settings (presets, steps, saving), a menu's keys, practice runs saving nothing, the sounds, the horn spooking deer, and the run titles.

### Phase 7: v0.7 "Graphical polish"
- After the v0.6 playtest: "focus on graphical polish, and move the starting location back slightly so it starts at the 4 way stop in Kalona and extend the end of the run so it finishes at the first stop light in Iowa City", and the corn "can pop in and out in a wave motion". The start should show the 4-way stop explicitly: a stop sign, and you accelerate through the intersection.
- **Built:**
  - **The corn wave, fixed.** The corn canopy used to sink into the ground around the car, where the detailed clumps are. Its grid is 16–32 m, too coarse for that: whole triangles tilted up through the clumps as the car went by, so the corn seemed to pop in and out in a wave. Now the canopy is cut away per pixel within 84 m of the car, and the clumps stand out to 92 m and sink under the canopy by 100 m.
  - **The real start and finish.** The bake now finds both ends from the cross streets (`tools/config.py`): the run goes from the northbound stop line at the IA-22 four-way stop in Kalona (12 m short of the middle of the intersection) to the stop line at Mormon Trek Blvd, the first stop light in Iowa City, past the US-218 interchange: 15.37 miles. The origin is pinned, so the buildings, trees and landmark keep their places; `bake_lidar.py --extend` re-baked just the lidar tiles near the new end (257 more buildings, 2,600 more trees).
  - **The 4-way stop** (`Intersections`). You start stopped at the stop sign, your bumper at the line. Stop signs with ALL WAY plates and street-name blades on all four corners, stop lines across every lane, and an Amish buggy waiting its turn on E Ave. A checkered KALONA · START banner over the line.
  - **The stop light** at Mormon Trek: signal heads on mast arms over every approach, cycling green, yellow, all red, then the cross street (never green both ways). An IOWA CITY · FINISH banner over the stop line.
  - **Side roads and town streets** (`tools/bake_streets.py`, `Streets`). Every road within 700 m of the highway from the road data: paved in town and on the highways (IA 22 gets a dashed center line, Mormon Trek four lanes), gravel out in the country (two paler wheel tracks), and private lanes. They sit just above the ground, and where they cross the highway's ditch they ride a fill up to the highway's level; their ends follow the edge of its pavement. They stream in with the terrain, with colliders that grip like asphalt or gravel, so you can drive down them. The grass verges run along them and the corn keeps off them.
  - **Towns** are lawns and houses: no crops inside the Kalona and Iowa City limits (`bake_places.py` writes the city outlines). Farmyards get mown lawns around the buildings too.
  - **Power lines** (`PowerLines`): wooden poles every 46 m just inside the fence, with crossarms, insulators and three sagging wires. The line crosses the road at a crossroad every few miles and steps aside for crossroads, streets, bridges and the landmark. The poles are solid.
  - **The sky** (`sky.gdshader`): clouds for each condition (fair-weather in summer, lit orange at harvest dusk, overcast in the storm and winter), the sun or moon, and stars at night.
  - **Tire marks and dust** (`TireMarks`): black skid marks when the tires slide on the asphalt, ruts in the gravel and grass, and dust off gravel and dirt, smoke from a hard slide, spray in the rain and snow in winter. The Low preset halves the dust.
  - **Tests.** Unit tests cover the stop-line-to-stop-line route, where the car starts, the 4-way stop, the light's cycle, the streets (meeting the highway at its edge and level, never under the ground, the lookup, the surfaces), no crops in town, the power line, the tire marks and the clouds; Python tests cover the street bake. The QA drive also checks streets don't pop in (they arrive ~1.3 km out). Every QA drive and scenario passes, and the frame rate is about what v0.6's was (§5.4).

### v0.7.1: after the v0.7 playtest
- "There are no driving motor noises... we're missing the acceleration, tire squeal, etc." (the horn, near misses and sirens were fine).
- **Why:** the engine was there, but nobody could hear it. Measured off the audio bus: about 20 dB under the horn in the range laptop and TV speakers play (above ~250 Hz). Its note was mostly a 30–140 Hz hum, two-thirds of its energy below that range, with a DC offset eating headroom. The tire squeal only came in for big sideways slides, and quietly.
- **Fixed** (`EngineSound`, `CarFeel`):
  - **The engine** is built from two wavetables of harmonics per car (mellow off the throttle, bright and buzzy on it), firing at 40–270 Hz (times each car's note), with intake hiss. Flat out it's ~5 dB under the horn on small speakers; idling ~15 dB under. The Tercel's little four buzzes higher than the Legend's V6, and the note drops at each upshift.
  - **The tires:** a louder two-tone screech in slides, hard stops from speed and full-throttle launches on the asphalt; gravel crunches whenever you're on it; road roar and wind rise with speed.
  - Both restart themselves if anything ever stops their audio.
- **Tests:** the engine and tire levels are checked against the horn's in the small-speaker range, for every car (it would have caught this).

### v0.7.2: after the v0.7.1 playtest
- "There is clipping on the vehicle tires where they move through the side of the car. Can we work on stress testing the vehicle models? Additionally, I'd like a full dash when using the in car view that includes speedometer, other gauges, etc."
- **Why the tires clipped:** the bodies had no wheel arches. The drawn wheels followed the suspension up past where the body ends, and steered out through the fenders, with the body leaning as much as 8.6° on top of that. Swept through every pose, the old models had tires through the body in nearly all of them (4,600 to 10,000 crossings per car).
- **Fixed** (`CarModel`, `ModelCheck`):
  - **Wheel arches** cut into every body, sized for each tire at full steering lock, with the suspension at its worst and the body leaning its most, plus a dark wheel well behind each so you can't see through the car.
  - The drawn wheels rise at most 4 cm above where they rest (`VISUAL_BUMP`), and the lean is capped (4° of roll, 1° of pitch, an ellipse of the two). Dents leave the arches' edges alone.
  - **`ModelCheck`** tests every tire edge against every body triangle, and every body edge against the tire. The unit tests sweep each car (and both cruisers) through steering lock to lock, the suspension from hanging to fully compressed, hard leans every way, and beaten in from all round: 0 crossings now. The drift and stress QA runs check the live car too, many times a second while it's thrown around (none allowed).
- **The in-car view** (`Cockpit`, `Gauges`): camera mode 2 (C or Y) puts you behind the wheel, replacing the hood camera there (the hood view moved to the end of the cycle).
  - **The dash** for each car: the Legend's has a big tachometer, a 160 mph speedometer, fuel, temperature and oil pressure; the Windstar's a wide minivan cluster; the base Tercel's no tachometer. An odometer (each car's own miles), a trip meter from Kalona, the gear, and warning lights (check engine, brake, high beams, low fuel, boost).
  - **The gauges work:** the speedometer and tach follow the car, the fuel runs down on the way to Iowa City (fastest in the Windstar), the temperature climbs as the engine warms and again as the car gets beaten up. The steering wheel turns with the front wheels. The radio shows the dash clock (set by the condition) and what's playing. The gauges glow at night.
  - Around it: the binnacle, the center stack, vents, glovebox, wood trim in the Legend, the windshield pillars, the mirror and the doors. The top of the body under the cabin is hidden in this view (it would be a floor at window-sill height).
- **The storm's gusts follow the run's seed** (`Weather`), like traffic, cops and deer, so a test run repeats exactly. They were random every run, and the Windstar's thunderstorm QA drive varied from about 20:30 to over 25:00 (its limit) depending on how they shoved it. Lightning and the rain's hiss stay random. Players still get different gusts each run.
- **Tests:** the model sweeps above; the driver can see the speedometer, odometer, tachometer and radio past the wheel and the body in every car (a check that catches the floor in the way); the gauges follow the speed, fuel, temperature, steering, gear, lights and clock.

### Phase 8: v0.8 "Highway 22 to Wellman"
- After v0.7.2: "let's plan one more route, which a user could choose. That route would run from Kalona to Wellman on Highway 22." Picked: finish at 8th Ave in downtown Wellman (where it stops for IA 22), choose it on a Route line in the garage.
- **The route.** From the same 4-way stop in Kalona (IA 1 and IA 22), starting in the intersection itself pointed west (see below), 6.75 miles west to 8 m short of 8th Ave in Wellman:
  - Larch, Kola, Kiwi and Juniper Ave, 120th St, Hickory and Gum Ave;
  - Ramsey Creek (mile 1.25), the English River (2.30, a 92 m bridge and its wooded valley) and Lime Creek (3.60), each signed at its bridge;
  - Mid-Prairie High School (6.0, below);
  - Wellman's city limit (pop 1,524) at mile 5.69, then its avenues, 1st to 8th.
  - It's all Washington County: two deputies (Highway 1 has four, over twice the miles), no county line to drag them over.
  - Par for the time bonus is 6:40 (Highway 1's 15:00, the same pace per mile).
- **Built:**
  - **The tools take a route** (`tools/config.py` ROUTES, `--route=<id>` on every script): the highway, the cross street at each end, search hints, the origin, the stop lines, no-passing at each end, the watersheds. Each route bakes into `game/data/routes/<id>/`; Highway 1 moved there, and re-baking it gives the same bytes.
  - **IA 22, baked from the same sources:** the road and terrain (571 tiles), the horizon, the creeks and city limits, 148 street pieces (Kalona's and Wellman's streets, the gravel roads), and from the lidar 2,066 buildings (1,220 houses, 85 barns, 700 sheds, 61 grain bins) and 72,000 trees.
  - **Two fixes the new route turned up in the bake:** IA 22 runs right along Wellman's city line for half a mile, which would have put up a dozen city limit signs (now the road counts as in town within 25 m of it, and short stays don't count); and named rivers through their own water weren't counted as creeks, which also gives Highway 1 its missing Old Mans Creek sign (mile 9.8, at its 66 m bridge; deer cross there now too).
  - **The game picks a route** (`Routes`): the garage's top line; changing it rebuilds the world for it (the game reloads, the garage opens again on the new route) and it's remembered. The HUD, menus, results ("Made it to Wellman"), run titles, route markers (WEST over IOWA 22), the finish banner (WELLMAN · FINISH), stop signs for 8th Ave (no lights), speed traps, the fields' section lines and the time bonus's par all come from the route. Each route keeps its own records; Highway 1's keep their old keys.
  - **Real bridges** (`Bridges`, after the owner's Street View of the English River bridge): where the road crosses a creek or river 3 m or more up there's a concrete deck with square edges (in the road mesh, in place of the grass foreslope), galvanized guardrails on posts along both edges and 25 m past each end (solid: you bounce off), and black-and-yellow end markers at the four corners. Under the ones over a creek the bake now leaves the real ground instead of filling it up to the road, and the creek's water runs along its real course (`places.json` "streams", from the NHD) under the deck. Highway 22 has four (Ramsey Creek, the English River's 92 m bridge 7.8 m up, its overflow channel, Lime Creek), Highway 1 four (Old Mans and Old Womans Creeks, one more, and the bridge over US 218, which keeps its fill since US 218 isn't drawn). The 1 m dips stay culverts. Named creeks' banks are grass, not crops, 25 m each side; nothing roadside (mailboxes, fences, signs, speed traps) stands on a deck, and deer cross short of the rails.
  - **Deputies keep a safe distance:** they followed 10 m back at any speed, and at 108 mph on IA 22 one rear-ended a Legend braking for the S-curve into the English River valley and totaled it. Now they hang back 10 m plus 0.45 s of their speed (~30 m at highway speed).
  - **Mid-Prairie High School** (the owner's second landmark, with Street View and a photo of the front): 1634 Highway 22, a mile east of Wellman, up the slope on the north side of the road. Built by hand like Kalona Cheese (`Landmarks`, `data/routes/highway22/landmarks.json`), sized and placed off the lidar:
    - the main building, turned 23 degrees off the road like the real one: two stories of red brick with bands of windows across the front, the round glass-and-brick entrance between its two halves with a canopy over the doors, one-story wings round the back and sides, the gym (brick, tan above) behind its glass lobby, and the greenhouse along the east end (its grow lights glow at night);
    - the flagpole on the lawn out front, the Stars and Stripes over Iowa's flag;
    - the gray front building nearest the road (light gray panels under a dark band, a tall glass entrance), and the bus barn out back;
    - the parking lots with the day's cars and pickups (solid), the lot lights, the drive across the front, two entrances down to IA 22 built up across the ditch, and the sign by the road: MID-PRAIRIE HIGH SCHOOL, HOME OF THE GOLDEN HAWKS.
    - The site falls about 5 m toward the road, so each wing stands on the ground at the middle of its front. A landmark's `clear` rectangles can now be turned with the building, so clearing the lidar's boxes leaves the trees on the lawn out front.
  - **The start, straight out of the 4-way stop** (the owner: "the car starts going through the intersection by driving north toward Iowa City. The car should be positioned to drive West toward Wellman, straight out of the intersection"): it already came in from the east on E Ave, but from the stop line the start looked just like Highway 1's. Now the start line is 12 m past the middle of the intersection (`start_stop_line_m` -12; the road and everything along it are unchanged), so you start in the intersection pointed west with nothing to cross before Larch Ave. Right out of it on both routes: a route marker (WEST over IOWA 22, NORTH over IOWA 1), then the miles to go (WELLMAN 7, IOWA CITY 15). And a finish on Highway 22 says WELLMAN!, not IOWA CITY!
  - **The cars, after photos of the real ones** (the owner: "I've noticed some clipping and seen things like the windstars windows standing out from the body. I'm going to insert reference pictures for all the vehicles and would like to start bringing the models closer to those vehicles in real life", with photos of a 1998 Windstar, a 1993 Legend sedan and a 1997 Tercel coupe). `CarModel` builds each body from two side outlines (the lower body and the greenhouse) measured off the photos and the real cars' dimensions, now carried across the car properly:
    - the sides follow each car's cross-section (tucked in at the sills, full at the shoulders, leaning in above the beltline), the corners round off at the nose and tail, and the hood and roof crown up in the middle;
    - the side glass is part of the greenhouse's sides, flush, between real pillars: the Windstar's black B, C and D pillars and privacy glass behind the front doors, the Legend's chrome window surrounds and little rear quarter windows, the Tercel's black frames. The Windstar's sliding door is now the van's own side over a dark doorway (it was a separate panel whose window stood out from the body);
    - the lights, grilles, license plates, rubbing strips and the Tercel's gray bumpers are drawn into the surface (the bumper that flies off leaves the spot dark); only the mirrors, the Windstar's roof rails and the Legend's hood and trunk lid (hinged at the glass) stand off it;
    - each car's wheels: the Windstar's swirled hubcaps (still flying off), the Legend's finned covers, the Tercel's five-spoke alloys, the deputies' black steel;
    - the photos' colors come first in the garage: Prairie Tan, Cayman Green (gray-green), Teal. The deputies' Crown Victorias are built the same way.
    - It costs more to work out (30 to 60 ms a car, 3,000 to 5,000 triangles), so each body is worked out once and copied (the deputies' while the game loads; one spawned at a speed trap now takes 4 ms), and a dent only touches the points near the hit (4 ms, was 2).
  - **The four-way stop in Kalona, like the real one** (the owner: "Let's work on the 4 way stop, where the runs start", with three Street View photos): both runs start in it, so it's laid out from the USGS road data's lines for its curves, the 2019 lidar for its light poles, signs and flagpole, and the photos for the rest (`tools/junction.py`, baked into each route's `junction.json` by `bake_streets.py`; `Junction` builds it, and the road mesh leaves its stretch out):
    - concrete all through, its slabs' joints showing; IA 1 opens a left-turn lane down the middle each side (its through lanes shift half a lane out, so you now start in the through lane right of the turn lane) and IA 22 stays two lanes;
    - a free right turn round every corner (a 4.6 m lane on a 15 to 23 m curve, running on beside the highway until its gore closes and it narrows away), the gores hatched, a YIELD sign where each one joins;
    - the lines, a stop line each way in, left-turn arrows in the turn lanes, and IA-1 painted across the lane a left-turner from IA 22 turns into, its letters facing them (IA-22 likewise for left-turners from IA 1);
    - an ALL WAY stop sign each way in, with the cross street's name; the buggy waits at IA 22's stop line on your right;
    - seven light poles on davit arms over the turning lanes, lighting the concrete at night;
    - the KALONA welcome sign on the southwest corner (two panels pointing at the junction: "Welcome to KALONA" over a horse and buggy on a peach sun, a white lattice skirt) in its flower bed, and the flagpole with the Stars and Stripes;
    - it meets each road at its own cross-section to the millimeter; the ground under it is pulled down so it can't poke through, the corn keeps off it, and no power pole, roadside sign, lidar tree or building stands on it.
    - **Fixed on the way:** on Highway 22, IA 1 was two roads side by side through the junction (the road data has it as two carriageways there), with an extra pair of stop signs. The junction's own IA 1 replaces both, and IA 1 carries on from each end of it once.
  - **8th Ave in Wellman** is a two-way stop with IA 22 having the right of way (the owner), as built: its stop signs face 8th Ave, with no ALL WAY plates, and a test now holds it to that.
- **Tests:** the four-way stop (both runs start on its concrete, Highway 1 in the through lane; the road leaves its stretch out and meets it at the road's own cross-section; one IA 1 on Highway 22; its stop and yield signs and the buggy; lamps lit only at night; nothing standing on it; the ground and the corn keep off it; the Python side checks the layout itself: both routes agree where it is, every turning lane on the pavement, right turns turning right, the paint on the concrete); the bridges (the English River's is real, open, with water under the deck and the valley under it; culverts stay fills; rails, markers and solid walls on every one; the deck in the road mesh; nothing roadside on a deck); the cars (the side glass flush in the greenhouse, the Windstar's door lying on its side, nothing past the sides but the mirrors, a triangle budget; no tire through the new bodies in any pose); Mid-Prairie High School (between Gum Ave and 1st Ave SE on the north side, the lidar's boxes there gone but the trees out front kept, solid and clear of the road and ditch, both flags, the sign); both routes load with their details, IA 22 runs from IA 1 in Kalona to 8th Ave (west, 6.75 mi, three creeks with bridges, one Wellman sign, no county line), both start lines are the same 4-way stop (in real coordinates), IA 22 starts in it pointed west with WEST 22 and WELLMAN 7 right out of it, each route has its own records, Wellman's finish has stop signs not lights, IA 22's two Washington County traps, the garage's route line, the par. CI smoke-tests and drives IA 22 too (three conditions, stress, a speed trap, deer) and takes its screenshots.

### v0.9: in a browser, with a shared leaderboard
- The owner: "Would it be possible for me to host it on something like railway so that it runs as a full web app?", then "Go ahead with Railway, no password, let's make it open to anyone with the url. Plan to add a shared top ten times/ top ten points leaderboard as well", and "Let's skip the radio for now".
- **Built:**
  - **The web build:** Godot's Web export with threads (it needs cross-origin isolation, which the server provides). In a browser there's no radio and no Quit. Godot's font has no arrows or triangles and a browser has no system fonts to borrow them from, so the game now carries its own few (`fonts/symbols.ttf`, cut from DejaVu Sans Bold). Its generated sounds (engine, tires, rain, sirens) stream rather than play as browser samples, which can't play generated sound.
  - **The server** (`server/app.py`, Starlette): serves the game, gzipped, with the isolation headers, and the leaderboard: `GET /api/leaderboard?route=` (the top ten times and the top ten scores; with `&challenge=<day>`, that day's daily challenge's), `POST /api/runs`. Runs go in Railway's Postgres (SQLite without it). It checks every run like the game does: a known route, car and condition, a name of 1 to 16 letters, numbers, spaces or `. ' _ -`, points 0 to 5 million, no time quicker than 150 mph the whole way, 20 runs per address per 10 minutes; a daily challenge's run must be in that day's route, car and condition, and in time (from an hour before the day starts, UTC, to two hours after it ends).
  - **In the game** (`Leaderboard`): every run that ends, finished or wrecked (not practice), is posted with the player's name, asked once on the results screen after the first run and changeable in Settings. The results say where it placed ("3rd fastest and 1st best score on Highway 1!"); the title screen's Leaderboard shows both top tens for the route. A desktop build joins in once `highway/leaderboard_url` is set to the site's address.
  - **The deploy:** CI exports the web build on every push and pull request, builds the server's Docker image and checks it (the headers, gzip, a run posted and on the board); on `main` it pushes the server and the build to the `web` branch as one fresh commit, which Railway builds and runs. The owner's one-time Railway setup is in `docs/WEB.md`.
- **Tests:** the server (headers, gzip and caching, no files outside the game, the top tens and ranks, bad runs turned away, names tidied, the rate limit) and the game's side (no Leaderboard without a site, the name setting, names tidied like the server does, what's posted, where it placed, the top-ten table; every character the game writes has a glyph in its own fonts).

### v0.9.1: on phones and tablets
- The owner, before setting up Railway: "I want to be sure that the web access will also be able to play the game, so we need to have a mobile optimized site and the option for touch controls".
- **Built:**
  - **Single-threaded web build** (Godot's recommended web export since 4.3): it runs on iPhones and iPads, where threaded builds don't. The scenery's worker tasks just run on the main thread there; the generated sounds stream.
  - **The page** (`game/web/shell.html`, Godot's own plus): no zooming or scrolling; held upright, a notice to turn the phone sideways; on Android the first tap goes full screen and locks it sideways; on an iPhone, a tip while it loads to add it to the home screen, where it opens full screen (the server's `/manifest.webmanifest`).
  - **Touch controls** (`Touch`, `TouchPad`): up on a phone or tablet from the start, on anything else once the screen's touched, away again on a key or gamepad; Settings, Touch controls: Auto, On, Off. Driving: the left of the screen is the wheel (thumb down anywhere, slide; 120 px for full lock), GAS and BRAKE bottom right (slide between them), BOOST (its meter round it), HANDBRAKE and HORN above, pause, camera and tow top right. Each is the same action its key is. The speed and meters move to the top right, out of the pedals' way, and the key hints go.
  - **Tapping everything else:** menu lines (the left or right of a setting steps it back or on), the garage's lines (arrows on all of them) with Back and Drive buttons, Run it again, Change car and Menu on the results, and the leaderboard name in a box on the page so the phone's keyboard comes up.
  - **Phones start on Low**, with the 3D at about 600 lines (`Settings.handheld_render_scale`).
- **Tests:** Auto follows the last thing used, On and Off stick; the setting; the 3D resolution for a phone's screen; the pedals (slide from gas to brake), the wheel (half the slide is half lock, past the end full lock, let go straight), two thumbs on one button, everything let go when the run ends; the garage takes taps; menus say tap. Checked in Chrome's phone emulation (Pixel 7, iPhone 14): menus, garage, driving with touch, pause, a finished run's name box and its place on the board, the portrait notice.

### v0.9.2: into town
- The owner: "I find the finish in both Iowa City and Wellman somewhat underwhelming because the road just stops. Ideally, the town of Wellman would be more built out so it feels like the player is actually driving into a town. See if you can find some images of Wellman to build it out more." Picked: keep the finish at IA 22 and 8th Ave and build Wellman up round it, downtown down 8th Ave; carry Highway 1 on past Mormon Trek into Iowa City; work from the aerial photos (no Street View).
- **Where Wellman's from:** the USGS US Topo maps' aerial photos of Wellman (2013 and 2015: the only ones the build machine can reach) and the 2019 lidar: a roof-height map along 8th Ave for each storefront's height and depth, and slices through the water tower's points for its legs, tank and roof.
- **Built:**
  - **The road runs on past both finishes** (`run_out_m`, 2 km, in `tools/config.py`). The finish lines haven't moved (the records are times to them), but the road, the ground, the streets, the trees and the buildings now go on: Highway 1 past Mormon Trek and Sunset St to Ruppert Rd in Iowa City, Highway 22 on through Wellman (8th and 9th Ave SW) and out west past 128th Pl. IA 1 is divided there, so its route search now goes by the old end (`search_via`) to stay on the same side all the way to the finish.
  - **Downtown Wellman** (`WellmanLandmarks`): 8th Ave south of IA 22, from 4th St down to 2nd St, 24 storefronts: brick fronts in eight colors at the lidar's heights and depths (3.6 to 11 m), with a cornice, pilasters, shop windows over kickplates, doors, sign bands with the shop (CAFE, HARDWARE, BANK...), awnings, and upstairs windows on the two-story ones (lit at night). Sidewalks and curbs, angle parking with the day's cars in it (solid), lamp posts. The lidar's boxes there are gone.
  - **The water tower,** north of the highway, where the lidar had a 40 m "bin": four battered legs with their struts and cross-bracing, the riser, the balcony, the tank and its cone roof, WELLMAN round both sides. The legs are solid.
  - **Co-ops' bins and elevators:** the lidar's tallest "barns" (14 m and up) were grain bins and elevators. Now one as wide as it's long is a bin and a long narrow one is an elevator (a new kind: tall concrete with a headhouse on top). 11 elevators on Highway 1, 14 on Highway 22.
  - **Main streets:** IA 22 through Wellman (1.3 km, east edge of town to west) and IA 1 into Iowa City (2.1 km, from just before Mormon Trek) have a concrete gutter instead of the gravel shoulder (`town_street` in a route's landmarks.json) and street lights on mast arms every 55 m, alternating sides, lit at night (solid poles), kept off the bridges, the 4-way stop and the cross streets.
- **The in-car view, refitted** (the owner: "after the new models, the inside of the car camera can look a bit off. Ie they're are gaps between the hood and the dash. Take another pass at the in car modeling and ensure there are no gaps or clipping"). From the driver's seat every face of the body faces away and isn't drawn, so anywhere the cockpit didn't cover, you saw straight out through the car. `Cockpit` is now fitted to the body itself (`CarModel.interior`):
  - the dash's top runs right up to the hood's back edge at the bottom of the windshield, following the hood's crown, all the way across (it stopped flat at the windshield's bottom, under the crown, so you saw in under the hood and out to the road);
  - the roof lining, pillars and window frames are the greenhouse's own shape turned inward (they were boxes and beams laid roughly along it);
  - the doors come up to the bottom of the windows along the rising beltline and out over the top of the body's side (they stopped short of it), the floor runs on under the dash, and there's a kick panel each side under it;
  - the mirror hangs from the windshield itself and the visors from the roof lining.
- **Dents keep clear of the wheels:** a fender pushed in again and again from the same side (the stress run's Tercel, nose first into one thing after another, after the re-bake changed what it hits) slid into its arch and the tire showed through it. A dent now never pushes a point of the body within 3 cm of an arch.
- **Tests:** both finishes stay put and both roads run on 2 km past them (Sunset St, 9th Ave SW); no barns over 14 m left, the co-op's bin and the elevators; downtown (no lidar boxes on the block, storefronts both sides, nothing solid in the street, the shops' signs); the water tower (the lidar's box gone, four solid legs, WELLMAN up on the tank both ways); the main streets (gutters there and not out in the country, the road mesh draws them, street lights behind the gutter and not at the cross streets); the in-car view (rays from the driver's eyes across the whole view, as wide as a phone held sideways: none gets out through the bodywork before it reaches something drawn, which the old cockpit failed in 38 to 129 places per car, and nothing in the way straight ahead); every car hit six times from each of eight sides without a tire through the body. The full QA drives ran on both routes (the roads were re-baked).

### v0.9.3: a once-over
- The owner: "take one more pass through the game, see what bugs or improvement areas you can find, and start working on addressing them". A pass through the whole game (the title screen, the garage, runs on both routes in every condition, finishing, wrecking, getting busted, practice, the menus, phone and tablet screens with the touch controls, ultrawide, the web build in a browser) and its code turned up:
- **Fixed:**
  - **The title screen's car was on a real run.** It drives from Kalona on its own, and nothing told the run apart from the player's: if it wrecked (or made it, left 17 minutes on the title screen) its score and time could be saved as your records, and in the browser posted to the shared leaderboard under your name (or the name box popped up over the title screen on a phone). Now a run counts (RunTracker.counts) only if it's the player's, from the start line: not practice, not the title screen's car (RunTracker.demo), and not a car put down up the road (a clock that starts more than 100 m past the line: a run started with --station past the finish was saving a 0.02 s best time).
  - **The road's surfaces.** Past the painted edge, the car counted everything on the road as gravel out to 10 m: so a bridge's concrete shoulders and the new paved gutters through town kicked up dust, crunched and gripped like gravel, and the grassy slope down to the ditch (past 6.5 m) gripped like gravel instead of grass. Now it's asphalt out to the edge of a deck and through town, gravel on the shoulder elsewhere, and grass past it (Car.road_surface).
  - **Points after the run's over.** Mailboxes and corn scored whether the clock was running or not, so after the finish (driving on into town) or a wreck, a flattened mailbox popped up points that didn't count and a combo that never ran out sat on the screen. Now nothing scores off the clock (ScoreKeeper.open), and a smashed mailbox, fence rail or hay bale makes its sound from the smash (PropField.smashed), not from the points, so it still clangs after the finish.
  - **A chase over the finish line** went on: siren, the PULL OVER countdown and a "bust" over the results. Now the deputy lets you go when you make it.
  - **Typing your name** for the leaderboard on the results (the keyboard) drove the car: W, A, S, D are letters too. The car leaves the keys alone while a text box has them.
  - **Freezes by the woods.** Coming up on a stand of trees, the game froze while their collision was put together: a fifth of a second by a thick wood on Highway 1, up to a second and a half by the thickest on Highway 22 (several times a run, on any computer). The trunks went onto a body already in the physics world, and Jolt rebuilt the body for each one added; now they all go on first (4 ms for 3,196 trees).
  - **Hitches building the world.** The streamer looked over every piece of the route (2,173 on Highway 1) six times a second, 6 to 24 ms a time; now it passes over the far ones quickly (about 1 ms). And in the browser, with no worker threads, a block of woods was worked out all in one frame (up to 11 ms on a desktop, several times that on a phone): now it's a slice a frame.
  - **iPads got a PC's graphics.** An iPad's Safari says it's a Mac, so the game took it for one: Medium graphics at full resolution (millions of pixels on a Retina screen) instead of a phone's or tablet's Low at about 600 lines, and the touch controls only came up once the screen was touched. A "Mac" with a touch screen counts as a tablet now (Settings.handheld), as the page's own script already reckoned.
  - **A chase followed you into the garage:** Change car from the pause menu with a deputy on your tail, and the siren and the deputy carried on while you picked a car.
  - **CI's runs had no trees or buildings to hit.** The collision was read back from the renderer, which headless has nothing in, so every trunk and wall sat at the origin. It's read from the scenery's own data now: the QA drives and stress tests run into the same trees you do, and the clip probe's building check means something.
- **Improved:**
  - **The end of the road.** Where the roads run on past the finish, they ended 2 km on in a field (the autopilot drove into a farmyard). Now there's a ROAD CLOSED barricade there: five Type III barricades from ditch to ditch (striped boards, amber lamps lit at night, the sign on the middle one) you can't get by; traffic stops short of it (it was piling up on the last point of the road, facing nowhere), the autopilot stops for it, and the tow truck puts you back this side of it.
  - **Driving on after the finish:** on a phone the pedals and the wheel stay up (they went away at the finish), and the results tuck away to a line at the top once you're back on the gas (after 3 seconds), coming back when you let off.
  - **"Next: 8th Ave SW in 300 ft"** when it's close, not "in 0.0 mi", and the next one along once you're at it.
- **Tests:** runs that don't count (the title screen's car, a car put down up the road, practice) save nothing and real ones still do; the menus walk checks the title screen's car isn't on a run that counts; what the road's made of across it (lanes, shoulder, verge; a bridge; through Wellman); after the finish: no points, the chase ends, the results tuck away and come back, the road's closed at a solid barricade square across it with the sign both ways, traffic stops short of it and none turns up past it; distances like a road sign; typing a name doesn't drive the car; a mailbox smashed off the clock still clangs; a block worked out a slice at a time comes out the same as all at once; the thickest wood's collision builds in a few ms, a trunk where each tree is; buildings' boxes are where the buildings are; the world's built around you and taken down behind. The menus walk checks a chase stays behind when you change car. The tests now start a frame in, so they can put nodes in the scene tree.

### v0.9.4: sound on phones
- The owner, on the browser version: "the mobile version had a slight stutter in the sound which wasn't present when running the web version from a pc browser".
- **Why:** the web build is single-threaded, so the game mixes its sound on the main thread between frames, into the browser's buffer. Godot sizes that buffer from the web output latency, 50 ms by default, rounded to a power of two: 2048 frames, 43 ms at a phone's 48 kHz. A phone draws a frame in about 33 ms at 30 fps, so any frame slower than 43 ms let the buffer run dry. A PC never comes close.
- **Fix:** `audio/driver/output_latency.web` is 100 ms: 4096 frames, 85 to 93 ms, twice the headroom. The generated sounds (engine, tires, rain, siren) already keep 186 ms ready, so they cover it. Sound in a browser now lags its cause by about 0.1 s instead of 0.05 s, which is hard to notice. The desktop game is unchanged (15 ms; it mixes on its own thread).
- Checked in Chromium: the browser buffer is 8192 samples (4096 frames) with the change, against 4096 before. A test checks the browser holds at least 80 ms of sound at 44.1 and 48 kHz, and that the engine keeps that much ready.

### v0.9.5: the buildings, from the air
- The owner: "take a look at all the models that you are using. Identify places where the models can be improved, prevent collisions between house models and landscape models. If you can find aerial photographs of actual buildings, use those to build out specific buildings. After this list, provide overall polish across the game's models. Focus on improving both looks and, where possible, performance."
- **What the look-over found:**
  - **Collisions**, counted over the baked data (both routes): 1,875 trees with their trunks inside a building and 2,423 crowns low enough to hit a wall reaching well into one (the lidar puts a tree where its crown is, and a crown hangs over a roof from a trunk in the yard); 161 pairs of buildings in each other, some of them misreads (a 185 x 73 m "shed" over a whole farmyard: one box round an L of buildings and the yard between); 22 buildings on a town street; one in a landmark; yard lights put down at a fixed corner of each house, whatever stood there; power poles never looking for buildings at all.
  - **Every roof the same:** a house's eaves at 62% of its height, a shed's at 78%, a fixed dark roof on every house and steel on every shed, and the ridge always along the long side. Up close, the walls and roof were smooth-shaded across the corners (the mesh tool's default), so boxes looked soft and the roof's two sides blended into each other; and the renderer turns a stretched instance's normals by its transform rather than the inverse transpose, which tipped every roof's light the wrong way.
  - **Trees** were faceted diamonds; traffic was stacked boxes on smooth white blobs for wheels; far yard lights drew as much as near ones.
- **The bake (`tools/bake_lidar.py`):**
  - **Footprints that fill their box poorly are cut up** into the rectangles that make them (the biggest rectangle in the roof cells, again and again): an L-shaped house is two boxes, a shed with lean-tos is three, not one box over the yard. Round bins stay whole.
  - **Each roof is read off the lidar:** the ridge (95th percentile of the cells), and a line fit across and along the building, both ways symmetric (a gable, its ridge either way) and one way only (a lean-to, or half a gable roof cut from its other half along the ridge), the shape that fits clearly best: the eaves come from its slope. Flatter than 6 degrees is a flat roof. The length now runs along the ridge.
  - **Tidying:** buildings on a street are moved off it (up to 4 m) or left out, as are ones in a landmark or mostly (20%) inside a bigger one; trees are moved out of buildings (crowns low enough to hit the walls reach a quarter of their radius over the roof at most), shrunk to fit if they can't move, or left out; and each house gets its yard light in its yard, the first spot off its corners or sides clear of every building, tree, street and landmark (`--tidy` does just this over what's baked).
- **The photos (`tools/aerial.py`, `tools/bake_aerial.py`):** the 2015 US Topo maps of the route's quads carry NAIP aerial photos (1.5 m a pixel) in an orthoimage layer; the tiles are read straight out of the PDFs and placed with the map's own georeferencing (in the game data's own projection). Each roof's color is the median of the photo over it, a meter in from the walls, leaving out leaves and shadow and taking the lit half of a gable; under trees or not there yet in 2015, it gets none and the game picks one. Highway 1: 2,798 of 5,057 roofs; Highway 22: 1,596 of 2,627.
- **The models (`SceneryMeshes`, `shaders/scenery.gdshader`):**
  - **Each building fitted to its own roof.** A model is built in two stretches, the walls (y 0 to 1) and the roof (1 to 2); the shader puts the first under the building's eaves and the second between them and its ridge, and lights the roof at the pitch that comes out. The ridge moves to one side for a lean-to. The roof takes its color from the instance's custom data, the walls their tint from its color: one model for every pitch, still one draw per kind per block.
  - **Farmhouses:** gable roof with fascia, soffits and barge boards, a brick chimney, corner boards, a front porch on posts over the door, and windows in one row or two (the shader drops the set that doesn't fit the eaves' height), attic windows in the gables. **Barns:** gambrel roof, white trim, big doors in both ends with white frames and X bracing, a hay door, a row of windows, a cupola. **Machine sheds:** low-pitch steel roof, a dark wainscot, a big sliding door with trim, an overhead door in the end, a walk door. **Bins:** ring seams, a concrete footing and a vent cap. **Trees:** a rounded crown (two rings, a dome on top), lighter on top. Buildings are flat-shaded (crisp corners); the walls darken a little toward the ground.
  - **Traffic:** the cars and pickups have raked windshields and back glass, pillars, bumpers and lamps; every vehicle flat-shaded, with dark tires and a hub instead of a white disc.
  - **Lighter where it can be:** walls have no top or bottom faces, far yard lights are a pole and a lamp (12 triangles, from 30), power poles lost their buried cap and two-thirds of their insulators' faces.
- **After the bake:** no tree trunk in a building on either route (from 1,875), nothing on a street or in a landmark, 58 pairs of buildings touching at an edge (from 161 overlapping, some wholly). 3,556 trees moved out of buildings, 90 shrunk and 189 left out; 4,469 yard lights placed. Highway 1 has 5,057 buildings now (2,440 gable roofs, 1,395 one slope, 1,222 flat), Highway 22 2,627: more than before, as the patches that ran several buildings together are cut up.
- **Measured** (the --benchmark drive from Kalona on Highway 1, 1280 x 720, software rendering): 236 draw calls a frame before, 237 after; 138k triangles before, 184k after (the new models' detail, and the buildings cut into their pieces); the frame rate the same (11 to 12 fps here). Checked in Chromium too: the web build draws the fitted roofs and their colors (WebGL 2, no shader errors).
- **Tests:** tools: the biggest rectangle in a grid, an L cut into two boxes, a round bin left whole, a gable read with its eaves, a ridge across the building turning it, a flat roof, a lean-to and its high side, a gable cut along its ridge, the tidying (moved off a street, out of a landmark, out from inside another, trees out of a building, the yard light in the yard), and the roof color (samples inside the walls, leaves and shadow left out, none under trees). Game: buildings in two stretches with their roof slopes, nothing over y = 1 on a tree or bin, far models lighter, each building's roof color and eaves (and flat and lean-to roofs) into the instance data, most roofs pitched and colored from the photos on both routes, no tree trunk in a building and every yard light clear of the walls, no power pole by a building.

### v0.9.6: the ways back, a daily challenge and a ghost
- The owner, from the list of next steps (skipping measuring on real phones): win back the triangles v0.9.5 added; driveways and farm lanes from the aerial photos; build out Kalona's start like Wellman; a ghost car of your best run; a daily challenge; southbound runs.
- **Lighter scenery.** Measured per frame by hiding each part in turn: at the Kalona start the buildings and trees were 159k of 264k triangles, the trees 88k of it, as a 512 m block switches its models all at once (3 to 4 times more trees had their detailed model than stand near the car). Trees, conifers and yard lights now switch to their plain models at 0.55 of the buildings' distance (about 250 m on Medium); the near tree is 30 triangles (from 36), the far one 8 (10); a house has one set of windows, built for two stories, which the shader moves for a one-story house (126 triangles, from 184). Kalona start 264k to 210k triangles a frame, the benchmark drive 184k to 162k, the same draw calls.
- **Driveways** (`tools/bake_driveways.py`): for each farmstead out of town with no road near its house, the cheapest path out to a road across the 2015 aerial photo (gravel and concrete cheap, grass and crops dear, buildings blocked), kept only if it really runs on a lane: 66 on Highway 1, 32 on Highway 22. Drawn as lane streets; each driveway off the highway gets its farm's mailbox, and the fence lines leave it a gap.
- **Stores and lots:** flat-roofed buildings in town by a road are stores, turned to face it, with a glass front, a sign band, an awning and a parapet (250 on Highway 1, 108 on Highway 22). `tools/bake_lots.py` traces the paved lots round them off the photos, each in its own color; `Lots` drapes them over the ground.
- **Ghost car** (`Ghost`): a run that counts is recorded (10 samples a second); a new best time keeps it in `user://ghosts/`, per route, car and condition like the records, and your car's model, see-through and pale blue, drives it again beside you next time; the HUD shows the gap ("ghost -1.3"). A Ghost car setting turns it off.
- **Daily challenge** (`Challenge`): the day (UTC) picks the route, the car and its paint, the condition, and the seed for the speed traps, the deer, the traffic and the gusts, the same on every try. The title screen's Daily challenge shows it and the day's top ten; Drive it builds the world for its route if need be and starts it from Kalona's end. The server picks the same way (FNV-1a of the date, then an LCG; both sides test the same days), keeps a `challenge` column, checks a posted run is that day's and in time, and returns its top tens with `&challenge=`.
- **The ways back:** `highway1_south` (Mormon Trek to the Kalona 4-way) and `highway22_east` (8th Ave in Wellman to the 4-way) drive the same baked data the other way (`RouteData.reversed_as`): stations run from the far end (s to length - s), so everything that works along the road works unchanged. What's placed by station is turned round (the road, crossroads and their sides, bridges, passing zones swapped between the two ways, town streets, the creeks, city limits and county line with entering and leaving swapped, the 4-way's gap); what's placed in the world is shared. The intersections are built at whichever end they are (`Routes` `start` and `finish`), the banners name the ends, the signs read SOUTH 1 and EAST 22, the county line runs Johnson to Washington; the power line and the street lights are laid out the way out, so they stand in the same places.

### v0.9.7: shadows, the ground up close, and night lights
- The owner asked for a close look at the graphics and recommendations; then "Start on that batch": sun shadows, ground detail, night lighting and the shimmer on cut fields (weather, car paint, trees and the rest came after in the list).
- **Sun shadows.** A Shadows setting (on for Medium and High, off on Low and on phones and tablets; High draws them out to 280 m in four steps, Medium 160 m in two). Everything standing casts them; none at night, faint under the storm's overcast, long at harvest dusk.
  - **The catch:** the Compatibility renderer draws a sun that casts shadows in a pass of its own and adds that pass's finished, tonemapped sRGB picture to the first: the sum of two curves, not the curve of the sum, so everything came out brighter (pale surfaces far more: a quarter brighter on average, 40% of a field clipped to white).
  - **The fix** (`shaders/sun.gdshaderinc`, in every lit shader of ours: the ground, roads, streets, lots, the 4-way, buildings and trees): the sun's pass is given exactly what takes the first pass to where one pass would have put it, back through the sRGB curve and Godot's filmic tonemapper, fog and all. Measured on a test plane from dark to pale, near and far into the fog: within 2/255 of the picture without shadows. The sky's faint reflection (which the renderer added on its own and the fix has to know about) is drawn by the shaders now, from a measured constant per condition.
  - Godot's own materials (the cars, signs) get the sun turned down per condition instead (`Condition.shadow_sun`, fitted to the picture's brightness): their brightness holds, strong colors come out a little stronger.
  - **Cost** (the benchmark drive, software rendering): 259 to about 400 draw calls and 165k to 420k triangles a frame.
- **Ground detail** (`shaders/ground.gdshaderinc`), all in world space so it's seamless across meshes and the same on overlapping pieces: grass in patches (broad to fine, greener and drier), soybeans and cut corn in 30-inch rows each field its own way, the combine's passes, hay in mown swaths, a fence row of rougher grass between fields; asphalt grain, lighter wheel paths and a darker strip down each lane, tar-sealed cracks and patches; gravel in round stones; the 4-way's slabs each their own shade. Every pattern finer than a few pixels fades to its average before it can shimmer, which ends the moiré on far-off cut fields. The terrain has smooth normals now, and its facets are eased toward them so the big triangles don't show from above. Low keeps only the broad patches.
- **Buggies on the shoulder, both ways.** The owner: "buggies do not drive on the shoulder, and only appear in the direction that the player is travelling... users can just drive on the shoulder the entire time and avoid everything." Buggies keep to the gravel shoulder now (5 m out, clear of the white line) and come both ways, thickest within 5 miles of Kalona (at the finish on the ways back, which had it at the wrong end). The lane's traffic and the autopilot drive on by one instead of queueing or passing (`Traffic.leader` and `oncoming_clear` look at the lane, or the shoulder); a buggy stops for you right in its path (so driving down the shoulder at one is yours to steer out of), pulls in round anything stopped on its shoulder (a deputy at a speed trap, you pulled over), and doesn't pull further over for a siren. The rest of the oncoming mix keeps its proportions. Tests in `test_buggies.gd`.
- **The leaderboard, from the owner's "Couldn't reach the leaderboard" on the live site.** The server checked out (health, every board, a rejected post and one real 0-point test post, `id` 96, all answered in a third of a second), so two fixes on the game's side:
  - **The name box** (first run, no name yet) dropped what was typed if an arrow key was held as the results came up: Godot's LineEdit doesn't start editing when it gets the focus with a `ui_up/down/left/right` held (so arrows can move past it), and waits for an Enter. Reproduced in Chromium on the live build and in a test; `Hud._focus_name_box` calls `edit()` after `grab_focus()`.
  - **Why it failed:** a run that can't be posted now says what went wrong ("Couldn't reach the leaderboard (timed out)", "(server error 502)", "(the connection failed)"), tells a run the server turned away apart from one that never got there, and logs the details to the browser's console.
- **Buildings shaped as real ones are built, and a graphics loop.** The owner: "some of the structures can stray outside of a logical structure shape, i.e. one massive flat side... make a plan to improve the graphics and then build a loop process that can be iterated through." The plan, the loop and its log are in `docs/GRAPHICS.md`; one iteration's steps in `.claude/skills/graphics-loop/SKILL.md`; `game --gallery=<shots.json>` takes a list of pictures from anywhere in one launch and `tools/gfx_loop.py` audits the buildings, captures the same shots every run and compares two runs. Iteration 1: `tools/buildings.py` (from the bake's `tidy()`) makes a gable read as two lean-tos one again, gives a house or barn read under one slope (or any lean-to wider than 12 m) its other half unless it's built onto something taller, leaves out the strips left cutting roof patches up, makes a silo or a co-op's bin or leg read as a shed or barn a bin or an elevator, a 32 m+ "house" a shed, and lowers the odd ridge no barn reaches. The audit found 1,010 such buildings on Highway 1 and 254 on Highway 22; none after.
- **Night lighting.** Hundreds of real lights would cost far too much, so `NightLamps` keeps every lamp (main streets, lots, Wellman's globes, every farm's yard light) in a grid and a few times a second hands the 16 nearest the camera (6 on Low), and the nearest traffic's headlights, to the ground shaders in a small texture: a pool under each lamp falling off like a real one, and a beam down the road ahead of each car. Each lamp and each vehicle's lights get a soft camera-facing halo (`shaders/glow.gdshader`), one draw call per set. The player's tail lights brighten under braking and the reversing lights come on going backward (`shaders/car_lights.gdshader`). About a dozen more draw calls at night; none of it by day.

### v0.9.15: farm machines and plows with their parts
- The owner: "now work on the models for the combines, snow plows, and any other vehicles we haven't touched yet" (the tractor and its hay wagon, the combine, the plow truck: the rest were done in v0.9.12 and v0.9.14).
- **The tractor** (`TrafficModels._tractor`): a hood lofted narrow to its grille, the weights under its nose, the engine and front axle under it, an exhaust stack, a glass cab on four posts over its platform and tank under a white roof with the beacon; black tires lugged across the tread on yellow rims round dark hubs (`_farm_wheel`), curved fenders over the back ones (`_fender`). The hay wagon on its tongue: frame, bed, a ladder rack at the front, stakes, a lamp bar, its slow-moving-vehicle triangle, the small square bales stacked crossways every other row, the top row short of the back. 748 triangles to 2,078.
- **The combine** (`_combine`): a corn head's trough and eight snouts, the feeder house up to a lofted body, a grain tank flared out past it, the unloading auger folded along the tank to its rest, a glass cab on posts under a white roof, the ladder from its door, the radiator's round screen and the stack, the straw spreader's discs; lugged drive tires under fenders. 240 to 1,708.
- **The plow truck** (`_snowplow`): the semi's nose and day cab in county orange, a ribbed dump box of salt with its shield over the cab, the spreader's chute and spinner, a curved moldboard angled across on its push frame and ram, its cutting edge dark, plow lights raised on posts over the blade, a wing plow on its arms down the right side, a tandem. 456 to 1,002. Its headlamps (lit at night) are the plow lights now, its beacon on the cab's roof.
- `test_the_farm_machines_and_the_plow_have_their_parts` (fails on the old models).

### v0.9.14: traffic with shape, and more of it
- The owner: "The modeling for the houses has really improved, as has the semis. The normal cars and the buggies do look a little bit rough still." Asked whether to model the assets in Blender, they chose to stay with code-built models: "Focus on the other car models and the buggies first."
- `MeshKit.loft` lofts a body through cross-sections along its length (`MeshKit.rounded`: a box section with its corners cut back), the left half mirroring the right, a color per edge of the outline.
- **The sedan** (`TrafficModels._sedan`): one slab with a glass box on it before. A lofted body from a sloped nose over the hood to a raised deck, rounded shoulders, a dark sill; the greenhouse with A, B and C pillars; a grille, bumpers, lamps and a plate; door seams and mirrors; each tire standing in a dark wheel arch (`_arch`). 354 triangles to 610.
- **The pickup** (`_pickup`): its bed was a solid block. The hood and cab lofted, a tall greenhouse, a chrome grille and bumper, mirrors, and an open bed: walls with rails, a tailgate with tall tail lamps, the liner, the wheel wells in it. 378 to 674.
- **The buggy** (`_buggy`, `_horse`): a bay standardbred lofted from rump to chest, a neck up from the withers, a head tapering to the muzzle, ears, a black mane and tail, black lower legs (still trotting by `buggy.gdshader`), its collar and saddle band; the buggy under an arched roof over the front, a windshield and dash, side and back windows, the lanterns on brackets, red tail lamps, the axles and springs, the shafts to the collar. 1,062 to 1,790. The cars' and pickups' lamps are placed on their new faces (`LAMPS`).
- `test_the_cars_are_shaped_and_the_pickups_bed_is_open` (fails on the old models on all three counts).
- **More traffic, at more speeds.** The owner: "moving the buggies to the side of the road cuts down on the player's ability to just drive on the shoulder, but now there isn't a lot of traffic on the road. Can you increase the frequency of cars and vary their speed so that the game is slightly more difficult?" A buggy took every other turn of the lanes' traffic near Kalona, so once they kept to the shoulder the lanes there were nearly empty. `Traffic`:
  - Buggies come on a clock of their own (`BUGGY_SECONDS` over `buggy_odds_at`), as often as before; the lanes' turns are all cars, trucks and tractors.
  - Oncoming traffic comes in bunches, 2.5-5 s apart, with a 12-22 s window to pass in three times in ten (`ONCOMING_SECONDS`, `ONCOMING_GAP`): one every 7.7 s on average (was every 8.5, and half of them buggies by Kalona). Going your way, one every 7-15 s (was 8-20). Up to 8 ahead each way (was 6).
  - Speeds: cars and pickups 49-67 mph (was 54-65), semis 49-60; going your way six in ten cars are slowpokes at 38-49 mph and the rest nearly keep up at 51-60. Every vehicle but a buggy drifts 3-8% either side of its own speed over 25-45 s (`WANDER`), so the gaps open and close.
  - The autopilot's pass wants the oncoming lane empty for as far as the oncoming traffic comes while it gets by (`_pass_clearance`: the time to gain on the line, at what its own engine pulls from the speed it's at, at the fastest oncoming speed, plus 120 m), not a fixed 450 m it seldom found in the thicker traffic. It holds back 8 m behind what it's pulling out from until it's clear of its side (`_pulling_out`), and it slows for something slow ahead no later than it could at 3.5 m/s², looking as far ahead as that takes (`FOLLOW_DECEL`): at 110 mph it came up on a tractor 150 m off, all it looked, with no room to pass, and couldn't stop.
  - Tests: `test_they_turn_up_both_ways_thickest_near_kalona` (rewritten: their own clock, the lanes never a buggy, bunches and windows), `test_traffic_drifts_round_its_own_speed`.

### v0.9.13: deer that don't wait for you
- The owner, after a playthrough: "I am still seeing corn clipping in and out when I drive at high speeds in the fall and summer. It looks like the first row of corn is being redrawn as I approach. The buggies look like they are stationary on the shoulder, they should be moving. The deer are almost impossible to hit. It looks like they avoid me, when they should be a legitimate obstacle."
- **Corn at speed** (`CornField`): its clump blocks were built from 20 m past where they show, the nearest first, 2 ms a tick; at full boost the row of blocks across the road wasn't done in time, and on a machine a quarter as fast (the web build) the first rows came up 33-78 m from the car. Blocks are wanted round where the car will be 1.6 s on as well (`LEAD_SECONDS`), the ones it'll reach first first, a block that's late gets 6 ms a tick, and the scan reads each field's crop once (a block 9 ms, not 11). Simulated at 70, 123 and 168 mph: nearest 122 m (old 100-117 m); a quarter as fast, 94-122 m (old 33-78 m). `test_corn_is_built_before_it_shows_at_full_boost`.
- **Buggies on the move** (`TrafficModels._buggy`, `shaders/buggy.gdshader`): they did go 9-11 mph, but as one stiff model; from a car at 70 one read as parked. The horse trots (its legs swing in diagonal pairs) and the wheels are open, spoked and turn, by how far it's gone (`Traffic` sets its `travel`); the one waiting at the 4-way stop stands still. `test_a_buggy_is_seen_to_be_on_the_move`.
- **Deer, an obstacle** (`Deer`): each deer paced itself to reach the road 1.1-1.8 s ahead of the car and waited at the roadside if it couldn't, so holding your speed and line missed them all (0 hits in 60 simulated herds). Now each sets its pace once, as it breaks, to cross the car's line from 0.2 s after to 1.7 s before the car gets there (`CROSS_LEAD`), the rest of the herd 0.3-0.7 s apart (`HERD_GAP`), and runs: holding on hits one in 36 of 60 herds of two or three; honking as they come, none. A frozen deer bolts 0.2-1.0 s before the car (was 0.6-1.0). The autopilot honks at deer on the road or nearly within 2.2 s and brakes for one in its lane within 1.6 s; the QA deer test turns that off for its deliberate hit. `test_deer_are_an_obstacle_not_a_show`.
- **The autopilot's passes** (CI's QA drive of the way back from Iowa City): held back behind a slow car and a tractor while deer were about, the Windstar started its pass from 38 mph with the 512 m of empty oncoming lane it wanted at full speed, wasn't past them when an oncoming car came within 150 m, and cut back in onto the tractor (then the same at mile 8, then totaled). It wants 12 m more a m/s it's short of its speed now (`PASS_CLEARANCE_SLOW`).

### v0.9.12: real semis
- The owner: "there should be a graphics work list for you. Start running through that" (`docs/GRAPHICS_NEXT.md`).
- **Iteration 22** (A1): all five conditions on both routes captured and looked at against their last captures. Nothing the shader work since made worse. Rain and snow fade out within 1.2 m of the camera (a drop falling past the lens was a white bar down the screen, and in the in-car view they fell through the roof). Bare winter trees noted as the plainest thing in winter (B13).
- **Iteration 23** (B1, B2): the semi a long-hood tractor with a sleeper, stacks, tanks and mirrors, its trailer's kingpin on the fifth wheel; the trailer a dry van with posts, taped rail, side markers, rear doors, underride bar, landing gear and tandem. The grain truck the same nose and cab with a ribbed box, tarp, hoist and tailgate. Every vehicle's lamps on its model (`LAMPS`, `BEACONS`; 16 hung off the old ones), the semi's markers and clearance lamps at night. One draw call each; the semi 1,572 triangles (was 560). Gallery shots can place vehicles (`"vehicles"`); the trucks are in the tour.
- **Iteration 24** (B3): the deer flat-shaded and lofted (`Deer._loft`): a deep chest tapering to the rump, a neck reaching forward, a head narrowing to the nose, ears turned out, the tail up as a white flag, white belly and rump, hams on the hind legs; one in three a buck with antlers (by the crossing's station, not the deer's dice); a gray-brown coat at harvest and in winter (`Condition.deer_coat`). Gallery shots can stage a herd (`"deer"`).
- **Iteration 25** (B4): muddy creek banks. `bake_lidar.py --yards` writes `banks.bin`, how far each terrain vertex is from a creek's or river's water's edge (`creek_banks`); `TerrainTiles` puts it in the terrain's `UV2.y` and `terrain.gdshader` draws bare wet mud down to the water, the grass damp and darker to 9 m, snow over them in winter. No measurable cost (seven alternating pairs).
- **Iteration 26** (B5): a house's windows drawn by the meter in `scenery.gdshader` (1 by 1.3 m, 3 m apart, centered, clear of the corners and the front door, a row per floor, white frames and two sashes, three in four lit at night), not stretched patches in the model; the far houses have them too. Houses 86 triangles, not 126; no measurable frame cost once the wall's derivatives were shared with the siding.
- **Iteration 27** (B6's silos): a bin as tall as a silo (`SILO_RATIO`, `SILO_MAX_SIDE`, the bake's rule) is a concrete-stave silo or, one in three, a blue glass-lined steel one, under a dome the shader makes from a ring of vertices up the bin's cone (in line with it on every other bin).
- **Iteration 28** (B7): Quonsets: one in seven of the sheds that could be (`Scenery.quonset`), their gable bent into an arch by the shader (+32 flag) from a point down each slope of the near shed model. Measured: High +1.9% triangles a frame, Low and Medium none, frame times the same; a model of their own would cost a draw call where one stands instead (the owner's call, C4).
- **Iteration 29** (B8): a tenth of the broadleaf trees columnar, a tenth spreading and flat-topped, never wider than drawn; each tree's form worked out once (`Scenery.crown_form`, the instance's custom green and blue), not hashed at every vertex (two hashes a leaf vertex fewer than before).
- **Iteration 30:** the horizon's ground (B9) and the sky (B11) looked at, nothing to fix; bare winter crowns (B13) thin to the haze toward their outline and are lit flatter, winter only, no steady cost. Breaking their outline for real (alpha-tested twigs) and a Quonset model of its own are written down as the owner's calls (C5, C6).
- **Iteration 31** (B10): town streets have concrete gutters and sidewalks, baked (`bake_lidar.py --yards` → `walks.json`: where each side has room, off streets and driveways, clear of buildings and IA 1) and laid in the street's own surface; `Streets.street_at` tests each run's bounds first. Street cells build in 0.23 s all told (0.16 before; 3.5 s when the checks ran in the game); 13% more street triangles. The side streets' lights are the owner's call (C7).
- **Tooling:** the top of `docs/GRAPHICS.md` is Done and Open now (E2); more shots pinned (E4); CI fails a change that takes the draw calls or triangles a frame over Low's or High's budget (`--budget-draw-calls`, `--budget-triangles`, averaged over fixed places by `--gallery`, `tools/budget_shots.json`: the benchmark's frames depend on the machine; E3). `--still` takes the same picture every time (to within a few pixels): the corn and water move by a `world_clock` shader global the game holds still, and the weather's falling, gusts, dust and the camera's easing are left out (E1); `compare` counts the pixels changed.
- **Iteration 32** (B6's co-ops): a co-op's concrete elevator fluted into its round bins (siding 8 in `scenery.gdshader`), its leg up past the roof.
- **Iteration 33** (B5): a concrete foundation shows under a house's and a barn's siding.
- **Iteration 34:** the owner: "Give quonsets their own model. ignore the see through twigs for winter. add the street lights." Quonsets are a kind of their own (`Scenery.kind_of`) with their own model, so the other sheds are plain gables again (C6). The side streets' lights (C7): `bake_lidar.py --yards` places them in `walks.json` (`street_lights`: a corner of each crossing and one a block, on the grass past the curb, clear of streets, driveways, buildings, crowns and IA 1, the head over a street; 348 on Highway 1, 231 on Highway 22) and `Landmarks._side_street_lights` builds them, one mesh a town (3 draw calls more in Kalona at night on High), lit by the street lights' `Glow` batch and `NightLamps`. The winter twigs (C5) declined.

### v0.9.11: nothing clips through anything
- The owner, from a screenshot: "the sign post clips through both sides of the sign... check for that, and other objects that may be inappropriately clipping".
- **Iteration 18:** every sign's post stood through its face (a box centered on the face's plane): it's behind it now, two for a wide one; the stop sign's post stops under its street-name blade; the signal mast's street name clears the heads and its arm ends in the pole. A box-pair detector over every box-built prop, and a world check of signs, mailboxes, poles, fences and bales against trees, buildings, streets and each other, found the rest: signs on the side roads they name, in one place, poles under crowns (44), fences and bales on trunks (3). `Roadside` finds each sign room; `Streets.street_at` sees across its cell borders; `PowerLines.crown_over` and `PropField` use the new `RouteData.trees_near`.
- **Iteration 19** (plan item 9): the fields differ more from one to the next: each its own tone (10%) and warmth, and a broad drift across the ground (170 and 61 m; the low ground darker, the knolls yellower) worked out per vertex in `terrain.gdshader`, not per pixel. The horizon's own coarse chunks are as they were.
- **Iteration 21:** the weather and the terrain's rare layers cost nothing where they don't show: `g_plowed`, `g_soaked` and the road's snow block return at once when `ground_snow` or `ground_wet` is 0, and `terrain.gdshader` does the ditch, woods' floor, yard lawn and fence-row grass only where their weight isn't 0 (the picture is the same: 302 of 22M pixels differ outside the render noise; about 3% faster on the software renderer, in all three alternating pairs). The benchmark timed the engine's capped `delta` (every frame read as exactly 133 ms on a software renderer) and times real frames now; `--gallery --time=<n>` times a held picture. `docs/GRAPHICS_NEXT.md` is the work list for the next session.
- **Iteration 20** (plan item 12): the engine smoke is soft round puffs that fade, rise and swell (it was flat gray squares); the dust already was. Tools: `gfx_loop.py capture --shots=` for a 16-second before and after, and `run_tests.gd` takes file names.

### v0.9.10: a July afternoon's greens
- The owner, on what was next ("summer field colors"): "Merge and start the next up".
- **Iteration 14:** the summer's crop and grass colors deeper and greener (`Condition`): corn from afar as dark as the 3D corn's top, beans a shade lighter, the grass greener than both instead of straw; a little less tassel in the corn's top from afar. The storm and night use them too.
- **Iteration 15** (plan item 2): the steel barns (painted white or gray: `Scenery.steel_barn`) under plain gables, the gambrel straightened in the shader (+16 on the instance's eaves value); the red ones keep their gambrels.
- **Iteration 16:** plowed roads in winter (`ground_snow` global, `g_plowed`): snow ridged on the shoulders and drifting back over the lane edges in wisps, the lanes salted pale but for the wheel tracks, the town's streets plowed to the curbs.
- **Iteration 17** (plan item 7): the ditch's grass past the mown foreslope: taller, rougher, darker in tufts, its seed heads going tan.

### v0.9.9: better looking, at no cost
- The owner: "let's think about ways to further improve the graphics... make suggestions for how these can be improved without impacting performance", then "Go ahead with the first group. Once that is finished, work through the rest of the suggestions. After completing the full list, loop through and look at any other graphical improvements."
- The review (every condition, new close-ups: the car, the in-car view, the creek) and its 13 suggestions are in `docs/GRAPHICS.md`, with what this renderer can do for free tested first (color adjustments and sky reflections yes, FXAA no). Budget: Low 250 draw calls and 135k triangles a frame, Medium 315 and 281k, High 406 and 462k; none of the passes adds to them.
- **Pass 3:** snow on the lawns (the lawn's green tint went with the verge's color: mint under snow); a color grade per condition (`Condition.GRADES`: the storm washed out, night cool); glossy paint on the player's car and traffic, dull when beaten up; a brighter moon, and the towns' glow on the night sky toward each end of the route.
- **Pass 4:** each tree its own (shaped and tinted in `scenery.gdshader`, hashed from where it stands, never wider than the crown the bake keeps clear): fall colors at harvest (green, yellow, orange, red), bare branches in winter (narrower crowns, a gray-brown tangle of twigs, little snow), conifers green all year with snow on their boughs.
- **Pass 5:** a wet road in the storm (`road.gdshader` `wet`: darker in patches on the paved part, the haze mirrored in it at a glancing look) and retroreflection (`sun.gdshaderinc` RETROREFLECTIVE: a headlight's light sent back toward it, for the road's lines and the signs' faces, `sign.gdshader`).
- **Pass 6:** the asphalt's and the concrete's grain smooth noise (hashed squares read as tiles up close); contact shading on the walls, per pixel and by the meter (dark at the foot, a little under the eaves); water that ripples and mirrors the sky (`water.gdshader`, frozen in winter); and all the paving wet in the rain from one global (`ground_wet`; `g_soaked`, `g_wet_shine`): the streets, the junction and the lots as well as the road.
- **Pass 7:** the woods' floor (`woods.bin`, baked: the share of the ground under the trees' crowns per terrain vertex; drawn by `terrain.gdshader` from UV2) and no corn in the woods (`CornField.clearance`, `WOODS_EDGE`); wooded creek banks are the woods' floor, not lawn. Item 13 (baked shading) needed nothing more: the trees' crowns had it, and the walls' is per pixel since pass 6.
- **Pass 8** (past the list: the loop's own pick): rain on the windshield and the wipers in the in-car view (`windshield_rain.gdshader` on the windshield's own glass, only in the rain): drops that bead back where the blades have been.
- **Pass 9:** the corn's top from above: rows each field's way, leaves and tassel flecks in smooth noise, fading to their average when too small to see; it was a checkerboard of hashed squares (`corn_canopy.gdshader`).
- **Pass 10** (plan item 3, walls that look built): each kind's siding drawn on its walls by the meter (`SceneryMeshes.SIDING` in the walls' spare UV2; `siding_shade`): a house's lap boards, a barn's boards and battens, a steel shed's ribs, a store's brick; and the hog barns (long, low, gable-roofed steel sheds 9-22 m wide: 49 on the two routes) get curtain sides.
- **Pass 11** (plan item 2, in part): hip roofs on some houses, picked per house (`Scenery.hipped`: 40% of one-story houses, 12% of two-story, 30% more if near square), drawn by the shader from the gable model (its gable ends, marked in UV2, sloped back to a shorter ridge; +8 on the instance's eaves value).
- **Room between the buildings** (the owner: "some buildings collide... buildings should not touch, and should also have logical separation"): `buildings.building_gap` (4 m between farm buildings, 3 m beside a house, 2 m a bin by a shed, 1 m two bins; a lean-to on its wall and a row of shops may touch), applied in the bake's `tidy()` biggest first: a crowding building cut back from the bigger one, or moved out (6 m at most), or left out. Highway 1: 531 cut back, 463 moved, 118 left out of 4,727; Highway 22: 222, 203 and 53 of 2,519. The audit counts it too.
- **Pass 13** (plan item 4, in part): the bins' corrugated steel (a seam between each ring of sheets, the ripples close up), as their siding.

### v0.9.8: room between the trees and the buildings
- The owner: "there are still some collisions with the trees and housing objects... often too close together. Can you work on ensuring that proper spacing is followed, and even if no collision is present, a logical amount of space is present between housing and trees?" Done as iteration 2 of the graphics loop (`docs/GRAPHICS.md`).
- **The rule** (`tools/buildings.py` `tree_room`, from the game's own tree models: a crown as wide as the lidar's but no wider than 0.625 of the height, a broadleaf's from 38% of its height up, a conifer's from 10%): a trunk 3 m from every wall at least, and the crown a meter clear of the walls unless it's all up over the ridge (a tall shade tree may spread over a low shed's roof). The old rule let a trunk stand 0.6 m from a wall and a crown reach a quarter of its width over the roof.
- **The fix** (the bake's `tidy()`, re-applied to both routes): a tree too close is moved out from the building, 6 m at most (never onto a street or a parking lot); else made smaller where it stood (crown and height together, at least 4 m tall and 1.5 m across the crown); else left out. Highway 1: 4,629 moved, 68 smaller, 131 left out of 98,411; Highway 22: 1,837, 20 and 73 of 73,129.
- The audit now counts trees crowding a building too: 2,322 buildings on Highway 1 and 657 on Highway 22 had a tree into them or too close; none after.

**Scope-creep parking lot** (not planned; pick from here for what's next): multiplayer, steering wheels, traffic on the side roads; from the graphics review: wet roads and rain on the windshield, bare winter branches and snow on the shoulders, car paint that catches the sky, more tree shapes and colors, water that ripples, anti-aliasing on Medium, rounder smoke.

---

## 8. Risks

| Risk | Mitigation |
|---|---|
| Car feel is mediocre, which kills an arcade game | Custom raycast car with every knob exposed; fast playtest loop with you; a placeholder car in Phase 1 so feel gets tuned before art |
| 1:1 scale + run-ending wrecks = frustration | Banked points, the tow-truck rule, practice mode (§4.4) |
| 24 km world on potato PCs | Fog, streaming by route distance, MultiMesh, prop sleeping, autopilot frame-time logging |
| Float jitter far from origin | Origin at the route midpoint (max ~12 km away) |
| Too much chaos content | Strict phase gates; conditions are data, not new systems |
| Friends get a "Windows protected your PC" warning | Expected for an unsigned hobby `.exe`. Click **More info → Run anyway**. Instructions ship in the zip. |
| Copyright | CC0 or self-made assets; music is bring-your-own; real place names are fine for a private game |
| Map data blocked from the cloud dev environment | Resolved: the USGS sources are reachable, and the baked data is committed |

---

## 9. What I need from you (open questions)

1. **Landmarks, in order heading north from Kalona.** I want the 5–15 things you'd point at from the passenger seat: buildings, signs, the hill that gives you air, where cops actually sit, deer spots, a weird mailbox. Rough locations are fine ("just past F62 on the right"). *So far: Kalona Cheese (v0.5.1) and Mid-Prairie High School on Highway 22 (v0.8). More are welcome on either road: a grain elevator, a church, a business you'd recognize.*
2. **The cars.** *Settled by the owner's photos (v0.8): a tan 1998 Windstar, a gray-green 1993 Legend sedan, a teal 1997 Tercel coupe, each built after its photo.* Inside-joke details still count: the tape deck, a door that didn't close, a dent.
3. ~~A phone video of the drive.~~ Not available, so Street View stands in. It needs a **Google Maps API key** saved as a secret in this cloud environment; the free monthly allowance easily covers a few hundred reference frames. Without one, I'll rely on your landmark list and the map data. Needed before Phase 5.
4. **A gamepad?** It plays fine on keyboard, but tell me if everyone will use controllers.
5. **A name.** Working title: *Highway 1*.
6. **Network access for this cloud environment.** The buildings and trees came from USGS lidar instead of OpenStreetMap, so OSM isn't needed any more. The one thing still blocked that matters is the **crop data** (`nassgeodata.gmu.edu`): allow that host in the environment's network settings and I'll put the real corn and bean fields where they are.
7. **Set `main` as the repo's default branch** (GitHub → Settings → General → Default branch). It's currently a feature branch.

### Where access to your Windows PC would help

All the code can be written in the cloud. Running Claude Code on your own Windows machine, or connecting this session to it, would help with three things:

- **Phase 0**: running the data pipeline there sidesteps the blocked map hosts.
- **Phase 1 onward**: launching the actual `.exe` on a real GPU. That lets me take screenshots and read frame times on *your* hardware instead of software rendering in CI.
- **Potato check**: if one of your machines is the weakest in the friend group, it becomes the performance target. Running the autopilot bot on it gives real numbers.

This becomes most useful once Phase 1 has a drivable build.
