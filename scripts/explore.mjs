// بوت نوباتي: يدخل Planilo، يقرا صفحة النوبات، ويبعثها لـ Zapier.
// الأسرار (تتحط في GitHub Secrets من أمين بيده): PLANILO_USER، PLANILO_PASS، NOBATI_WEBHOOK
// ما نطبعوش في اللوغ أي محتوى من النوبات أو الباسورد.
import { chromium } from "playwright";
import { mkdirSync, writeFileSync } from "node:fs";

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
const allDays = new Map();
const browser = await chromium.launch();
const ctx = await browser.newContext({ locale: "it-IT", timezoneId: "Europe/Rome", viewport: { width: 1400, height: 900 } });
const page = await ctx.newPage();
const post = (tag, text) => fetch(NOBATI_WEBHOOK, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ text: `${tag}|${new Date().toISOString()}\n${text}` }) });
try {
  await page.goto(LOGIN, { waitUntil: "domcontentloaded", timeout: 60000 });
  await page.getByPlaceholder(/nome cognome/i).pressSequentially(PLANILO_USER.trim(), { delay: 60 });
  await page.getByPlaceholder(/password/i).pressSequentially(PLANILO_PASS.trim(), { delay: 60 });
  await page.getByRole("button", { name: /login/i }).click();
  await page.waitForTimeout(6000);
  await page.goto(SHIFTS, { waitUntil: "domcontentloaded", timeout: 60000 });
  await page.waitForTimeout(3000);
  await page.getByText(/^totale$/i).first().click();
  await page.waitForTimeout(2500);
  await page.locator("select").nth(1).selectOption({ label: "Service" }).catch((e) => console.log("sel " + e.message.slice(0, 80)));
  await page.waitForTimeout(2500);
  const dateBox = page.locator('input[type="text"]').filter({ hasText: "" }).locator("visible=true");
  const vals = await page.evaluate(() => [...document.querySelectorAll("input")].map((i, n) => n + ":" + i.type + ":" + i.value.slice(0, 12) + ":" + i.className.slice(0, 30)));
  console.log("INPUTS " + JSON.stringify(vals.filter((v) => /\d\d\.\d\d\.\d{4}/.test(v))));
  const arrows = await page.evaluate(() => [...document.querySelectorAll("a,button")].filter((e) => e.querySelector("svg,i") && !(e.innerText || "").trim()).map((e) => e.tagName + "." + e.className.slice(0, 40)));
  console.log("ARROWS " + JSON.stringify(arrows));
  await post("TEAMDAY0", await page.evaluate(() => document.body.innerText));
  // نجرب السهم الأيمن (اليوم التالي)
  for (const sel of ["a.ml-3", "a.btn-next", "button.next"]) {
    const el = page.locator(sel).last();
    if (await el.isVisible().catch(() => false)) {
      await el.click(); await page.waitForTimeout(2500);
      console.log("arrow ok " + sel);
      await post("TEAMDAY1", await page.evaluate(() => document.body.innerText));
      break;
    }
  }
} finally {
  await browser.close();
}
