"""The graphics loop: look at the game the same way every time, find what looks wrong,
fix it, look again. One iteration's steps are in .claude/skills/graphics-loop/SKILL.md;
docs/GRAPHICS.md keeps the plan and the log.

    python tools/gfx_loop.py audit [--route=highway1]
    python tools/gfx_loop.py capture <label> [--routes=highway1,highway22] [--conditions=summer]
                                     [--sets=tour,pinned,worst] [--worst=12] [--like=<label>]
                                     [--shots=<name>,<name>] [--still] [--godot=<path>]
    python tools/gfx_loop.py compare <before> <after>

audit     Every baked building held up against how real ones are built, and against the
          trees around it (tools/buildings.py: room for a yard, crowns clear of walls), the
          worst first, weighted by how near the road it stands (what a player sees).
          Writes build/gfx/audit-<route>.json.
capture   The same pictures every run: a tour of each route and pinned views of things
          fixed before (tools/gfx_shots.json), plus the audit's worst buildings, through
          the game's --gallery mode (software rendering under xvfb, 1280x720, no traffic,
          deer or cops unless a shot asks). PNGs, the shot list and a contact sheet per
          route and condition in build/gfx/<label>/. --like=<label> retakes exactly an
          earlier capture's shots instead (after a fix: the same cameras on the same spots).
          --shots=a,b keeps only the shots whose names contain one of those (a name is
          like tour-mile-5-corn or pinned-house-strip-75m): with --like, a quick before and
          after of just those, in a minute: capture <after> --like=<before> --shots=mile-5
          then compare <before> <after>. --still holds the world still (the game's --still:
          no sway, ripples, falling rain or snow, gusts or dust; the camera where it's
          going): the same code takes the same pictures to within a few pixels, so a
          before and after both taken --still differ only where the change did.
compare   Two captures side by side, the most changed first: build/gfx/<before>-vs-<after>/
          (one image per shot that's in both, and a sheet of the most changed).
"""

from __future__ import annotations

import json
import math
import os
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.spatial import cKDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import buildings  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
OUT = ROOT / "build" / "gfx"
SHOTS = ROOT / "tools" / "gfx_shots.json"
ROUTES = ["highway1", "highway22"]  # (the ways back drive the same data)
SEEN_M = 150.0        # buildings this near the road are what a player looks at...
GLIMPSED_M = 400.0    # ...these get a glance; past that, barely
THUMB = (320, 180)


def route_points(route: str) -> tuple[np.ndarray, float, dict]:
    r = json.loads((GAME / "data" / "routes" / route / "route.json").read_text())
    pts = np.array(r["points"], float).reshape(-1, 3)
    return pts, float(r["spacing_m"]), r


def structures(route: str) -> list[dict]:
    return json.loads((GAME / "data" / "routes" / route / "structures.json").read_text())["buildings"]


def trees(route: str) -> np.ndarray:
    """The route's trees: rows of x, z, height, crown radius, conifer (trees.bin)."""
    return np.fromfile(GAME / "data" / "routes" / route / "trees.bin", dtype="<f4").reshape(-1, 5).astype(float)


def audit(route: str) -> list[dict]:
    """Every building with something implausible about it (its shape, trees crowding it, or
    another building into it or too close), worst first: its index, what's wrong, a score
    (how bad times how much it's seen) and where it is."""
    pts, spacing, r = route_points(route)
    road = cKDTree(pts[:, [0, 2]])
    bs = structures(route)
    near = buildings.neighbors(bs)
    crowded = buildings.tree_crowding(bs, trees(route))
    jammed = buildings.building_crowding(bs, buildings.neighbors(bs, 150.0))
    out = []
    for i, b in enumerate(bs):
        found = buildings.problems(b, [bs[j] for j in near[i]]) + crowded.get(i, []) + jammed.get(i, [])
        if not found:
            continue
        d, k = road.query([b["x"], b["z"]])
        station = k * spacing
        if not r["start_station"] - 200 <= station <= r["finish_station"] + 2000:
            continue
        seen = 1.0 if d <= SEEN_M else 0.4 if d <= GLIMPSED_M else 0.1
        size = math.sqrt(b["length"] * b["width"]) * max(b["height"], 3.0) / 60.0
        score = seen * max(s for _, s in found) * (1.0 + min(size, 4.0))
        out.append({"index": i, "problems": [[p, round(s, 2)] for p, s in found], "score": round(score, 2),
                    "station": round(station), "from_road": round(float(d)), "building": b})
    out.sort(key=lambda o: -o["score"])
    return out


def frame(b: dict, pts: np.ndarray, spacing: float, turn: float = 0.6) -> dict:
    """A shot of a building from the road's side of it, a little round its corner: the
    station to build the world at, and where to stand and look ([x, z], meters up)."""
    road = cKDTree(pts[:, [0, 2]])
    d, k = road.query([b["x"], b["z"]])
    px, pz = pts[k, 0], pts[k, 2]
    ux, uz = (b["x"] - px, b["z"] - pz) if d > 1.0 else (1.0, 0.0)
    n = math.hypot(ux, uz) or 1.0
    ux, uz = ux / n, uz / n
    c, s = math.cos(turn), math.sin(turn)
    vx, vz = ux * c - uz * s, ux * s + uz * c
    size = max(b["length"], b["width"])
    back = min(max(size * 1.1, 18.0) + 14.0, 70.0)
    # (From over the trees' tops, looking down at it: a farmstead's grove hides it otherwise.)
    return {"station": round(k * spacing), "eye": [round(b["x"] - vx * back, 2), round(b["z"] - vz * back, 2)],
            "eye_up": round(max(b["height"] * 1.6, 16.0), 1), "look": [round(b["x"], 2), round(b["z"], 2)],
            "look_up": round(b["height"] * 0.3, 1), "fov": 55, "hide_car": True}


def nearest_building(bs: list[dict], x: float, z: float) -> dict | None:
    if not bs:
        return None
    tree = cKDTree([(b["x"], b["z"]) for b in bs])
    _, k = tree.query([x, z])
    return bs[int(k)]


def shot_list(route: str, sets: list[str], worst: int) -> list[dict]:
    """The pictures for one route: the tour and the pinned shots from tools/gfx_shots.json,
    and the audit's `worst` buildings."""
    pts, spacing, _ = route_points(route)
    spec = json.loads(SHOTS.read_text()).get(route, {})
    shots = []
    if "tour" in sets:
        shots += [dict(s, name="tour-" + s["name"]) for s in spec.get("tour", [])]
    if "pinned" in sets:
        bs = structures(route)
        for s in spec.get("pinned", []):
            if "building_at" in s:  # (whichever building's nearest the spot: indices change with a bake)
                b = nearest_building(bs, *s["building_at"])
                if b is not None:
                    shots.append(dict(frame(b, pts, spacing), name="pinned-" + s["name"]))
            else:
                shots.append(dict(s, name="pinned-" + s["name"]))
    if "worst" in sets:
        for o in audit(route)[:worst]:
            b = o["building"]
            shots.append(dict(frame(b, pts, spacing), name="worst-%s-%d-%d" % (b["kind"], round(b["x"]), round(b["z"]))))
    return shots


def godot_binary(given: str | None) -> str:
    for cand in (given, os.environ.get("GODOT"), shutil.which("godot")):
        if cand and Path(cand).exists() or (cand and shutil.which(cand)):
            return cand
    sys.exit("no Godot: pass --godot=<path> or set GODOT")


def only_named(shots: list[dict], terms: list[str] | None) -> list[dict]:
    """The shots whose names contain any of `terms` (all of them if there are none)."""
    if not terms:
        return shots
    return [s for s in shots if any(t in s.get("name", "") for t in terms)]


def capture(label: str, routes: list[str], conditions: list[str], sets: list[str], worst: int, godot: str,
            like: str | None = None, only: list[str] | None = None, still: bool = False) -> Path:
    """`like`: retake exactly the shots of an earlier capture (the same cameras: a before
    and after of everything it looked at, its worst buildings then included)."""
    run = OUT / label
    run.mkdir(parents=True, exist_ok=True)
    for route in routes:
        shots = shot_list(route, sets, worst)
        for cond in conditions:
            if like:
                earlier = OUT / like / route / cond / "shots.json"
                if not earlier.exists():
                    print(f"{route} {cond}: not in {like}")
                    continue
                shots = json.loads(earlier.read_text())["shots"]
            shots = only_named(shots, only)
            if not shots:
                print(f"{route} {cond}: no shot named like {only}")
                continue
            folder = run / route / cond
            folder.mkdir(parents=True, exist_ok=True)
            spec = folder / "shots.json"
            spec.write_text(json.dumps({"out": str(folder), "shots": shots}, indent=1))
            cmd = ["xvfb-run", "-a", "-s", "-screen 0 1280x720x24", godot, "--path", str(GAME),
                   "--rendering-driver", "opengl3", "--resolution", "1280x720", "--",
                   f"--gallery={spec}", f"--route={route}", f"--condition={cond}", "--car=legend",
                   "--no-deer", "--no-cops", "--no-traffic"] + (["--still"] if still else [])
            print(f"{route} {cond}: {len(shots)} shots...", flush=True)
            done = subprocess.run(cmd, capture_output=True, text=True, timeout=60 * 20)
            saved = [ln for ln in done.stdout.splitlines() if ln.startswith("gallery ")]
            bad = [ln for ln in saved if not ln.endswith("-> OK")]
            print(f"  {len(saved) - len(bad)} saved" + (f", {len(bad)} failed" if bad else "")
                  + ("" if done.returncode == 0 else f" (exit {done.returncode})"))
            if done.returncode != 0 and not saved:
                print(done.stdout[-2000:], done.stderr[-2000:])
            sheet(sorted(folder.glob("*.png")), run / f"sheet-{route}-{cond}.png", f"{label}: {route}, {cond}")
    (run / "audit.json").write_text(json.dumps({r: audit(r)[:200] for r in routes}, indent=1, default=str))
    print(f"-> {run}")
    return run


def _font(size: int):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            continue
    return ImageFont.load_default()


def sheet(images: list[Path], out: Path, title: str, cols: int = 4, captions: list[str] | None = None) -> None:
    """A contact sheet: the images as thumbnails in a grid, each captioned."""
    if not images:
        return
    rows = math.ceil(len(images) / cols)
    tw, th = THUMB
    pad, cap, head = 6, 18, 30
    canvas = Image.new("RGB", (cols * (tw + pad) + pad, head + rows * (th + cap + pad) + pad), (24, 24, 28))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 6), title, fill=(240, 240, 240), font=_font(16))
    small = _font(11)
    for n, path in enumerate(images):
        x = pad + (n % cols) * (tw + pad)
        y = head + (n // cols) * (th + cap + pad)
        with Image.open(path) as im:
            canvas.paste(im.convert("RGB").resize(THUMB, Image.LANCZOS), (x, y))
        text = captions[n] if captions else path.stem
        draw.text((x, y + th + 2), text[:52], fill=(210, 210, 210), font=small)
    canvas.save(out)


def difference(a: Path, b: Path) -> float:
    """Mean absolute difference of two pictures, 0-255."""
    with Image.open(a) as ia, Image.open(b) as ib:
        x = np.asarray(ia.convert("RGB").resize(THUMB), float)
        y = np.asarray(ib.convert("RGB").resize(THUMB), float)
    return float(np.abs(x - y).mean())


def changed_pixels(a: Path, b: Path, threshold: int = 2) -> int:
    """How many pixels differ by more than `threshold` (0-255, in any channel), at full size:
    between two --still captures, the pixels the change touched."""
    with Image.open(a) as ia, Image.open(b) as ib:
        x = np.asarray(ia.convert("RGB"), int)
        y = np.asarray(ib.convert("RGB"), int)
    if x.shape != y.shape:
        return x.shape[0] * x.shape[1]
    return int((np.abs(x - y).max(axis=2) > threshold).sum())


def compare(before: str, after: str) -> Path:
    a, b = OUT / before, OUT / after
    out = OUT / f"{before}-vs-{after}"
    out.mkdir(parents=True, exist_ok=True)
    pairs = []
    for pa in sorted(a.glob("*/*/*.png")):
        pb = b / pa.relative_to(a)
        if pb.exists():
            pairs.append((difference(pa, pb), pa, pb, changed_pixels(pa, pb)))
    pairs.sort(key=lambda t: -t[0])
    font = _font(18)
    sides = []
    for diff, pa, pb, pixels in pairs:
        rel = pa.relative_to(a)
        name = "__".join(rel.with_suffix("").parts)
        with Image.open(pa) as ia, Image.open(pb) as ib:
            w, h = ia.size
            both = Image.new("RGB", (w * 2 + 8, h + 30), (24, 24, 28))
            both.paste(ia.convert("RGB"), (0, 30))
            both.paste(ib.convert("RGB"), (w + 8, 30))
        d = ImageDraw.Draw(both)
        d.text((6, 5), f"{before}  ({name}, changed {diff:.1f}, {pixels} pixels)", fill=(240, 240, 240), font=font)
        d.text((w + 14, 5), after, fill=(240, 240, 240), font=font)
        path = out / f"{name}.png"
        both.save(path)
        sides.append((diff, path, name, pixels))
    if sides:
        sheet([p for _, p, _, _ in sides[:24]], out / "most-changed.png", f"{before} vs {after}: the most changed",
              cols=2, captions=[f"{n} ({d:.1f}, {px} px)" for d, _, n, px in sides[:24]])
    (out / "changes.json").write_text(json.dumps([{"shot": n, "changed": round(d, 2), "pixels": px} for d, _, n, px in sides], indent=1))
    print(f"{len(sides)} shots in both; most changed: " + ", ".join(f"{n} {d:.1f} ({px} px)" for d, _, n, px in sides[:5]))
    print(f"-> {out}")
    return out


def _opt(args: list[str], name: str, default: str | None = None) -> str | None:
    for a in args:
        if a.startswith(f"--{name}="):
            return a.split("=", 1)[1]
    return default


def main(argv: list[str]) -> None:
    if len(argv) < 2 or argv[1] not in ("audit", "capture", "compare"):
        sys.exit(__doc__)
    cmd, rest = argv[1], argv[2:]
    if cmd == "audit":
        route = _opt(rest, "route", "highway1")
        found = audit(route)
        OUT.mkdir(parents=True, exist_ok=True)
        (OUT / f"audit-{route}.json").write_text(json.dumps(found, indent=1, default=str))
        tally: dict[str, int] = {}
        for o in found:
            for p, _ in o["problems"]:
                tally[p] = tally.get(p, 0) + 1
        print(f"{route}: {len(found)} buildings with something wrong: " + ", ".join(f"{k} {v}" for k, v in sorted(tally.items())))
        for o in found[:15]:
            b = o["building"]
            print(f"  {o['score']:5.1f}  #{o['index']:<5} station {o['station']:>6} {o['from_road']:>4} m off  {b['kind']:6} "
                  f"{b.get('roof', ''):5} {b['length']:.0f}x{b['width']:.0f} m, {b['height']:.1f} m  "
                  + "; ".join(p for p, _ in o["problems"]))
    elif cmd == "capture":
        positional = [a for a in rest if not a.startswith("--")]
        if not positional:
            sys.exit("capture <label>")
        capture(positional[0], (_opt(rest, "routes") or ",".join(ROUTES)).split(","),
                (_opt(rest, "conditions") or "summer").split(","), (_opt(rest, "sets") or "tour,pinned,worst").split(","),
                int(_opt(rest, "worst", "12")), godot_binary(_opt(rest, "godot")), _opt(rest, "like"),
                _opt(rest, "shots").split(",") if _opt(rest, "shots") else None, "--still" in rest)
    else:
        positional = [a for a in rest if not a.startswith("--")]
        if len(positional) != 2:
            sys.exit("compare <before> <after>")
        compare(*positional)


if __name__ == "__main__":
    main(sys.argv)
