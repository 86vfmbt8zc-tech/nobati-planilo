// ضوء ثابت في الغرفة، والوثيقة هي التي تميل
float hash(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float noise(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y); }
vec3 spectrum(float t){ t=fract(t); vec3 c=.5+.5*cos(6.28318*(t+vec3(0.,.33,.67))); return pow(c,vec3(.8)); }

// الغلاف: الذهب معدن يعكس، والجلد يلين تحت الضوء
vec3 cover(vec3 c, vec2 uv, float asp, vec2 tilt, vec2 px){
  vec2 q=vec2(uv.x*asp,uv.y);
  float gold=smoothstep(.34,.62,c.r);
  float axis=dot(q-vec2(asp*.5,.5),normalize(vec2(1.,.55)));
  float move=dot(tilt,normalize(vec2(1.,.8)))*1.5;
  float d=axis-move;
  float grain=noise(q*420.)*.5+noise(q*170.)*.5;
  float wide=exp(-d*d*5.), core=exp(-d*d*42.), second=exp(-(d+.95)*(d+.95)*16.)+exp(-(d-.95)*(d-.95)*16.);
  vec3 deep=vec3(.60,.42,.17), warm=vec3(1.,.83,.47), white=vec3(1.,.97,.86);
  float lum=clamp(c.r*1.06,0.,1.);
  vec3 metal=mix(deep,warm,clamp(.42+wide*.62+second*.45,0.,1.))*lum;
  metal=mix(metal,white,clamp(core*.92+second*.22,0.,1.)*(.72+.28*grain));
  metal+=(spectrum(d*1.3+.12)-.5)*.10*wide;
  vec3 skin=c+vec3(.10,.17,.12)*wide*(.55+.45*grain)+vec3(.10,.12,.09)*core*(.4+.6*grain);
  return mix(skin,metal,gold);
}

// صفحة البيانات: غشاء شفاف فيه رسم لا يظهر إلا من زاوية. foil: الوردة والدوائر، النجوم، الاسم
vec3 metalhue(float t){ return mix(spectrum(t),vec3(1.,.90,.55),.22); }
vec3 page(vec3 c, vec2 uv, float asp, vec2 tilt, vec3 foil){
  vec2 q=vec2(uv.x*asp,uv.y);
  float rough=noise(q*7.)*.55+noise(q*23.)*.30+noise(q*90.)*.15;
  float d=dot(q-vec2(asp*.5,.5),normalize(vec2(1.,-.45)))-dot(tilt,normalize(vec2(1.,-.7)))*1.7+(rough-.5)*.20;
  float sheen=exp(-d*d*6.), hot=exp(-d*d*70.);
  // لمعة الغشاء: فضة دافئة، وعلى طرفيها أثر من ألوان الطيف
  vec3 film=mix(vec3(.94,.95,.95),vec3(1.,.96,.80),sheen)+(spectrum(d*.9+.30)-.5)*.07*sheen;
  c=mix(c,film,sheen*.32+hot*.30*(.45+rough*.55));
  // كل طبقة من الرسم تضيء في زاوية، ولونها يدور مع الميل. المربعات الصغيرة تلمع متفرقة كما في الختم الحقيقي
  float a=tilt.x+tilt.y*.7, bit=hash(floor(q*46.));
  float ring=length(q-vec2(asp*.70,.45)), way=atan(q.y-.45,q.x-asp*.70)/6.28318;
  float w1=pow(.5+.5*cos(6.28318*(a*1.15+way+ring*.35)),3.);
  float w2=pow(.5+.5*cos(6.28318*(a*1.6-way*2.+.30+bit*.16)),4.);
  float w3=pow(.5+.5*cos(6.28318*(a*1.35+way*2.+.62)),4.);
  vec3 k1=metalhue(a*1.2+way*2.+ring*.8+.10), k2=metalhue(a*2.0+way+bit*.30+.12), k3=metalhue(a*1.6-way*2.+.45);
  c=mix(c,mix(k1,vec3(1.),.22),foil.r*w1*.58);
  c=mix(c,mix(k2,vec3(1.),.06),foil.g*w2*.86);
  c=mix(c,mix(k3,vec3(1.),.14),foil.b*w3*.70);
  c-=(foil.r*.014+foil.g*.018+foil.b*.018);
  return c;
}
