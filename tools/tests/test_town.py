import json

import numpy as np

import config
from bake_town import bake_tiles, missing_tiles


def test_the_town_square_in_game_and_utm():
    was = config.ROUTE_ID
    config.use("highway22")
    x0, z0, x1, z1 = config.town_box_game()
    assert (x1 - x0, z1 - z0) == (3000.0, 3000.0)
    assert x0 < 5121.0 < x1 and z0 < -1093.0 < z1  # round Kalona's 4-way
    e0, n0, _ = config.ORIGIN
    w, s, e, n = config.town_box_utm()
    assert (w, e) == (e0 + x0, e0 + x1) and (s, n) == (n0 - z1, n0 - z0)  # (game z is south)
    inside = config.in_town_box(np.array([5121.0, x0 - 1.0, 5121.0]), np.array([-1093.0, -1093.0, z1 + 1.0]))
    assert inside.tolist() == [True, False, False]
    assert config.town_only(["bake_lots.py", "--town"]) and not config.town_only(["bake_lots.py"])
    config.use("highway1")
    assert config.town_box_game() is None and config.town_box_utm() is None  # (Highway 1 has none)
    assert not config.in_town_box(0.0, 0.0)
    try:
        config.town_only(["bake_lots.py", "--town"])
        assert False, "--town on a route with no town"
    except SystemExit:
        pass
    config.use(was)


def test_only_the_tiles_the_corridor_lacks():
    route = {"terrain": {"tile_size_m": 256.0, "tiles": [[0, 0, 10.0], [1, 0, 300.0]]}}
    tiles = missing_tiles(route, (-10.0, -10.0, 600.0, 200.0))
    assert sorted(tiles) == [(-1, -1), (-1, 0), (0, -1), (1, -1), (2, -1), (2, 0)]


def test_a_tile_far_off_the_road_is_the_ground_as_it_is():
    # A straight road along z = 0, 2 m apart; flat ground at 3 m that the road sits 1 m under.
    pts = np.column_stack([np.arange(0, 2000, 2.0), np.full(1000, 1.0), np.zeros(1000)])
    route = {"origin": {"easting": 1000.0, "northing": 5000.0, "elevation_m": 200.0}, "spacing_m": 2.0,
             "points": pts.ravel().tolist(), "terrain": {"tile_size_m": 256.0, "grid": 33, "tiles": []}}
    dem = lambda e, n: np.full(len(e), 203.0)
    new, heights, dist = bake_tiles(route, [(2, 3), (2, -1)], dem)
    assert new[0][:2] == [2, 3] and abs(new[0][2] - 2.5 * 256) < 2.0  # the station of the nearest road point
    assert np.allclose(heights[0], 3.0) and dist[0].min() == 255  # far off: untouched, and 255+ m from it
    assert heights[1][-1].max() < 3.0  # the row along the road: carved down to it
    assert dist[1][-1].max() == 0
