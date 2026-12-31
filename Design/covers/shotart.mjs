import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'
import fs from 'fs'
const L = JSON.parse(fs.readFileSync('air/list.json'))
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium-1243/chrome-linux64/chrome' })
for (const [n, w, h] of L) { const p = await b.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 3 }); await p.goto(`file:///home/claude/kznew/air/${n}.html`); await p.waitForTimeout(250); await p.screenshot({ path: `air/${n}.png`, omitBackground: true }); await p.close() }
await b.close()
