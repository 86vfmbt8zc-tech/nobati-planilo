import test from "node:test";
import assert from "node:assert/strict";
import { decrypt, encrypt, mergeDays, shouldPost, shouldWait } from "./store.mjs";

const NOW = Date.parse("2026-12-24T12:00:00Z");
const day = (date, ...times) => ({ date, off: !times.length, times });

test("encrypt: round trip, trimmed key, wrong key rejected", () => {
  const o = { days: [day("2026-12-24", ["06:00", "12:30"])] };
  assert.deepEqual(decrypt(encrypt(o, " k1\n"), "k1"), o);
  assert.throws(() => decrypt(encrypt(o, "k1"), "k2"));
  assert.notEqual(encrypt(o, "k1"), encrypt(o, "k1"));
});
test("merge: past kept, fresh wins, dropped future day disappears, window respected", () => {
  const old = [day("2026-08-01"), day("2026-12-18", ["06:00", "12:30"]), day("2026-12-21", ["06:00", "12:30"]), day("2026-12-30", ["06:00", "12:30"])];
  const fresh = [day("2026-12-22"), day("2026-12-21", ["07:00", "12:30"]), day("2027-06-01")];
  assert.deepEqual(mergeDays(old, fresh, NOW).map((d) => [d.date, d.times[0]?.[0]]),
    [["2026-12-18", "06:00"], ["2026-12-21", "07:00"], ["2026-12-22", undefined]]);
  assert.equal(mergeDays(old, [], NOW), old);
});
test("post: first of the Rome day, on change, after a failure; otherwise quiet", () => {
  const days = [day("2026-12-24", ["18:00", "20:45"])];
  const old = { posted: "2026-12-24T04:00:00Z", days };
  assert.equal(shouldPost(old, days, NOW), false);
  assert.equal(shouldPost(old, [day("2026-12-24", ["18:45", "20:45"])], NOW), true);
  assert.equal(shouldPost({ ...old, posted: null }, days, NOW), true);
  assert.equal(shouldPost(null, days, NOW), true);
  assert.equal(shouldPost({ ...old, posted: "2026-12-23T22:30:00Z" }, days, NOW), true);
  assert.equal(shouldPost({ ...old, posted: "2026-12-23T23:30:00Z" }, days, NOW), false);
});
test("wait: only scheduled runs, only a recent rejected password", () => {
  const st = { ok: false, reason: "login", at: "2026-12-24T10:00:00Z" };
  assert.equal(shouldWait(st, "schedule", NOW), true);
  assert.equal(shouldWait(st, "workflow_dispatch", NOW), false);
  assert.equal(shouldWait({ ...st, at: "2026-12-24T03:00:00Z" }, "schedule", NOW), false);
  assert.equal(shouldWait({ ...st, reason: "error" }, "schedule", NOW), false);
  assert.equal(shouldWait(null, "schedule", NOW), false);
});
