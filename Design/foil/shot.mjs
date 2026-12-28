// معاينة اللمعة في المتصفح: node shot.mjs still TN,IT look.jpg أو node shot.mjs film TN,IT مجلد 300
import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'; import { createServer } from 'http'; import { readFileSync, writeFileSync } from 'fs'
const T={js:'text/javascript',html:'text/html'}
const srv=createServer((q,r)=>{try{const f='../..'+decodeURI(q.url.split('?')[0]);r.setHeader('content-type',T[f.split('.').pop()]||'application/octet-stream');r.end(readFileSync(f))}catch{r.statusCode=404;r.end()}}).listen(8913)
const N=Object.fromEntries(JSON.parse(readFileSync('../../Resources/nations.json')).map(n=>[n.id,{map:n.id,name:n.short,shapes:n.shapes,one:n.tones[0],two:n.tones[1],asp:n.id==='TN'?1.42:1.586,paper:'#e8e9ea'}]))
const b=await chromium.launch({executablePath:'/opt/pw-browsers/chromium-1243/chrome-linux64/chrome',args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']})
const p=await b.newPage({viewport:{width:1300,height:900}});p.on('console',m=>!m.text().includes('ReadPixels')&&console.log(m.text()));p.on('pageerror',e=>console.log('ERR',e.message))
await p.goto('http://127.0.0.1:8913/Design/foil/look.html');await p.waitForFunction('window.ready')
const [mode,ids,...rest]=process.argv.slice(2), ns=ids.split(',').map(i=>N[i]);await p.evaluate(ns=>start(ns),ns)
const grab=async f=>{const d=await p.evaluate(()=>document.getElementById('c').toDataURL('image/jpeg',.92));writeFileSync(f,Buffer.from(d.split(',')[1],'base64'))}
if(mode==='still'){const tilts=[.02,.22,.42,.62];await p.evaluate(([c,k,w])=>draw(c,k,w),[ns.flatMap((_,k)=>tilts.map(a=>[k,[a,0],0])),2,1000]);await grab(rest[0]);const a=await p.evaluate(()=>ATLAS.toDataURL());writeFileSync(rest[0]+'.atlas.png',Buffer.from(a.split(',')[1],'base64'))}
if(mode==='film'){const n=+rest[1],fps=30;for(let i=0;i<n;i++){const s=i/fps,x=.30*Math.sin(s*1.1)+.05,y=.10*Math.sin(s*.8);await p.evaluate(([c,k,w])=>draw(c,k,w),[ns.map((_,k)=>[k,[x,y],s*.035]),1,1080]);await grab(`${rest[0]}/${String(i).padStart(4,'0')}.jpg`)}}
await b.close();srv.close()
