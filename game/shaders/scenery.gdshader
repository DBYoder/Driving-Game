// Buildings and trees (Scenery), and the landmarks' and the junction's models (`fitted`
// off: drawn as they're built, colored by their vertex colors). See SceneryMeshes for how
// the scenery's models are laid out.
//
// Per instance: COLOR tints the walls (it's already multiplied into the vertex colors);
// INSTANCE_CUSTOM is the roof's color (rgb) and the eaves' share of the height (a; plus 8
// for a house's hip roof: its gable ends sloped back to the ridge, which ends short; plus
// 16 for a steel barn's plain gable: its gambrel straightened; plus 32 for a Quonset: a
// shed's gable bent into an arch): a
// model's walls (y 0 to 1) are fitted under the eaves, its roof (1 to 2) between them and
// the ridge. Plus 2 for a roof sloping one way, up to the +z side (a lean-to, or half a
// gable roof the lidar cut along its ridge), 4 up to the -z side: the ridge is moved to
// that side. Trees, bins and the rest have a = 1 and nothing over y = 1.
// UV.x is the part (walls, roof, roof trim, wall trim; +30 for a house's door and porch:
// moved to suit a one-story house), UV.y and UV2 its color or the roof's slope; a wall's
// UV2.x its siding (SceneryMeshes.SIDING). A house's windows are drawn here, by the meter.
// Vertex alpha says what a face is: 0 plain, 1/3 a window (glows warm at night), 2/3 a
// lamp (a yard light, glows white), 1 leaves (the season's color: green, fall colors,
// bare branches). Snow settles on whatever faces up.
//
// The renderers turn an instance's normals by its transform as it is (not its inverse
// transpose), which tips a stretched model's slopes the wrong way: normals are divided
// by the scale squared first to come out right.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "res://shaders/sun.gdshaderinc"

uniform vec3 leaf : source_color = vec3(0.25, 0.42, 0.17);
uniform float fall : hint_range(0.0, 1.0) = 0.0;  // the leaves turned: each tree its own color
uniform float bare : hint_range(0.0, 1.0) = 0.0;  // winter: broadleaf crowns bare, twiggy branches
uniform vec3 needles : source_color = vec3(0.13, 0.24, 0.13);  // a conifer's, all year round
uniform vec3 behind : source_color = vec3(0.76, 0.81, 0.85);  // the haze: seen through a bare crown's twigs
uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 snow_color : source_color = vec3(0.90, 0.92, 0.96);
uniform float night : hint_range(0.0, 1.0) = 0.0;  // lit windows
uniform bool fitted = false;  // Scenery's instances: walls and roofs fitted to each building

const float TWO_STORY_M = 4.4;  // eaves this high: a two-story house's windows and door
const float HOUSE_EAVES = 0.05;  // a house's roof out past its walls (SceneryMeshes.HOUSE_EAVES)
const float HOUSE_ENDS = 0.03;  // and past its ends (SceneryMeshes.HOUSE_ENDS)
const float HOG_BARN_M = 36.0;  // a low steel shed this long (and 9-22 m wide) is a hog barn, with curtain sides
// A house's windows (SceneryMeshes.window_centers does the same arithmetic): 1 m by 1.3,
// 3 m apart along a wall and centered on it, none within 1.1 m of a corner or 1.4 m of the
// front door (SceneryMeshes.DOOR_X across the +z wall); a row on each floor.
const vec2 WINDOW_SIZE = vec2(1.0, 1.3);
const float WINDOW_EVERY = 3.0;
const float WINDOW_CORNER = 1.1;
const float WINDOW_DOOR = 1.4;
const float DOOR_X = -0.22;
const float WINDOW_SILL = 0.9;  // the ground floor's sill, meters up
// A bin as tall as SILO_RATIO times its width, and no wider than SILO_MAX_SIDE, is a silo
// (tools/buildings.py and SceneryMeshes agree; wider, it's a co-op's bin): a concrete-stave
// tower, or about one in three a dark blue glass-lined steel one, under a dome (the bin's
// cone, its ring of vertices at BIN_ROOF_RING pushed out round).
const float SILO_RATIO = 1.6;
const float SILO_MAX_SIDE = 9.0;
const float BIN_EAVES = 0.78;
const float BIN_PEAK = 0.95;
const float BIN_ROOF_RING = 0.55;
const float COLUMNAR = 0.1;  // of the broadleaf trees, this share columnar (Scenery.COLUMNAR)...
const float SPREADING = 0.1;  // ...and this share spreading, flat-topped (Scenery.SPREADING)
const float WINDOW_HEAD = 0.45;  // the upper floor's window tops, meters under the eaves
const float FOUNDATION_M = 0.45;  // a house's or barn's foundation shows this high

// How much of a box reaching `reach` either side of 0 covers a pixel `px` wide at `d` (0 to
// 1: its edges smoothed, so a window far off goes soft, not jagged).
float cover(float d, float reach, float px) {
	return clamp((reach - abs(d)) / max(px, 1e-4) + 0.5, 0.0, 1.0);
}

// A wall's siding, as a shade on its color: a house's lap boards (a shadow line under each),
// a barn's vertical boards and battens, a steel shed's ribs (a light and a dark edge), a
// store's brick courses, a bin's corrugated steel (the ripples, and a seam between each
// ring of sheets), a co-op elevator's slip-formed concrete (its walls fluted into the bins they
// hold); each fading out as it gets too fine to see. `at` is meters along the wall and up it,
// `px` how many of them a pixel covers (fwidth: taken once, in fragment()), `wall_m` the wall's
// length.
float siding_shade(vec3 at, vec2 px, float wall_m) {
	float along = at.x;
	float up = at.y;
	float fa = px.x;
	float fu = px.y;
	if (at.z < 0.5) {
		return 1.0;
	} else if (at.z < 1.5) {
		float board = fract(up / 0.2);
		return 1.0 - 0.13 * smoothstep(0.78, 1.0, board) * (1.0 - smoothstep(0.02, 0.06, fu));
	} else if (at.z < 2.5) {
		float batten = abs(fract(along / 0.4) - 0.5) * 0.4;  // meters from the batten
		return 1.0 - 0.14 * (1.0 - smoothstep(0.025, 0.035, batten)) * (1.0 - smoothstep(0.03, 0.08, fa));
	} else if (at.z > 7.5) {
		// A co-op elevator: a row of round concrete bins, about 7 m across, darker where they
		// join; the slip-form's faint rings.
		float n = max(1.0, round(wall_m / 7.0));
		float x = fract((along + wall_m * 0.5) / (wall_m / n)) * 2.0 - 1.0;
		float ring = fract(up / 1.2);
		return (0.8 + 0.22 * sqrt(max(1.0 - x * x, 0.0)))
			* (1.0 - 0.05 * (1.0 - smoothstep(0.0, 0.04, min(ring, 1.0 - ring))) * (1.0 - smoothstep(0.02, 0.06, fu)));
	} else if (at.z > 5.5) {
		if (at.z > 6.5) {
			// A glass-lined steel silo: its sheets' vertical seams, a ring every 1.4 m.
			float seam = abs(fract(along / 1.5) - 0.5) * 1.5;
			float ring = fract(up / 1.4);
			return 1.0 - 0.18 * (1.0 - smoothstep(0.015, 0.03, seam)) * (1.0 - smoothstep(0.02, 0.06, fa))
				- 0.12 * (1.0 - smoothstep(0.0, 0.03, min(ring, 1.0 - ring))) * (1.0 - smoothstep(0.02, 0.06, fu));
		}
		// Concrete staves in courses 0.76 m tall, steel hoops round them every 0.55 m, the
		// concrete streaked by the weather.
		float course = fract(up / 0.76);
		float joint = 1.0 - smoothstep(0.0, 0.012, min(course, 1.0 - course) * 0.76);
		float hoop = fract(up / 0.55);
		float band = 1.0 - smoothstep(0.0, 0.035, min(hoop, 1.0 - hoop) * 0.55);
		float streak = 0.5 + 0.5 * sin(along * 2.3 + sin(along * 0.7) * 2.0);
		return (1.0 - 0.06 * joint * (1.0 - smoothstep(0.015, 0.04, max(fa, fu))) - 0.16 * band * (1.0 - smoothstep(0.03, 0.08, fu)))
			* (0.88 + 0.12 * mix(1.0, streak, 1.0 - smoothstep(0.05, 0.2, fa)));
	} else if (at.z < 3.5) {
		float rib = fract(along / 0.23);
		return 1.0 + (smoothstep(0.0, 0.08, rib) - smoothstep(0.08, 0.16, rib) - 0.6 * (smoothstep(0.16, 0.2, rib)
			- smoothstep(0.2, 0.26, rib))) * 0.14 * (1.0 - smoothstep(0.02, 0.06, fa));
	}
	if (at.z < 4.5) {
		float course = fract(up / 0.2);
		float bricks = abs(fract(along / 0.4 + step(0.5, fract(up / 0.4)) * 0.5) - 0.5);
		float mortar = max(1.0 - smoothstep(0.0, 0.08, min(course, 1.0 - course)), 1.0 - smoothstep(0.0, 0.03, 0.5 - bricks));
		return 1.0 - 0.12 * mortar * (1.0 - smoothstep(0.02, 0.05, max(fa, fu)));
	}
	float ring = fract(up / 0.82);
	float seam = 1.0 - smoothstep(0.0, 0.05, min(ring, 1.0 - ring));
	return 1.0 - 0.2 * seam * (1.0 - smoothstep(0.04, 0.12, fu))
		+ 0.08 * cos(TAU * up / 0.068) * (1.0 - smoothstep(0.012, 0.03, fu));
}

varying float up;
varying vec2 wall;  // a wall's meters up from the ground and down from the eaves (99: not a wall)
varying vec3 siding;  // a wall's meters along it and up it, and its siding (0: none)
varying float curtain;  // 1 on a hog barn's long walls: curtain sides
varying float tree_hash;  // a tree's own number, from where it stands (0 for anything else)
varying float evergreen;  // a conifer (Scenery marks its instances: custom red 0)
varying vec3 crown;  // where in its crown a leaf face is (model space, from the crown's middle)
varying vec2 facade;  // a house's wall: its length, and where along it the front door is (999: none)

// An integer hash of a lattice cell to [0, 1) (no sin(): the trees stand 15 km out).
float h01(vec2 p) {
	uvec2 c = uvec2(ivec2(floor(p)) + ivec2(1 << 20));
	uint h = (c.x * 0x27d4eb2du) ^ (c.y * 0x165667b1u);
	h ^= h >> 15u;
	h *= 0x2c1b3c6du;
	h ^= h >> 12u;
	return float(h & 0xFFFFFFu) / 16777216.0;
}

void vertex() {
	wall = vec2(99.0);
	siding = vec3(0.0);
	curtain = 0.0;
	facade = vec2(0.0, 999.0);
	if (fitted) {
		vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		float ea = INSTANCE_CUSTOM.a;
		float quonset = step(31.0, ea);
		ea -= 32.0 * quonset;
		float plain = step(15.0, ea);
		ea -= 16.0 * plain;
		float hip = step(7.0, ea);
		ea -= 8.0 * hip;
		float lean = ea > 3.0 ? -1.0 : (ea > 1.5 ? 1.0 : 0.0);
		float e = clamp(ea - (lean > 0.5 ? 2.0 : (lean < -0.5 ? 4.0 : 0.0)), 0.05, 1.0);
		float ridge = lean * 0.5;  // the ridge's z
		float code = UV.x + 0.01;
		float story = floor(code / 10.0);
		float part = floor(code - story * 10.0);
		if (story > 2.5 && e * scale.y < TWO_STORY_M) {
			VERTEX.y *= 2.0;  // a one-story house's door and porch, up to suit (see SceneryMeshes)
		}
		float y = VERTEX.y;
		// A silo: the bin's walls up to a dome as round as the silo's wide, its cone's ring
		// pushed out to the dome (the vent on top folded away), concrete or blue steel.
		float silo = float(abs(UV2.x - 5.0) < 0.5 && scale.y >= SILO_RATIO * max(scale.x, scale.z)
			&& max(scale.x, scale.z) <= SILO_MAX_SIDE);
		float steel = 0.0;
		bool domed = false;
		if (silo > 0.5) {
			steel = step(h01(MODEL_MATRIX[3].xz * 5.0 + 3.0), 0.33);
			float dome = 0.5 * max(scale.x, scale.z) / scale.y;  // (its radius, as a share of the height)
			float top = 1.0 - dome;
			float r = length(VERTEX.xz);
			if (abs(NORMAL.y) < 0.3 && y < BIN_EAVES + 0.001) {
				y = y * top / BIN_EAVES;  // the wall (and its footing)
				COLOR.rgb = steel > 0.5 ? vec3(0.1, 0.16, 0.3) : vec3(0.8, 0.79, 0.75) * (0.94 + 0.12 * h01(MODEL_MATRIX[3].xz));
			} else {
				// The roof, round: the eaves, the ring at 45 degrees, the top (and the vent, gone).
				domed = true;
				float k = y > BIN_PEAK - 0.06 ? 0.0 : (r > 0.4 ? 1.0 : 0.7071);
				vec2 out_xz = r > 0.001 ? VERTEX.xz / r : vec2(0.0);
				VERTEX.xz = out_xz * 0.5 * k;
				y = top + dome * sqrt(1.0 - k * k);
				vec3 m = vec3(VERTEX.x * scale.x, (y - top) * scale.y, VERTEX.z * scale.z);
				NORMAL = normalize(m) * scale;  // (a dome's: divided by the scale squared below)
				COLOR.rgb = steel > 0.5 ? vec3(0.78, 0.8, 0.82) : vec3(0.72, 0.72, 0.7);
			}
		}
		// A hip roof: its gable ends (UV2.y) slope back from the eaves, out over the ends'
		// walls as far as the sides' are, to where the ridge ends, half the house's width
		// in from each end (the same pitch all round); the barge boards go.
		bool hip_end = hip > 0.5 && part == 0.0 && UV2.y > 0.5;
		float hip_in = clamp(0.5 * scale.z / scale.x, 0.0, 0.5);  // (in the model's x)
		if (hip_end && y < 1.5) {
			y = 1.0 - 2.0 * HOUSE_EAVES;  // (the sides' eaves: the slope run on out past the wall)
			VERTEX.x = sign(VERTEX.x) * (0.5 + HOUSE_ENDS);
			VERTEX.z = abs(VERTEX.z) > 0.25 ? sign(VERTEX.z) * (0.5 + HOUSE_EAVES) : 0.0;
		}
		if (hip > 0.5 && ((part == 2.0 && abs(VERTEX.x) > 0.5 && abs(NORMAL.x) > 0.5)
				|| (part == 0.0 && COLOR.a > 0.17 && y > 1.0 && !hip_end))) {
			VERTEX = vec3(0.0);  // (nor the gables' attic windows)
		}
		bool roofy = part == 1.0 || part == 2.0 || y > 1.0 || hip_end;
		if (plain > 0.5 && roofy) {
			// A steel barn: the gambrel (SceneryMeshes.GAMBREL: a knee at 0.37 across, 1.6 up)
			// straightened to a gable, everything on the roof moved with it.
			float az = abs(VERTEX.z);
			float gambrel = az > 0.37 ? 1.0 + (0.5 - az) / 0.13 * 0.6 : 1.6 + (0.37 - az) / 0.37 * 0.4;
			y += (1.0 + (0.5 - az) * 2.0) - gambrel;
		}
		if (quonset > 0.5 && roofy) {
			// A Quonset: its model's gable (SceneryMeshes.QUONSET_GABLE: points along each
			// slope) bent out into an arch from the eaves, round over the top; the ends with it.
			float az = min(abs(VERTEX.z), 0.5);
			y += sqrt(max(1.0 - 4.0 * az * az, 0.0)) - (0.5 - az) * 2.0;
		}
		float side = sign(NORMAL.z);
		VERTEX.y = roofy ? e + (y - 1.0) * (1.0 - e) : y * e;
		if (roofy) {  // each side of the ridge squeezed or stretched to meet it where it is
			if (lean != 0.0 && VERTEX.z * lean > 0.001) {
				VERTEX.y = 1.0;  // (a lean-to has no roof on its high side: nothing left of it)
			}
			VERTEX.z = ridge + VERTEX.z * (1.0 - 2.0 * ridge * sign(VERTEX.z));
		} else if (lean != 0.0 && y > 0.999 && VERTEX.z * lean > 0.45 && abs(NORMAL.z) > 0.5) {
			VERTEX.y = 1.0;  // a lean-to's high wall, up under the ridge (its ends: the gables)
		}
		if (hip > 0.5 && (part == 1.0 || hip_end) && y > 1.99) {
			VERTEX.x = sign(VERTEX.x) * (0.5 - hip_in);  // the ridge's ends
		}
		if (part == 1.0) {
			COLOR.rgb = INSTANCE_CUSTOM.rgb * UV.y;
			vec2 slope = plain > 0.5 ? vec2(0.5, 1.0) : UV2;  // (run, rise: a gable's)
			if (quonset > 0.5) {  // (the arch's, where this vertex is on it: smooth over the top)
				float az = min(abs(VERTEX.z), 0.5);
				slope = vec2(sqrt(max(1.0 - 4.0 * az * az, 0.0)), 4.0 * az);
			}
			NORMAL = vec3(0.0, slope.x * (1.0 - 2.0 * ridge * side), side * slope.y * (1.0 - e));
		} else if (part >= 2.0) {
			COLOR.rgb = vec3(UV2.x, UV2.y, UV.y);
		} else if (hip_end) {
			// Roofing, lit at its own pitch: run and rise in meters, times the scale (it's
			// divided by the scale squared below).
			COLOR.rgb = INSTANCE_CUSTOM.rgb;
			float run = (HOUSE_ENDS + hip_in) * scale.x;
			float rise = (1.0 + 2.0 * HOUSE_EAVES) * (1.0 - e) * scale.y;
			NORMAL = vec3(sign(VERTEX.x) * rise, run, 0.0) * scale;
		}
		NORMAL = normalize(NORMAL / (scale * scale));
		// Where on the wall (the walls; trees shade themselves): fragment() darkens it down by
		// the ground and up under the eaves, where less of the sky's light reaches it.
		if (part == 0.0 && COLOR.a < 0.1 && !hip_end) {
			// (A gable end, up under the roof, has no eaves over it: its top's not shaded.)
			wall = vec2(VERTEX.y, y > 1.0 || domed ? 99.0 : e - VERTEX.y) * scale.y;
			bool long_side = abs(NORMAL.z) > abs(NORMAL.x);
			// (A bin's cone roof is no wall.)
			siding = vec3(long_side ? VERTEX.x * scale.x : VERTEX.z * scale.z, VERTEX.y * scale.y,
				(UV2.x > 4.5 && abs(NORMAL.y) > 0.3) || domed ? 0.0 : UV2.x + silo + steel);  // (6: a silo's staves, 7: its steel)
			if (silo > 0.5) {
				siding.x = (VERTEX.x + VERTEX.z) * 0.7071 * scale.x;  // (round it, with no seam between faces)
			}
			facade = vec2(long_side ? scale.x : scale.z, long_side && NORMAL.z > 0.0 ? DOOR_X * scale.x : 999.0);
			// A hog barn: a long, low, gable-roofed steel shed as wide as a confinement barn
			// (its long walls are curtains, rolled up and down for the air). Its shape, not
			// its eaves: the lidar reads those high.
			curtain = float(long_side && abs(UV2.x - 3.0) < 0.5 && scale.x > HOG_BARN_M && scale.z > 9.0
				&& scale.z < 22.0 && scale.y < 6.6 && e < 0.97);
		}
	}
	// A tree's leaves (vertex alpha 1): each crown its own shape, taller or shorter and more
	// or less round, never wider than the tree's drawn (the bake keeps buildings clear of
	// that: tools/buildings.py), smaller and sparser when bare.
	tree_hash = h01(MODEL_MATRIX[3].xz * 3.0);  // (a tree's own number; a house's, for its lit windows)
	evergreen = 0.0;
	crown = vec3(0.0);
	if (fitted && COLOR.a > 0.83) {
		vec2 at = MODEL_MATRIX[3].xz * 3.0;
		evergreen = step(INSTANCE_CUSTOM.r, 0.5);
		vec3 middle = vec3(0.0, 0.6, 0.0);  // (SceneryMeshes' crowns)
		vec3 p = VERTEX - middle;
		if (evergreen < 0.5) {
			// About one in ten columnar (narrow and tall, from low down), one in ten spreading
			// (as wide as it's drawn, its top flat), the rest round: never wider than drawn.
			// Scenery works out each tree's form and its own share of width and height once
			// (INSTANCE_CUSTOM g and b: Scenery.crown_form), not here for every vertex.
			float form = INSTANCE_CUSTOM.g;
			float vary = INSTANCE_CUSTOM.b;
			float columnar = step(form, COLUMNAR);
			float spreading = step(1.0 - SPREADING, form);
			float narrow = mix(mix(0.82, 1.0, vary), 0.55, columnar);
			narrow = mix(narrow, 1.0, spreading);
			float lump = min(1.0 + (h01(at + VERTEX.xz * 37.0 + VERTEX.y * 11.0) - 0.5) * 0.18, 1.0 / narrow);
			p.xz *= narrow * lump * mix(1.0, 0.62, bare);  // (bare, a vase of branches, not a canopy)
			p.y *= mix(mix(0.88, 1.2, fract(vary * 7.31)), 1.15, columnar);
			p.y *= p.y > 0.0 ? 1.0 - 0.45 * spreading : 1.0 - 0.1 * spreading;
			VERTEX = middle - vec3(0.0, 0.05 * columnar, 0.0) + p;
		}
		crown = p;
	}
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

void fragment() {
	sun_dist = length(VERTEX);
	float contact = mix(0.64, 1.0, smoothstep(0.1, 1.5, wall.x)) * mix(0.84, 1.0, smoothstep(0.05, 0.7, wall.y));
	vec2 px = vec2(fwidth(siding.x), fwidth(siding.y));  // (meters a pixel: outside every branch)
	vec3 base = COLOR.rgb * contact * siding_shade(siding, px, facade.x);
	// A house's and a barn's foundation: concrete showing under the siding, its top edge
	// smoothed by how much a pixel covers.
	if (siding.z > 0.5 && siding.z < 2.5) {
		float footing = 1.0 - smoothstep(FOUNDATION_M - px.y, FOUNDATION_M + px.y, wall.x);
		base = mix(base, vec3(0.56, 0.55, 0.52) * contact * (0.94 + 0.08 * fract(siding.x * 0.37)), footing);
	}
	// A house's windows, by the meter: white frames, two sashes of dark glass with the sky a
	// little in their tops, each on its floor; most lit at night. (wall.x is siding.y.)
	float glass = 0.0;
	float lit = 0.0;
	if (abs(siding.z - 1.0) < 0.5 && wall.y < 50.0) {
		float eaves = wall.x + wall.y;
		float n = floor((facade.x - 2.0 * WINDOW_CORNER) / WINDOW_EVERY) + 1.0;
		float u = siding.x / WINDOW_EVERY + (n - 1.0) * 0.5;
		float k = clamp(floor(u + 0.5), 0.0, max(n - 1.0, 0.0));
		float dx = (u - k) * WINDOW_EVERY;
		float clear = step(WINDOW_DOOR, abs((k - (n - 1.0) * 0.5) * WINDOW_EVERY - facade.y)) * step(0.5, n);
		float top0 = min(WINDOW_SILL + WINDOW_SIZE.y, eaves - 0.35);
		float top1 = eaves - WINDOW_HEAD;
		// (which floor's window this pixel is by: the upper one's, on a two-story house, from
		// halfway between the two)
		float row = step(TWO_STORY_M, eaves) * step((top0 + top1 - WINDOW_SIZE.y) * 0.5, wall.x);
		float mid = mix((WINDOW_SILL + top0) * 0.5, top1 - WINDOW_SIZE.y * 0.5, row);
		float tall = mix((top0 - WINDOW_SILL) * 0.5, WINDOW_SIZE.y * 0.5, row);  // (half its height)
		float dy = wall.x - mid;
		float outer = cover(dx, WINDOW_SIZE.x * 0.5, px.x) * cover(dy, tall, px.y) * clear;
		glass = cover(dx, WINDOW_SIZE.x * 0.5 - 0.07, px.x) * cover(dy, tall - 0.07, px.y)
			* (1.0 - cover(dy - 0.03, 0.025, px.y)) * clear;  // (and the sashes' meeting rail)
		vec3 pane = vec3(0.07, 0.09, 0.14) + vec3(0.12, 0.14, 0.17) * smoothstep(-0.2, 1.0, dy / tall);
		base = mix(mix(base, vec3(0.9, 0.9, 0.88) * contact, outer), pane, glass);
		lit = glass * step(fract(tree_hash * 7.9 + k * 0.618 + row * 0.37 + facade.x * 0.13), 0.72);
	}
	// A hog barn's curtain sides: a band of tarp from a meter up to under the eaves,
	// sagging a little between the posts (every 3 m).
	float band = curtain * step(0.9, wall.x) * step(0.35, wall.y);
	float post = 1.0 - smoothstep(0.06, 0.1, abs(fract(siding.x / 3.0 + 0.5) - 0.5) * 3.0);
	float sag = 0.5 + 0.5 * cos(TAU * siding.x / 3.0);
	base = mix(base, vec3(0.80, 0.78, 0.66) * (0.9 + 0.1 * sag) * (1.0 - 0.45 * post), band);
	float a = COLOR.a;
	float leafy = step(0.83, a);
	float lamp = step(0.5, a) * (1.0 - leafy);
	float window = step(0.17, a) * (1.0 - step(0.5, a));
	// The leaves: the season's color, each tree a little its own; in the fall each turns its
	// own way (still green, yellow, orange, red); a conifer's needles stay green all year.
	float vary = 1.0 - 0.6 * bare;  // (bare branches are all much the same gray-brown)
	vec3 own = leaf * (1.0 + vec3((tree_hash - 0.5) * 0.18, (fract(tree_hash * 7.3) - 0.5) * 0.1,
		(fract(tree_hash * 3.1) - 0.5) * 0.3) * vary);
	vec3 turned = tree_hash < 0.18 ? vec3(0.30, 0.40, 0.14) : tree_hash < 0.48 ? vec3(0.68, 0.55, 0.14)
		: tree_hash < 0.85 ? leaf : vec3(0.58, 0.17, 0.08);
	own = mix(mix(own, turned, fall), needles, evergreen);
	vec3 c = mix(base, own * base.g * 2.4, leafy);
	// Bare branches: a tangle of darker twigs running up and out through the crown (two
	// crossing sets, so it doesn't read as ribs).
	float spin = atan(crown.z, crown.x) + tree_hash * 6.3;
	float twig = abs(sin(spin * 13.0 + crown.y * 9.0)) * abs(sin(spin * 7.0 - crown.y * 17.0));
	float twiggy = leafy * bare * (1.0 - evergreen);
	c *= mix(1.0, 0.74 + 0.4 * twig, twiggy);
	// And a bare crown isn't solid: toward its outline (its faces turned edge-on to the eye)
	// the twigs thin out and the sky shows through them; the facets are lit flatter, as a
	// tangle of twigs is, not as a pod.
	float thin = 0.0;
	if (twiggy > 0.0) {  // (winter only)
		thin = twiggy * (1.0 - smoothstep(0.04, 0.4, abs(dot(NORMAL, VIEW)))) * 0.5;
		NORMAL = normalize(mix(NORMAL, VIEW, 0.65 * twiggy));
	}
	// Snow on whatever faces up, and on a conifer's boughs (not on bare twigs).
	float settle = mix(smoothstep(0.3, 0.7, up), smoothstep(0.12, 0.5, up) * 0.8, evergreen * leafy);
	float s = snow * settle * (1.0 - lamp - window - glass) * (1.0 - 0.75 * twiggy);
	ALBEDO = mix(c, snow_color, s) * (1.0 - thin);
	ROUGHNESS = 0.9;
	// (The sky's reflection, as the sun's fix needs to know it: shaders/sun.gdshaderinc.)
	SPECULAR = 0.0;
	EMISSION = (vec3(1.0, 0.78, 0.42) * (window + lit) * 0.9 + vec3(0.85, 0.92, 1.0) * lamp * 3.0) * night + sun_sheen()
		+ behind * 0.75 * thin;
}
