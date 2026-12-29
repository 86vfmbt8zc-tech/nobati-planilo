import { Vector3 } from 'three'
export const R = 6371, D = Math.PI / 180
/** الوحدة كيلومتر. محور ص إلى القطب الشمالي */
export const at = (lat, lon, h = 0, v = new Vector3()) => { const c = Math.cos(lat * D), r = R + h; return v.set(r * c * Math.cos(lon * D), r * Math.sin(lat * D), -r * c * Math.sin(lon * D)) }
export const east = (lat, lon, v = new Vector3()) => v.set(-Math.sin(lon * D), 0, -Math.cos(lon * D))
export const north = (lat, lon, v = new Vector3()) => v.set(-Math.sin(lat * D) * Math.cos(lon * D), Math.cos(lat * D), Math.sin(lat * D) * Math.sin(lon * D))
export const back = v => { const l = v.length(); return { lat: Math.asin(v.y / l) / D, lon: Math.atan2(-v.z, v.x) / D } }
export const km = (a, b) => { const x = at(a.lat, a.lon), y = at(b.lat, b.lon); return x.angleTo(y) * R }
export const clamp = (x, a, b) => x < a ? a : x > b ? b : x
export const mix = (a, b, t) => a + (b - a) * t
export const ease = t => t < .5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2
export const turn = (a, b, t) => a + ((((b - a) % 360) + 540) % 360 - 180) * t
/** أين الشمس الآن: اتجاه من مركز الأرض */
export function sun(ms, v = new Vector3()) {
  const d = ms / 864e5 - 10957.5, g = (357.529 + .98560028 * d) * D, q = 280.459 + .98564736 * d
  const l = (q + 1.915 * Math.sin(g) + .02 * Math.sin(2 * g)) * D, e = 23.439 * D
  const ra = Math.atan2(Math.cos(e) * Math.sin(l), Math.cos(l)) / D, dec = Math.asin(Math.sin(e) * Math.sin(l)) / D
  return at(dec, ((ra - (280.46061837 + 360.98564736629 * d)) % 360 + 540) % 360 - 180, 0, v).normalize()
}
