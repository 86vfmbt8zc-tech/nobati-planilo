import { chromium } from '/home/claude/kz3d/node_modules/playwright/index.mjs'; import { createServer } from 'http'; import { readFileSync, writeFileSync } from 'fs'
const srv = createServer((q, r) => { try { r.end(readFileSync('.' + decodeURI(q.url.split('?')[0]))) } catch { r.statusCode = 404; r.end() } }).listen(8912)
const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
const p = await b.newPage({ viewport: { width: 1300, height: 900 } }); p.on('console', m => !m.text().includes('ReadPixels') && console.log(m.text())); p.on('pageerror', e => console.log('ERR', e.message))
await p.goto('http://127.0.0.1:8912/holo.html'); await p.waitForFunction('window.ready')
const T = [[-.55, 0], [-.32, .1], [-.12, .02], [.08, -.05], [.3, .08], [.52, .12]]
for (const k of [0, 1]) { await p.evaluate(([k, T]) => sheet(k, T, 3, 620), [k, T]); const d = await p.evaluate(() => document.getElementById('c').toDataURL('image/jpeg', .9)); writeFileSync(`p${k}.jpg`, Buffer.from(d.split(',')[1], 'base64')) }
if (process.argv[2] === 'film') { const n = 150; for (let i = 0; i < n; i++) { const t = i / n * 2 * Math.PI, x = [.5 * Math.sin(t), .16 * Math.sin(2 * t)]
    for (const k of [0, 1]) { await p.evaluate(([k, T]) => sheet(k, T, 1, 1000), [k, [x]]); const d = await p.evaluate(() => document.getElementById('c').toDataURL('image/jpeg', .92)); writeFileSync(`frames/${k}_${String(i).padStart(3, '0')}.jpg`, Buffer.from(d.split(',')[1], 'base64')) } } }
const f = await p.evaluate(() => FOIL.toDataURL('image/png')); writeFileSync('foil.png', Buffer.from(f.split(',')[1], 'base64'))
await b.close(); srv.close()
