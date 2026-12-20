// بوت نوباتي: يدخل Planilo، يقرا صفحة النوبات، ويبعثها لـ Zapier.
// الأسرار (تتحط في GitHub Secrets من أمين بيده): PLANILO_USER، PLANILO_PASS، NOBATI_WEBHOOK
// ما نطبعوش في اللوغ أي محتوى من النوبات أو الباسورد.
import { chromium } from "playwright";
import { mkdirSync, writeFileSync } from "node:fs";
import { createCipheriv, createHash, randomBytes } from "node:crypto";

function writeStatus(ok, reason = "") {
  mkdirSync("data", { recursive: true });
  writeFileSync("data/status.json", JSON.stringify({ ok, reason, at: new Date().toISOString() }));
}
function fail(code, reason) {
  writeStatus(false, reason);
  process.exit(code);
}

const { PLANILO_USER, PLANILO_PASS, NOBATI_WEBHOOK } = process.env;
for (const [k, v] of Object.entries({ PLANILO_USER, PLANILO_PASS, NOBATI_WEBHOOK })) {
  if (!v) { console.error(`ناقص السر: ${k}`); fail(2, "secrets"); }
}

const LOGIN = "https://app.planilo.it/it/login";
const SHIFTS = "https://app.planilo.it/it/area-utente/gestione-risorse-umane/turni-di-lavoro";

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
function encryptTeam(obj, pass) {
  const key = createHash("sha256").update(pass.trim()).digest();
  const iv = randomBytes(12);
  const c = createCipheriv("aes-256-gcm", key, iv);
  const ct = Buffer.concat([c.update(JSON.stringify(obj), "utf8"), c.final()]);
  return Buffer.concat([iv, ct, c.getAuthTag()]).toString("base64");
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
  for (let i = 0; i < WEEKS; i++) {
    const label = await weekLabel();
    const text = await page.evaluate(() => document.body.innerText);
    console.log(`أسبوع ${i}: ${label} (${text.length})`);
    for (const d of parseWeek(label, text)) allDays.set(d.date, d);
    const res = await fetch(NOBATI_WEBHOOK, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ text: `SHIFTS|${new Date().toISOString()}|week${i}|${label}\n${text}` }),
    });
    console.log(`Zapier: ${res.status}`);
    if (!res.ok) process.exit(4);
    if (i === WEEKS - 1) break;
    await next.click();
    await page.waitForFunction((old) => !document.body.innerText.includes(old), label, { timeout: 15000 }).catch(() => {});
    await page.waitForTimeout(1500);
  }
  if (process.env.TEAM_KEY) {
    try {
      const team = await readTeam(page, PLANILO_USER.trim());
      mkdirSync("data", { recursive: true });
      writeFileSync("data/team.enc", JSON.stringify({ v: 1, updated: new Date().toISOString(), data: encryptTeam({ days: team }, process.env.TEAM_KEY) }));
      console.log(`الفريق: ${team.length} أيام`);
    } catch (e) {
      console.log("الفريق فشل: " + String(e.message).slice(0, 100));
    }
  }
  mkdirSync("data", { recursive: true });
  writeFileSync("data/shifts.json", JSON.stringify({ updated: new Date().toISOString(), days: [...allDays.values()].filter((d) => Math.abs(new Date(d.date) - Date.now()) < 50 * 86400000).sort((a, b) => a.date.localeCompare(b.date)) }, null, 1));
  writeStatus(true);
  console.log(`كتبت data/shifts.json: ${allDays.size} يوم`);
} catch (e) {
  console.error("خطأ:", e.message.split("\n")[0]);
  await alertWebhook("error: " + e.message.split("\n")[0].slice(0, 150));
  fail(1, "error");
} finally {
  await browser.close();
}
