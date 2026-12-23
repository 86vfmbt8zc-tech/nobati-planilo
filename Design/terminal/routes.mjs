import { route, GATES, long, body, glass, hall, strip } from './src/place.js'
const inside = ([x, y], q) => { let c = false; for (let i = 0, j = q.length - 1; i < q.length; j = i++) { const [a, b] = q[i], [d, e] = q[j]; if ((b > y) !== (e > y) && x < (d - a) * (y - b) / (e - b) + a) c = !c } return c }
let bad = 0, n = 0
for (const desk of ['', 'A', 'B', 'C']) for (const schengen of [false, true]) for (let gate = 0; gate <= 24; gate++) {
  if (schengen && gate > 16) continue
  const r = route({ desk, gate, schengen }); n++
  r.forEach((s, i) => { if (i && JSON.stringify(s.path[0]) !== JSON.stringify(r[i - 1].path.at(-1))) { bad++; console.log('gap', desk, schengen, gate, s.kind) }
    for (const p of s.path) { if (p.some(v => !Number.isFinite(v))) { bad++; console.log('nan', gate) }
      if (p[2] === 0 ? !inside(p, hall) : !(inside(p, body) || inside(p, glass) || inside(p, strip)) && !Object.values(GATES).some(g => Math.hypot(g[0] - p[0], g[1] - p[1]) < 5) && !(p[0] > -86 && p[0] < -80 && p[1] < -64)) { bad++; console.log('outside', desk, schengen, gate, s.kind, p) } } })
  const e = r.at(-1); if (schengen ? gate : gate >= 17) { if (e.kind !== 'gate' || Math.hypot(e.path.at(-1)[0] - GATES[gate][0], e.path.at(-1)[1] - GATES[gate][1]) > .1) { bad++; console.log('end', schengen, gate) } } else if (e.kind !== 'hall') { bad++; console.log('hall', gate) }
  if (schengen === r.some(s => s.kind === 'stamp')) { bad++; console.log('stamp', gate) }
  const m = r.reduce((x, s) => x + long(s.path), 0); if (m < 200 || m > 620) { bad++; console.log('long', desk, schengen, gate, Math.round(m)) }
}
console.log(n, 'routes', bad, 'bad')
