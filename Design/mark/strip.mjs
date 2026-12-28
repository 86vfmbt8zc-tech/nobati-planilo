import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'; import { writeFileSync } from 'fs'
const b=await chromium.launch({executablePath:'/opt/pw-browsers/chromium-1243/chrome-linux64/chrome'}),p=await b.newPage();p.on('pageerror',e=>console.log('ERR',e.message));await p.goto('file:///home/claude/kzmark/strip.html');await p.waitForFunction('SEAL.complete')
const T=(a,s)=>Array.from({length:12},(_,i)=>a+i*s)
await p.evaluate(([r,t])=>strip(r,150,t),[[['shut','look',0],['shut','look',0],['look','ok',0],['ok','go',0],['look','no',0],['look','shut',0],['shut','look',1],['look','ok',1]],[T(0,.075),T(.9,.21),T(0,.07),T(0,.03),T(0,.065),T(0,.08),T(.1,.12),T(0,.075)]])
const d=await p.evaluate(()=>document.getElementById('c').toDataURL()).catch(()=>null);if(!d){await p.locator('#c').screenshot({path:'/tmp/strip.png'});await b.close();process.exit()}writeFileSync('/tmp/strip.png',Buffer.from(d.split(',')[1],'base64'));await b.close()
