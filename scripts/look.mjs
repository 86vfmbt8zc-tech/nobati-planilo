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
  step = "folder";
  await page.goto(HOME + "/gestione-risorse-umane/documenti", { waitUntil: "networkidle", timeout: 60000 });
  const rows = () => page.evaluate(() => [...document.querySelectorAll(".planilodlist-container tbody tr")].map((r) => ({
    text: r.innerText.trim().replace(/\s+/g, " "), links: [...r.querySelectorAll("a")].map((a) => ({ cls: a.className, href: a.getAttribute("href"), title: a.title, data: { ...a.dataset } })) })));
  const crumb = () => page.evaluate(() => document.querySelector(".planilodlist-container .breadcrumb")?.innerText.trim().replace(/\s+/g, " ") || "");
  out.tree = [];
  async function enter(re) {
    const before = await crumb();
    await page.locator("a.planilodlist-changefolder").filter({ hasText: re }).last().click();
    await page.waitForFunction((b) => { const c = document.querySelector(".planilodlist-container .breadcrumb")?.innerText.trim().replace(/\s+/g, " "); return c !== undefined && c !== b; }, before, { timeout: 20000 });
    await page.waitForTimeout(1500);
    const r = await rows();
    out.tree.push({ crumb: await crumb(), rows: r });
    return r;
  }
  out.net = [];
  page.on("console", (m) => out.net.push("console " + m.text().slice(0, 300)));
  page.on("pageerror", (e) => out.net.push("pageerror " + String(e).slice(0, 300)));
  page.on("response", async (r) => { if (["xhr", "fetch"].includes(r.request().resourceType())) out.net.push(`${r.request().method()} ${r.url()} ${r.status()} REQ ${(r.request().postData() || "").slice(0, 300)} RES ${(await r.text().catch(() => "")).slice(0, 4000)}`); });
  const srcs = await page.evaluate(() => [...document.scripts].map((x) => x.src || "inline:" + x.textContent));
  for (const u of srcs) {
    const code = u.startsWith("inline:") ? u : /planilo/.test(u) ? await (await ctx.request.get(u)).text().catch(() => "") : "";
    for (const m of code.matchAll(/planilodlist-(changefolder|downloadfolder|download|open|file)/g))
      out.net.push(`${u.slice(0, 120)} @${m.index}: ${code.slice(Math.max(0, m.index - 500), m.index + 1200)}`);
  }
  const a = page.locator("a.planilodlist-changefolder").filter({ hasText: /salari e tasse/i });
  out.net.push("events " + await a.last().evaluate((el) => { const j = window.jQuery; const f = (n) => j?._data?.(n, "events"); const o = {}; for (let n = el; n; n = n.parentElement || (n === document ? null : document)) { const e = f(n); if (e) o[(n.id || n.nodeName) + "." + (n.className || "")] = Object.entries(e).map(([k, v]) => k + ":" + v.map((x) => x.selector || "-").join(",")); if (n === document) break; } return JSON.stringify(o); }));
  await a.last().dblclick();
  await page.waitForTimeout(6000);
  await snap("after-dblclick");
  out.tree.push({ crumb: await crumb(), rows: await rows() });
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
