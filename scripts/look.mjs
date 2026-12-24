// قراءة فقط: يدخل Planilo، يلقى صفحة كشوف الراتب، وينزّل آخرهم.
// المستودع عام: اللوغ فيه أعداد برك، والنتيجة تتشفّر بمفتاح عام ما يتفتحش كان عند Claude في الشات.
import { chromium } from "playwright";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { createCipheriv, publicEncrypt, randomBytes } from "node:crypto";

const { PLANILO_USER, PLANILO_PASS } = process.env;
const HOME = "https://app.planilo.it/it/area-utente";
const WANT = /bust[ae]|paga|cedolin|document|stipend|salar|lohn|contratt|ore |saldo|timbra|presenz/i;
const AVOID = /logout|esci|elimin|delete|cancell|conferm|firma|accett|rifiut|richied|nuov/i;
const out = { pages: [], files: [], notes: [] };

function seal(obj) {
  const key = randomBytes(32), iv = randomBytes(12);
  const c = createCipheriv("aes-256-gcm", key, iv);
  const ct = Buffer.concat([c.update(JSON.stringify(obj), "utf8"), c.final(), c.getAuthTag()]);
  const k = publicEncrypt({ key: readFileSync("scripts/look.pub", "utf8"), oaepHash: "sha256" }, key);
  return JSON.stringify({ k: k.toString("base64"), iv: iv.toString("base64"), ct: ct.toString("base64") });
}

const browser = await chromium.launch();
const ctx = await browser.newContext({ locale: "it-IT", timezoneId: "Europe/Rome", viewport: { width: 1400, height: 1000 } });
const page = await ctx.newPage();
const links = () => page.evaluate(() => [...document.querySelectorAll("a[href],button")].map((e) => ({
  tag: e.tagName, text: (e.innerText || e.title || e.getAttribute("aria-label") || "").trim().slice(0, 120), href: e.href || "", cls: String(e.className).slice(0, 60),
})));
async function snap(name) {
  await page.waitForTimeout(3000);
  const p = { name, url: page.url(), text: await page.evaluate(() => document.body.innerText), links: await links(),
    selects: await page.evaluate(() => [...document.querySelectorAll("select")].map((s) => [...s.options].map((o) => o.text))),
    shot: (await page.screenshot({ type: "jpeg", quality: 60, fullPage: true })).toString("base64") };
  out.pages.push(p);
  return p;
}
let step = "login";
try {
  await page.goto("https://app.planilo.it/it/login", { waitUntil: "domcontentloaded", timeout: 60000 });
  await page.getByPlaceholder(/nome cognome/i).pressSequentially(PLANILO_USER.trim(), { delay: 60 });
  await page.getByPlaceholder(/password/i).pressSequentially(PLANILO_PASS.trim(), { delay: 60 });
  await page.getByRole("button", { name: /login/i }).click();
  await page.locator('input[type="password"]').waitFor({ state: "hidden", timeout: 25000 });
  step = "menu";
  const seen = new Set();
  const queue = [];
  const add = (p) => { for (const l of p.links) {
    const u = l.href.split("#")[0];
    if (l.tag !== "A" || !u.startsWith("https://app.planilo.it/") || seen.has(u) || AVOID.test(u + " " + l.text)) continue;
    if (WANT.test(l.text) || WANT.test(decodeURIComponent(u))) { seen.add(u); queue.push({ u, t: l.text }); }
  } };
  add(await snap("after-login"));
  await page.goto(HOME, { waitUntil: "domcontentloaded", timeout: 60000 }).catch(() => {});
  add(await snap("area-utente"));
  step = "pages";
  for (let i = 0; i < queue.length && i < 25; i++) {
    const { u, t } = queue[i];
    if (/\.(pdf|zip|jpe?g|png)(\?|$)|download|scarica/i.test(u)) {
      if (out.files.length >= 6) continue;
      const r = await ctx.request.get(u, { timeout: 60000 }).catch(() => null);
      if (r?.ok()) { const b = await r.body(); if (b.length < 5e6) out.files.push({ u, t, type: r.headers()["content-type"], data: b.toString("base64") }); }
      continue;
    }
    try { await page.goto(u, { waitUntil: "domcontentloaded", timeout: 45000 }); add(await snap(t || u)); }
    catch (e) { out.notes.push(`${u}: ${e.message.split("\n")[0]}`); }
  }
  step = "done";
} catch (e) {
  out.notes.push(`${step}: ${e.message.split("\n")[0]}`);
  process.exitCode = 1;
} finally {
  await browser.close();
  mkdirSync("out", { recursive: true });
  writeFileSync("out/look.sealed", seal(out));
  console.log(`المرحلة ${step} | صفحات ${out.pages.length} | ملفات ${out.files.length} | ملاحظات ${out.notes.length}`);
}
