// رسم أولي للإصبع. الوحدات كما في التطبيق: مربع ضلعه ١٠٠
const E3=t=>{t=Math.min(1,Math.max(0,t));return t<.5?4*t*t*t:1-Math.pow(-2*t+2,3)/2}, OUT=t=>1-Math.pow(1-Math.min(1,Math.max(0,t)),3), SP=(t,a,b)=>(t-a)/(b-a), CL=t=>Math.min(1,Math.max(0,t));
const SPR=t=>{t=CL(t);return 1-Math.exp(-6.2*t)*Math.cos(8.4*t)*(1-t*t*t)};
const L=2.7;
function beat(T){const t=T%L;
  return {p:E3(SP(t,.52,1.22))-SPR(SP(t,1.62,2.42)), come:OUT(SP(t,.04,.46)), k:OUT(SP(t,.36,.54))-E3(SP(t,1.20,1.42)), a:OUT(SP(t,.04,.36))-E3(SP(t,1.24,1.56)), r:SP(t,.46,1.04), off:E3(SP(t,1.20,1.60)), g:SP(t,.70,1.40)}}
function rr(c,x,y,w,h,r){c.beginPath();c.roundRect(x,y,w,h,r)}
function handPath(){const p=new Path2D();
  p.moveTo(-6.3,8);p.bezierCurveTo(-6.3,1.6,-3.4,-.6,0,-.6);p.bezierCurveTo(3.4,-.6,6.3,1.6,6.3,8);
  p.bezierCurveTo(6.4,14,6.6,19,7,25.2);
  p.bezierCurveTo(9,21.6,17.2,21.6,18.6,27.4);p.bezierCurveTo(20.8,24.2,28.2,25,29.2,30.8);p.bezierCurveTo(31.4,28.4,38,30,38.4,36.2);
  p.bezierCurveTo(39,46,37.6,52,34.4,59);p.bezierCurveTo(32.6,64,32.4,72,32.6,90);p.lineTo(5,90);
  p.bezierCurveTo(5,74,3.4,66,-3,58);p.bezierCurveTo(-8,52,-13.4,46.6,-17.4,41.4);p.bezierCurveTo(-21.2,36,-15,30.6,-9.6,34.6);p.bezierCurveTo(-8,35.8,-7.4,36.4,-6.9,36.8);
  p.bezierCurveTo(-6.9,28,-6.4,18,-6.3,8);p.closePath();return p}
const DARK={top:'#fff6e2',mid:'#f0d9a8',low:'#c69a55',edge:'rgba(120,80,28,.55)',crease:'rgba(112,72,22,.62)',nail:['#fffdf8','#f3dfc4'],rim:'rgba(255,255,255,.9)',ink:'#e3c98a',ground:'#000'};
const LIGHT={...DARK,ink:'#7d0d16',ground:'#fff',gl:.0};
function hand(c,P,S){const p=handPath();
  // ظل ناعم يفصلها عمّا تحتها
  c.save();c.shadowColor='rgba(0,0,0,.55)';c.shadowBlur=9*S;c.shadowOffsetY=3*S;c.fillStyle=P.mid;c.fill(p);c.restore();
  let g=c.createLinearGradient(-8,0,14,70);g.addColorStop(0,P.top);g.addColorStop(.42,P.mid);g.addColorStop(1,P.low);c.fillStyle=g;c.fill(p);
  c.save();c.clip(p);
  // استدارة: الجهة اليمنى أغمق، واليسرى فيها ضوء
  c.filter=`blur(${1.6*S}px)`;c.strokeStyle=P.edge;c.lineWidth=3.2;c.save();c.translate(-1.1,-.6);c.stroke(p);c.restore();
  c.filter=`blur(${1.0*S}px)`;c.strokeStyle=P.crease;c.lineCap='round';c.lineWidth=2.0;
  for(const [a,b,d,e,f,h] of [[7,24.5,7.6,32,7,43],[18.6,27.4,19.4,34,18.6,43],[29.2,30.8,30,37,28.8,44.5]]){c.beginPath();c.moveTo(a,b);c.quadraticCurveTo(d,e,f,h);c.stroke()}
  c.beginPath();c.moveTo(-6.9,36.8);c.quadraticCurveTo(-5.4,43,-1,47.5);c.stroke();
  c.lineWidth=.9;c.filter=`blur(${.45*S}px)`;c.strokeStyle=P.edge;for(const y of [18.2,20.2]){c.beginPath();c.moveTo(-3.2,y);c.quadraticCurveTo(0,y+1.1,3.2,y);c.stroke()}
  c.filter=`blur(${1.1*S}px)`;c.strokeStyle=P.rim;c.lineWidth=1.8;c.beginPath();c.moveTo(-3.9,14);c.bezierCurveTo(-4.1,22,-4.2,28,-4.2,35);c.stroke();
  c.beginPath();c.moveTo(10,26.4);c.quadraticCurveTo(12.6,24.4,15.4,26);c.stroke();c.beginPath();c.moveTo(21.4,29.4);c.quadraticCurveTo(23.8,27.6,26.4,29.4);c.stroke();c.beginPath();c.moveTo(31.6,33.2);c.quadraticCurveTo(33.6,31.8,35.6,33.6);c.stroke();
  c.restore();
  // الظفر
  let n=c.createLinearGradient(0,1,0,11);n.addColorStop(0,P.nail[0]);n.addColorStop(1,P.nail[1]);
  c.beginPath();c.moveTo(-3.7,5.4);c.bezierCurveTo(-3.6,1.7,-1.8,.9,0,.9);c.bezierCurveTo(1.8,.9,3.6,1.7,3.7,5.4);c.bezierCurveTo(3.8,9.4,2.4,10.6,0,10.6);c.bezierCurveTo(-2.4,10.6,-3.8,9.4,-3.7,5.4);c.closePath();
  c.fillStyle=n;c.fill();c.strokeStyle=P.edge;c.lineWidth=.55;c.stroke();
}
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
