shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float desk_lamp : hint_range(0.0, 1.0) = 1.0;
uniform float daylight : hint_range(0.0, 1.0) = 0.6;
uniform float blackout : hint_range(0.0, 1.0) = 0.0;

// Only the two opened casements have glass. No full-width screen copy, so
// the unblocked yard remains sharp and these highlights are cheap on GLES.
void fragment() {
	float edge = 1.0 - smoothstep(0.005, 0.045, min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y)));
	float diagonal = UV.x * 0.59 + UV.y;
	float streak = smoothstep(0.43, 0.48, diagonal) * (1.0-smoothstep(0.52,0.64,diagonal));
	float upper = smoothstep(0.88, 1.07, diagonal)*(1.0-smoothstep(1.12,1.29,diagonal));
	float grazing = pow(1.0 - abs(dot(normalize(NORMAL),normalize(VIEW))), 2.6);
	ALBEDO = mix(vec3(0.36,0.52,0.66),vec3(0.91,0.55,0.24),desk_lamp*streak*0.88);
	ALPHA = (0.025 + edge*0.09 + grazing*0.07 + streak*(0.05+desk_lamp*0.10) + upper*daylight*0.10) * mix(1.0, 0.12, blackout);
}
