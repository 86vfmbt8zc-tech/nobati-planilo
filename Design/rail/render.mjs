import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'; import { readFileSync, mkdirSync } from 'fs'
const L = JSON.parse(readFileSync('svg/list.json')); mkdirSync('png', { recursive: true })
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium-1243/chrome-linux64/chrome' })
for (const [k, [w, h]] of Object.entries(L)) { const c = await b.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: 1200 / 361 }), p = await c.newPage(); await p.goto(`file://${process.cwd()}/svg/${k}.html`); await p.screenshot({ path: `png/${k}.png`, omitBackground: true }); await c.close() }
await b.close()
