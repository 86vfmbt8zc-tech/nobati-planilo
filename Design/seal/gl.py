import base64
core=open('core.txt').read(); b=base64.b64encode(open('coin.png','rb').read()).decode()
fs='''#version 300 es
precision highp float; precision highp int; uniform sampler2D M; out vec4 O;
#define float2 vec2
#define float3 vec3
#define float4 vec4
#define fn
#define atan2(a,b) atan(a,b)
#define COIN float unused
#define MAP(p) texture(M, p)
float3 spectrum(float t) { return pow(0.5 + 0.5 * cos(6.28318 * (fract(t) + float3(0.0, 0.33, 0.67))), float3(0.8)); }
'''+core+'''
void main(){ vec2 p=vec2(gl_FragCoord.x,640.-gl_FragCoord.y); vec3 bg=vec3(.957,.957,.949); vec4 o=vec4(0);
 // صف كبير بميل مختلف، وصف بالحجم الحقيقي
 float w=300.; if(p.y<300.){ float i=floor(p.x/w); vec2 q=(vec2(mod(p.x,w),p.y)/w-.5)*2.; vec2 L=i==0.?vec2(.10,-.04):i==1.?vec2(-.30,.0):i==2.?vec2(.42,.12):i==3.?vec2(.05,-.42):vec2(-.2,.38); o=sealCoin(0.,q,L,2./w);} 
 else { float s=198.; float i=floor(p.x/s); vec2 q=(vec2(mod(p.x,s),p.y-330.)/s-.5)*2.; if(abs(q.y)<1.) o=sealCoin(0.,q,vec2(-.45+i*.13,-.04+.1*sin(i)),2./s);} 
 O=vec4(o.rgb+bg*(1.-o.a),1.); }'''
import json
open('gl.html','w').write('<meta charset=utf8><style>body{margin:0}canvas{display:block}</style><canvas id=c width=1500 height=640></canvas><script>const FS='+json.dumps(fs)+''';
const g=c.getContext('webgl2',{preserveDrawingBuffer:true,premultipliedAlpha:false}),S=(t,s)=>{const h=g.createShader(t);g.shaderSource(h,s);g.compileShader(h);if(!g.getShaderParameter(h,g.COMPILE_STATUS))throw Error(g.getShaderInfoLog(h));return h};
const P=g.createProgram();g.attachShader(P,S(g.VERTEX_SHADER,`#version 300 es
in vec2 a;void main(){gl_Position=vec4(a,0,1);}`));g.attachShader(P,S(g.FRAGMENT_SHADER,FS));g.linkProgram(P);g.useProgram(P);
g.bindBuffer(g.ARRAY_BUFFER,g.createBuffer());g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),g.STATIC_DRAW);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0);
const i=new Image();i.onload=()=>{g.bindTexture(g.TEXTURE_2D,g.createTexture());g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,i);g.generateMipmap(g.TEXTURE_2D);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,g.LINEAR_MIPMAP_LINEAR);g.drawArrays(g.TRIANGLES,0,3)};i.src="data:image/png;base64,'''+b+'''"</script>''')
