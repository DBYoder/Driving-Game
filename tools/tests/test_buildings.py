import math

import numpy as np
from PIL import Image

import buildings as B
import gfx_loop


def house(**kw):
    b = {"x": 0.0, "z": 0.0, "length": 14.0, "width": 9.0, "yaw": 0.0, "height": 7.0, "eave": 4.5,
         "roof": "gable", "kind": "house"}
    b.update(kw)
    return b


def test_a_plain_farmhouse_is_fine():
    assert B.problems(house()) == []


def test_the_two_halves_of_a_gable_are_made_one_again():
    # Cut along its ridge (local x, z = 0): a half each side, each up toward the ridge.
    north = house(z=-2.5, width=5.0, roof="lean", high=1, eave=4.0)  # up toward +z
    south = house(z=2.5, width=5.0, roof="lean", high=-1, eave=4.2)  # up toward -z
    assert B.lean_pairs([north, south]) == [(0, 1)]
    out, counts = B.reshape([north, south])
    assert counts["lean-to pairs made gables"] == 1 and len(out) == 1
    g = out[0]
    assert g["roof"] == "gable" and "high" not in g
    assert math.isclose(g["width"], 10.0) and math.isclose(g["length"], 14.0)
    assert abs(g["x"]) < 1e-6 and abs(g["z"]) < 1e-6
    assert math.isclose(g["eave"], 4.1)


def test_two_lean_tos_back_to_back_are_not_a_gable():
    # Both up toward +z: one behind the other, not facing.
    a = house(z=-2.5, width=5.0, roof="lean", high=1)
    b = house(z=2.5, width=5.0, roof="lean", high=1)
    assert B.lean_pairs([a, b]) == []


def test_a_wide_one_slope_roof_becomes_a_gable_of_the_same_pitch():
    shed = house(kind="shed", length=40.0, width=23.0, height=10.3, eave=5.4, roof="lean", high=1)
    assert [p for p, _ in B.problems(shed)] == ["wide lean-to"]
    out, counts = B.reshape([shed])
    g = out[0]
    assert counts["lone lean-tos made gables"] == 1 and g["roof"] == "gable" and "high" not in g
    assert math.isclose(B.pitch(g), B.pitch(shed), rel_tol=1e-3)
    assert g["height"] == shed["height"]


def test_a_house_under_one_slope_is_half_a_gable():
    lone = house(width=10.0, height=8.9, eave=2.9, roof="lean", high=-1)
    assert [p for p, _ in B.problems(lone)] == ["one-slope house"]
    out, counts = B.reshape([lone])
    assert counts["lone lean-tos made gables"] == 1 and out[0]["roof"] == "gable"
    shed = house(kind="shed", width=6.0, height=4.0, eave=2.6, roof="lean", high=1)
    assert B.problems(shed) == [], "a small shed can stand under one slope"


def test_a_lean_to_built_onto_a_barn_stays():
    barn = house(kind="barn", length=30.0, width=14.0, height=12.0, eave=8.0)
    # Along the barn's +z side, up toward it: its high edge against the barn's wall.
    lean = house(kind="shed", length=30.0, width=13.0, z=7.0 + 6.5, height=7.5, eave=4.0, roof="lean", high=-1)
    assert B.built_onto(lean, [barn])
    assert B.problems(lean, [barn]) == []
    out, counts = B.reshape([barn, lean])
    assert counts["lone lean-tos made gables"] == 0
    assert sorted(b["roof"] for b in out) == ["gable", "lean"]


def test_strips_go_and_towers_become_bins_and_elevators():
    strip = house(length=75.0, width=4.0, roof="lean", high=1)
    silo = house(kind="shed", length=5.0, width=7.0, height=21.9, eave=20.8)
    co_op_bin = house(kind="barn", length=16.0, width=16.0, height=30.9, eave=28.0, x=200.0)
    leg = house(kind="barn", length=14.0, width=5.0, height=24.6, eave=20.0, x=400.0)
    headhouse = house(kind="store", roof="flat", length=13.0, width=5.0, height=27.4, eave=27.4, x=1000.0)
    apartments = house(kind="store", roof="flat", length=30.0, width=20.0, height=20.0, eave=20.0, x=1200.0)
    long_house = house(length=40.0, width=10.0, x=600.0)
    tall_barn = house(kind="barn", length=40.0, width=18.0, height=20.0, eave=12.0, x=800.0)
    out, counts = B.reshape([strip, silo, co_op_bin, leg, long_house, tall_barn, headhouse, apartments])
    assert counts["slivers left out"] == 1 and len(out) == 7
    kinds = [b["kind"] for b in out]
    assert kinds == ["bin", "bin", "elevator", "shed", "barn", "elevator", "store"]
    assert out[4]["height"] == B.MAX_HEIGHT["barn"] and out[4]["eave"] < out[4]["height"]
    for b in out:
        assert B.problems(b, out) == [], b


def test_reshaping_twice_changes_nothing():
    rng = np.random.default_rng(7)
    bs = []
    for k in range(80):
        roof = ["gable", "lean", "flat"][k % 3]
        b = house(x=float(k % 10) * 40.0, z=float(k // 10) * 40.0, yaw=float(rng.uniform(0, math.pi)),
                  length=float(rng.uniform(3, 60)), width=float(rng.uniform(3, 30)),
                  height=float(rng.uniform(3, 30)), roof=roof, kind=["house", "barn", "shed"][k % 3])
        b["eave"] = b["height"] * 0.6
        if roof == "lean":
            b["high"] = 1 if k % 2 else -1
        bs.append(b)
    once, _ = B.reshape(bs)
    twice, counts = B.reshape(once)
    assert not any(counts.values()), counts
    assert once == twice


def test_a_building_is_framed_from_the_road():
    pts = np.column_stack([np.zeros(200), np.zeros(200), np.arange(200) * 2.0])  # the road along +z at x=0
    b = house(x=60.0, z=200.0)
    shot = gfx_loop.frame(b, pts, 2.0)
    assert shot["station"] == 200
    ex, ez = shot["eye"]
    assert 0.0 < ex < 60.0, "between the road and the building"
    assert shot["look"] == [60.0, 200.0] and shot["hide_car"]


def test_compare_finds_what_changed(tmp_path, monkeypatch):
    monkeypatch.setattr(gfx_loop, "OUT", tmp_path)
    for label, shade in (("a", 40), ("b", 40)):
        d = tmp_path / label / "highway1" / "summer"
        d.mkdir(parents=True)
        Image.new("RGB", (64, 36), (shade, shade, shade)).save(d / "same.png")
        Image.new("RGB", (64, 36), (shade if label == "a" else 200, 0, 0)).save(d / "changed.png")
    out = gfx_loop.compare("a", "b")
    import json
    changes = json.loads((out / "changes.json").read_text())
    assert changes[0]["shot"].endswith("changed") and changes[0]["changed"] > 10
    assert changes[1]["changed"] == 0
    assert (out / "most-changed.png").exists()
