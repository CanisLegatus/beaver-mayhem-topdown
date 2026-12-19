shader_type canvas_item;

uniform vec2 sight_origin;
uniform sampler2D sight_ranges : filter_nearest, repeat_enable;
uniform float sight_radius = 296.0;
uniform float ray_count = 144.0;
varying vec2 world_vertex;

void vertex() {
 world_vertex = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
 // Buildings use an upright visual projection over a flat physical ground.
 // Project this strip back toward the feet of ordinary objects/actors. For
 // actual hits, take the shorter adjacent ray so roofs do not bleed around
 // wall edges, or make a translucent corridor through the building itself.
 vec2 offset = world_vertex + vec2(0.0, 13.0) - sight_origin;
 float radial_dist = length(offset);
 if (radial_dist < sight_radius) {
  float unit = atan(offset.y, offset.x + 0.00001) / TAU;
  float sector = floor(unit * ray_count);
  float lower = texture(sight_ranges, vec2((sector + 0.5) / ray_count, 0.5)).r;
  float upper = texture(sight_ranges, vec2((sector + 1.5) / ray_count, 0.5)).r;
  float hit_dist = min(lower, upper) * sight_radius;
  float at_wall = smoothstep(max(0.0, hit_dist - 25.0), max(1.0, hit_dist - 3.0), radial_dist);
  float at_edge = smoothstep(sight_radius - 58.0, sight_radius - 11.0, radial_dist);
  COLOR.a *= max(0.06, max(at_wall, at_edge));
 }
}
