import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'
import fs from 'fs'
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium-1243/chrome-linux64/chrome' })
for (const [n, w, h] of JSON.parse(fs.readFileSync('jobs.json'))) { const s = n == 'leather' || n == 'paper' ? 2 : 3, p = await b.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: s }); await p.goto(`file:///home/claude/kzcards/b-${n}.html`); await p.waitForTimeout(200); await p.screenshot({ path: `b-${n}.png`, omitBackground: true }); await p.close() }
await b.close()
