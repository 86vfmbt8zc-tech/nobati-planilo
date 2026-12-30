import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium-1243/chrome-linux64/chrome' })
for (const n of process.argv.slice(2)) { const p = await b.newPage({ viewport: { width: 361, height: 228 }, deviceScaleFactor: 3 }); await p.goto(`file:///home/claude/kznew/art-${n}.html`); await p.waitForTimeout(400); await p.screenshot({ path: `art-${n}.png` }); await p.close() }
await b.close()
