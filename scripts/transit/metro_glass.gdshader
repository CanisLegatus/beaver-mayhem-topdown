shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Fragment light only on the glazing. The world behind it is the real
// gallery, not a screen grab. Reflect the two ceiling luminaires analytically
// in car space: no second camera, capture or fullscreen post-process.
uniform float slide;
uniform float nocturne;
uniform float streak;
varying vec3 eye;
varying vec3 car;

void vertex() {
    VERTEX.x += INSTANCE_CUSTOM.x * slide;
    // The quad node never scales; the multimesh instance carries only XY
    // dimension, rotation of the carriage and translation. Recover local view.
    vec3 cam = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
    eye = cam * mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
    eye -= vec3(VERTEX.xy * INSTANCE_CUSTOM.yz, 0.0);
    car = vec3(INSTANCE_CUSTOM.w + VERTEX.y * INSTANCE_CUSTOM.z, 0.0, 0.0);
}
void fragment() {
    vec3 v = normalize(eye);
    float grazing = 1.0 - abs(v.z);
    float slope = v.y / max(0.10, abs(v.z));
    float reflected = car.x - 1.31 * slope;
    float warm = (1.0 - smoothstep(.024, .077, abs(reflected - 2.37))) * smoothstep(.02, .10, UV.y);
    float second = 1.0 - smoothstep(.035, .080, abs(car.x - 3.13 * slope - 2.37));
    float light = (warm + .65 * second) * (.32 + .44 * nocturne);
    float stripe = smoothstep(.78, .99, UV.x) * streak * .25;
    ALBEDO = vec3(.145,.26,.33) + light * vec3(1.,.75,.48) + vec3(stripe);
    ALPHA = clamp(.068 + .19 * grazing * grazing + .29 * light + stripe, .045, .44);
}
