// بوت نوباتي: يدخل Planilo، يقرا صفحة النوبات، ويبعثها لـ Zapier.
// الأسرار (تتحط في GitHub Secrets من أمين بيده): PLANILO_USER، PLANILO_PASS، NOBATI_WEBHOOK
// ما نطبعوش في اللوغ أي محتوى من النوبات أو الباسورد.
import { chromium } from "playwright";

const { PLANILO_USER, PLANILO_PASS, NOBATI_WEBHOOK } = process.env;
for (const [k, v] of Object.entries({ PLANILO_USER, PLANILO_PASS, NOBATI_WEBHOOK })) {
  if (!v) { console.error(`ناقص السر: ${k}`); process.exit(2); }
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

const browser = await chromium.launch();
const ctx = await browser.newContext({
  locale: "it-IT",
  timezoneId: "Europe/Rome",
  viewport: { width: 1400, height: 900 },
});
const page = await ctx.newPage();

try {
  await page.goto(LOGIN, { waitUntil: "networkidle", timeout: 60000 });
  await page.getByPlaceholder(/nome cognome/i).fill(PLANILO_USER);
  await page.getByPlaceholder(/password/i).fill(PLANILO_PASS);
  await page.getByRole("button", { name: /login/i }).click();

  // نستنّاو يخرج من صفحة اللوغين
  await page.waitForURL((u) => !u.pathname.endsWith("/login"), { timeout: 30000 })
    .catch(() => {});
  if (page.url().includes("/login")) {
    console.error("فشل الدخول (باسورد غالط أو الموقع صدّ البوت)");
    await alertWebhook("login-failed");
    process.exit(3);
  }
  console.log("الدخول نجح");

  await page.goto(SHIFTS, { waitUntil: "networkidle", timeout: 60000 });
  await page.waitForTimeout(3000);
  const text = await page.evaluate(() => document.body.innerText);
  console.log(`طول النص: ${text.length}`);

  const res = await fetch(NOBATI_WEBHOOK, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ text: `SHIFTS|${new Date().toISOString()}\n${text}` }),
  });
  console.log(`Zapier: ${res.status}`);
  if (!res.ok) process.exit(4);
} catch (e) {
  console.error("خطأ:", e.message.split("\n")[0]);
  await alertWebhook("error");
  process.exit(1);
} finally {
  await browser.close();
}
