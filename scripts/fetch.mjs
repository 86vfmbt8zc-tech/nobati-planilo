// بوت نوباتي: يدخل Planilo، يقرا صفحة النوبات، ويبعثها لـ Zapier.
// الأسرار (تتحط في GitHub Secrets من أمين بيده): PLANILO_USER، PLANILO_PASS، NOBATI_WEBHOOK، TEAM_KEY
// النوبات والفريق يتكتبو مشفّرين بـ TEAM_KEY. KEEP_PLAIN_SHIFTS=1 يخلّي النسخة المكشوفة لين يتنصّب التطبيق الجديد.
// ما نطبعوش في اللوغ أي محتوى من النوبات أو الباسورد.
import { chromium } from "playwright";
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { decrypt, encrypt, mergeDays, romeDay, shouldPost, shouldWait } from "./store.mjs";
import { parsePayslip } from "./payslip.mjs";

function writeStatus(ok, reason = "") {
  mkdirSync("data", { recursive: true });
  writeFileSync("data/status.json", JSON.stringify({ ok, reason, at: new Date().toISOString() }));
}
function fail(code, reason) {
  writeStatus(false, reason);
  process.exit(code);
}

const { PLANILO_USER, PLANILO_PASS, NOBATI_WEBHOOK, TEAM_KEY } = process.env;
for (const [k, v] of Object.entries({ PLANILO_USER, PLANILO_PASS, NOBATI_WEBHOOK, TEAM_KEY })) {
  if (!v) { console.error(`ناقص السر: ${k}`); fail(2, "secrets"); }
}

const LOGIN = "https://app.planilo.it/it/login";
const SHIFTS = "https://app.planilo.it/it/area-utente/gestione-risorse-umane/turni-di-lavoro";

const readJson = (path) => { try { return JSON.parse(readFileSync(path, "utf8")); } catch { return null; } };
if (shouldWait(readJson("data/status.json"), process.env.GITHUB_EVENT_NAME)) {
  console.log("كلمة السر مرفوضة من قريب، نستنّاو قبل محاولة جديدة");
  process.exit(0);
}
// آخر نسخة محفوظة: المشفّرة أولا، وإلا المكشوفة القديمة
function lastShifts() {
  const enc = readJson("data/shifts.enc");
  if (enc) {
    try { return { updated: enc.updated, posted: enc.posted, days: decrypt(enc.data, TEAM_KEY).days }; }
    catch { console.log("النسخة القديمة ما تفتحتش بالمفتاح الحالي"); }
  }
  return readJson("data/shifts.json");
}

async function alertWebhook(reason) {
  await fetch(NOBATI_WEBHOOK, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ text: `ALERT|${reason}` }),
  }).catch(() => {});
}


// يحوّل نص أسبوع Planilo إلى أيام: التاريخ + أوقات النوبة أو راحة
const DAY = /^[ \t]*(lun|mar|mer|gio|ven|sab|dom)[ \t]*\n[ \t]*(\d{1,2})[ \t]*$/gm;
function parseWeek(label, text) {
  const m = label.match(/(\d\d)\.(\d\d)(?:\.\d\d)? - (\d\d)\.(\d\d)\.(\d\d)/);
  if (!m) return [];
  const [, d1, m1, d2, m2, yy] = m.map(Number);
  const endYear = 2000 + yy;
  const startYear = m1 > m2 ? endYear - 1 : endYear;
  const start = new Date(Date.UTC(startYear, m1 - 1, d1));
  const marks = [...text.matchAll(DAY)].map((x) => ({ i: x.index, end: x.index + x[0].length }));
  const out = [];
  for (let k = 0; k < marks.length && k < 7; k++) {
    const chunk = text.slice(marks[k].end, k + 1 < marks.length ? marks[k + 1].i : undefined);
    const dt = new Date(start.getTime() + k * 86400000).toISOString().slice(0, 10);
    const times = [...chunk.matchAll(/(\d\d:\d\d)\s*-\s*(\d\d:\d\d)/g)].map((t) => [t[1], t[2]]);
    out.push({ date: dt, off: /giorno libero|ferie|assenza/i.test(chunk) && !times.length, times });
  }
  return out;
}

// ===== زملاء الشغل (قسم Service) لأول 4 أيام، يتشفّر قبل ما يتحط في الريبو =====
const TIME_RX = /^(\d\d:\d\d)\s*-\s*(\d\d:\d\d)$/;
function cleanName(l) {
  const w = l.trim().split(/\s+/);
  if (w.length >= 3 && w[0].length <= 4 && w[0][0].toLowerCase() === w[1][0].toLowerCase()) w.shift();
  return w.join(" ");
}
function parseTeamDay(text) {
  const dm = text.match(/[a-zé]{3}\.\s+(\d\d)\.(\d\d)\.(\d\d)/i);
  if (!dm) return null;
  const date = `20${dm[3]}-${dm[2]}-${dm[1]}`;
  const lines = text.slice(dm.index + dm[0].length).split("\n").map((l) => l.trim()).filter(Boolean);
  const end = lines.findIndex((l) => /^(powered by|©)/i.test(l));
  const body = end >= 0 ? lines.slice(0, end) : lines;
  const T = body.map((l, i) => (TIME_RX.test(l) ? i : -1)).filter((i) => i >= 0);
  const people = new Map();
  T.forEach((ti, k) => {
    const [, a, b] = body[ti].match(TIME_RX);
    const stop = k + 1 < T.length ? T[k + 1] - 1 : body.length;
    for (const l of body.slice(ti + 1, stop)) {
      const name = cleanName(l);
      if (!name) continue;
      const e = people.get(name) || { name, times: [] };
      e.times.push([a, b]);
      people.set(name, e);
    }
  });
  return { date, people: [...people.values()] };
}
async function readTeam(page, me) {
  await page.getByText(/^totale$/i).first().click();
  await page.waitForTimeout(2500);
  await page.locator("select").nth(1).selectOption({ label: "Service" });
  await page.waitForTimeout(2500);
  const out = [];
  for (let i = 0; i < 4; i++) {
    const text = await page.evaluate(() => document.body.innerText);
    const d = parseTeamDay(text);
    if (d) {
      d.people.forEach((p) => { p.mine = /^io$/i.test(p.name.trim()) || p.name.toLowerCase() === me.toLowerCase(); });
      out.push(d);
    }
    if (i === 3) break;
    await page.locator("a.ml-3.no-offline").last().click();
    await page.waitForTimeout(2500);
  }
  return out;
}
// ===== كشوف الراتب: نقراو كل كشف جديد مرة وحدة، ونحفظو الأرقام برك (بلا اسم وبلا وثيقة) =====
const DOCS = "https://app.planilo.it/it/area-utente/gestione-risorse-umane/documenti";
const LIST = ".planilodlist-container";
async function openFolder(page, name) {
  const before = await page.locator(LIST).innerText();
  await page.locator("a.planilodlist-changefolder").filter({ hasText: name }).first().dblclick();
  await page.waitForFunction(([sel, old]) => { const c = document.querySelector(sel); return c && c.innerText !== old; }, [LIST, before], { timeout: 20000 });
  await page.waitForTimeout(1000);
}
function pdfText(buffer) {
  return execFileSync("pdftotext", ["-layout", "-", "-"], { input: buffer, encoding: "utf8", maxBuffer: 1e7 });
}
async function readPayslips(page, old) {
  await page.goto(DOCS, { waitUntil: "networkidle", timeout: 60000 });
  await openFolder(page, /salari e tasse/i);
  await openFolder(page, /buste paga/i);
  const files = await page.evaluate((sel) => [...document.querySelectorAll(`${sel} tbody tr`)]
    .map((r) => ({ name: r.innerText.trim().replace(/\s+/g, " "), id: r.querySelector("a.planilodlist-download")?.dataset.id })), LIST);
  const seen = new Set(old?.seen ?? []);
  const slips = new Map((old?.slips ?? []).map((s) => [s.month, s]));
  for (const f of files) {
    if (!f.id || !/\.pdf$/i.test(f.name) || seen.has(f.name)) continue;
    const [res] = await Promise.all([
      page.waitForResponse((r) => /\/ajax\/document$/.test(r.url()), { timeout: 30000 }),
      page.locator(`a.planilodlist-download[data-id="${f.id}"]`).first().click(),
    ]);
    const slip = parsePayslip(pdfText(Buffer.from((await res.json()).blob_content, "base64")));
    if (slip) slips.set(slip.month, slip);
    seen.add(f.name);
    await page.waitForTimeout(600);
  }
  return { slips: [...slips.values()].sort((a, b) => a.month.localeCompare(b.month)), seen: [...seen] };
}

const allDays = new Map();

const browser = await chromium.launch();
const ctx = await browser.newContext({
  locale: "it-IT",
  timezoneId: "Europe/Rome",
  viewport: { width: 1400, height: 900 },
});
const page = await ctx.newPage();
const net = [];
let loginReply = "";
page.on("response", async (r) => {
  const req = r.request();
  if (["POST", "PUT"].includes(req.method())) {
    const path = new URL(r.url()).pathname;
    net.push(`${req.method()} ${path} ${r.status()}`);
    if (path === "/it/post") {
      loginReply = (await r.text().catch(() => "")).replace(/\s+/g, " ").slice(0, 160);
    }
  }
});

try {
  await page.goto(LOGIN, { waitUntil: "domcontentloaded", timeout: 60000 });
  await page.getByPlaceholder(/nome cognome/i).pressSequentially(PLANILO_USER.trim(), { delay: 60 });
  await page.getByPlaceholder(/password/i).pressSequentially(PLANILO_PASS.trim(), { delay: 60 });
  await page.getByRole("button", { name: /login/i }).click();
  await page.waitForTimeout(4000);

  // نستنّاو لين تختفي خانة الباسورد (يعني دخلنا) أو يطلع خطأ
  const pwBox = page.locator('input[type="password"]');
  await pwBox.waitFor({ state: "hidden", timeout: 25000 }).catch(() => {});
  await page.waitForTimeout(2000);
  if (await pwBox.isVisible().catch(() => false)) {
    const hint = (await page.evaluate(() => document.body.innerText))
      .split("\n").map((l) => l.trim()).filter(Boolean)
      .filter((l) => !/^(Nome|Password|Login|powered by)/i.test(l)).slice(0, 5).join(" / ");
    console.error("فشل الدخول: " + hint);
    await alertWebhook("login-failed: " + hint.slice(0, 80) + " | net: " + net.slice(0, 6).join(", ") + " | reply: " + loginReply + " | url: " + new URL(page.url()).pathname);
    fail(3, "login");
  }
  console.log("الدخول نجح");

  await page.goto(SHIFTS, { waitUntil: "domcontentloaded", timeout: 60000 });
  await page.waitForTimeout(3000);
  if (await pwBox.isVisible().catch(() => false)) {
    await alertWebhook("session-lost");
    fail(5, "session");
  }
  const WEEKS = 5; // الأسبوع الحالي + 4 جاية
  const next = page.locator("a.mr-3.no-offline").first().locator('xpath=following::a[contains(@class,"ml-3")][1]');
  const weekLabel = () => page.evaluate(() => (document.body.innerText.match(/\d\d\.\d\d(?:\.\d\d)? - \d\d\.\d\d\.\d\d/) || [""])[0]);
  const weeks = [];
  for (let i = 0; i < WEEKS; i++) {
    const label = await weekLabel();
    const text = await page.evaluate(() => document.body.innerText);
    console.log(`أسبوع ${i}: ${label} (${text.length})`);
    for (const d of parseWeek(label, text)) allDays.set(d.date, d);
    weeks.push(`SHIFTS|${new Date().toISOString()}|week${i}|${label}\n${text}`);
    if (i === WEEKS - 1) break;
    await next.click();
    await page.waitForFunction((old) => !document.body.innerText.includes(old), label, { timeout: 15000 }).catch(() => {});
    await page.waitForTimeout(1500);
  }
  const fresh = [...allDays.values()];
  if (!fresh.length) throw new Error("ما لقينا حتى يوم في صفحة النوبات");
  mkdirSync("data", { recursive: true });
  try {
    const team = await readTeam(page, PLANILO_USER.trim());
    writeFileSync("data/team.enc", JSON.stringify({ v: 1, updated: new Date().toISOString(), data: encrypt({ days: team }, TEAM_KEY) }));
    console.log(`الفريق: ${team.length} أيام`);
  } catch (e) {
    console.log("الفريق فشل: " + String(e.message).slice(0, 100));
  }

  const old = lastShifts();
  let posted = old?.posted ?? null;
  if (shouldPost(old, fresh)) {
    posted = null;   // لو Zapier طاح، المحاولة الجاية تعاود
    let ok = true;
    for (const text of weeks) {
      const res = await fetch(NOBATI_WEBHOOK, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ text }),
      }).catch(() => null);
      console.log(`Zapier: ${res?.status ?? "ما وصلش"}`);
      if (!res?.ok) { ok = false; process.exitCode = 4; break; }
    }
    if (ok) posted = new Date().toISOString();
  } else {
    console.log("Zapier: ما تبدّل شي");
  }

  const updated = new Date().toISOString();
  const days = mergeDays(old?.days ?? [], fresh);
  writeFileSync("data/shifts.enc", JSON.stringify({ v: 1, updated, posted, data: encrypt({ days }, TEAM_KEY) }));
  if (process.env.KEEP_PLAIN_SHIFTS === "1") writeFileSync("data/shifts.json", JSON.stringify({ updated, days }, null, 1));
  else if (existsSync("data/shifts.json")) rmSync("data/shifts.json");
  writeStatus(true);
  console.log(`كتبت النوبات: ${days.length} يوم`);

  // كشف الراتب يخرج مرة في الشهر: نشوفو عليه مرة في اليوم، ولو فشل النوبات محفوظة
  const pay = readJson("data/pay.enc");
  if (!pay || romeDay(pay.updated) !== romeDay(Date.now())) {
    try {
      let known = null;
      try { known = pay && decrypt(pay.data, TEAM_KEY); } catch { /* المفتاح تبدّل: نقراو الكل من جديد */ }
      const pays = await readPayslips(page, known);
      writeFileSync("data/pay.enc", JSON.stringify({ v: 1, updated: new Date().toISOString(), data: encrypt(pays, TEAM_KEY) }));
      console.log(`كشوف الراتب: ${pays.slips.length} من ${pays.seen.length}`);
    } catch (e) {
      console.log("كشوف الراتب فشلت: " + String(e.message).split("\n")[0].slice(0, 100));
    }
  }
} catch (e) {
  console.error("خطأ:", e.message.split("\n")[0]);
  await alertWebhook("error: " + e.message.split("\n")[0].slice(0, 150));
  fail(1, "error");
} finally {
  await browser.close();
}
