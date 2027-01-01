import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium-1243/chrome-linux64/chrome', args:['--allow-file-access-from-files'] })
const p = await b.newPage({ viewport: { width: 1500, height: 640 }, deviceScaleFactor: 1.3 }); p.on('pageerror',e=>console.log(e.message)); await p.goto('file:///home/claude/kzgate/gate.html'); await p.waitForTimeout(700); await p.screenshot({ path: '/tmp/gate.png' }); await b.close()
