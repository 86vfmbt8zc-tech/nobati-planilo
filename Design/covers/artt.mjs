import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium-1243/chrome-linux64/chrome' })
const p = await b.newPage({ viewport: { width: 300, height: 44 }, deviceScaleFactor: 4 }); await p.goto('file:///home/claude/kznew/art-transit-train.html'); await p.waitForTimeout(300); await p.screenshot({ path: 'art-transit-train.png', omitBackground: true }); await b.close()
