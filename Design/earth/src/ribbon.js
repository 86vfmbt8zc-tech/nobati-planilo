import { BufferAttribute, BufferGeometry, Color, DoubleSide, GLSL3, Mesh, ShaderMaterial, Vector2, Vector3 } from 'three'
import { at } from './geo.js'
/** خط عرضه ثابت بالنقاط: قلب واضح وهالة خفيفة، يبهت كلما ابتعد عن الطائرة. dash: متقطع */
export class Ribbon extends Mesh {
  constructor(o) {
    super(new BufferGeometry(), new ShaderMaterial({ glslVersion: GLSL3, transparent: true, depthWrite: false, side: DoubleSide,
      uniforms: { size: { value: new Vector2(1, 1) }, col: { value: new Color(o.color).convertLinearToSRGB() }, wide: { value: o.width }, halo: { value: o.halo || 0 }, dash: { value: new Vector2(...(o.dash || [0, 0])) }, px: { value: 1 }, fade: { value: o.fade ?? 1 }, alpha: { value: o.alpha ?? 1 }, soft: { value: o.soft || 0 } },
      vertexShader: `in vec3 prev; in vec3 next; in vec2 way; uniform vec2 size; uniform float wide, halo; out float s; out float l; out float k;
      void main() { vec4 a = projectionMatrix * modelViewMatrix * vec4(prev, 1.), b = projectionMatrix * modelViewMatrix * vec4(next, 1.), p = projectionMatrix * modelViewMatrix * vec4(position, 1.);
        vec2 d = (b.xy / max(b.w, .001) - a.xy / max(a.w, .001)) * size; d = length(d) > .001 ? normalize(d) : vec2(0., 1.); float w = wide * .5 + halo + 1.;
        s = way.x * w; l = way.y; k = uv.x; p.xy += vec2(-d.y, d.x) * way.x * w * 2. / size * p.w; gl_Position = p; }`,
      fragmentShader: `precision highp float; in float s; in float l; in float k; out vec4 o; uniform vec3 col; uniform float wide, halo, px, fade, alpha, soft; uniform vec2 dash;
      void main() { float r = abs(s), a = 1. - smoothstep(wide * .5 - .7 - soft, wide * .5 + .5 + soft, r);
        if (dash.x > 0.) { float m = mod(l / px, dash.x + dash.y); a *= smoothstep(0., 1.2, m) * (1. - smoothstep(dash.x - 1.2, dash.x, m)); }
        if (halo > 0.) a = max(a, .34 * pow(max(0., 1. - max(0., r - wide * .5) / halo), 2.2));
        a *= alpha * mix(fade, 1., 1. - k); if (a < .004) discard; o = vec4(col, a); }` }))
    this.frustumCulled = false; this.visible = false; this.renderOrder = o.order || 6
  }
  /** النقاط من الطائرة إلى البعيد: [عرض، طول، ارتفاع] */
  put(pts, h, O) {
    const n = pts.length; if (n < 2) { this.visible = false; return }
    const V = pts.map(p => at(p[0], p[1], h(p[2])).sub(O)), P = new Float32Array(n * 6), A = new Float32Array(n * 6), B = new Float32Array(n * 6), W = new Float32Array(n * 4), U = new Float32Array(n * 4), I = []; let l = 0
    V.forEach((v, i) => { const a = V[Math.max(0, i - 1)], b = V[Math.min(n - 1, i + 1)]; if (i) l += v.distanceTo(a); for (const s of [0, 1]) { const j = i * 2 + s; v.toArray(P, j * 3); a.toArray(A, j * 3); b.toArray(B, j * 3); W[j * 2] = s * 2 - 1; W[j * 2 + 1] = l; U[j * 2] = l } if (i < n - 1) I.push(i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) })
    for (let j = 0; j < n * 2; j++) U[j * 2] /= l || 1
    const g = this.geometry; g.dispose(); const q = this.geometry = new BufferGeometry(); q.setAttribute('position', new BufferAttribute(P, 3)); q.setAttribute('prev', new BufferAttribute(A, 3)); q.setAttribute('next', new BufferAttribute(B, 3)); q.setAttribute('way', new BufferAttribute(W, 2)); q.setAttribute('uv', new BufferAttribute(U, 2)); q.setIndex(I)
    this.position.copy(O); this.updateMatrixWorld(); this.visible = true
  }
}
