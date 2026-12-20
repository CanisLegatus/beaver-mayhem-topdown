shader_type spatial;
// Authored four-tile atlas: deck, vertical cladding, soffit, roadbed.
// Material follows the station's jurisdiction. Modeling/clearance stay native.
uniform sampler2D finish_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform int surface_role = -1;
uniform float local_scale = .34;
varying vec3 world_p;
varying vec3 direction;
varying vec4 tint;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	direction = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	tint = COLOR;
}

void fragment() {
	vec3 axis = abs(direction);
	float floor_mask = step(.58, axis.y);
	vec2 point;
	int face;
	if (floor_mask > .5) {
		point = world_p.xz;
		face = direction.y > 0.0 ? 0 : 2;
	} else {
		point = vec2(axis.x > axis.z ? world_p.z : world_p.x, -world_p.y);
		face = 1;
	}
	int role = surface_role < 0 ? face : surface_role;
	vec2 texcoord = point * local_scale;
	// Inset and derivatives avoid both atlas edge bleed and anti-aliasing
	// discontinuities at world-projection repeat seams on low-end GPU.
	vec2 tile = fract(texcoord) * .984 + .008;
	vec2 uv = vec2((tile.x + float(role)) * .25, tile.y);
	vec2 sx = dFdx(texcoord) * vec2(.246, .984);
	vec2 sy = dFdy(texcoord) * vec2(.246, .984);
	vec3 sample_color = textureGrad(finish_atlas, uv, sx, sy).rgb;
	float base_light = role == 2 ? .91 : 1.0;
	ALBEDO = sample_color * (base_light + dot(tint.rgb, vec3(.2126,.7152,.0722)) * .09);
	ROUGHNESS = role == 3 ? .95 : .82;
}
