"""How real buildings are built, held up against the lidar's boxes: what's implausible
about one (problems(), for the graphics loop's audit: tools/gfx_loop.py) and how the
bake reshapes the ones that are (reshape(), from bake_lidar.tidy()).

A building is a structures.json entry, in game coordinates: center x, z; length along its
local x (a gable's ridge, a lean-to's high edge), width across it (local z); yaw (the
game's Basis(Vector3.UP, yaw): local x is (cos yaw, -sin yaw) in (x, z), local z is
(sin yaw, cos yaw)); height (the ridge, or a lean-to's high edge) and eave over the
ground; roof gable, flat or lean ("high" +1: up toward local +z, -1 toward -z); kind.

What goes wrong, reading roofs off the lidar: a gable cut along its ridge comes out as
two lean-tos, or one when the other half went to a neighbor; a noisy roof reads as one
slope; the cutting of joined roofs leaves strips; a silo or a tree over a roof stands a
shed or a barn up too tall.
"""

from __future__ import annotations

import math

LEAN_MAX_SPAN = 12.0    # m a lean-to's roof runs at most: wider is half a gable, or a misread
LEAN_KINDS = ("shed",)  # only a shed stands alone under one slope (a house's or a barn's is half a gable)
ROOFED = ("house", "barn", "shed")  # (bins and elevators are drawn their own way; stores flat)
SLIVER_WIDTH = 4.5      # a piece narrower than this...
SLIVER_ASPECT = 5.0     # ...and this many times as long is a strip left cutting a roof patch up
HOUSE_MAX_LONG = 32.0   # no farmhouse is longer (longer: a shed, or several buildings run together)
MAX_HEIGHT = {"house": 11.0, "barn": 16.0, "shed": 13.0}  # ridges higher than this are a tree or a silo over it
SILO_MAX_SIDE = 9.0     # a footprint no longer than this...
SILO_RATIO = 1.6        # ...standing this many times as tall is a silo
TOWER_MAX_SIDE = 25.0   # taller than any barn on a footprint no longer than this: a co-op's bin or elevator
BIN_SQUARE = 1.3        # (a bin's footprint about square; longer, an elevator's leg and headhouse)
STORE_MAX_HEIGHT = 15.0  # a small town's shops are lower; a "store" higher than this...
STORE_TOWER = 1.5        # ...and this many times as tall as it's long is an elevator
MAX_PITCH = {"gable": 1.4, "lean": 1.0}  # rise over run (54 and 45 degrees)
PITCH_SLACK = 0.01      # (the heights are to the centimeter)
MIN_EAVE = 2.4          # bake_lidar.MIN_EAVE_M
PAIR_GAP = 1.5          # two lean-tos whose high edges are this close...
PAIR_YAW = math.radians(8.0)  # ...running this nearly the same way...
PAIR_OVERLAP = 0.5      # ...alongside each other for this share of the shorter...
PAIR_HEIGHT = 1.5       # ...with their high edges this near the same height: one gable
TOUCH = 1.0             # m: a building this near another's edge is built onto it


def axes(b: dict) -> tuple[tuple[float, float], tuple[float, float]]:
    """Its local x (along) and z (across) as unit vectors in (x, z)."""
    c, s = math.cos(b["yaw"]), math.sin(b["yaw"])
    return (c, -s), (s, c)


def corners(b: dict, grow: float = 0.0) -> list[tuple[float, float]]:
    (ax, az), (cx, cz) = axes(b)
    hl, hw = b["length"] / 2 + grow, b["width"] / 2 + grow
    return [(b["x"] + ax * u * hl + cx * v * hw, b["z"] + az * u * hl + cz * v * hw)
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def contains(b: dict, x: float, z: float, grow: float = 0.0) -> bool:
    (ax, az), (cx, cz) = axes(b)
    dx, dz = x - b["x"], z - b["z"]
    return abs(dx * ax + dz * az) <= b["length"] / 2 + grow and abs(dx * cx + dz * cz) <= b["width"] / 2 + grow


def pitch(b: dict) -> float:
    rise = b["height"] - b.get("eave", b["height"])
    if b.get("roof") == "lean":
        return rise / max(b["width"], 0.1)
    if b.get("roof") == "gable":
        return rise / max(b["width"] / 2, 0.1)
    return 0.0


def high_edge(b: dict) -> tuple[float, float, float, float]:
    """A lean-to's high edge: its middle (x, z) and which way is up (out of it)."""
    _, (cx, cz) = axes(b)
    side = 1.0 if b.get("high", 1) > 0 else -1.0
    return b["x"] + cx * side * b["width"] / 2, b["z"] + cz * side * b["width"] / 2, cx * side, cz * side


def built_onto(b: dict, others: list[dict]) -> bool:
    """Does a lean-to's high edge stand against something at least as tall (a lean-to on a
    barn: what the shape's for)?"""
    ex, ez, ux, uz = high_edge(b)
    probe = (ex + ux * TOUCH, ez + uz * TOUCH)
    return any(o is not b and o.get("eave", o["height"]) >= b["height"] - 0.5 and contains(o, *probe, grow=0.5)
               for o in others)


def lone_lean(b: dict, others: list[dict]) -> bool:
    """A one-slope roof that can't be one: too wide, or on a house or a barn, and not built
    onto anything (half a gable, or a misread: drawn, one wall stands up to the ridge)."""
    return b.get("roof") == "lean" and b["kind"] in ROOFED \
        and (b["width"] > LEAN_MAX_SPAN or b["kind"] not in LEAN_KINDS) and not built_onto(b, others)


def is_sliver(b: dict) -> bool:
    short, long = sorted((b["length"], b["width"]))
    return b["kind"] != "bin" and short < SLIVER_WIDTH and long > SLIVER_ASPECT * short


def tower_kind(b: dict) -> str | None:
    """What a building too tall for its kind really is: "bin" (a silo, or a co-op's big
    round bin) or "elevator" (a co-op's leg and headhouse), or None."""
    if b["kind"] in ("bin", "elevator"):
        return None
    short, long = sorted((b["length"], b["width"]))
    if b["kind"] == "store":  # (in town, so a narrow one this tall is the co-op's headhouse)
        return "elevator" if b["height"] > STORE_MAX_HEIGHT and b["height"] >= STORE_TOWER * long else None
    if long <= SILO_MAX_SIDE and b["height"] >= SILO_RATIO * long:
        return "bin"
    if b["kind"] in MAX_HEIGHT and b["height"] > MAX_HEIGHT[b["kind"]] and long <= TOWER_MAX_SIDE:
        return "bin" if long <= BIN_SQUARE * short else "elevator"
    return None


def lean_pairs(buildings: list[dict], near: list[list[int]] | None = None) -> list[tuple[int, int]]:
    """Lean-tos that are the two halves of one gable: running the same way, up toward each
    other to high edges that meet, about as high, side by side. `near[i]`: the indices of
    the buildings close to building i (all of them if None)."""
    pairs, taken = [], set()
    for i, a in enumerate(buildings):
        if a.get("roof") != "lean" or i in taken:
            continue
        ax_, az_, aux, auz = high_edge(a)
        for j in (near[i] if near is not None else range(len(buildings))):
            b = buildings[j]
            if j <= i or j in taken or b.get("roof") != "lean":
                continue
            bx, bz, bux, buz = high_edge(b)
            if aux * bux + auz * buz > -math.cos(PAIR_YAW):  # (up toward each other)
                continue
            if abs((bx - ax_) * aux + (bz - az_) * auz) > PAIR_GAP or abs(a["height"] - b["height"]) > PAIR_HEIGHT:
                continue
            (lx, lz), _ = axes(a)
            sa = (a["x"] * lx + a["z"] * lz, a["length"] / 2)
            sb = (b["x"] * lx + b["z"] * lz, b["length"] / 2)
            overlap = min(sa[0] + sa[1], sb[0] + sb[1]) - max(sa[0] - sa[1], sb[0] - sb[1])
            if overlap >= PAIR_OVERLAP * min(a["length"], b["length"]):
                pairs.append((i, j))
                taken.update((i, j))
                break
    return pairs


def merge_pair(a: dict, b: dict) -> dict:
    """One gable from its two halves: the ridge where their high edges meet, across both."""
    (lx, lz), (cx, cz) = axes(a)
    ex, ez, ux, uz = high_edge(a)
    # Along the ridge: both pieces' extents; across: from a's low edge to b's.
    def span(o: dict, ox: float, oz: float, dx: float, dz: float, half: float) -> tuple[float, float]:
        m = (o["x"] - ox) * dx + (o["z"] - oz) * dz
        return m - half, m + half
    along = [*span(a, ex, ez, lx, lz, a["length"] / 2), *span(b, ex, ez, lx, lz, b["length"] / 2)]
    lo, hi = min(along), max(along)
    a_far = a["width"]   # a's low edge, behind the ridge (against "up")
    b_far = b["width"]   # b's low edge, past it
    mid_across = (b_far - a_far) / 2
    mid_along = (lo + hi) / 2
    out = dict(a)
    out.pop("high", None)
    out.update({
        "x": round(ex + lx * mid_along + ux * mid_across, 2), "z": round(ez + lz * mid_along + uz * mid_across, 2),
        "length": round(hi - lo, 2), "width": round(a_far + b_far, 2), "roof": "gable",
        "height": round(max(a["height"], b["height"]), 2),
        "eave": round((a.get("eave", a["height"]) + b.get("eave", b["height"])) / 2, 2),
        "kind": a["kind"] if a["length"] * a["width"] >= b["length"] * b["width"] else b["kind"],
    })  # (the length runs along the ridge, as the bake has it, even where that's the short way)
    return out


def problems(b: dict, others: list[dict] = ()) -> list[tuple[str, float]]:
    """What's implausible about a building: [(rule, how bad: 1 just over the line)]. `others`:
    the buildings near it (for a lean-to built onto something)."""
    out = []
    roof = b.get("roof", "gable")
    if lone_lean(b, others):
        out.append(("wide lean-to" if b["width"] > LEAN_MAX_SPAN else "one-slope %s" % b["kind"],
                    max(b["width"] / LEAN_MAX_SPAN, 1.0) + pitch(b)))
    if is_sliver(b):
        short, long = sorted((b["length"], b["width"]))
        out.append(("sliver", long / short / SLIVER_ASPECT))
    if b["kind"] == "house" and max(b["length"], b["width"]) > HOUSE_MAX_LONG:
        out.append(("long house", max(b["length"], b["width"]) / HOUSE_MAX_LONG))
    tower = tower_kind(b)
    if tower:
        out.append(("%s as a %s" % (tower, b["kind"]), max(b["height"] / MAX_HEIGHT.get(b["kind"], b["height"]), 1.2)))
    elif b["kind"] in MAX_HEIGHT and b["height"] > MAX_HEIGHT[b["kind"]]:
        out.append(("tall %s" % b["kind"], b["height"] / MAX_HEIGHT[b["kind"]]))
    if roof in MAX_PITCH and pitch(b) > MAX_PITCH[roof] + PITCH_SLACK:
        out.append(("steep roof", pitch(b) / MAX_PITCH[roof]))
    return out


def neighbors(buildings: list[dict], reach: float = 60.0) -> list[list[int]]:
    """For each building, the indices of the others whose centers are within `reach` m."""
    from scipy.spatial import cKDTree
    if not buildings:
        return []
    pts = [(b["x"], b["z"]) for b in buildings]
    tree = cKDTree(pts)
    return [[j for j in tree.query_ball_point(p, reach) if j != i] for i, p in enumerate(pts)]


def reshape(buildings: list[dict]) -> tuple[list[dict], dict]:
    """The buildings as real ones are built: a gable's two lean-to halves made one again;
    a lean-to that can't be one (too wide, or a house's or a barn's, and not built onto
    something taller) a gable of the same pitch;
    strips left cutting roofs up left out; a farmhouse too long a shed; ridges
    no higher than any barn's (a tower that tall on a small footprint a bin or an elevator)
    and roofs no steeper than they're built. Returns the new list
    and how many of each change. Running it again changes nothing."""
    counts = {"lean-to pairs made gables": 0, "lone lean-tos made gables": 0, "slivers left out": 0,
              "towers made bins and elevators": 0, "long houses made sheds": 0, "ridges lowered": 0, "roofs flattened": 0}
    near = neighbors(buildings)
    pairs = lean_pairs(buildings, near)
    merged = {i for p in pairs for i in p}
    out = [merge_pair(buildings[i], buildings[j]) for i, j in pairs]
    counts["lean-to pairs made gables"] = len(pairs)
    for i, b in enumerate(buildings):
        if i in merged:
            continue
        if is_sliver(b):
            counts["slivers left out"] += 1
            continue
        out.append(dict(b))
    near = neighbors(out)
    for i, b in enumerate(out):
        tower = tower_kind(b)
        if tower:
            b["kind"] = tower
            counts["towers made bins and elevators"] += 1
        if b["kind"] == "house" and max(b["length"], b["width"]) > HOUSE_MAX_LONG:
            b["kind"] = "shed"
            counts["long houses made sheds"] += 1
        if b["kind"] in MAX_HEIGHT and b["height"] > MAX_HEIGHT[b["kind"]]:
            scale = MAX_HEIGHT[b["kind"]] / b["height"]
            b["height"] = MAX_HEIGHT[b["kind"]]
            b["eave"] = round(max(min(b.get("eave", b["height"]) * scale, b["height"]), MIN_EAVE), 2)
            counts["ridges lowered"] += 1
        if lone_lean(b, [out[j] for j in near[i]]):
            b["roof"] = "gable"  # the same pitch, up from both sides to the middle
            b["eave"] = round((b["height"] + b.get("eave", b["height"])) / 2, 2)
            b.pop("high", None)
            counts["lone lean-tos made gables"] += 1
        roof = b.get("roof", "gable")
        if roof in MAX_PITCH and pitch(b) > MAX_PITCH[roof] + PITCH_SLACK:
            run = b["width"] if roof == "lean" else b["width"] / 2
            eave = math.ceil((b["height"] - MAX_PITCH[roof] * run) * 100.0) / 100.0  # (up: no steeper once rounded)
            b["eave"] = min(max(eave, MIN_EAVE), b["height"])
            counts["roofs flattened"] += 1
    return out, counts


# Trees beside buildings, as the game draws them (Scenery, SceneryMeshes): a crown as wide
# as the lidar's but no wider across than MAX_CROWN_SPREAD times the tree's height; a
# broadleaf's crown from CROWN_LOW of its height up (widest a little above that), a
# conifer's from CONIFER_LOW (widest at the bottom).
CROWN_SPREAD = 0.625    # (a radius: Scenery.MAX_CROWN_SPREAD / 2)
CROWN_LOW = 0.38
CONIFER_LOW = 0.1
TRUNK_GAP = 3.0         # m from a trunk to any wall at least: a yard's width, not a flower bed's
CROWN_GAP = 1.0         # m clear between a crown and a building it comes down beside
OVER_RIDGE = 0.5        # a crown this far over a building's ridge may spread over its roof


def crown(h: float, r: float, conifer: bool) -> tuple[float, float]:
    """A tree's crown as drawn: its radius and how high its lowest leaves are."""
    return min(r, CROWN_SPREAD * h), h * (CONIFER_LOW if conifer else CROWN_LOW)


def tree_room(h: float, r: float, conifer: bool, b: dict) -> float:
    """How far a tree's trunk has to stand from a building's walls: a yard's width, and its
    crown clear of them by CROWN_GAP, unless it's all up over the ridge (a shade tree over
    a low shed may spread over its roof)."""
    radius, low = crown(h, r, conifer)
    if low >= b["height"] + OVER_RIDGE:
        return TRUNK_GAP
    return max(TRUNK_GAP, radius + CROWN_GAP)


def tree_crowding(buildings: list[dict], trees) -> dict[int, list[tuple[str, float]]]:
    """For each building with trees too close: [("tree into it" or "tree too close", how
    bad)], the worst tree's. `trees`: rows of x, z, height, crown radius, conifer (trees.bin)."""
    import shapely
    if not buildings or len(trees) == 0:
        return {}
    polys = [shapely.Polygon(corners(b)) for b in buildings]
    index = shapely.STRtree(polys)
    reach = TRUNK_GAP + float(max(min(t[3], CROWN_SPREAD * t[2]) for t in trees)) + CROWN_GAP
    out: dict[int, tuple[str, float]] = {}
    for x, z, h, r, conifer in trees:
        p = shapely.Point(float(x), float(z))
        for j in index.query(p.buffer(reach)):
            need = tree_room(float(h), float(r), conifer > 0.5, buildings[j])
            d = 0.0 if polys[j].contains(p) else polys[j].distance(p)
            if d >= need - 1e-6:
                continue
            radius, _ = crown(float(h), float(r), conifer > 0.5)
            into = d < min(radius, need)  # (the crown, or the trunk, in it)
            bad = ("tree into it", 2.0 + (need - d) / max(need, 0.1)) if into else ("tree too close", 1.0 + (need - d) / max(need, 0.1))
            if int(j) not in out or bad[1] > out[int(j)][1]:
                out[int(j)] = bad
    return {j: [v] for j, v in out.items()}


# Buildings beside each other, as farmsteads and towns are built: none touching another or
# into it, and room between them (to walk round a house, to drive a tractor between a barn
# and a shed). The exceptions are built that way: a lean-to's high side against the wall
# it's built onto (shapes.built_onto), a row of stores in town sharing their side walls,
# and a co-op's bins and elevator, joined by their legs and conveyors.
GAP = 4.0               # m between two farm buildings' walls at least
HOUSE_GAP = 3.0         # a house and whatever's beside it (a town's side yards; a garage)
BIN_GAP = 1.0           # two bins in a row
BIN_YARD_GAP = 2.0      # a bin and a shed or a barn (the dryer and the auger run between)
TOWER_GAP = 0.5         # a co-op's bins and its elevator
ALIGNED = math.radians(4.0)  # (walls this near parallel: a row of stores, a piece cut back)
OVERLAP_SLACK = 0.5     # m² of overlap that's only the rounding
MIN_SIDE = 3.0          # a building cut back keeps at least this much of each side...
KEEP_AREA = 0.6         # ...and this share of its footprint (a big one, rather than left out,
KEEP_BIG = 0.35         # this share, if it's at least BIG_M2)
BIG_M2 = 100.0


def footprint_poly(b: dict):
    import shapely
    return shapely.Polygon(corners(b))


def aligned(a: dict, b: dict) -> bool:
    d = abs(a["yaw"] - b["yaw"]) % (math.pi / 2)
    return min(d, math.pi / 2 - d) < ALIGNED


def attached(a: dict, b: dict) -> bool:
    """Is one built onto the other (a lean-to against a taller wall)?"""
    return (a.get("roof") == "lean" and built_onto(a, [b])) or (b.get("roof") == "lean" and built_onto(b, [a]))


def building_gap(a: dict, b: dict) -> float:
    """How far apart two buildings' walls are built at least (0: they may touch)."""
    kinds = {a["kind"], b["kind"]}
    if attached(a, b) or kinds == {"store"}:  # (a town's shops share their side walls)
        return 0.0
    if kinds <= {"bin", "elevator"}:
        return BIN_GAP if kinds == {"bin"} else TOWER_GAP
    if "house" in kinds:
        return HOUSE_GAP
    return BIN_YARD_GAP if "bin" in kinds else GAP


def spacing(a: dict, b: dict, pa=None, pb=None) -> tuple[float, float, float]:
    """(the gap between their walls, the area they overlap, the gap they need)."""
    pa = pa if pa is not None else footprint_poly(a)
    pb = pb if pb is not None else footprint_poly(b)
    inter = pa.intersection(pb).area if pa.intersects(pb) else 0.0
    return (0.0 if inter > 0.0 else pa.distance(pb)), inter, building_gap(a, b)


def crowds(gap: float, overlap: float, need: float) -> bool:
    return overlap > OVERLAP_SLACK or gap < need - 0.05


def building_crowding(buildings: list[dict], near: list[list[int]] | None = None) -> dict[int, list[tuple[str, float]]]:
    """For each building too close to another: [("building into it", "touching another" or
    "building too close", how bad)], the worst, on the smaller of each pair."""
    polys = [footprint_poly(b) for b in buildings]
    near = near if near is not None else neighbors(buildings, 150.0)
    out: dict[int, tuple[str, float]] = {}
    for i, a in enumerate(buildings):
        for j in near[i]:
            if j <= i or not polys[i].dwithin(polys[j], GAP):
                continue
            gap, overlap, need = spacing(a, buildings[j], polys[i], polys[j])
            if not crowds(gap, overlap, need):
                continue
            small = i if polys[i].area <= polys[j].area else j
            if overlap > OVERLAP_SLACK:
                bad = ("building into it", 2.0 + overlap / max(polys[small].area, 1.0))
            elif gap < 0.3:
                bad = ("touching another", 1.5)
            else:
                bad = ("building too close", 1.0 + (need - gap) / need)
            if small not in out or bad[1] > out[small][1]:
                out[small] = bad
    return {k: [v] for k, v in out.items()}


def keep_pitch(b: dict) -> dict:
    """No steeper than it's built (MAX_PITCH), after its width changes."""
    roof = b.get("roof", "gable")
    if roof in MAX_PITCH and pitch(b) > MAX_PITCH[roof] + PITCH_SLACK:
        run = b["width"] if roof == "lean" else b["width"] / 2
        b["eave"] = min(max(math.ceil((b["height"] - MAX_PITCH[roof] * run) * 100.0) / 100.0, MIN_EAVE), b["height"])
    return b


def cut_back(b: dict, o: dict, need: float, keep: float = KEEP_AREA) -> dict | None:
    """`b` with its wall facing `o` brought in until they're `need` m apart (the far walls
    stay where the lidar has them), along whichever of its sides that takes least; None if
    that would leave a side shorter than MIN_SIDE or less than `keep` of it (or it's a
    bin: round)."""
    if b["kind"] == "bin":
        return None
    (ax, az), (cx, cz) = axes(b)
    us = [(x - b["x"]) * ax + (z - b["z"]) * az for x, z in corners(o)]
    vs = [(x - b["x"]) * cx + (z - b["z"]) * cz for x, z in corners(o)]
    best = None
    for key, lo, hi, half, (dx, dz) in (("length", min(us), max(us), b["length"] / 2, (ax, az)),
                                         ("width", min(vs), max(vs), b["width"] / 2, (cx, cz))):
        if (lo + hi) / 2 >= 0.0:  # o's on this side: our wall there comes back to lo - need
            cut, side = half - (lo - need), 1.0
        else:
            cut, side = (hi + need) + half, -1.0
        if cut <= 0.0 or 2 * half - cut < MIN_SIDE:
            continue
        if best is None or cut < best[1]:
            best = (key, cut, side, dx, dz)
    if best is None:
        return None
    key, cut, side, dx, dz = best
    out = dict(b)
    out[key] = round(b[key] - cut, 2)
    out["x"] = round(b["x"] - dx * side * cut / 2, 2)
    out["z"] = round(b["z"] - dz * side * cut / 2, 2)
    if out["length"] * out["width"] < keep * b["length"] * b["width"] or is_sliver(out) or tower_kind(out):
        return None  # (too little left, or what's left reads as a strip or a tower)
    return keep_pitch(out)


def push_away(b: dict, o: dict, need: float, most: float, step: float = 0.5) -> dict | None:
    """`b` moved straight out from `o`, a little at a time, till they're `need` m apart;
    None if that's more than `most` m."""
    po = footprint_poly(o)
    moved = 0.0
    out = dict(b)
    while moved <= most:
        pb = footprint_poly(out)
        gap, overlap, _ = spacing(out, o, pb, po)
        if not crowds(gap, overlap, need):
            return out
        near = po.exterior.interpolate(po.exterior.project(pb.centroid)) if not po.contains(pb.centroid) else po.centroid
        dx, dz = pb.centroid.x - near.x, pb.centroid.y - near.y
        d = math.hypot(dx, dz)
        if d < 1e-6:
            dx, dz, d = b["x"] - o["x"] + 1e-3, b["z"] - o["z"], math.hypot(b["x"] - o["x"] + 1e-3, b["z"] - o["z"])
        out = dict(out, x=round(out["x"] + dx / d * step, 2), z=round(out["z"] + dz / d * step, 2))
        moved += step
    return None
