shader_type canvas_item;
// Mobile Port Phase 1 (the floor light's cost): the lit floor at screen size from its steps.
// room_light.gdshader's level pass ran the light's loops once per ART pixel into RoomView's LitFloor
// (the step 0..5 as lvl * 40 / 255 in red); here each screen pixel reads its art pixel's step (the
// same texel as the baked room's, nearest) and colours the baked room with room_light.gdshader's own
// expression and constants, so the result is the per-screen-pixel path's, pixel for pixel.

uniform sampler2D level_tex : filter_nearest;
uniform vec3 lift = vec3(0.13, 0.22, 0.94);

const float MULT[6] = float[6](0.2, 0.48, 0.74, 1.0, 1.15, 1.3);
const float LIFT[6] = float[6](0.0, 0.0, 0.0, 0.0, 0.06, 0.16);

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	int lvl = clamp(int(texture(level_tex, UV).r * (255.0 / 40.0) + 0.5), 0, 5);
	COLOR = vec4(base.rgb * MULT[lvl] + lift * LIFT[lvl], base.a);
}
