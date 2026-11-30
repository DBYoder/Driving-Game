// Buildings and trees (Scenery), and the landmarks' and the junction's models (`fitted`
// off: drawn as they're built, colored by their vertex colors). See SceneryMeshes for how
// the scenery's models are laid out.
//
// Per instance: COLOR tints the walls (it's already multiplied into the vertex colors);
// INSTANCE_CUSTOM is the roof's color (rgb) and the eaves' share of the height (a): a
// model's walls (y 0 to 1) are fitted under the eaves, its roof (1 to 2) between them and
// the ridge. Plus 2 for a roof sloping one way, up to the +z side (a lean-to, or half a
// gable roof the lidar cut along its ridge), 4 up to the -z side: the ridge is moved to
// that side. Trees, bins and the rest have a = 1 and nothing over y = 1.
// UV.x is the part (walls, roof, roof trim, wall trim; +10/+20/+30 for a house's lower
// and upper rows of windows and its door: moved to suit a one-story house), UV.y and UV2
// its color or the roof's slope.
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
uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 snow_color : source_color = vec3(0.90, 0.92, 0.96);
uniform float night : hint_range(0.0, 1.0) = 0.0;  // lit windows
uniform bool fitted = false;  // Scenery's instances: walls and roofs fitted to each building

const float TWO_STORY_M = 4.4;  // eaves this high: a two-story house's windows and door

varying float up;
varying vec2 wall;  // a wall's meters up from the ground and down from the eaves (99: not a wall)
varying float tree_hash;  // a tree's own number, from where it stands (0 for anything else)
varying float evergreen;  // a conifer (Scenery marks its instances: custom red 0)
varying vec3 crown;  // where in its crown a leaf face is (model space, from the crown's middle)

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
	if (fitted) {
		vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		float ea = INSTANCE_CUSTOM.a;
		float lean = ea > 3.0 ? -1.0 : (ea > 1.5 ? 1.0 : 0.0);
		float e = clamp(ea - (lean > 0.5 ? 2.0 : (lean < -0.5 ? 4.0 : 0.0)), 0.05, 1.0);
		float ridge = lean * 0.5;  // the ridge's z
		float code = UV.x + 0.01;
		float story = floor(code / 10.0);
		float part = floor(code - story * 10.0);
		if (story > 0.5 && e * scale.y < TWO_STORY_M) {  // a one-story house (see SceneryMeshes)
			if (story == 1.0) {
				VERTEX.y = 0.52 + (VERTEX.y - 0.27) * 1.9;  // the lower row of windows, up the wall
			} else if (story == 2.0) {
				VERTEX = vec3(0.0);  // no upper row
			} else {
				VERTEX.y *= 2.0;  // the door and porch
			}
		}
		float y = VERTEX.y;
		bool roofy = part == 1.0 || part == 2.0 || y > 1.0;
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
		if (part == 1.0) {
			COLOR.rgb = INSTANCE_CUSTOM.rgb * UV.y;
			NORMAL = vec3(0.0, UV2.x * (1.0 - 2.0 * ridge * side), side * UV2.y * (1.0 - e));
		} else if (part >= 2.0) {
			COLOR.rgb = vec3(UV2.x, UV2.y, UV.y);
		}
		NORMAL = normalize(NORMAL / (scale * scale));
		// Where on the wall (the walls; trees shade themselves): fragment() darkens it down by
		// the ground and up under the eaves, where less of the sky's light reaches it.
		if (part == 0.0 && COLOR.a < 0.1) {
			wall = vec2(VERTEX.y, e - VERTEX.y) * scale.y;
		}
	}
	// A tree's leaves (vertex alpha 1): each crown its own shape, taller or shorter and more
	// or less round, never wider than the tree's drawn (the bake keeps buildings clear of
	// that: tools/buildings.py), smaller and sparser when bare.
	tree_hash = 0.0;
	evergreen = 0.0;
	crown = vec3(0.0);
	if (fitted && COLOR.a > 0.83) {
		vec2 at = MODEL_MATRIX[3].xz * 3.0;
		tree_hash = h01(at);
		evergreen = step(INSTANCE_CUSTOM.r, 0.5);
		vec3 middle = vec3(0.0, 0.6, 0.0);  // (SceneryMeshes' crowns)
		vec3 p = VERTEX - middle;
		if (evergreen < 0.5) {
			float narrow = mix(0.82, 1.0, h01(at + 17.0));
			float lump = min(1.0 + (h01(at + VERTEX.xz * 37.0 + VERTEX.y * 11.0) - 0.5) * 0.18, 1.0 / narrow);
			p.xz *= narrow * lump * mix(1.0, 0.62, bare);  // (bare, a vase of branches, not a canopy)
			p.y *= mix(0.88, 1.2, h01(at + 41.0));
			VERTEX = middle + p;
		}
		crown = p;
	}
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

void fragment() {
	sun_dist = length(VERTEX);
	float contact = mix(0.64, 1.0, smoothstep(0.1, 1.5, wall.x)) * mix(0.84, 1.0, smoothstep(0.05, 0.7, wall.y));
	vec3 base = COLOR.rgb * contact;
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
	// Snow on whatever faces up, and on a conifer's boughs (not on bare twigs).
	float settle = mix(smoothstep(0.3, 0.7, up), smoothstep(0.12, 0.5, up) * 0.8, evergreen * leafy);
	float s = snow * settle * (1.0 - lamp - window) * (1.0 - 0.75 * twiggy);
	ALBEDO = mix(c, snow_color, s);
	ROUGHNESS = 0.9;
	// (The sky's reflection, as the sun's fix needs to know it: shaders/sun.gdshaderinc.)
	SPECULAR = 0.0;
	EMISSION = (vec3(1.0, 0.78, 0.42) * window * 0.9 + vec3(0.85, 0.92, 1.0) * lamp * 3.0) * night + sun_sheen();
}
