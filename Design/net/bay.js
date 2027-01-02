// رقم الرصيف كما على اللافتة في المحطة. يقوله الخادم الرسمي مع كل رحلة، ونحفظ ما عرفناه فيظهر بلا إنترنت أيضًا
import { clock } from './lines.js'
const EFA = 'https://efa.sta.bz.it/apb/', head = id => id.split(':').slice(1, 3).join(':'), tail = id => id.split(':').at(-1), fine = s => /^(\d{1,2}|[A-Z]\d?)$/.test(s || '') ? s : ''
// ميرانو، من لوحتها الرسمية
const KNOWN = { '22021:210:31039': '1', '22021:210:31041': '3', '22021:210:2835': 'E', '22021:210:1': 'D', '22021:210:2063': 'U', '22021:210:2848': 'T', '22021:210:2840': 'M', '22021:210:2837': 'G', '22021:210:2565': 'C', '22021:210:5358': 'A', '22021:210:2839': 'I', '22021:210:2844': 'N', '22021:210:2689': 'B' }

export class Bays {
  constructor(L, had) {
    this.L = L; this.sign = { ...KNOWN, ...had }; this.trip = new Map(); this.asked = new Map(); this.busy = new Set(); this.fresh = false
    // في موقف من جهتين لا رصيف يُذكر. في محطة القطار ومجمع الحافلات نعم
    const n = new Map(); for (const s of L.stops) { const k = head(s.id); n.set(k, (n.get(k) || 0) + 1) } this.many = n
    this.rail = new Set(); for (const t of L.J.trips) if (L.rail(t)) for (let i = 0; i < t[4].length; i += 4) this.rail.add(head(L.stops[t[4][i]].id))
  }
  key(h, line, day, sec) { return `${h}|${line}|${day}|${Math.round(sec / 60)}` }
  // اسم المكان كما في اللافتة: نتعلمه من أي جواب يمر بنا
  learn(l) { const p = l?.properties, n = fine(p?.plannedPlatformName || p?.platformName), now_ = fine(p?.platformName) || n; if (!l?.id || !now_) return null; const h = head(l.id); for (const x of [tail(l.id), p.platform]) if (n && x && this.sign[`${h}:${x}`] !== n) { this.sign[`${h}:${x}`] = n; this.fresh = true } return { n: now_, moved: !!n && now_ !== n } }
  // القطار يُسأل عنه محطة محطة، فنعرف رصيفه في كل واحدة
  hear(id, i, day, l) { const v = this.learn(l); if (v) this.trip.set(`${id}|${i}|${day}`, v) }
  // لوحة محطة واحدة، مرة في الدقيقة على الأكثر
  async ask(ids, ms) {
    const hs = [...new Set([...ids].map(i => this.L.stops[i]?.id).filter(Boolean).map(id => id.split(':').slice(0, 3).join(':')))].filter(h => h.startsWith('it:') && this.shows(h)).slice(0, 3); let any = false
    await Promise.all(hs.map(async h => { if (this.busy.has(h) || ms - (this.asked.get(h) || 0) < 60000) return; this.busy.add(h); try { const v = await (await fetch(`${EFA}XML_DM_REQUEST?outputFormat=rapidJSON&type_dm=any&mode=direct&useRealtime=1&limit=100&name_dm=${h}`, { cache: 'no-store' })).json(); this.asked.set(h, ms); for (const e of v.stopEvents || []) { const r = e.transportation, w = e.departureTimePlanned; if (!r || !w) continue; const b = this.learn(e.location); if (!b) continue; const c = clock(Date.parse(w)); this.trip.set(this.key(head(h), r.properties?.lineDisplay === 'TRAIN' ? 'R' : r.number || r.disassembledName, c.day, c.sec), b); any = true } } catch { this.asked.set(h, ms - 45000) } this.busy.delete(h) }))
    return any
  }
  shows(id) { return (this.many.get(head(id)) || 0) > 2 || this.rail.has(head(id)) }
  // رصيف هذه الرحلة في هذه المحطة: من الخادم الآن، وإلا المعتاد. moved: تغيّر اليوم
  of(t, i, day) { const s = this.L.stops[t[4][i]]; if (!s?.id || !this.shows(s.id)) return null; const d = t[4][i + 2] ?? t[4][i + 1], h = head(s.id); return this.trip.get(`${t[0]}|${i / 4}|${day}`) || this.trip.get(this.key(h, this.L.rail(t) ? 'R' : this.L.name(t), day + Math.floor(d / 86400), d % 86400)) || (this.sign[`${h}:${tail(s.id)}`] ? { n: this.sign[`${h}:${tail(s.id)}`], moved: false } : null) }
}
