// رسم أولي للإصبع. الوحدات كما في التطبيق: مربع ضلعه ١٠٠
const E3=t=>{t=Math.min(1,Math.max(0,t));return t<.5?4*t*t*t:1-Math.pow(-2*t+2,3)/2}, OUT=t=>1-Math.pow(1-Math.min(1,Math.max(0,t)),3), SP=(t,a,b)=>(t-a)/(b-a), CL=t=>Math.min(1,Math.max(0,t));
const SPR=t=>{t=CL(t);return 1-Math.exp(-6.2*t)*Math.cos(8.4*t)*(1-t*t*t)};
const L=2.7;
function beat(T){const t=T%L;
  return {p:E3(SP(t,.52,1.22))-SPR(SP(t,1.62,2.42)), come:OUT(SP(t,.04,.46)), k:OUT(SP(t,.36,.54))-E3(SP(t,1.20,1.42)), a:OUT(SP(t,.04,.36))-E3(SP(t,1.24,1.56)), r:SP(t,.46,1.04), off:E3(SP(t,1.20,1.60)), g:SP(t,.70,1.40)}}
function rr(c,x,y,w,h,r){c.beginPath();c.roundRect(x,y,w,h,r)}
function handPath(){const p=new Path2D();p.moveTo(-6.5,6.5);p.arc(0,6.5,6.5,Math.PI,0,false);p.lineTo(6.5,26);
  p.bezierCurveTo(8,22.5,17,22.5,18,28);p.bezierCurveTo(20,25,28,26,28.5,31.5);p.bezierCurveTo(31,29.5,37.5,31,37.5,36.5);p.bezierCurveTo(38,48,36,56,31.6,63);p.lineTo(31.2,96);p.lineTo(3,96);p.lineTo(2.8,64);
  p.bezierCurveTo(-3,57,-10,50,-15.5,42);p.bezierCurveTo(-19,36.5,-12.5,31.5,-6.5,37.5);p.closePath();return p}
const DARK={skin:'rgb(241,220,174)',line:'rgb(140,107,46)',nail:'rgb(255,246,223)',ink:'#e3c98a',ground:'#000'},LIGHT={skin:'rgb(125,13,22)',line:'#fff',nail:'rgb(250,222,212)',ink:'#7d0d16',ground:'#fff'};
// اليد كما كانت في أول نسخة: نفس الخطوط والألوان. الجديد ظل خفيف تحتها، ومعصم أطول يذوب
function hand(c,P,S){const p=handPath();c.save();c.shadowColor='rgba(0,0,0,.45)';c.shadowBlur=6*S;c.shadowOffsetY=2*S;c.fillStyle=P.skin;c.fill(p);c.restore();
  c.fillStyle=P.skin;c.fill(p);c.strokeStyle=P.line;c.lineWidth=1.8;c.lineCap=c.lineJoin='round';c.stroke(p);
  for(const [x,a,z] of [[6.5,26,36],[18,28.5,37],[28.5,32,39]]){c.beginPath();c.moveTo(x,a);c.lineTo(x,z);c.stroke()}
  c.beginPath();c.roundRect(-3.4,2.6,6.8,8,3.2);c.fillStyle=P.nail;c.fill()}
function card(c,P,y,s,gl){c.save();c.translate(50,y+16.5);c.scale(s,s);c.translate(-50,-16.5);
  const r=()=>rr(c,24,0,52,33,5.4);
  r();c.fillStyle=P.ground;c.fill();let g=c.createLinearGradient(24,0,60,36);c.globalAlpha=.30;c.fillStyle=P.ink;c.fill();c.globalAlpha=1;
  c.save();r();c.clip();const x=-10+130*gl;if(gl>0&&gl<1){let h=c.createLinearGradient(x-16,0,x+16,12);h.addColorStop(0,'rgba(255,245,215,0)');h.addColorStop(.5,`rgba(255,245,215,${.5*Math.sin(Math.PI*gl)})`);h.addColorStop(1,'rgba(255,245,215,0)');c.fillStyle=h;c.fillRect(24,0,52,33)}c.restore();
  c.fillStyle=P.ink;c.globalAlpha=.85;rr(c,59,6,11,13,2.5);c.fill();c.globalAlpha=.6;rr(c,30,8,21.8,2.6,1.3);c.fill();rr(c,30,15,15.6,2.6,1.3);c.fill();c.globalAlpha=1;
  r();c.strokeStyle=P.ink;c.lineWidth=1.9;c.stroke();c.restore()}
// layers: [بداية, نهاية, ضباب]
function draw(cv,T,P,S,held){const W=140,H=150,c=cv.getContext('2d');cv.width=W*S;cv.height=H*S;c.scale(S,S);c.translate(20,16);
  const b=beat(T),y=38-26*b.p;
  card(c,P,y,1-.035*b.k*(1-CL(b.p*1.2)),b.g);
  if(b.r>0&&b.r<1){c.strokeStyle=P.ink;c.globalAlpha=(1-b.r)*.8;c.lineWidth=2*(1-b.r)+.3;c.beginPath();c.arc(50,y+26,5+17*OUT(b.r),0,7);c.stroke();c.globalAlpha=1}
  if(b.a<=0)return;
  const hx=50+3*(1-b.come)+2.5*b.off, hy=y+20+16*(1-b.come)+(1-b.k)*3-7*b.off, sc=1.10-.10*b.k, rot=-.10-.10*CL(b.p)+.10*(1-b.come);
  // اليد وحدها، ثم تذوب نحو الأسفل: ضباب يزيد طبقة بعد طبقة
  const hnd=document.createElement('canvas');hnd.width=cv.width;hnd.height=cv.height;const h=hnd.getContext('2d');h.scale(S,S);h.translate(20,16);h.translate(hx,hy);h.scale(sc,sc);h.rotate(rot);hand(h,P,S*sc);
  const N=[[0,0,0],[74,88,1.1],[84,98,2.6],[94,109,5]],end=[96,120];
  N.forEach(([a,z,bl],i)=>{const m=document.createElement('canvas');m.width=cv.width;m.height=cv.height;const k=m.getContext('2d');k.filter=bl?`blur(${bl*S}px)`:'none';k.drawImage(hnd,0,0);k.filter='none';k.globalCompositeOperation='destination-in';
    let q=k.createLinearGradient(0,0,0,H*S);const f=v=>Math.min(1,(v+16)/H);
    if(i>0){q.addColorStop(f(a),'rgba(0,0,0,0)');q.addColorStop(f(z),'#000')}else q.addColorStop(0,'#000');
    k.fillStyle=q;k.fillRect(0,0,m.width,m.height);
    let e=k.createLinearGradient(0,0,0,H*S);e.addColorStop(f(80),'#000');e.addColorStop(f(end[0]),'rgba(0,0,0,.80)');e.addColorStop(f(108),'rgba(0,0,0,.34)');e.addColorStop(f(end[1]),'rgba(0,0,0,0)');k.fillStyle=e;k.fillRect(0,0,m.width,m.height);
    // الطبقة الأوضح تختفي حين تبدأ التي بعدها
    if(i<N.length-1){let o=k.createLinearGradient(0,0,0,H*S);o.addColorStop(f(N[i+1][1]),'#000');o.addColorStop(Math.min(1,f(N[i+1][1]+10)),'rgba(0,0,0,0)');k.fillStyle=o;k.fillRect(0,0,m.width,m.height)}
    c.save();c.setTransform(1,0,0,1,0,0);c.globalAlpha=CL(b.a);c.drawImage(m,0,0);c.restore()});
}
