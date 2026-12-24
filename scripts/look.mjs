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
  let list = await enter(/salari e tasse/i);
  // ندخلو في مجلد آخر عام لو فمّا مجلدات أعوام
  for (let depth = 0; depth < 3; depth++) {
    const years = list.filter((r) => /changefolder/.test(JSON.stringify(r.links)) && /20\d\d/.test(r.text)).map((r) => r.text).sort();
    if (!years.length) break;
    list = await enter(new RegExp(years.at(-1).replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
  }
  await snap("files");
  out.html = await page.evaluate(() => document.querySelector("#docf-container").outerHTML.slice(0, 200000));
  step = "files";
  const idx = list.map((r, i) => i).filter((i) => !/changefolder/.test(JSON.stringify(list[i].links)));
  const pick = [...new Set([...idx.slice(0, 2), ...idx.slice(-3)])];
  for (const i of pick) {
    try {
      const tr = page.locator(".planilodlist-container tbody tr").nth(i);
      const dl = tr.locator("a[class*=download], a[title*=carica]");
      const target = (await dl.count()) ? dl.first() : tr.locator("a").first();
      const [d] = await Promise.all([page.waitForEvent("download", { timeout: 20000 }), target.click()]);
      const b = readFileSync(await d.path());
      out.files.push({ t: list[i].text, name: d.suggestedFilename(), data: b.toString("base64") });
    } catch (e) { out.notes.push(`file ${i}: ${e.message.split("\n")[0]}`); }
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
