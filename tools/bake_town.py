"""A town baked in full, not just the corridor along the road: its square (config.py
"town": Kalona's, 3 km round the 4-way, with the Casey's, the sale barn and the airpark)
gets the ground, the streets, the buildings and the trees all the way across, for the
scenes set in town (docs/COLLECTION_PLAN.md §2). The road and everything baked along it
stay as they were.

    python tools/bake_town.py --route=highway22          the ground: the square's terrain tiles
                                                         the corridor doesn't have, added
    python tools/bake_places.py --route=highway22        then the rest, each now reaching
    python tools/bake_streets.py --route=highway22       across the square too
    python tools/bake_lidar.py --route=highway22 --town  (the buildings and trees past the corridor)
    python tools/bake_aerial.py --route=highway22 --town      (and the photo-based ones redone in
    python tools/bake_driveways.py --route=highway22 --town   the square alone: a fresh copy of the
    python tools/bake_lots.py --route=highway22 --town        photos reads a hair differently)
    python tools/bake_lidar.py --route=highway22 --yards

Outside the square, everything stays as it was baked, building for building and tree for tree.

The new tiles go on the end of the route's tile list (the game finds tiles by where they
are, not by their order), with their heights carved against the road the same way as the
corridor's (bake_route.bake_terrain), and the station of the road point nearest each.
"""

from __future__ import annotations

import json
import math
import sys

import numpy as np
from scipy.spatial import cKDTree

import config
from bake_route import carve
from sources import dem_sampler


def missing_tiles(route: dict, box: tuple[float, float, float, float]) -> list[tuple[int, int]]:
    """The tiles over the town square (game x/z box) that the route doesn't have yet."""
    t = route["terrain"]
    size = t["tile_size_m"]
    have = {(a, b) for a, b, _ in t["tiles"]}
    x0, z0, x1, z1 = box
    return [(a, b) for a in range(math.floor(x0 / size), math.ceil(x1 / size))
            for b in range(math.floor(z0 / size), math.ceil(z1 / size)) if (a, b) not in have]


def bake_tiles(route: dict, tiles: list[tuple[int, int]], dem) -> tuple[list, np.ndarray, np.ndarray]:
    """Heights and road distances for `tiles`, as bake_route.bake_terrain makes them (the
    town's tiles are all well off the road's bridges, so none's open underneath)."""
    t = route["terrain"]
    size, grid = t["tile_size_m"], t["grid"]
    o = route["origin"]
    e0, n0, h0 = o["easting"], o["northing"], o["elevation_m"]
    pts = np.array(route["points"]).reshape(-1, 3)
    tree = cKDTree(pts[:, [0, 2]])
    local = np.arange(grid) * (size / (grid - 1))
    lx, lz = np.meshgrid(local, local)  # row = z, col = x
    heights = np.empty((len(tiles), grid, grid), dtype=np.float32)
    road_dist = np.empty((len(tiles), grid, grid), dtype=np.uint8)
    out = []
    for k, (a, b) in enumerate(tiles):
        x, z = a * size + lx, b * size + lz
        natural = dem(e0 + x.ravel(), n0 - z.ravel()) - h0
        d, i = tree.query(np.column_stack([x.ravel(), z.ravel()]))
        heights[k] = carve(natural, pts[i, 1], d).reshape(grid, grid)
        road_dist[k] = np.clip(np.round(d), 0, 255).reshape(grid, grid)
        near = tree.query([(a + 0.5) * size, (b + 0.5) * size])[1]
        out.append([int(a), int(b), round(float(near * route["spacing_m"]), 1)])
    return out, heights, road_dist


def main():
    config.use_args(sys.argv)
    box = config.town_box_game()
    if box is None:
        raise SystemExit(f"{config.ROUTE_ID} has no town (config.py)")
    path = config.OUT_DIR / "route.json"
    route = json.loads(path.read_text())
    t = route["terrain"]
    size = t["tile_size_m"]
    o = route["origin"]
    tiles = missing_tiles(route, box)
    print(f"{config.TOWN['name']}: {len(tiles)} tiles to add to the {len(t['tiles'])} the corridor has")
    if not tiles:
        return
    xs = [a * size for a, _ in tiles] + [(a + 1) * size for a, _ in tiles]
    zs = [b * size for _, b in tiles] + [(b + 1) * size for _, b in tiles]
    pad = size
    dem = dem_sampler(o["easting"] + min(xs) - pad, o["northing"] - max(zs) - pad,
                      o["easting"] + max(xs) + pad, o["northing"] - min(zs) + pad)
    new, heights, road_dist = bake_tiles(route, tiles, dem)
    # Check against the corridor: a tile it has, baked again here, comes out the same.
    check = [tuple(t["tiles"][0][:2])]
    _, again, _ = bake_tiles(route, check, dem_sampler(
        o["easting"] + check[0][0] * size - pad, o["northing"] - (check[0][1] + 1) * size - pad,
        o["easting"] + (check[0][0] + 1) * size + pad, o["northing"] - check[0][1] * size + pad))
    old = np.fromfile(config.OUT_DIR / t["file"], dtype="<f4").reshape(-1, t["grid"], t["grid"])
    print(f"a corridor tile baked again: within {np.abs(again[0] - old[0]).max():.3f} m of what's there")
    t["tiles"] = t["tiles"] + new
    path.write_text(json.dumps(route, separators=(",", ":")))
    with open(config.OUT_DIR / t["file"], "ab") as f:
        heights.astype("<f4").tofile(f)
    with open(config.OUT_DIR / t["distance_file"], "ab") as f:
        road_dist.tofile(f)
    print(f"added {len(new)} tiles: now {len(t['tiles'])}, {len(t['tiles']) * t['grid'] ** 2 * 4 / 1e6:.1f} MB of heights")
    print("next: bake_places, bake_streets, bake_lidar --town, bake_aerial --town, bake_driveways --town, "
          "bake_lots --town, bake_lidar --yards")


if __name__ == "__main__":
    main()
