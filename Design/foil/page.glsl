in vec2 uv; out vec4 o; uniform sampler2D t, f; uniform vec2 tilt; uniform float asp, time, px; uniform vec3 one, two;
vec3 artSpace(vec2 uv, float asp) {
  const float A = 1250.0 / 880.0;
  if (asp >= A) return vec3(uv.x, (uv.y - 0.5) * (A / asp) + 0.5, 1.0);
  return vec3((uv.x - 0.5) * (asp / A) + 0.5, uv.y, 1.0);
}
void main() {
  vec3 page = texture(t, uv).rgb, c = page; vec2 q = vec2(uv.x * asp, uv.y);
  vec3 spot = artSpace(uv, asp); vec2 at = (spot.xy - vec2(0.70, 0.45)) * vec2(1250.0 / 880.0, 1.0);
  Film a = pageArt(f, spot.xy * vec2(1250.0 / 880.0, 1.0), tilt.x + tilt.y * 0.7 + time, px, one, two, one.x > 0.8 && one.y < 0.2 && one.z < 0.2 ? 0.0 : 1.0);
  float ink = 1.0 - smoothstep(0.28, 0.66, dot(page, vec3(0.299, 0.587, 0.114)));
  c = mix(page, a.color * 0.88, a.mask * spot.z * smoothstep(0.29, 0.36, spot.x) * (1.0 - ink * 0.95));
  o = vec4(clamp(c, 0.0, 1.0), 1.0);
}
