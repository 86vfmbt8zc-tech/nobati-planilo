import { chromium } from '/home/claude/kzcov/node_modules/playwright/index.mjs'; import { spawn } from 'child_process'; import { createServer } from 'http'; import { readFileSync } from 'fs'
const srv=createServer((q,r)=>{try{r.end(readFileSync('.'+q.url))}catch{r.statusCode=404;r.end()}}).listen(8931)
const b=await chromium.launch({executablePath:'/opt/pw-browsers/chromium-1243/chrome-linux64/chrome'}),p=await b.newPage();p.on('pageerror',e=>console.log('ERR',e.message));await p.goto('http://127.0.0.1:8931/film.html');await p.evaluate(()=>ready)
const f=spawn('ffmpeg',['-v','error','-y','-f','image2pipe','-framerate','60','-c:v','mjpeg','-i','-','-c:v','libx264','-pix_fmt','yuv420p','-crf','17','-movflags','+faststart',process.argv[2]]);f.stderr.on('data',d=>console.log(''+d))
for(let i=0;i<60*11.2;i++){const d=await p.evaluate(t=>{frame(t);return document.getElementById('c').toDataURL('image/jpeg',.93)},i/60);f.stdin.write(Buffer.from(d.split(',')[1],'base64'))}
f.stdin.end();await new Promise(r=>f.on('close',r));await b.close();srv.close()
