shader_type canvas_item;
// M124 (the "Living light" mockup): THE BOOT SECTOR's floor lit by its own machine (RoomLight).
// The light at each art pixel (its centre) is the ambient, plus each point light and each powered
// trace segment, falling off straight to its radius; less a four-step vignette at the floor's
// edges. It is cut into six flat steps (a 4x4 ordered dither only in the middle of a step's edge);
// step 3 is the floor as it was baked, the ones under it darker, the ones over it lifted. The walls
// keep to steps 1..4. Only the baked room is drawn with this: doors, traces, plates and every
// body on the floor keep their own colours.

uniform vec2 art_size = vec2(432.0, 240.0);
uniform vec4 floor_rect = vec4(16.0, 32.0, 400.0, 192.0);
uniform float ambient = 0.6;
uniform int point_count = 0;
uniform vec4 points[64];
uniform int seg_count = 0;
uniform vec4 segs[24];
uniform float seg_i[24];
uniform float seg_r = 12.0;
// M124.2: THE HEAP's allocated blocks (x, y, w, h), lit inside and falling off past their edge.
uniform int rect_count = 0;
uniform vec4 rects[48];
uniform float rect_i[48];
uniform float rect_r = 6.0;
// M124.3: THE KERNEL's privilege rings (cx, cy, rx, ry), lit along their line.
uniform int ring_count = 0;
uniform vec4 rings[3];
uniform float ring_i[3];
uniform float ring_r = 10.0;
uniform float vignette = 0.035;
uniform vec3 lift = vec3(0.13, 0.22, 0.94);
// Mobile Port Phase 1: the level pass (RoomView's LitFloor, one fragment per art pixel) writes the step
// alone, lvl * 40 / 255 in red (exact in 8 bits); room_light_apply.gdshader turns it into the colour
// at screen size with the very expression below, so the pixels are the per-screen-pixel path's.
uniform bool level_out = false;

const float MULT[6] = float[6](0.2, 0.48, 0.74, 1.0, 1.15, 1.3);
const float LIFT[6] = float[6](0.0, 0.0, 0.0, 0.0, 0.06, 0.16);
const float BAYER[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 p = floor(UV * art_size) + 0.5;
	float l = ambient;
	for (int i = 0; i < 64; i++) {
		if (i >= point_count) {
			break;
		}
		vec4 q = points[i];
		l += q.w * max(0.0, 1.0 - distance(p, q.xy) / q.z);
	}
	for (int i = 0; i < 24; i++) {
		if (i >= seg_count) {
			break;
		}
		vec2 a = segs[i].xy;
		vec2 ab = segs[i].zw - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
		l += seg_i[i] * max(0.0, 1.0 - distance(p, a + ab * t) / seg_r);
	}
	for (int i = 0; i < 48; i++) {
		if (i >= rect_count) {
			break;
		}
		vec2 h = rects[i].zw * 0.5;
		vec2 c = rects[i].xy + h;
		float d = length(max(abs(p - c) - h, vec2(0.0)));
		l += rect_i[i] * max(0.0, 1.0 - d / rect_r);
	}
	for (int i = 0; i < 3; i++) {
		if (i >= ring_count) {
			break;
		}
		vec2 q = (p - rings[i].xy) / rings[i].zw;
		float lq = max(length(q), 0.0001);
		float g = length(q / rings[i].zw) / lq;   // the gradient's length: f / |grad f| is the distance
		float d = abs(lq - 1.0) / max(g, 0.0001);
		l += ring_i[i] * max(0.0, 1.0 - d / ring_r);
	}
	vec2 lo = p - floor_rect.xy;
	vec2 hi = floor_rect.xy + floor_rect.zw - p;
	float e = min(min(lo.x, lo.y), min(hi.x, hi.y));
	bool wall = e < 0.0;
	if (!wall && e < 28.0) {
		l -= vignette * (4.0 - floor(e / 7.0));
	}
	float v = l * 5.0;
	float f = floor(v);
	int bi = int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0));
	if (v - f > 0.5 + (BAYER[bi] / 15.0 - 0.5) * 0.5) {
		f += 1.0;
	}
	int lvl = clamp(int(f), 0, 5);
	if (wall) {
		lvl = clamp(lvl, 1, 4);
	}
	if (level_out) {
		COLOR = vec4(float(lvl) * (40.0 / 255.0), 0.0, 0.0, 1.0);
	} else {
		COLOR = vec4(base.rgb * MULT[lvl] + lift * LIFT[lvl], base.a);
	}
}
