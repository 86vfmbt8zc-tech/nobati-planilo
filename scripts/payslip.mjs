// يقرا نص كشف الراتب (pdftotext -layout) ويرجّع الأرقام اللي يحتاجها التطبيق برك.
// كل رصيد يتحسب ويتقارن بالمكتوب: لو ما تطابقش يرجع null عوض رقم غالط.
const MONTHS = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"];
const NUM = /\d{1,3}(?:\.\d{3})*,\d{2}-?/g;
const num = (s) => {
  const v = Number(s.replace(/-$/, "").replace(/\./g, "").replace(",", "."));
  return s.endsWith("-") ? -v : v;
};
const nums = (s) => (s.match(NUM) ?? []).map(num);
const round = (v) => Math.round(v * 100) / 100;
const close = (a, b) => Math.abs(a - b) < 0.02;

// رصيد = السابق + المكتسب - المستعمل
function balance([prev, got, used, left]) {
  return left !== undefined && close(prev + got - used, left) ? left : null;
}

// سطر يوم: «D 1 6,67 FL1,52F» = الأحد 1، 6.67 عادية + 1.52 زايدة. FG ناقصة وما تتحسبش
function parseDays(lines) {
  const out = new Map();
  for (const l of lines) {
    const m = l.match(/^\s{0,2}[SD]?\s{0,2}(\d{1,2})(?=\s|$)(?:\s+(\d{1,2},\d{2})(?=\s|$))?(?:\s+((?:F[LG]|FE|[A-Z])[\dA-Z,]*)(?=\s|$))?/);
    if (!m) continue;
    const day = Number(m[1]);
    if (day < 1 || day > 31 || out.has(day) || day !== out.size + 1) continue;
    const extra = m[3]?.match(/^FL(\d*,\d{1,2})/)?.[1];
    out.set(day, round((m[2] ? num(m[2]) : 0) + (extra ? Number(`0${extra}`.replace(",", ".")) : 0)));
  }
  return [...out.values()];
}

function voice(text, code) {
  const line = text.split("\n").find((l) => l.includes(` ${code} `));
  if (!line) return null;
  const [hours, rate, amount] = nums(line.slice(line.indexOf(code) + code.length).replace(/\d+,\d{2}%/, "").replace(/(\d+,\d{2})\d{3}\b/g, "$1")).slice(-3);
  return amount === undefined ? null : { hours, rate, amount };
}

export function parsePayslip(text) {
  const lines = text.split("\n");
  const foot = lines.map((l) => l.match(new RegExp(`(${MONTHS.join("|")})\\s+(20\\d\\d)\\s+(\\d{1,3}(?:\\.\\d{3})*,\\d{2})\\s*$`, "i")) && l).findLast(Boolean);
  if (!foot) return null;
  const [, name, year, net] = foot.match(/([a-z]+)\s+(20\d\d)\s+([\d.]+,\d{2})\s*$/i);
  const f = nums(foot);
  const flexAt = lines.findLastIndex((l) => /BANCA ORE/.test(l));
  const flex = flexAt < 0 ? [] : nums(lines.slice(flexAt + 1, flexAt + 8).find((l) => nums(l).length >= 7) ?? "");
  const worked = lines.map((l) => l.match(/\s(\d{2,3},\d{2})\s+(\d{1,2},\d{2})\s+(\d{2,3},\d{2})\s+\d{1,2}\s+26,00\b/)).find(Boolean);
  const hours = worked ? num(worked[1]) : 0;
  const head = lines.slice(0, lines.findIndex((l) => /IMPONIBILE\s+FISCALE/.test(l)) + 1 || undefined);
  const daily = parseDays(head);
  return {
    month: `${year}-${String(MONTHS.indexOf(name.toLowerCase()) + 1).padStart(2, "0")}`,
    net: num(net),
    hours,
    days: worked ? num(worked[2]) : 0,
    balance: flex.length >= 7 && close(flex[4] - flex[5], flex[6]) ? flex[6] : null,
    leave: { ferie: balance(f), permessi: balance(flex), rol: balance(f.slice(5)) },
    holiday: voice(text, "1.0525"),
    sunday: voice(text, "1.0630"),
    // الأيام تتقبل كان مجموعها يطابق ساعات الكشف
    daily: close(daily.reduce((a, b) => a + b, 0), hours) ? daily : [],
  };
}
