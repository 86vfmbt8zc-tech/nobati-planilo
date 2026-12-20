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
const net = [];
page.on("response", (r) => {
  const req = r.request();
  if (["POST", "PUT"].includes(req.method())) {
    net.push(`${req.method()} ${new URL(r.url()).pathname} ${r.status()}`);
  }
});

try {
  await page.goto(LOGIN, { waitUntil: "networkidle", timeout: 60000 });
  await page.getByPlaceholder(/nome cognome/i).fill(PLANILO_USER.trim());
  await page.getByPlaceholder(/password/i).fill(PLANILO_PASS.trim());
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
    await alertWebhook("login-failed: " + hint.slice(0, 80) + " | net: " + net.slice(0, 6).join(", ") + " | url: " + new URL(page.url()).pathname);
    process.exit(3);
  }
  console.log("الدخول نجح");

  await page.goto(SHIFTS, { waitUntil: "networkidle", timeout: 60000 });
  await page.waitForTimeout(3000);
  if (await pwBox.isVisible().catch(() => false)) {
    await alertWebhook("session-lost");
    process.exit(5);
  }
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
