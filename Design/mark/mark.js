// نموذج علامة الوجه: نفس الحساب المكتوب في OpenMark.swift
const clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)), lerp=(a,b,t)=>a+(b-a)*t
const inout=t=>{t=clamp(t);return t<.5?4*t*t*t:1-Math.pow(-2*t+2,3)/2}, out=t=>1-Math.pow(1-clamp(t),3)
const spring=t=>{t=clamp(t);return 1-Math.exp(-7*t)*Math.cos(9.5*t)*(1-t*t*t)}
// كل حالة: هدف كل قيمة. وكل انتقال: متى تبدأ وكم تدوم وبأي منحنى
const goal={shut:{m:0,lock:1,eyes:0,nose:0,mouth:0,check:0,x1:0,x2:0,green:0,red:0,gone:0},look:{m:1,lock:0,eyes:1,nose:1,mouth:1,check:0,x1:0,x2:0,green:0,red:0,gone:0},ok:{m:0,lock:0,eyes:0,nose:0,mouth:0,check:1,x1:0,x2:0,green:1,red:0,gone:0},no:{m:0,lock:0,eyes:0,nose:0,mouth:0,check:0,x1:1,x2:1,green:0,red:1,gone:0},go:{m:0,lock:0,eyes:0,nose:0,mouth:0,check:1,x1:0,x2:0,green:1,red:0,gone:1}}
const beats={shut:{m:[.08,.34,inout],lock:[.22,.50,spring],eyes:[0,.12,out],nose:[0,.12,out],mouth:[0,.12,out],check:[0,.12,out],x1:[0,.12,out],x2:[0,.12,out],green:[0,.2,out],red:[0,.2,out],gone:[0,.2,out]},
 look:{lock:[0,.16,inout],m:[.06,.46,inout],eyes:[.26,.36,spring],nose:[.36,.26,inout],mouth:[.46,.34,inout],check:[0,.12,out],x1:[0,.12,out],x2:[0,.12,out],green:[0,.2,out],red:[0,.2,out],gone:[0,.2,out]},
 ok:{eyes:[0,.13,inout],nose:[0,.11,inout],mouth:[0,.13,inout],m:[.03,.27,inout],green:[.06,.20,out],check:[.22,.26,inout],lock:[0,.1,out],x1:[0,.1,out],x2:[0,.1,out],red:[0,.1,out],gone:[0,.1,out]},
 no:{eyes:[0,.12,inout],nose:[0,.10,inout],mouth:[0,.12,inout],m:[.03,.25,inout],red:[.02,.16,out],x1:[.20,.15,inout],x2:[.32,.15,inout],lock:[0,.1,out],check:[0,.1,out],green:[0,.1,out],gone:[0,.1,out]},
 go:Object.fromEntries(Object.keys(goal.go).map(k=>[k,[0,.18,inout]]))}
function value(from,to,t){const o={};for(const k in goal[to]){const [d,l,c]=beats[to][k];o[k]=t<=d?from[k]:lerp(from[k],goal[to][k],c((t-d)/l))}return o}
function star(g,r,q=.765){g.beginPath();for(let i=0;i<16;i++){const a=-Math.PI/2+i*Math.PI/8,k=i%2?r*q:r;g[i?'lineTo':'moveTo'](Math.cos(a)*k,Math.sin(a)*k)}g.closePath()}
function trim(g,pts,p){let L=0;const s=[];for(let i=1;i<pts.length;i++){const l=Math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1]);s.push(l);L+=l}let n=L*clamp(p);if(n<=0)return;g.beginPath();g.moveTo(...pts[0]);for(let i=1;i<pts.length&&n>0;i++){const k=Math.min(1,n/s[i-1]);g.lineTo(lerp(pts[i-1][0],pts[i][0],k),lerp(pts[i-1][1],pts[i][1],k));n-=s[i-1]}g.stroke()}
const mix=(a,b,t)=>a.map((x,i)=>lerp(x,b[i],t)), css=(c,a=1)=>`rgba(${c.map(Math.round)},${a})`
function draw(g,v,to,t,dark){ // المركز صفر، ونصف الضلع خمسون
 const base=dark?[227,201,138]:[125,13,22], gold=dark?[255,236,190]:[196,150,66]; let ink=mix(mix(base,[40,167,80],v.green),[226,44,44],v.red)
 g.save(); g.lineCap='round'; g.lineJoin='round'
 if(to==='no'){const s=t-.16;if(s>0&&s<.55)g.translate(9*Math.exp(-5.2*s)*Math.sin(s*34),0)}
 const press=to==='ok'?.10*Math.exp(-Math.pow((t-.40)/.09,2)):0, big=(1+press)*(1-.35*v.gone); g.scale(big,big); g.globalAlpha=1-v.gone
 // دعوة إلى اللمس وهي مقفلة: دائرة تتسع وتذوب
 if(to==='shut'&&t>.9){const w=((t-.9)%2.6)/1.3;if(w<1){g.strokeStyle=css(ink,.45*(1-w));g.lineWidth=3.2*(1-w)+.4;g.beginPath();g.arc(0,0,36+20*out(w),0,7);g.stroke()}}
 if(to==='no'&&t>1.4){const w=((t-1.4)%2.6)/1.3;if(w<1){g.strokeStyle=css(ink,.45*(1-w));g.lineWidth=3.2*(1-w)+.4;g.beginPath();g.arc(0,0,36+20*out(w),0,7);g.stroke()}}
 // النجاح: نجمة الشعار تنفتح من الحلقة، ومعها ثمانية أشعة
 if(to==='ok'||to==='go'){const p=(t-.34)/.62;if(p>0&&p<1&&to==='ok'){const e=out(p);g.save();g.rotate(.39*e);g.strokeStyle=css(gold,(1-p)*.95);g.lineWidth=3.4*(1-p)+.6;star(g,38+26*e);g.stroke();g.restore();g.strokeStyle=css(ink,1-p);g.lineWidth=4*(1-p)+.5;for(let i=0;i<8;i++){const a=i*Math.PI/4+Math.PI/8,r0=42+20*e,r1=r0+11*Math.sin(Math.PI*Math.min(1,p*1.15));g.beginPath();g.moveTo(Math.cos(a)*r0,Math.sin(a)*r0);g.lineTo(Math.cos(a)*r1,Math.sin(a)*r1);g.stroke()}}}
 // الإطار: حلقة تنفتح أربع زوايا، وتدور ربع دورة وهي تتبدّل
 const m=v.m, s=lerp(36,35,m), rc=lerp(36,13,m), e=8*m
 g.fillStyle=css(ink,.11*(1-m));g.beginPath();g.arc(0,0,36,0,7);g.fill()
 g.strokeStyle=css(gold,.9*Math.pow(1-m,3));g.lineWidth=1.3;g.beginPath();g.arc(0,0,30.5,0,7);g.stroke()
 g.save();g.rotate((to==='look'?-1:1)*Math.PI/2*(1-m));g.strokeStyle=css(ink);g.lineWidth=lerp(4.4,5.4,m)
 for(let i=0;i<4;i++){g.save();g.rotate(i*Math.PI/2);const c=s-rc;g.beginPath();g.moveTo(-c+e,-s);g.lineTo(-c,-s);g.arc(-c,-c,rc,-Math.PI/2,-Math.PI,true);g.lineTo(-s,-c+e);g.stroke();g.restore()}
 g.restore()
 // القفل
 if(v.lock>.01){g.save();g.globalAlpha*=clamp(v.lock*1.4);const k=.55+.45*v.lock;g.scale(k,k);g.fillStyle=css(ink);g.beginPath();g.roundRect(-13,-3,26,20,5);g.fill();g.strokeStyle=css(ink);g.lineWidth=4.4;const up=(1-clamp(v.lock))*7;g.beginPath();g.moveTo(-8,-3-up*.2);g.lineTo(-8,-8-up);g.arc(0,-8-up,8,Math.PI,0);g.lineTo(8,-3-up);g.stroke();g.fillStyle=dark?'#000':'#fff';g.beginPath();g.arc(0,5,2.7,0,7);g.fill();g.beginPath();g.moveTo(-1.3,5);g.lineTo(1.3,5);g.lineTo(2.3,11.5);g.lineTo(-2.3,11.5);g.fill();g.restore()}
 // الوجه: ينظر يمينًا ويسارًا ويرمش، وخط ضوء يمر عليه
 const live=to==='look'?Math.max(0,t-.80):0, turn=.42*Math.sin(live*2.4)*Math.min(1,live*2), nod=1.6*Math.sin(live*1.7)
 const X=(x,z)=>x*Math.cos(turn)+z*Math.sin(turn), face=Math.max(v.eyes,v.nose,v.mouth)
 if(face>.01){const c=live%2.6, blink=1-.88*Math.exp(-Math.pow((c-1.25)/.055,2)), shrink=to==='look'?1:.7+.3*v.eyes
  g.save();g.scale(shrink,shrink);g.translate(0,nod);g.strokeStyle=css(ink);g.lineWidth=5.2
  if(v.eyes>.01){g.globalAlpha*=clamp(v.eyes*1.5);for(const x of [-12,12]){const h=4.2*v.eyes*blink;g.beginPath();g.moveTo(X(x,5),-10-h);g.lineTo(X(x,5),-10+h);g.stroke()}g.globalAlpha=1-v.gone}
  if(v.nose>.01){const N=[];for(let i=0;i<=16;i++){const q=i/16;N.push(q<.62?[X(1.6,9),lerp(-12,1.5,q/.62)]:[X(1.6-5*((q-.62)/.38),9),1.5+2.4*Math.sin((q-.62)/.38*Math.PI/2)])}g.globalAlpha*=clamp(v.nose*2);trim(g,N,v.nose);g.globalAlpha=1-v.gone}
  if(v.mouth>.01){const M=[];for(let i=0;i<=20;i++){const q=i/20*2-1;M.push([X(13*q,6),11+7.5*(1-q*q)])}g.globalAlpha*=clamp(v.mouth*2);const h=M.length/2|0;trim(g,M.slice(h),v.mouth);trim(g,M.slice(0,h+1).reverse(),v.mouth)}
  g.restore()
  if(to==='look'&&live>0){const a=Math.min(1,live*3)*(1-v.gone),y=30*Math.cos(live*3.1-Math.PI),dir=Math.sign(Math.sin(live*3.1-Math.PI))||1;g.save();g.beginPath();g.roundRect(-32,-32,64,64,12);g.clip();const G=g.createLinearGradient(0,y,0,y+dir*22);G.addColorStop(0,css(gold,.50*a));G.addColorStop(1,css(gold,0));g.fillStyle=G;g.fillRect(-32,Math.min(y,y+dir*22),64,22);g.fillStyle=css(gold,.95*a);g.fillRect(-32,y-.9,64,1.8);g.restore()}}
 g.strokeStyle=css(ink);g.lineWidth=6
 if(v.check>.01)trim(g,[[-14.5,1.5],[-4.5,11.5],[15.5,-10.5]],v.check)
 if(v.x1>.01)trim(g,[[-10.5,-10.5],[10.5,10.5]],v.x1); if(v.x2>.01)trim(g,[[10.5,-10.5],[-10.5,10.5]],v.x2)
 g.restore()}
