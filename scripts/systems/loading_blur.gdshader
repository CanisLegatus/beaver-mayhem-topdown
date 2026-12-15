shader_type canvas_item;
render_mode unshaded;

// Nine bilinear taps, no mipmap generation, history or secondary viewport.
uniform sampler2D room : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
 vec2 uv = SCREEN_UV;
 vec2 d = SCREEN_PIXEL_SIZE * clamp(0.0075 / SCREEN_PIXEL_SIZE.y, 3.0, 12.0);
 vec3 blur = texture(room, uv).rgb * 0.20;
 blur += texture(room, uv + vec2(d.x, 0.0)).rgb * 0.13;
 blur += texture(room, uv - vec2(d.x, 0.0)).rgb * 0.13;
 blur += texture(room, uv + vec2(0.0, d.y)).rgb * 0.13;
 blur += texture(room, uv - vec2(0.0, d.y)).rgb * 0.13;
 blur += texture(room, uv + d).rgb * 0.07;
 blur += texture(room, uv - d).rgb * 0.07;
 blur += texture(room, uv + vec2(d.x, -d.y)).rgb * 0.07;
 blur += texture(room, uv + vec2(-d.x, d.y)).rgb * 0.07;
 float radius = length((uv - vec2(0.5)) * vec2(0.94, 1.08));
 float shade = mix(0.52, 0.23, smoothstep(0.08, 0.72, radius));
 COLOR = vec4(mix(vec3(0.065, 0.035, 0.062), blur, shade), 1.0);
}
