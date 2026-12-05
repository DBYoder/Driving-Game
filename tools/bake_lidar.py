"""Find the real buildings and trees along the route in the USGS lidar.

    python tools/bake_lidar.py [--route=<id>]      (after bake_route.py and bake_places.py)

Writes game/data/routes/<id>/structures.json (one footprint, height and kind per building),
trees.bin, yard_dist.bin (meters from the nearest building at every terrain tile
vertex, so the game keeps corn out of farmyards; 0 everywhere in town, from places.json)
woods.bin (how much of the ground around each vertex is under the trees' crowns: the
woods' floor, not a field, and no corn) banks.bin (how far each vertex is from a creek's
water: its muddy banks) and walks.json (where the town streets' sidewalks go). `--yards`
redoes the last four from structures.json, trees.bin, places.json and streets.json. `--extend OLD_ROUTE.json` re-bakes
only the tiles near road added past the end of an older route.json and swaps them in;
`--town` adds the buildings and trees of the route's town square (config.py "town",
bake_town.py) that the corridor doesn't reach, keeping everything it has.
The point clouds come from the 2019 eastern Iowa flight (leaf-off, in spring), read
from the public Entwine copy on AWS and cached in tools/.cache/ept/. The
first run downloads ~1.5 GB; re-runs are offline.

The points are only sorted into ground and "unclassified", so the rest is done here:
  - Height above ground comes from a ground grid made of the ground points.
  - A roof sends a laser pulse back once; a bare tree in spring sends back several
    (twigs, branches, ground), so cells of mostly single returns, smooth on top, are
    roof, and the rest of what stands 3 m+ off the ground is tree. Evergreens return
    single pulses too, but they're rough on top, and their trees are marked conifer.
  - Thin lines (power lines, fences) are opened away, and anything sitting on a road
    (bridges, overpasses, signs) is dropped.
  - A patch of roof that fills its rectangle poorly (an L-shaped house, a row of hog
    barns joined at the ends, a farmstead's roofs run together) is cut into the
    rectangles that make it up, biggest first (not a round bin, or a co-op's bins and
    elevator, standing taller than any barn).
  - Each building's roof is read off its points: the ridge height, the eave height (from
    the slope of the roof), and its shape: a gable (the ridge along the length, which is
    set to be the ridge's direction), one slope (a lean-to, or half a gable the cutting
    parted from its other half: "high" says which side's up), or flat.
  - Then it's reshaped where the reading can't be right (tools/buildings.py: a gable cut
    in two lean-tos made one again, a house under one slope given its other half, strips
    left out, a silo read as a shed a bin) and tidied (tidy()): no buildings on the town
    streets or in a landmark, none
    mostly inside another, and the trees are moved out of the buildings (a lidar tree is
    where its crown is, so one over a roof stood in the house) or left out.
"""

from __future__ import annotations

import json
import math
import time
from pathlib import Path

import numpy as np
import shapely
from scipy import ndimage
from scipy.spatial import cKDTree

import buildings as shapes
import config
from bake_route import project_roads
from lidar import EptReader
from sources import read_roads

MIN_HEIGHT_M = 2.0       # lower than this above the ground is crops, cars, fences
TREE_MIN_HEIGHT_M = 3.0
TREE_MAX_HEIGHT_M = 55.0  # taller is a radio mast's lattice, not a tree (Iowa's tallest are ~45 m)
ROOF_SINGLE_SHARE = 0.75  # share of single-return points in a roof cell's neighborhood
ROOF_ROUGHNESS_M = 0.9    # a roof's cells vary less than this in height (3x3)
MIN_BUILDING_M2 = 25.0
MAX_BUILDING_M2 = 8000.0
MIN_FILL = 0.4            # cells over minimum rectangle; less is probably trees
ROAD_CLEAR_M = 14.0       # nothing kept this close to the route's centerline...
OTHER_ROAD_CLEAR_M = 6.0  # ...or another road's
TREE_BLOCK_M = 8.0        # one tree per block of tree cells (bigger blocks: fewer, bigger trees)
TREE_MIN_COVER = 0.3      # share of a block that's canopy for a tree to stand there
CONIFER_SINGLE_SHARE = 0.6
BIN_ROUND_SHARE = 0.71
SPLIT_FILL = 0.8          # a roof patch filling less of its rectangle than this is cut up...
SPLIT_MIN_M2 = 150.0      # ...if it's this big
SPLIT_MAX_PIECES = 12
SPLIT_MAX_HEIGHT_M = 14.0  # ...but not a co-op's bins and elevators (as tall as no barn is)
FLAT_PITCH = 0.1          # rise per run: flatter than this (6 degrees) is a flat roof
MIN_EAVE_M = 2.4
SLIVER_M = 3.0            # narrower than this, a piece is what was left cutting a roof up: left out
OVERLAP_DROP = 0.2        # a building this much inside a bigger one is part of it (or a misread): left out
STREET_CLEAR_M = 1.0      # buildings and tree trunks keep this far off a street's edge...
STREET_SHIFT_M = 4.0      # ...a building moved up to this far to (the lidar's edges are a meter or two out)
BUILDING_SHIFT_M = 6.0    # a building crowding a bigger one is moved this far out at most (buildings.building_gap)
TREE_SHIFT_M = 6.0        # a tree too close to a building is moved this far out at most (buildings.tree_room)...
MIN_TREE_M = 4.0          # ...or made smaller where it stood, if that leaves a tree this tall...
MIN_CROWN_M = 1.5         # ...with a crown this wide (radius); or left out
STORE_ROAD_M = 60.0       # a flat-roofed building in town this near a road is a store (its front to it)...
STORE_HOUSE_M2 = 260.0    # ...as is a "house" that big
YARD_LIGHT_CLEAR_M = 2.0  # a yard light's pole this far from any building or street at least


def ground_grid(x, y, z, is_ground, west, north, size, cell):
    """Lowest ground point per cell over a size x size box, holes filled from the nearest."""
    n = int(round(size / cell))
    i = np.clip(((x - west) / cell).astype(int), 0, n - 1)
    j = np.clip(((north - y) / cell).astype(int), 0, n - 1)
    grid = np.full((n, n), np.inf)
    np.minimum.at(grid, (j[is_ground], i[is_ground]), z[is_ground])
    hole = ~np.isfinite(grid)
    if hole.all():
        return None
    if hole.any():
        idx = ndimage.distance_transform_edt(hole, return_distances=False, return_indices=True)
        grid = grid[tuple(idx)]
    return grid


def cell_rasters(x, y, hag, single, west, north, size, cell):
    """Per cell, for points standing MIN_HEIGHT_M+ off the ground: count, single-return
    count and the highest point above ground."""
    n = int(round(size / cell))
    i = np.clip(((x - west) / cell).astype(int), 0, n - 1)
    j = np.clip(((north - y) / cell).astype(int), 0, n - 1)
    up = hag >= MIN_HEIGHT_M
    count = np.zeros((n, n), np.float32)
    singles = np.zeros((n, n), np.float32)
    top = np.zeros((n, n), np.float32)
    np.add.at(count, (j[up], i[up]), 1)
    np.add.at(singles, (j[up & single], i[up & single]), 1)
    np.maximum.at(top, (j[up], i[up]), hag[up])
    return count, singles, top


def classify_cells(count, singles, top):
    """Roof and tree masks, and the single-return share (for telling conifers apart)."""
    around = ndimage.uniform_filter(count, 3)
    share = ndimage.uniform_filter(singles, 3) / np.maximum(around, 1e-6)
    has = (top > 0).astype(np.float32)
    k = np.maximum(ndimage.uniform_filter(has, 3), 1e-6)
    mean = ndimage.uniform_filter(top, 3) / k
    rough = np.sqrt(np.maximum(ndimage.uniform_filter(top * top, 3) / k - mean * mean, 0))
    standing = around > 0.3
    roof = standing & (share >= ROOF_SINGLE_SHARE) & (rough < ROOF_ROUGHNESS_M) & (top >= MIN_HEIGHT_M + 0.5)
    roof = ndimage.binary_opening(roof, np.ones((2, 2)))
    tree = standing & ~roof & (top >= TREE_MIN_HEIGHT_M)
    tree = ndimage.binary_opening(tree, np.ones((3, 3)))  # power lines and fences are thinner
    return roof, tree, share


def building_kind(length, width, height, fill, round_share=0.0):
    """What a footprint most likely is (sets the model and colors in the game).
    `round_share` is its area over its smallest enclosing circle's: a (rasterized)
    circle scores ~0.75, a square 0.64."""
    area = length * width
    # Round, or small, square and tall (a bin or silo: houses that narrow aren't that tall).
    if length < 1.15 * width and 4.0 <= length <= 25.0 and height >= 4.0 \
            and (round_share >= BIN_ROUND_SHARE or (length <= 11.0 and height >= 0.9 * length)):
        return "bin"
    if area < 60.0:
        return "shed"
    if height >= 9.0 and area <= 900.0:
        return "barn"
    if area <= 320.0 and height <= 10.0:
        return "house"
    return "shed"  # machine sheds, hog buildings, shops


def largest_rectangle(grid: np.ndarray) -> tuple[int, int, int, int, int]:
    """The biggest all-True axis-aligned rectangle in a boolean grid: (area, row0, col0,
    row1, col1), row1/col1 exclusive (the histogram-and-stack method, one pass a row)."""
    rows, cols = grid.shape
    heights = np.zeros(cols + 1, int)
    best = (0, 0, 0, 0, 0)
    for r in range(rows):
        heights[:cols] = np.where(grid[r], heights[:cols] + 1, 0)
        stack: list[int] = []
        for c in range(cols + 1):
            while stack and heights[stack[-1]] >= heights[c]:
                h = heights[stack.pop()]
                left = stack[-1] + 1 if stack else 0
                area = h * (c - left)
                if area > best[0]:
                    best = (area, r - h + 1, left, r + 1, c)
            stack.append(c)
    return best


def split_patch(e: np.ndarray, n: np.ndarray, cell: float, yaw: float) -> list[tuple]:
    """Cut a patch of roof cells (UTM centers) into rectangles in the frame turned by `yaw`,
    biggest first: [(center e, center n, size along yaw, size across, cell mask)]."""
    c, s = math.cos(yaw), math.sin(yaw)
    u = e * c + n * s
    v = -e * s + n * c
    i = np.round((u - u.min()) / cell).astype(int)
    j = np.round((v - v.min()) / cell).astype(int)
    grid = np.zeros((j.max() + 1, i.max() + 1), bool)
    grid[j, i] = True
    # Close one-cell gaps (the rotated cells don't tile the turned grid exactly).
    grid = ndimage.binary_closing(grid, np.ones((2, 2))) | grid
    out = []
    min_cells = MIN_BUILDING_M2 / (cell * cell)
    for _ in range(SPLIT_MAX_PIECES):
        area, r0, c0, r1, c1 = largest_rectangle(grid)
        if area < min_cells or min(r1 - r0, c1 - c0) * cell < 2.0:
            break
        grid[r0:r1, c0:c1] = False
        uc = u.min() + (c0 + c1 - 1) / 2 * cell
        vc = v.min() + (r0 + r1 - 1) / 2 * cell
        mask = (i >= c0) & (i < c1) & (j >= r0) & (j < r1)
        out.append((uc * c - vc * s, uc * s + vc * c, (c1 - c0) * cell, (r1 - r0) * cell, mask))
    return out


def roof_shape(u: np.ndarray, v: np.ndarray, h: np.ndarray, length: float, width: float) -> tuple[float, float, str, int]:
    """A roof read off its cells (u along the length, v across it, h above the ground):
    (ridge height, eave height, how it slopes, which way). It slopes "length" (a gable
    with its ridge along the length), "width" (the ridge across it), "flat", or one way
    only (a lean-to, or half a gable roof cut along its ridge from the other half):
    "lean_v" (across the width) or "lean_u" (along the length), up toward +v or +u if the
    last number is 1, -v or -u if it's -1."""
    ridge = float(np.percentile(h, 95))
    inner = (np.abs(u) <= length / 2 - 0.7) & (np.abs(v) <= width / 2 - 0.7)  # not the gutters
    if inner.sum() >= 8:
        u, v, h = u[inner], v[inner], h[inner]
    if len(h) < 6:
        return ridge, ridge, "flat", 0
    fits = {}
    for axis, d, run in (("length", np.abs(v), width / 2), ("width", np.abs(u), length / 2),
                         ("lean_v", v, width), ("lean_u", u, length)):
        a = np.column_stack([np.ones_like(d), d])
        coef, *_ = np.linalg.lstsq(a, h, rcond=None)
        resid = float(np.sqrt(np.mean((a @ coef - h) ** 2)))
        slope = float(coef[1])
        if axis in ("length", "width"):
            fits[axis] = (resid, -slope, run, 0)  # (down from the ridge)
        else:
            fits[axis] = (resid, abs(slope), run, 1 if slope > 0 else -1)
    # Ridges mostly run the long way: another shape only if it fits clearly better.
    axis = "length"
    for other in ("width", "lean_v", "lean_u"):
        if fits[other][0] < 0.75 * fits[axis][0] and fits[other][1] > FLAT_PITCH:
            axis = other
    _, pitch, run, side = fits[axis]
    if pitch < FLAT_PITCH:
        return ridge, ridge, "flat", 0
    eave = min(max(ridge - min(pitch, 1.6) * run, MIN_EAVE_M), ridge - 0.3)
    return ridge, eave, axis, side


def buildings_from_mask(roof, top, west, north, cell):
    """Oriented boxes for the patches of roof (a patch that fills its rectangle poorly is
    cut into the rectangles that make it up): center (east, north), length (along the
    ridge), width, yaw of the length (radians counterclockwise from east), ridge and eave
    heights, roof ("gable" or "flat")."""
    labels, n = ndimage.label(roof, np.ones((3, 3)))
    out = []
    for k, sl in enumerate(ndimage.find_objects(labels), start=1):
        if sl is None:
            continue
        rows, cols = np.nonzero(labels[sl] == k)
        area = len(rows) * cell * cell
        if area < MIN_BUILDING_M2 or area > MAX_BUILDING_M2:
            continue
        e = west + (cols + sl[1].start + 0.5) * cell
        nn = north - (rows + sl[0].start + 0.5) * cell
        heights = top[sl][rows, cols]
        corners = np.concatenate([np.column_stack([e + dx, nn + dy])
                                  for dx in (-cell / 2, cell / 2) for dy in (-cell / 2, cell / 2)])
        cloud = shapely.MultiPoint(corners)
        rect = cloud.minimum_rotated_rectangle
        round_share = area / (math.pi * shapely.minimum_bounding_radius(cloud) ** 2)
        ring = np.asarray(rect.exterior.coords)[:4]
        sides = ring[1:] - ring[:-1]
        lengths = np.hypot(sides[:, 0], sides[:, 1])
        long_i = int(np.argmax(lengths[:2]))
        length, width = float(lengths[long_i]), float(lengths[1 - long_i])
        if width < 2.0:
            continue
        fill = area / (length * width)
        yaw = math.atan2(sides[long_i, 1], sides[long_i, 0])
        center = ring.mean(axis=0)
        tall = float(np.percentile(heights, 90)) >= SPLIT_MAX_HEIGHT_M
        if fill >= SPLIT_FILL or area < SPLIT_MIN_M2 or round_share >= BIN_ROUND_SHARE or tall:
            # (A round bin fills ~79% of its box; a co-op's bins and elevator stand together.)
            if fill < MIN_FILL:
                continue
            pieces = [(center[0], center[1], length, width, np.ones(len(e), bool))]
        else:
            pieces = split_patch(e - center[0], nn - center[1], cell, yaw)
            pieces = [(center[0] + pe, center[1] + pn, pl, pw, m) for pe, pn, pl, pw, m in pieces]
        for pe, pn, plen, pwid, mask in pieces:
            pyaw = yaw
            if pwid > plen:
                plen, pwid, pyaw = pwid, plen, yaw + math.pi / 2
            if pwid < 2.0 or mask.sum() < 4:
                continue
            h = heights[mask]
            c, s = math.cos(pyaw), math.sin(pyaw)
            du, dn = e[mask] - pe, nn[mask] - pn
            u = du * c + dn * s
            v = -du * s + dn * c
            ridge, eave, axis, side = roof_shape(u, v, h, plen, pwid)
            whole = len(pieces) == 1
            kind = building_kind(plen, pwid, float(np.percentile(h, 90)), fill if whole else 1.0,
                                 round_share if whole else 0.0)
            if axis in ("width", "lean_u") and kind != "bin":
                # Turned a quarter: the length along the ridge (or the high edge). The old
                # +u is the new -v.
                plen, pwid, pyaw = pwid, plen, pyaw + math.pi / 2
                side = -side
            roof = {"flat": "flat", "lean_v": "lean", "lean_u": "lean"}.get(axis, "gable")
            b = {"e": float(pe), "n": float(pn), "length": plen, "width": pwid, "yaw": pyaw,
                 "height": ridge, "eave": eave, "roof": roof, "fill": fill if whole else 1.0, "kind": kind}
            if roof == "lean":
                b["high"] = -side  # the high side, game z across the building (+v is -z)
            out.append(b)
    return out


def trees_from_mask(tree, top, share, west, north, cell, block=TREE_BLOCK_M):
    """One tree per block of mostly-canopy cells: (east, north, height, crown radius,
    conifer 0/1), placed at the middle of the canopy in the block."""
    b = int(round(block / cell))
    n = tree.shape[0] // b * b
    t = tree[:n, :n].reshape(n // b, b, n // b, b)
    cover = t.mean(axis=(1, 3))
    out = []
    for bj, bi in zip(*np.nonzero(cover >= TREE_MIN_COVER)):
        r0, c0 = bj * b, bi * b
        rows, cols = np.nonzero(tree[r0:r0 + b, c0:c0 + b])
        h = top[r0 + rows, c0 + cols]
        e = west + (c0 + cols.mean() + 0.5) * cell
        nn = north - (r0 + rows.mean() + 0.5) * cell
        conifer = float(share[r0 + rows, c0 + cols].mean()) >= CONIFER_SINGLE_SHARE
        radius = block * 0.5 * math.sqrt(cover[bj, bi]) + 0.8
        height = float(np.percentile(h, 90))
        if height > TREE_MAX_HEIGHT_M:
            continue
        out.append((e, nn, height, radius, 1.0 if conifer else 0.0))
    return out


def corridor_tiles(route_xy, half_width, tile):
    tree = cKDTree(route_xy)
    reach = half_width + tile * math.sqrt(0.5)
    xs = np.arange(math.floor((route_xy[:, 0].min() - reach) / tile), math.ceil((route_xy[:, 0].max() + reach) / tile))
    ys = np.arange(math.floor((route_xy[:, 1].min() - reach) / tile), math.ceil((route_xy[:, 1].max() + reach) / tile))
    cands = np.array([(a, b) for a in xs for b in ys])
    d, near = tree.query((cands + 0.5) * tile)
    keep = d <= reach
    return cands[keep][np.argsort(near[keep])]


def footprint(b: dict, east_north: bool = False) -> shapely.Polygon:
    """A building's footprint as a polygon, in game x/z (or UTM east/north)."""
    c, s = math.cos(b["yaw"]), math.sin(b["yaw"])
    hl, hw = b["length"] / 2, b["width"] / 2
    # yaw is counterclockwise from east looking down, i.e. in east/north; game z = -north.
    pts = [(dx * c - dy * s, dx * s + dy * c) for dx, dy in ((-hl, -hw), (hl, -hw), (hl, hw), (-hl, hw))]
    if east_north:
        return shapely.Polygon([(b["e"] + u, b["n"] + v) for u, v in pts])
    return shapely.Polygon([(b["x"] + u, b["z"] - v) for u, v in pts])


def yard_distances(route: dict, structures: list[dict]) -> np.ndarray:
    """Meters (0-255) from each terrain tile vertex to the nearest building footprint, in
    the order and layout of terrain.bin."""
    t = route["terrain"]
    size, grid = t["tile_size_m"], t["grid"]
    step = size / (grid - 1)
    out = np.full((len(t["tiles"]), grid, grid), 255, dtype=np.uint8)
    if not structures:
        return out
    shapes = [footprint(b) for b in structures]
    index = shapely.STRtree(shapes)
    local = np.arange(grid) * step
    lx, lz = np.meshgrid(local, local)  # row = z, col = x
    for k, (a, b, _) in enumerate(t["tiles"]):
        pts = shapely.points(a * size + lx.ravel(), b * size + lz.ravel())
        nearest = index.query_nearest(pts, max_distance=255.0, return_distance=True, all_matches=False)
        (src, _), dist = nearest
        d = np.full(len(pts), 255.0)
        d[src] = dist
        out[k] = np.clip(np.round(d), 0, 255).reshape(grid, grid)
    return out


def landmark_footprints() -> list[dict]:
    """The hand-built landmarks' rectangles (the route's landmarks.json), as buildings:
    the corn and the fences keep their distance from them too."""
    path = config.OUT_DIR / "landmarks.json"
    if not path.exists():
        return []
    out = []
    for lm in json.loads(path.read_text())["landmarks"]:
        for c in lm["clear"]:
            if len(c) == 5:  # [x, z, half_x, half_z, yaw]: turned with the building
                x, z, hx, hz, yaw = c
                out.append({"x": x, "z": z, "length": 2 * hx, "width": 2 * hz,
                            "yaw": yaw, "height": 6.0, "kind": "landmark"})
            else:  # [x0, z0, x1, z1], square to the compass
                x0, z0, x1, z1 = c
                out.append({"x": (x0 + x1) / 2, "z": (z0 + z1) / 2, "length": x1 - x0, "width": z1 - z0,
                            "yaw": 0.0, "height": 6.0, "kind": "landmark"})
    return out


def in_towns(route: dict) -> np.ndarray:
    """Per terrain tile vertex: inside city limits (the route's places.json "towns")."""
    t = route["terrain"]
    size, grid = t["tile_size_m"], t["grid"]
    out = np.zeros((len(t["tiles"]), grid, grid), dtype=bool)
    path = config.OUT_DIR / "places.json"
    towns = json.loads(path.read_text()).get("towns", []) if path.exists() else []
    if not towns:
        return out
    area = shapely.union_all([shapely.Polygon(np.reshape(tw["outline"], (-1, 2))) for tw in towns])
    shapely.prepare(area)
    local = np.arange(grid) * (size / (grid - 1))
    lx, lz = np.meshgrid(local, local)
    for k, (a, b, _) in enumerate(t["tiles"]):
        out[k] = shapely.contains_xy(area, a * size + lx, b * size + lz)
    return out


def along_streams(route: dict) -> np.ndarray:
    """Per terrain tile vertex: within STREAM_YARD_M of a named creek or river (the
    route's places.json "streams"), where the banks are grass and trees, not crops."""
    t = route["terrain"]
    size, grid = t["tile_size_m"], t["grid"]
    out = np.zeros((len(t["tiles"]), grid, grid), dtype=bool)
    streams = stream_lines()
    if not streams:
        return out
    banks = shapely.union_all([shapely.LineString(np.reshape(s["points"], (-1, 2))) for s in streams]).buffer(
        config.STREAM_YARD_M)
    shapely.prepare(banks)
    local = np.arange(grid) * (size / (grid - 1))
    lx, lz = np.meshgrid(local, local)
    for k, (a, b, _) in enumerate(t["tiles"]):
        out[k] = shapely.contains_xy(banks, a * size + lx, b * size + lz)
    return out


CREEK_HALF_M = 4.0    # half the water drawn for a creek (Bridges.CREEK_WIDTH)...
RIVER_HALF_M = 12.0   # ...and for a river (RIVER_WIDTH: a stream whose name ends "River")
BANK_FAR_M = 20.5     # banks.bin counts down from this far from the water's edge (TerrainTiles.BANK_FAR)


def stream_lines() -> list[dict]:
    """The named creeks and rivers (places.json "streams"), or none."""
    path = config.OUT_DIR / "places.json"
    return json.loads(path.read_text()).get("streams", []) if path.exists() else []


def creek_banks(route: dict, streams: list[dict]) -> np.ndarray:
    """Per terrain tile vertex, in the layout of terrain.bin: how far it is from the edge of a
    creek's or river's water (drawn `CREEK_HALF_M` or `RIVER_HALF_M` either side of its line),
    as round((BANK_FAR_M - meters) * 10), 0-255: 0 is BANK_FAR_M or further (and the ground with
    no byte at all reads as that), 205 the water's edge, 255 5 m out under the water."""
    t = route["terrain"]
    size, grid = t["tile_size_m"], t["grid"]
    out = np.zeros((len(t["tiles"]), grid, grid), dtype=np.uint8)
    local = np.arange(grid) * (size / (grid - 1))
    lx, lz = np.meshgrid(local, local)
    for river in (False, True):
        lines = [shapely.LineString(np.reshape(s["points"], (-1, 2))) for s in streams
                 if s.get("name", "").endswith("River") == river and len(s["points"]) >= 4]
        if not lines:
            continue
        half = RIVER_HALF_M if river else CREEK_HALF_M
        water = shapely.union_all(lines)
        near = water.buffer(BANK_FAR_M + half + size * 0.75)
        shapely.prepare(near)
        for k, (a, b, _) in enumerate(t["tiles"]):
            if not shapely.contains_xy(near, (a + 0.5) * size, (b + 0.5) * size):
                continue
            meters = shapely.distance(water, shapely.points(a * size + lx, b * size + lz)) - half
            out[k] = np.maximum(out[k], np.clip(np.round((BANK_FAR_M - meters) * 10.0), 0, 255).astype(np.uint8))
    return out


SIDEWALK_PARKWAY_M = 2.0    # a town street's sidewalk starts this far past its edge (Streets.PARKWAY)...
SIDEWALK_M = 1.5            # ...and is this wide (Streets.WALK)
SIDEWALK_IA1_CLEAR_M = 8.0  # none nearer IA 1's centerline than this (its shoulder)
SIDEWALK_BUILDING_M = 0.4   # nor this near a building


def sidewalks(route: dict, streets: list[dict], buildings: list[dict], towns: list[dict]) -> dict[int, list[str]]:
    """Where a town's paved streets' sidewalks go (game: Streets._add_walks), worked out here so
    the game doesn't have to as it streams the streets in. For each paved street (not a
    driveway) whose middle point is in a town: per side (left, right as you go along its
    points), a "1" for each point where the sidewalk's row there (its inner edge, middle and
    outer edge) is on the terrain, off every street and driveway, clear of the buildings and IA
    1, else "0". {street index: [left, right]}."""
    if not towns or not streets:
        return {}
    t = route["terrain"]
    size = t["tile_size_m"]
    tiles = {(int(a), int(b)) for a, b, _ in t["tiles"]}
    area = shapely.union_all([shapely.Polygon(np.reshape(tw["outline"], (-1, 2))) for tw in towns])
    shapely.prepare(area)
    paved = shapely.union_all([shapely.LineString(np.reshape(s["points"], (-1, 5))[:, [0, 4]]).buffer(s["half_width"])
                               for s in streets if len(s["points"]) >= 10])
    shapely.prepare(paved)
    footprints = []
    for b in buildings:
        c, s_ = math.cos(b["yaw"]), math.sin(b["yaw"])
        u, v = np.array([c, -s_]) * b["length"] / 2, np.array([s_, c]) * b["width"] / 2
        o = np.array([b["x"], b["z"]])
        footprints.append(shapely.Polygon([o - u - v, o + u - v, o + u + v, o - u + v]).buffer(SIDEWALK_BUILDING_M))
    built = shapely.union_all(footprints) if footprints else shapely.Polygon()
    shapely.prepare(built)
    pts = np.array(route["points"]).reshape(-1, 3)[:, [0, 2]]
    ia1 = shapely.LineString(pts).buffer(SIDEWALK_IA1_CLEAR_M)
    shapely.prepare(ia1)
    out = {}
    for k, st in enumerate(streets):
        xz = np.reshape(st["points"], (-1, 5))[:, [0, 4]]
        n = len(xz)
        if st["kind"] != "paved" or st.get("driveway") or n < 2 or not shapely.contains_xy(area, *xz[n // 2]):
            continue
        fwd = xz[np.minimum(np.arange(n) + 1, n - 1)] - xz[np.maximum(np.arange(n) - 1, 0)]
        fwd /= np.maximum(np.hypot(fwd[:, 0], fwd[:, 1]), 1e-9)[:, None]
        right = np.column_stack([-fwd[:, 1], fwd[:, 0]])
        sides = []
        for side in (-1.0, 1.0):
            inner = xz + right * side * (st["half_width"] + SIDEWALK_PARKWAY_M)
            ok = np.ones(n, dtype=bool)
            for at in (inner, inner + right * side * SIDEWALK_M / 2, inner + right * side * SIDEWALK_M):
                on_tiles = np.array([(math.floor(x / size), math.floor(z / size)) in tiles for x, z in at])
                ok &= on_tiles & ~shapely.contains_xy(paved, at[:, 0], at[:, 1]) \
                    & ~shapely.contains_xy(built, at[:, 0], at[:, 1]) & ~shapely.contains_xy(ia1, at[:, 0], at[:, 1])
            sides.append("".join("1" if f else "0" for f in ok))
        out[k] = sides
    return out


LIGHT_SET_BACK_M = 1.0     # a side street's light stands this far past its edge (before the sidewalk)...
LIGHT_EVERY_M = 75.0       # ...one at a corner, and along a block one this far from the last
LIGHT_MERGE_M = 25.0       # one light a corner, however many pieces of street meet there
LIGHT_BUILDING_M = 1.5     # clear of a building by this...
LIGHT_CROWN_M = 0.6        # ...of a tree's crown by this past its edge (as the utility poles)...
LIGHT_IA1_M = 20.0         # ...and of IA 1's centerline (its main street has lights of its own)
LIGHT_STEP_M = 3.0         # (walking a block)
LIGHT_REACH_M = 2.0        # its head this far out from the pole (game: SIDE_LIGHT_ARM and the head), over a street


def street_lights(route: dict, streets: list[dict], buildings: list[dict], trees: np.ndarray,
                  town: set[int]) -> list[list[float]]:
    """The towns' side streets' lights (game: Landmarks._side_street_lights): one on a corner
    of each crossing of two town streets (`town`: their indices), and along a block wherever
    the last is LIGHT_EVERY_M behind, alternating sides; each on the grass between the curb
    and the sidewalk, clear of every street and driveway, the buildings, the trees' crowns and
    IA 1, with its head out over a street (on a T, over the street that goes on), or none
    there. [x, z, yaw]: its arm points the way yaw turns +z, over the street."""
    if not town:
        return []
    t = route["terrain"]
    size = t["tile_size_m"]
    tiles = {(int(a), int(b)) for a, b, _ in t["tiles"]}
    paved = shapely.union_all([shapely.LineString(np.reshape(s["points"], (-1, 5))[:, [0, 4]]).buffer(s["half_width"] + 0.3)
                               for s in streets if len(s["points"]) >= 10])
    shapely.prepare(paved)
    surface = shapely.union_all([shapely.LineString(np.reshape(s["points"], (-1, 5))[:, [0, 4]]).buffer(s["half_width"] - 0.3)
                                 for s in streets if len(s["points"]) >= 10])  # (its head well in over it)
    shapely.prepare(surface)
    foot = []
    for b in buildings:
        c, s_ = math.cos(b["yaw"]), math.sin(b["yaw"])
        u, v = np.array([c, -s_]) * b["length"] / 2, np.array([s_, c]) * b["width"] / 2
        o = np.array([b["x"], b["z"]])
        foot.append(shapely.Polygon([o - u - v, o + u - v, o + u + v, o - u + v]).buffer(LIGHT_BUILDING_M))
    built = shapely.union_all(foot) if foot else shapely.Polygon()
    shapely.prepare(built)
    pts = np.array(route["points"]).reshape(-1, 3)[:, [0, 2]]
    ia1 = shapely.LineString(pts).buffer(LIGHT_IA1_M)
    shapely.prepare(ia1)
    crowns = np.array([shapes.crown(h, r, bool(c))[0] for h, r, c in trees[:, 2:5]]) if len(trees) else np.zeros(0)
    index = cKDTree(trees[:, :2]) if len(trees) else None
    reach = (crowns.max() if len(crowns) else 0.0) + LIGHT_CROWN_M

    def clear(p: np.ndarray) -> bool:
        if (math.floor(p[0] / size), math.floor(p[1] / size)) not in tiles:
            return False
        if shapely.contains_xy(paved, *p) or shapely.contains_xy(built, *p) or shapely.contains_xy(ia1, *p):
            return False
        if index is not None:
            for i in index.query_ball_point(p, reach):
                if np.hypot(*(trees[i, :2] - p)) < crowns[i] + LIGHT_CROWN_M:
                    return False
        return True

    lights: list[list[float]] = []
    placed = []  # (x, z)

    def near(p, d):
        return any(math.hypot(p[0] - q[0], p[1] - q[1]) < d for q in placed)

    def over(p, arm):
        return shapely.contains_xy(surface, *(p + arm * LIGHT_REACH_M))

    def place(p, arm):
        lights.append([round(float(p[0]), 2), round(float(p[1]), 2), round(math.atan2(arm[0], arm[1]), 3)])
        placed.append((p[0], p[1]))

    def heading(xz, at):
        i = int(np.argmin(np.hypot(xz[:, 0] - at[0], xz[:, 1] - at[1])))
        d = xz[min(i + 1, len(xz) - 1)] - xz[max(i - 1, 0)]
        d = d / max(np.hypot(*d), 1e-9)
        return d, np.array([-d[1], d[0]])

    lines = {k: np.reshape(streets[k]["points"], (-1, 5))[:, [0, 4]] for k in town}
    keys = sorted(town)
    # The corners.
    for a_i, i in enumerate(keys):
        li = shapely.LineString(lines[i])
        for j in keys[a_i + 1:]:
            cross = li.intersection(shapely.LineString(lines[j]))
            for g in getattr(cross, "geoms", [cross]):
                if g.is_empty or g.geom_type != "Point":
                    continue
                at = np.array([g.x, g.y])
                if near(at, LIGHT_MERGE_M):
                    continue
                d, n = heading(lines[i], at)
                hw_i, hw_j = streets[i]["half_width"], streets[j]["half_width"]
                start = int(abs(at[0] * 7 + at[1] * 13)) % 4
                for k in range(4):
                    a, b = ((1, 1), (1, -1), (-1, -1), (-1, 1))[(start + k) % 4]
                    p = at + d * a * (hw_j + LIGHT_SET_BACK_M + 0.5) + n * b * (hw_i + LIGHT_SET_BACK_M)
                    arm = next((v for v in (-n * b, -d * a) if over(p, v)), None)
                    if arm is not None and clear(p):
                        place(p, arm)
                        break
    # Along the blocks.
    for k in keys:
        xz, hw = lines[k], streets[k]["half_width"]
        seg = np.hypot(*np.diff(xz, axis=0).T)
        along = np.concatenate([[0.0], np.cumsum(seg)])
        side = 1.0
        s = 0.0
        while s <= along[-1]:
            i = min(int(np.searchsorted(along, s, side="right")) - 1, len(xz) - 2)
            f = (s - along[i]) / max(seg[i], 1e-9)
            at = xz[i] + (xz[i + 1] - xz[i]) * f
            if not near(at, LIGHT_EVERY_M):
                d = (xz[i + 1] - xz[i]) / max(seg[i], 1e-9)
                n = np.array([-d[1], d[0]])
                for b in (side, -side):
                    p = at + n * b * (hw + LIGHT_SET_BACK_M)
                    if clear(p) and over(p, -n * b):
                        place(p, -n * b)
                        side = -side
                        break
            s += LIGHT_STEP_M
    return lights


def write_walks(route: dict, buildings: list[dict], trees: np.ndarray | None = None) -> None:
    """walks.json: the town streets' sidewalks (sidewalks()) and their lights (street_lights())."""
    streets_path = config.OUT_DIR / "streets.json"
    places_path = config.OUT_DIR / "places.json"
    streets = json.loads(streets_path.read_text())["streets"] if streets_path.exists() else []
    towns = json.loads(places_path.read_text()).get("towns", []) if places_path.exists() else []
    walks = sidewalks(route, streets, buildings, towns)
    lights = street_lights(route, streets, buildings, trees if trees is not None else np.zeros((0, 5)), set(walks))
    (config.OUT_DIR / "walks.json").write_text(json.dumps({
        "note": "Per town street (by its index in streets.json): where its sidewalks go, left and right, "
                "a character per point (tools/bake_lidar.py sidewalks); and the side streets' lights, "
                "[x, z, the arm's yaw] (street_lights).",
        "walks": {str(k): v for k, v in walks.items()}, "lights": lights}, separators=(",", ":")))
    print(f"walks: {len(walks)} town streets, {sum(v.count('1') for w in walks.values() for v in w)} sidewalk rows, "
          f"{len(lights)} street lights")


WOODS_RES_M = 2.0     # the crowns are drawn on a grid this fine...
WOODS_AROUND_M = 24.0  # ...and each terrain vertex takes the share under them this far across (a
#                        lone tree in a field is a little shade, a woodlot most of it)


def woods_cover(route: dict, trees: np.ndarray) -> np.ndarray:
    """Per terrain tile vertex, in the layout of terrain.bin: the share (0-255) of the
    ground around it that's under the trees' crowns, as the game draws them (game trees:
    x, z, height, lidar crown radius, conifer)."""
    t = route["terrain"]
    size, grid = t["tile_size_m"], t["grid"]
    step = size / (grid - 1)
    out = np.zeros((len(t["tiles"]), grid, grid), dtype=np.uint8)
    if len(trees) == 0:
        return out
    radii = np.array([shapes.crown(h, r, bool(c))[0] for h, r, c in trees[:, 2:5]])
    index = cKDTree(trees[:, :2])
    margin = radii.max() + WOODS_AROUND_M
    n = int(round((size + 2 * margin) / WOODS_RES_M))
    centers = (np.arange(n) + 0.5) * WOODS_RES_M - margin  # cell centers, from the tile's corner
    window = int(round(WOODS_AROUND_M / WOODS_RES_M))
    at = np.round((np.arange(grid) * step + margin) / WOODS_RES_M - 0.5).astype(int)
    for k, (a, b, _) in enumerate(t["tiles"]):
        near = index.query_ball_point([(a + 0.5) * size, (b + 0.5) * size], size * 0.71 + margin)
        if not near:
            continue
        under = np.zeros((n, n), dtype=bool)  # row = z, col = x
        for i in near:
            x, z = trees[i, 0] - a * size, trees[i, 1] - b * size
            r = radii[i]
            c0, c1 = np.searchsorted(centers, [x - r, x + r])
            r0, r1 = np.searchsorted(centers, [z - r, z + r])
            if c0 >= c1 or r0 >= r1:
                continue
            dx, dz = centers[c0:c1] - x, centers[r0:r1] - z
            under[r0:r1, c0:c1] |= dz[:, None] ** 2 + dx[None, :] ** 2 <= r * r
        share = ndimage.uniform_filter(under.astype(np.float32), size=window, mode="constant")
        out[k] = np.clip(np.round(share[np.ix_(at, at)] * 255), 0, 255).astype(np.uint8)
    return out


WOODS_EDGE = 0.35  # more of the ground than this under the crowns is the woods (CornField.WOODS_EDGE)


def write_yards(route: dict, structures: list[dict], trees: np.ndarray) -> None:
    """yard_dist.bin, woods.bin, banks.bin and walks.json."""
    woods = woods_cover(route, trees)
    woods.tofile(config.OUT_DIR / "woods.bin")
    print(f"woods: {(woods > 128).sum()} terrain vertices mostly under trees")
    banks = creek_banks(route, stream_lines())
    banks.tofile(config.OUT_DIR / "banks.bin")
    print(f"banks: {(banks >= 175).sum()} terrain vertices within 3 m of a creek's or river's water")
    yards = yard_distances(route, structures + landmark_footprints())
    yards[in_towns(route)] = 0  # all lawns in town: no crops
    # Nor on the creeks' banks: grass, or the woods' floor where they're wooded (a lawn's
    # mown, so it's drawn over the woods' floor).
    yards[along_streams(route) & (woods <= WOODS_EDGE * 255)] = 0

    yards.tofile(config.OUT_DIR / "yard_dist.bin")
    print(f"yards: {(yards < 30).sum()} terrain vertices within 30 m of a building")
    write_walks(route, structures, trees)


def bake_tiles(tiles, route_tree, other_area, town=None) -> tuple[list[dict], list[tuple]]:
    """Buildings and trees (UTM) in the cores of these lidar tiles, kept if they're within
    the corridor along the route but clear of it and of the other roads; or with `town` (a
    prepared UTM area), those in it that are past the corridor instead."""
    reader = EptReader()
    tile, margin, cell = config.LIDAR_TILE_M, config.LIDAR_MARGIN_M, config.LIDAR_CELL_M
    buildings, trees = [], []
    t0 = time.time()
    for done, (a, b) in enumerate(tiles):
        west, south = a * tile - margin, b * tile - margin
        size = tile + 2 * margin
        north = south + size
        p = reader.read(west, south, west + size, north, config.LIDAR_DEPTH)
        p = p.take((p.classification != 7) & (p.classification != 18))
        if len(p) == 0:
            continue
        g = config.LIDAR_GROUND_CELL_M
        ground = ground_grid(p.x, p.y, p.z, p.classification == 2, west, north, size, g)
        if ground is None:
            continue
        n = ground.shape[0]
        gi = np.clip(((p.x - west) / g).astype(int), 0, n - 1)
        gj = np.clip(((north - p.y) / g).astype(int), 0, n - 1)
        hag = np.where(p.classification == 1, p.z - ground[gj, gi], 0.0)
        single = p.number_of_returns == 1
        count, singles, top = cell_rasters(p.x, p.y, hag, single, west, north, size, cell)
        roof, tree, share = classify_cells(count, singles, top)

        def core(e, nn):
            return a * tile <= e < (a + 1) * tile and b * tile <= nn < (b + 1) * tile

        for bl in buildings_from_mask(roof, top, west, north, cell):
            if not core(bl["e"], bl["n"]):
                continue
            d, _ = route_tree.query([bl["e"], bl["n"]])
            reach = math.hypot(bl["length"], bl["width"]) / 2
            if town is None and (d - reach < ROAD_CLEAR_M or d > config.LIDAR_HALF_WIDTH_M + reach):
                continue
            if town is not None and (d <= config.LIDAR_HALF_WIDTH_M + reach or not town.contains(shapely.Point(bl["e"], bl["n"]))):
                continue
            if other_area.contains(shapely.Point(bl["e"], bl["n"])):
                continue
            buildings.append(bl)
        for tr in trees_from_mask(tree, top, share, west, north, cell):
            if not core(tr[0], tr[1]):
                continue
            d, _ = route_tree.query(tr[:2])
            if town is None and (d - tr[3] < ROAD_CLEAR_M - 4.0 or d > config.LIDAR_HALF_WIDTH_M):
                continue
            if town is not None and (d <= config.LIDAR_HALF_WIDTH_M or not town.contains(shapely.Point(tr[0], tr[1]))):
                continue
            if other_area.contains(shapely.Point(tr[0], tr[1])):
                continue
            trees.append(tr)
        if done % 10 == 0 or done == len(tiles) - 1:
            print(f"tile {done + 1}/{len(tiles)}: {len(buildings)} buildings, {len(trees)} trees, {time.time() - t0:.0f} s")
    return buildings, trees


def main():
    import sys
    config.use_args(sys.argv)
    out_dir = config.OUT_DIR
    if "--reclassify" in sys.argv:  # new kind rules, same footprints
        path = out_dir / "structures.json"
        data = json.loads(path.read_text())
        for b in data["buildings"]:
            if b["kind"] != "bin":  # (round ones already found stay bins)
                b["kind"] = building_kind(b["length"], b["width"], b["height"], 1.0)
        path.write_text(json.dumps(data, separators=(",", ":")))
        kinds = {k: sum(1 for b in data["buildings"] if b["kind"] == k) for k in ("house", "barn", "shed", "bin")}
        print(f"buildings: {len(data['buildings'])} {kinds}")
        return
    if "--tidy" in sys.argv:  # the tidying alone, over what's baked
        route = json.loads((out_dir / "route.json").read_text())
        pts = np.array(route["points"]).reshape(-1, 3)
        data = json.loads((out_dir / "structures.json").read_text())
        trees = np.fromfile(out_dir / "trees.bin", dtype="<f4").reshape(-1, 5)
        structures, trees = tidy(data["buildings"], trees, out_dir, pts[:, [0, 2]])
        write_structures(out_dir, structures, trees, route)
        return
    if "--yards" in sys.argv:
        route = json.loads((out_dir / "route.json").read_text())
        write_yards(route, json.loads((out_dir / "structures.json").read_text())["buildings"],
                    np.fromfile(out_dir / "trees.bin", dtype="<f4").reshape(-1, 5))
        return
    route = json.loads((out_dir / "route.json").read_text())
    o = route["origin"]
    pts = np.array(route["points"]).reshape(-1, 3)
    route_xy = np.column_stack([pts[:, 0] + o["easting"], o["northing"] - pts[:, 2]])
    route_tree = cKDTree(route_xy)
    roads = read_roads(config.ROAD_BBOX)
    project_roads(roads)
    town_box = config.town_box_utm()
    # (In the town square, the route's own highway is another road too: E Ave, past where it starts.)
    other = shapely.MultiLineString([ln for r in roads for ln in r.lines
                                     if config.ROUTE_STATE not in r.state_routes or ("--town" in sys.argv and town_box)])
    other_area = shapely.prepared.prep(other.buffer(OTHER_ROAD_CLEAR_M))
    tile = config.LIDAR_TILE_M
    if "--town" in sys.argv:
        if town_box is None:
            raise SystemExit(f"{config.ROUTE_ID} has no town (config.py)")
        w, so, e, n = town_box
        tiles = [(a, b) for a in range(math.floor(w / tile), math.ceil(e / tile))
                 for b in range(math.floor(so / tile), math.ceil(n / tile))]
        print(f"{config.TOWN['name']}: baking {len(tiles)} lidar tiles over the square, for what's past the corridor")
        fresh_b, fresh_t = bake_tiles(tiles, route_tree, other_area, shapely.prepared.prep(shapely.box(*town_box)))
        data = json.loads((out_dir / "structures.json").read_text())
        trees = np.fromfile(out_dir / "trees.bin", dtype="<f4").reshape(-1, 5)
        print(f"adding {len(fresh_b)} buildings and {len(fresh_t)} trees to the {len(data['buildings'])} and {len(trees)} there")
        structures = data["buildings"] + game_structures(fresh_b, o)
        if fresh_t:
            trees = np.vstack([trees, game_trees(fresh_t, o)])
        structures, trees = tidy(structures, trees, out_dir, pts[:, [0, 2]])
        write_structures(out_dir, structures, trees, route)
        return
    if "--extend" in sys.argv:
        # The route got longer (same origin, same road up to the old end): bake just the
        # tiles near the new road and swap them in, keeping everything else as it was.
        old = json.loads(Path(sys.argv[sys.argv.index("--extend") + 1]).read_text())
        old_n = len(old["points"]) // 3
        tiles = corridor_tiles(route_xy[max(old_n - 1, 0):], config.LIDAR_HALF_WIDTH_M, tile)
        print(f"re-baking {len(tiles)} tiles past the old end")
        fresh_b, fresh_t = bake_tiles(tiles, route_tree, other_area)
        redone = {(int(a), int(b)) for a, b in tiles}

        def in_redone(e, nn):
            return (math.floor(e / tile), math.floor(nn / tile)) in redone

        data = json.loads((out_dir / "structures.json").read_text())
        kept = [s for s in data["buildings"] if not in_redone(s["x"] + o["easting"], o["northing"] - s["z"])]
        old_trees = np.fromfile(out_dir / "trees.bin", dtype="<f4").reshape(-1, 5)
        keep = np.array([not in_redone(x + o["easting"], o["northing"] - z) for x, z in old_trees[:, :2]], dtype=bool)
        print(f"kept {len(kept)}/{len(data['buildings'])} buildings and {keep.sum()}/{len(old_trees)} trees")
        structures = kept + game_structures(fresh_b, o)
        trees = old_trees[keep]
        if fresh_t:
            trees = np.vstack([trees, game_trees(fresh_t, o)])
        structures, trees = tidy(structures, trees, out_dir, pts[:, [0, 2]])
        write_structures(out_dir, structures, trees, route)
        return
    tiles = corridor_tiles(route_xy, config.LIDAR_HALF_WIDTH_M, tile)
    buildings, trees = bake_tiles(tiles, route_tree, other_area)
    structures, trees = tidy(game_structures(buildings, o), game_trees(trees, o), out_dir, pts[:, [0, 2]])
    write_structures(out_dir, structures, trees, route)


def game_structures(buildings: list[dict], o: dict) -> list[dict]:
    """Game coordinates: x = east, z = south of the origin."""
    return [{
        "x": round(bl["e"] - o["easting"], 2), "z": round(o["northing"] - bl["n"], 2),
        "length": round(bl["length"], 2), "width": round(bl["width"], 2),
        "yaw": round(bl["yaw"], 4), "height": round(bl["height"], 2),
        "eave": round(bl.get("eave", bl["height"] * 0.6), 2), "roof": bl.get("roof", "gable"), "kind": bl["kind"],
        **({"high": bl["high"]} if "high" in bl else {}),
    } for bl in buildings]


def street_area(out_dir: Path) -> shapely.Geometry:
    """The town streets and side roads (the route's streets.json, game x/z), each out to
    STREET_CLEAR_M past its edge. (Not the driveways: they were traced round the
    buildings, after them; bake_driveways.py.)"""
    path = out_dir / "streets.json"
    if not path.exists():
        return shapely.Polygon()
    parts = []
    for st in json.loads(path.read_text())["streets"]:
        if st.get("driveway"):
            continue
        p = np.reshape(st["points"], (-1, 5))
        if len(p) >= 2:
            parts.append(shapely.LineString(p[:, [0, 4]]).buffer(st["half_width"] + STREET_CLEAR_M))
    area = shapely.union_all(parts) if parts else shapely.Polygon()
    shapely.prepare(area)
    return area


def lot_area(out_dir: Path) -> shapely.Geometry:
    """The parking lots (the route's lots.json, game x/z; bake_lots.py clears the trees
    off them), for keeping a moved tree off them."""
    path = out_dir / "lots.json"
    if not path.exists():
        return shapely.Polygon()
    polys = [shapely.Polygon(np.reshape(lot["outline"], (-1, 2))) for lot in json.loads(path.read_text())["lots"]]
    area = shapely.union_all([p.buffer(0) for p in polys]) if polys else shapely.Polygon()
    shapely.prepare(area)
    return area


def _away(poly: shapely.Geometry, x: float, z: float, need: float) -> tuple[float, float]:
    """(x, z) moved straight away from `poly` until it's `need` m clear of it."""
    p = shapely.Point(x, z)
    edge = poly.exterior
    q = edge.interpolate(edge.project(p))
    dx, dz = x - q.x, z - q.y
    d = math.hypot(dx, dz)
    if d < 1e-6:  # on the edge: out from the middle
        c = poly.centroid
        dx, dz, d = x - c.x, z - c.y, max(math.hypot(x - c.x, z - c.y), 1e-6)
    if poly.contains(p):
        dx, dz = -dx, -dz
    return q.x + dx / d * need, q.y + dz / d * need


def tidy(structures: list[dict], trees: np.ndarray, out_dir: Path, route_xz: np.ndarray) -> tuple[list[dict], np.ndarray]:
    """Buildings shaped as real ones are built (buildings.reshape: a gable read as two
    lean-tos made one again, strips left cutting roofs up left out, a silo a bin...), and
    buildings and trees that don't run into each other, the streets or the landmarks:
    - buildings on a street are moved off it (up to STREET_SHIFT_M) or left out, and ones in a
      landmark's rectangles are left out (the landmark stands there);
    - a building mostly inside a bigger one (OVERLAP_DROP) is left out, as is a sliver
      narrower than SLIVER_M (what was left over cutting a roof patch up);
    - a building into a bigger one, touching it or closer than buildings are built
      (buildings.building_gap: 4 m between farm buildings, 3 m beside a house; a lean-to
      built onto a wall, a row of stores and a co-op's bins excepted) is cut back from it
      (its far walls where the lidar has them), or moved out from it (BUILDING_SHIFT_M at
      most, not onto a street, a lot or a landmark, nor nearer the road), or, a big one,
      cut back further; or left out;
    - a tree stands a yard's width from a building's walls, its crown clear of them by a
      meter unless it's all up over the ridge (buildings.tree_room: the lidar puts a tree
      where its crown is, and a crown hangs over a roof from a trunk in the yard): moved
      out from it a little way, or made smaller where it stood, or left out, as are trees
      on a street or by a landmark."""
    structures, shaped = shapes.reshape(structures)  # (as real ones are built: tools/buildings.py)
    print("reshaped: " + ", ".join(f"{k} {v}" for k, v in shaped.items() if v))
    streets = street_area(out_dir)
    landmarks = [footprint(b) for b in landmark_footprints()]
    lm = shapely.union_all(landmarks) if landmarks else shapely.Polygon()
    shapely.prepare(lm)
    route_tree = cKDTree(route_xz)
    counts = {"off street": 0, "street": 0, "landmark": 0, "inside another": 0, "sliver": 0}
    kept: list[dict] = []
    for b in structures:
        if b["width"] < SLIVER_M and b["kind"] != "bin":
            counts["sliver"] += 1
            continue
        poly = footprint(b)
        if lm.intersects(poly) and lm.intersection(poly).area > 1.0:
            counts["landmark"] += 1
            continue
        if streets.intersects(poly) and streets.intersection(poly).area > 1.0:
            moved = False
            for _ in range(int(STREET_SHIFT_M / 0.5)):  # half a meter at a time, away from it
                c = streets.intersection(poly).centroid
                dx, dz = b["x"] - c.x, b["z"] - c.y
                d = max(math.hypot(dx, dz), 1e-6)
                b = dict(b, x=b["x"] + dx / d * 0.5, z=b["z"] + dz / d * 0.5)
                poly = footprint(b)
                if streets.intersection(poly).area <= 1.0:
                    moved = True
                    break
            if moved and route_tree.query([b["x"], b["z"]])[0] - math.hypot(b["length"], b["width"]) / 2 >= ROAD_CLEAR_M:
                counts["off street"] += 1
            else:
                counts["street"] += 1
                continue
        kept.append(b)
    # Biggest first: a smaller one mostly inside a bigger one goes; one crowding a bigger
    # one is cut back from it, or moved out from it, or goes.
    kept.sort(key=lambda b: -b["length"] * b["width"])
    out: list[dict] = []
    polys: list[shapely.Polygon] = []
    cells: dict[tuple[int, int], list[int]] = {}  # (100 m squares: what's been placed near)
    lots = lot_area(out_dir)
    counts.update({"cut back": 0, "moved apart": 0, "crowded": 0})

    def placed_near(b: dict) -> list[int]:
        cx, cz = int(b["x"] // 100), int(b["z"] // 100)
        return [j for dx in (-1, 0, 1) for dz in (-1, 0, 1) for j in cells.get((cx + dx, cz + dz), [])]

    def fits(b: dict, orig: dict) -> bool:
        if b.get("roof") == "lean":  # (a lean-to stays built onto what it was)
            beside = [out[j] for j in placed_near(b)]
            if shapes.lone_lean(b, beside) and not shapes.lone_lean(orig, beside):
                return False
        poly = footprint(b)
        if streets.intersects(poly) and streets.intersection(poly).area > 1.0:
            return False
        if lots.intersects(poly) and lots.intersection(poly).area > 1.0 > lots.intersection(footprint(orig)).area:
            return False
        if lm.intersects(poly) and lm.intersection(poly).area > 1.0:
            return False
        road = lambda o: route_tree.query([o["x"], o["z"]])[0] - math.hypot(o["length"], o["width"]) / 2
        return road(b) >= min(ROAD_CLEAR_M, road(orig))

    def make_room(b: dict) -> tuple[dict | None, str]:
        orig, how = b, ""
        for _ in range(6):
            poly = footprint(b)
            worst = None
            for j in placed_near(b):
                if not polys[j].dwithin(poly, shapes.GAP):
                    continue
                gap, overlap, need = shapes.spacing(b, out[j], poly, polys[j])
                if shapes.crowds(gap, overlap, need):
                    bad = overlap + need - gap
                    if worst is None or bad > worst[0]:
                        worst = (bad, j, need)
            if worst is None:
                return b, how
            _, j, need = worst
            cut = shapes.cut_back(b, out[j], need)
            if cut is not None and fits(cut, orig) and not shapes.crowds(*shapes.spacing(cut, out[j])):
                b, how = cut, how or "cut back"
                continue
            pushed = shapes.push_away(b, out[j], need, BUILDING_SHIFT_M)
            if pushed is not None and math.hypot(pushed["x"] - orig["x"], pushed["z"] - orig["z"]) <= BUILDING_SHIFT_M \
                    and fits(pushed, orig):
                b, how = pushed, "moved apart"
                continue
            cut = shapes.cut_back(b, out[j], need, shapes.KEEP_BIG) if b["length"] * b["width"] >= shapes.BIG_M2 else None
            if cut is not None and fits(cut, orig) and not shapes.crowds(*shapes.spacing(cut, out[j])):
                b, how = cut, how or "cut back"
                continue
            return None, "crowded"
        return None, "crowded"

    for b in kept:
        poly = footprint(b)
        inside = sum(poly.intersection(polys[j]).area for j in placed_near(b) if polys[j].intersects(poly))
        if inside > OVERLAP_DROP * poly.area:
            counts["inside another"] += 1
            continue
        b, how = make_room(b)
        if how:
            counts[how] += 1
        if b is None:
            continue
        out.append(b)
        polys.append(footprint(b))
        cells.setdefault((int(b["x"] // 100), int(b["z"] // 100)), []).append(len(out) - 1)
    # (A lean-to whose wall went is a gable now, as reshape makes one; the same footprints.
    # And biggest first again, as they'll be sorted next time: a re-run changes nothing.)
    order = sorted(range(len(out)), key=lambda k: -out[k]["length"] * out[k]["width"])
    out, polys = [out[k] for k in order], [polys[k] for k in order]
    out, again = shapes.reshape(out)
    assert not again["lean-to pairs made gables"] and not again["slivers left out"], again
    index = shapely.STRtree(polys)
    moved = shrunk = dropped = 0
    tree_out = []
    reach = shapes.TRUNK_GAP + shapes.CROWN_GAP + (float(max(min(t[3], shapes.CROWN_SPREAD * t[2]) for t in trees))
                                                    if len(trees) else 0.0)

    def crowding(x: float, z: float, h: float, r: float, conifer: bool) -> tuple[int, float] | None:
        """The first building the tree stands too close to (shapes.tree_room), and how far
        out from its walls the trunk needs to be; None if it's clear of them all."""
        p = shapely.Point(x, z)
        for j in index.query(p.buffer(reach)):
            need = shapes.tree_room(h, r, conifer, out[j])
            if polys[j].contains(p) or polys[j].distance(p) < need - 1e-6:
                return int(j), need
        return None

    for x, z, h, r, conifer in trees.astype(float):
        con = conifer > 0.5
        orig = (x, z)
        # Out from the buildings it's too close to, a little way: a yard's width from the
        # walls, the crown clear of them (and not out onto a street or a parking lot).
        clear = False
        for _ in range(6):
            bad = crowding(x, z, h, r, con)
            if bad is None:
                clear = math.hypot(x - orig[0], z - orig[1]) <= TREE_SHIFT_M \
                    and ((x, z) == orig or not (streets.contains(shapely.Point(x, z)) or lots.contains(shapely.Point(x, z))))
                break
            x, z = _away(polys[bad[0]], x, z, bad[1] + 0.05)
        if not clear:
            # Or smaller where it stood (crown and height alone: the same shape of tree),
            # if that leaves a tree with its trunk a yard's width from the walls.
            x, z = orig
            p = shapely.Point(x, z)
            radius, _ = shapes.crown(h, r, con)
            scale = 1.0
            for j in index.query(p.buffer(reach)):
                d = 0.0 if polys[j].contains(p) else polys[j].distance(p)
                if d < shapes.TRUNK_GAP:
                    scale = 0.0
                    break
                scale = min(scale, (d - shapes.CROWN_GAP) / max(radius, 0.01))
            if scale * h < MIN_TREE_M or scale * radius < MIN_CROWN_M \
                    or crowding(x, z, h * scale, radius * scale, con) is not None:
                dropped += 1
                continue
            h, r = h * scale, radius * scale
            shrunk += 1
        elif (x, z) != orig:
            moved += 1
        p = shapely.Point(x, z)
        radius, _ = shapes.crown(h, r, con)
        if streets.contains(p) or lots.contains(p) or (not lm.is_empty and lm.distance(p) < radius + shapes.CROWN_GAP) \
                or route_tree.query([x, z])[0] - r < ROAD_CLEAR_M - 4.0:
            dropped += 1
            continue
        tree_out.append((x, z, h, r, conifer))
    trees_out = np.array(tree_out, dtype="<f4").reshape(-1, 5)
    lights = place_yard_lights(out, polys, index, trees_out, streets, lm, route_tree)
    stores = mark_stores(out, out_dir, route_xz)
    print(f"tidy: buildings {counts}; trees moved out of buildings {moved}, shrunk {shrunk}, left out {dropped}; "
          f"yard lights {lights}; stores {stores}")
    return out, trees_out


def mark_stores(buildings: list[dict], out_dir: Path, route_xz: np.ndarray) -> int:
    """The flat-roofed buildings in town that aren't houses (or are big for one) and stand
    by a road are shops, offices, the bank, the cafe: kind "store", turned (yaw, length
    and width) so the road is off its +z or -z side, and "front" that side (+1 or -1)."""
    path = out_dir / "places.json"
    towns = json.loads(path.read_text()).get("towns", []) if path.exists() else []
    if not towns:
        return 0
    area = shapely.union_all([shapely.Polygon(np.reshape(t["outline"], (-1, 2))) for t in towns])
    shapely.prepare(area)
    lines = [shapely.LineString(route_xz)]
    spath = out_dir / "streets.json"
    if spath.exists():
        lines += [shapely.LineString(np.reshape(st["points"], (-1, 5))[:, [0, 4]])
                  for st in json.loads(spath.read_text())["streets"]
                  if not st.get("driveway") and st["kind"] != "lane" and len(st["points"]) >= 10]
    roads = shapely.STRtree(lines)
    n = 0
    for b in buildings:
        b.pop("front", None)
        if b["kind"] == "store":
            b["kind"] = "shed"  # (decided afresh)
        if b.get("roof") != "flat" or b["kind"] in ("bin", "elevator") \
                or (b["kind"] == "house" and b["length"] * b["width"] < STORE_HOUSE_M2):
            continue
        p = shapely.Point(b["x"], b["z"])
        if not area.contains(p):
            continue
        k = roads.nearest(p)
        line = lines[k]
        if line.distance(footprint(b)) > STORE_ROAD_M:
            continue
        q = line.interpolate(line.project(p))
        dx, dz = q.x - b["x"], q.y - b["z"]
        c, s = math.cos(b["yaw"]), math.sin(b["yaw"])
        lx, lz = dx * c - dz * s, dx * s + dz * c  # in the building's own frame (x along, z across)
        if abs(lx) / (b["length"] / 2) > abs(lz) / (b["width"] / 2):  # the road's off an end: turn it
            b["yaw"] = b["yaw"] + math.pi / 2
            b["length"], b["width"] = b["width"], b["length"]
            lx, lz = -lz, lx
        b["kind"] = "store"
        b["front"] = 1 if lz > 0 else -1
        n += 1
    return n


def place_yard_lights(buildings: list[dict], polys: list, index, trees: np.ndarray, streets, lm, route_tree) -> int:
    """Each house's pole light (its "light": [x, z]) somewhere in its yard: off its
    corners or out from its sides, the first spot clear of every building, tree, street
    and landmark (null if there isn't one)."""
    tree_index = cKDTree(trees[:, :2]) if len(trees) else None
    biggest = float(trees[:, 3].max()) if len(trees) else 0.0
    placed = 0
    for b in buildings:
        b.pop("light", None)
        if b["kind"] != "house":
            continue
        b["light"] = None
        c, s = math.cos(b["yaw"]), math.sin(b["yaw"])
        hl, hw = b["length"] / 2, b["width"] / 2
        for a, d in ((hl + 6, hw + 4), (-hl - 6, hw + 4), (hl + 6, -hw - 4), (-hl - 6, -hw - 4),
                     (hl + 8, 0.0), (-hl - 8, 0.0), (0.0, hw + 8), (0.0, -hw - 8)):
            # (a, d) along and across the house as the game turns it (Basis(UP, yaw)).
            x, z = b["x"] + a * c + d * s, b["z"] - a * s + d * c
            p = shapely.Point(x, z)
            if any(polys[j].distance(p) < YARD_LIGHT_CLEAR_M for j in index.query(p.buffer(YARD_LIGHT_CLEAR_M))):
                continue
            if tree_index is not None and any(
                    math.hypot(trees[k, 0] - x, trees[k, 1] - z) < max(trees[k, 3] * 0.8, YARD_LIGHT_CLEAR_M)
                    for k in tree_index.query_ball_point([x, z], biggest)):
                continue
            if streets.distance(p) < YARD_LIGHT_CLEAR_M or (not lm.is_empty and lm.distance(p) < YARD_LIGHT_CLEAR_M) \
                    or route_tree.query([x, z])[0] < ROAD_CLEAR_M:
                continue
            b["light"] = [round(x, 2), round(z, 2)]
            placed += 1
            break
    return placed


def game_trees(trees: list[tuple], o: dict) -> np.ndarray:
    return np.array([(e - o["easting"], o["northing"] - nn, h, r, c) for e, nn, h, r, c in trees], dtype="<f4").reshape(-1, 5)


def write_structures(out_dir, structures: list[dict], arr: np.ndarray, route: dict) -> None:
    (out_dir / "structures.json").write_text(json.dumps({
        "source": "USGS 3DEP lidar, IA Eastern 2019 (public domain), via the usgs-lidar-public Entwine copy",
        "note": "x east, z south (game meters); length runs along the ridge (the long side, mostly), "
                "yaw is its direction counterclockwise from east (radians); height is the ridge's, eave "
                "the eaves' (the same for a flat roof); roof gable, flat or lean (one slope, up to the high "
                "side: +1 or -1 along the building's own z); roof_color the roof's in the "
                "2015 aerial photo (tools/bake_aerial.py), if it was there",
        "buildings": structures,
    }, separators=(",", ":")))
    arr.astype("<f4").tofile(out_dir / "trees.bin")
    write_yards(route, structures, arr)
    kinds = {k: sum(1 for s in structures if s["kind"] == k) for k in ("house", "barn", "shed", "bin")}
    print(f"buildings: {len(structures)} {kinds}")
    print(f"trees: {len(arr)}, {int(arr[:, 4].sum()) if len(arr) else 0} conifers")


if __name__ == "__main__":
    main()
