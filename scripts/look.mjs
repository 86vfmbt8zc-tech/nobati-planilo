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
  await page.goto(HOME + "/gestione-risorse-umane/documenti", { waitUntil: "domcontentloaded", timeout: 60000 });
  await page.waitForTimeout(3000);
  await page.getByText(/^\s*salari e tasse\s*$/i).first().click();
  await snap("salari");
  out.html = await page.evaluate(() => document.querySelector("main, .content, #content, .page-content")?.outerHTML?.slice(0, 200000) || document.body.outerHTML.slice(0, 200000));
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
