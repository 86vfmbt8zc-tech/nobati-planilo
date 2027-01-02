// خيط الثلج: يقرأ ويحسب وحده، ويرسل الصورة جاهزة. الصفحة لا تنتظره ولا تتعطل به
import { Snow } from './snow.js'
import { Relief } from './relief.js'
let S = null
onmessage = async ({ data: m }) => {
  if (m.start) { const r = new Relief(m.start[0]).join(new Relief(m.start[1])); S = new Snow(r.at, () => Date.now(), { white: m.white, say: o => postMessage({ say: o }), bad: e => postMessage({ bad: String(e?.stack || e).slice(0, 300) }) }); S.told = m.told
    S.put = G => { const o = G.o.slice(); postMessage({ grid: S.grid.indexOf(G), o }, [o.buffer]) }; S.done = () => postMessage({ done: { line: S.line, date: S.date, id: S.id, daily: S.daily && { t: [S.daily.t.reduce((a, b) => Math.max(a, b), 0)] }, hour_: S.hs === S.hour_ ? undefined : (S.hs = S.hour_), L: S.L && !S.sent ? (S.sent = true, S.L) : undefined } }); postMessage({ hi: 1 }); return }
  if (!S) return; if (m.told) S.told = m.told; if ('white' in m) S.O.white = m.white
  try { if (m.do === 'gather') await S.gather(); else if (m.do === 'since') { await S.since(); S.lay() } else if (m.do === 'lay') S.lay() } catch (e) { postMessage({ bad: String(e?.stack || e).slice(0, 300) }) } if (m.id) postMessage({ ok: m.id })
}
