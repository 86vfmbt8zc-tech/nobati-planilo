import test from "node:test";
import assert from "node:assert/strict";
import { parsePayslip } from "./payslip.mjs";

// كشف مصنوع باليد بأرقام مخترعة، بنفس تركيب الكشف الحقيقي
const slip = (o = {}) => `
GG.   ORD.  STRAOR.  ALTRE     ORE LAVORATE   GG. LAVORATI   ORE LAVORABILI
D 1 6,67        FL1,00F              21,00          4,00           173,42          26             26,00
  2 6,00        FG,67          I  1.0001 Retribuzione ordinaria        26,00               1.000,00
  3                            I  1.0525 Lavoro festivo      20,00%     6,67   10,00000        66,70
  4 6,33        FG,34          I  1.0630 Magg.lav. domenicale 10,00%    7,67   0,80000          6,14
D25
S 5             FL1,00
     IMPONIBILE FISCALE    IRPEF LORDA
     PERMESSI / EX-FESTIVITA'      BANCA ORE      FLESSIBILITA'
     RESID. PREC.  MATURATI
         10,00     5,00  3,00  12,00      8,00  ${o.used ?? "20,50"} 12,50-     0,10
     FERIE    R.O.L.
         1,00  4,00  6,00  1,00-  6,00    2,00   3,00   1,00    4,00     100   30 Novembre   2026     1.234,56`;

test("reads the numbers, trailing minus included", () => {
  const s = parsePayslip(slip());
  assert.equal(s.month, "2026-11");
  assert.equal(s.net, 1234.56);
  assert.equal(s.hours, 21);
  assert.equal(s.balance, -12.5);
  assert.deepEqual(s.leave, { ferie: -1, permessi: 12, rol: 4 });
  assert.deepEqual(s.holiday, { hours: 6.67, rate: 10, amount: 66.7 });
  assert.deepEqual(s.sunday, { hours: 7.67, rate: 0.8, amount: 6.14 });
  assert.deepEqual(s.daily, [7.67, 6, 0, 6.33, 1]);
});
test("a balance that does not add up is dropped, not guessed", () => {
  assert.equal(parsePayslip(slip({ used: "21,50" })).balance, null);
});
test("anything that is not a payslip gives null", () => assert.equal(parsePayslip("Contratto collettivo"), null));
