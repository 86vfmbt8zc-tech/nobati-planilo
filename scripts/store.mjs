// تشفير ملفات البيانات، الاحتفاظ بالأيام اللي فاتت، ومتى نبعثو لـ Zapier.
import { createCipheriv, createDecipheriv, createHash, randomBytes } from "node:crypto";

const DAY_MS = 86400000;
export const KEEP_BACK = 100;   // أيام نحتفظو بيهم للوراء (ملخص الشهر)
export const KEEP_AHEAD = 50;

const keyOf = (pass) => createHash("sha256").update(pass.trim()).digest();

// base64( iv[12] ++ ciphertext ++ tag[16] ) = نفس شكل AES.GCM.SealedBox(combined:) في التطبيق
export function encrypt(obj, pass) {
  const iv = randomBytes(12);
  const c = createCipheriv("aes-256-gcm", keyOf(pass), iv);
  const ct = Buffer.concat([c.update(JSON.stringify(obj), "utf8"), c.final()]);
  return Buffer.concat([iv, ct, c.getAuthTag()]).toString("base64");
}
export function decrypt(b64, pass) {
  const raw = Buffer.from(b64, "base64");
  const d = createDecipheriv("aes-256-gcm", keyOf(pass), raw.subarray(0, 12));
  d.setAuthTag(raw.subarray(raw.length - 16));
  return JSON.parse(Buffer.concat([d.update(raw.subarray(12, raw.length - 16)), d.final()]).toString("utf8"));
}

export const romeDay = (t) => new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Rome" }).format(new Date(t));

// الأيام الجديدة تغلب، والأيام اللي قبل أول يوم مقروء تبقى من النسخة القديمة
export function mergeDays(oldDays, freshDays, now = Date.now()) {
  if (!freshDays.length) return oldDays;
  const first = freshDays.map((d) => d.date).sort()[0];
  return [...oldDays.filter((d) => d.date < first), ...freshDays]
    .filter((d) => {
      const diff = (new Date(d.date) - now) / DAY_MS;
      return diff > -KEEP_BACK && diff < KEEP_AHEAD;
    })
    .sort((a, b) => a.date.localeCompare(b.date));
}

// Zapier: مرة في اليوم، وزيد كل مرة تتبدّل فيها نوبة (باش ما نحرقوش عدد المهام)
export function shouldPost(old, freshDays, now = Date.now()) {
  if (!old?.posted || romeDay(old.posted) !== romeDay(now)) return true;
  const sig = (d) => JSON.stringify([d.off, d.times]);
  const before = new Map(old.days.map((d) => [d.date, sig(d)]));
  return freshDays.some((d) => before.get(d.date) !== sig(d));
}

// كلمة السر غلط؟ التشغيل المجدول يستنّى 8 ساعات قبل ما يعاود، باش Planilo ما يسكّرش الحساب
export function shouldWait(status, event, now = Date.now()) {
  return event === "schedule" && status?.ok === false && status.reason === "login"
    && now - new Date(status.at) < 8 * 3600000;
}
