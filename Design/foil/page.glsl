in vec2 uv; out vec4 o; uniform sampler2D t, f; uniform vec2 tilt; uniform float asp, time, px; uniform vec3 one, two;
vec3 artSpace(vec2 uv, float asp) {
  const float A = 1250.0 / 880.0;
  if (asp >= A) return vec3(uv.x, (uv.y - 0.5) * (A / asp) + 0.5, 1.0);
  return vec3((uv.x - 0.5) * (asp / A) + 0.5, uv.y, 1.0);
}
void main() {
  vec3 page = texture(t, uv).rgb, c = page; vec2 q = vec2(uv.x * asp, uv.y);
  vec3 spot = artSpace(uv, asp); vec2 at = (spot.xy - vec2(0.70, 0.45)) * vec2(1250.0 / 880.0, 1.0);
  float rough = noise(q * 7.0) * 0.55 + noise(q * 23.0) * 0.30 + noise(q * 90.0) * 0.15;
  float d = dot(q - vec2(asp * 0.5, 0.5), normalize(vec2(1.0, -0.45))) - dot(tilt, normalize(vec2(1.0, -0.7))) * 1.7 + (rough - 0.5) * 0.20;
  float sheen = exp(-d * d * 6.0), hot = exp(-d * d * 70.0);
  vec3 film = mix(vec3(0.94, 0.95, 0.95), vec3(1.0, 0.96, 0.80), sheen) + (spectrum(d * 0.9 + 0.30) - 0.5) * 0.07 * sheen;
  c = mix(c, film, sheen * 0.32 + hot * 0.30 * (0.45 + rough * 0.55));
  Film a = foilArt(f, at, tilt.x + tilt.y * 0.7 + time, px, one, two);
  float calm = 0.24 + 0.34 * exp(-d * d * 9.0);
  c = mix(c, a.color, a.mask * spot.z * calm);
  float ink = 1.0 - smoothstep(0.28, 0.66, dot(page, vec3(0.299, 0.587, 0.114)));
  c = mix(c, page, ink * 0.92);
  o = vec4(clamp(c, 0.0, 1.0), 1.0);
}
