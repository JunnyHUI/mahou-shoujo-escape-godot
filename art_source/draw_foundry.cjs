// Foundry map sprites. Run with Node 22.11+ from the project root.
// One texel is half a world unit. Keep the materials free of cast shadows.
const fs = require('node:fs'), z = require('node:zlib')
const out = 'pixel_top/foundry/'
fs.mkdirSync(out,{recursive:true})
let W,H,pixels,seed=73261
const rand = n=>Math.floor((seed=Math.imul(seed,1664525)+1013904223>>>0)*n/4294967296)
const pick = a=>a[rand(a.length)]
const rgb = (r,g,b)=> (Math.max(0,Math.min(255,Math.round(r)))<<16) | (Math.max(0,Math.min(255,Math.round(g)))<<8) | Math.max(0,Math.min(255,Math.round(b)))
const shade = (c,i)=>rgb((c>>16)+i,(c>>8&255)+i,(c&255)+i)
function mix(c,d,t) {
  return rgb((c>>16)*(1-t)+(d>>16)*t,(c>>8&255)*(1-t)+(d>>8&255)*t,(c&255)*(1-t)+(d&255)*t)
}
function start(w,h) {W=w;H=h;pixels=Buffer.alloc((W*4+1)*H)}
function dot(x,y,c,a=255) {
  x=Math.round(x);y=Math.round(y)
  if(x<0||y<0||x>=W||y>=H)return
  const i=y*(4*W+1)+1+4*x
  pixels[i]=c>>16;pixels[i+1]=c>>8;pixels[i+2]=c;pixels[i+3]=a
}
function rect(x,y,w,h,c,a) {
  for(let j=0;j<h;j++)for(let i=0;i<w;i++)dot(x+i,y+j,c,a)
}
function line(x,y,u,v,c,s=1) {
  const n=Math.ceil(Math.max(Math.abs(u-x),Math.abs(v-y),1))
  for(let i=0;i<=n;i++)rect(x+(u-x)*i/n,y+(v-y)*i/n,s,s,c)
}
function path(c,s,...p) {
  for(let i=2;i<p.length;i+=2)line(p[i-2],p[i-1],p[i],p[i+1],c,s)
}
function disc(x,y,r,c,h=r) {
  for(let j=-h;j<=h;j++){
    const dx=Math.round(r*Math.sqrt(1-(j/h)**2))
    rect(x-dx,y+j,dx*2+1,1,c)
  }
}
function chamfer(x,y,w,h,c,d=2) {
  for(let j=0;j<h;j++){
    const dx=Math.max(0,d-j,d+j+1-h)
    rect(x+dx,y+j,w-2*dx,1,c)
  }
}
const ink=0x0a1122, deep=0x162039, shadow=0x202c47, iron=0x384963, steel=0x5a7590,
  silver=0x9bbec6,white=0xe7fff0,rust=0x773e37,copper=0xbd693e,gold=0xf5ad54,lemon=0xffe198,
  teal=0x147988,sea=0x34c2be,mint=0x96fff2,red=0xe45042
function plate(x,y,w,h,c,d=2) {
  chamfer(x,y,w,h,ink,d)
  chamfer(x+1,y+1,w-2,h-2,mix(c,deep,.54),Math.max(d-1,0))
  chamfer(x+1,y+1,w-3,h-4,shade(c,34),Math.max(d-1,0))
  chamfer(x+2,y+2,w-4,h-5,c,Math.max(d-2,0))
}
function bolt(x,y,c=silver) {
  rect(x-1,y-1,3,4,ink)
  rect(x-1,y-1,2,2,c)
  dot(x-1,y-1,shade(c,65))
}
function studs(x,y,w,h,c=silver) {
  for(const u of [x,x+w])for(const v of [y,y+h])bolt(u,v,c)
}
function pipe(x,y,len,r,c,vert=false) {
  const ramp=[ink,mix(c,deep,.3),shade(c,60),shade(c,25),c,mix(c,deep,.33),mix(c,ink,.5),ink]
  for(let i=0;i<r;i++){
    const color=ramp[Math.round(i*7/(r-1))]
    if(vert)rect(x+i,y,1,len,color)
    else rect(x,y+i,len,1,color)
  }
}
function light(x,y,w,c=mint) {
  rect(x-1,y-1,w+2,5,ink)
  rect(x,y,w,3,mix(c,deep,.32))
  rect(x,y,w,2,c)
  rect(x+1,y+1,w-2,1,0xffffea)
}
function louver(x,y,w,h,c=steel) {
  rect(x,y,w,h+1,c)
  rect(x,y,w,h,ink)
  for(let j=1;j<h-1;j+=3){
    rect(x+1,y+j,w-2,1,mix(c,deep,.45))
    rect(x+1,y+j+1,w-2,1,c)
  }
}
function stripes(x,y,w,h,c=gold) {
  rect(x,y,w,h,deep)
  for(let i=0;i<w;i++)for(let j=0;j<h;j++)if((i+j)%9<4)dot(x+i,y+j,c)
}
function cog(x,y,r,c=steel) {
  disc(x,y+1,r+1,ink)
  disc(x,y,r,c)
  disc(x,y,r-2,shadow)
  for(let i=0;i<8;i++) {
    const a=i*Math.PI/4
    line(x,y,x+Math.sin(a)*r,y+Math.cos(a)*r,c,r>6?2:1)
  }
  disc(x,y,Math.ceil(r*.47),ink)
  disc(x,y,Math.ceil(r*.42),shade(c,28))
  disc(x,y,Math.max(1,Math.round(r*.2)),deep)
  rect(x-2,y-r,5,1,shade(c,58))
}
function png(id) {
  function num(i){let b=Buffer.alloc(4);b.writeUInt32BE(i);return b}
  function block(name,b=Buffer.alloc(0)){
    const body=Buffer.concat([Buffer.from(name),b])
    return Buffer.concat([num(b.length),body,num(z.crc32(body))])
  }
  fs.writeFileSync(out+id+'.png',Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
    block('IHDR',Buffer.concat([num(W),num(H),Buffer.from([8,6,0,0,0])])),
    block('IDAT',z.deflateSync(pixels)),block('IEND')]))
}


// Tiles span several metres so identical worn corners don't touch on screen.
const floors={
  toolroom:[0x595366,48,40], hallway:[0x324760,40,60], janitor:[0x396473,24,24],
  archives:[0x55435a,32,32], salvage:[0x584553,40,20], parts:[0x395362,48,40],
  assembly:[0x37506a,60,60], 'motor-test':[0x364761,40,40], fabrication:[0x664755,48,32],
  prototype:[0x425969,40,40], 'rig-test':[0x444467,60,40], dispatch:[0x53505d,40,40],
  packing:[0x67515a,48,32], returns:[0x504053,48,40], staging:[0x414c5b,40,40],
  exit:[0x305865,40,24], lounge:[0x7a5050,80,13], stores:[0x425569,40,40],cell:[0x505064,48,40]
}
for(const [name,[base,tw,th]] of Object.entries(floors)){
  const wood=name==='lounge',metal=['hallway','assembly','rig-test','exit','motor-test','staging'].includes(name)
  const w=tw*Math.ceil(220/tw),h=th*Math.ceil(216/th)
  start(w,h)
  for(let y=0;y<h;y+=th)for(let x=0;x<w;x+=tw){
    const c=shade(base,rand(11)-5), dark=mix(c,ink,metal?.51:.39)
    rect(x,y,tw,th,dark)
    rect(x+1,y+1,tw-1,th-1,c)
    rect(x+1,y+1,tw-1,1,shade(c,15))
    rect(x+1,y+1,1,th-1,shade(c,8))
    rect(x+2,y+th-1,tw-2,1,shade(c,-6))
    for(let j=0;j<tw*th/55;j++){
      const px=x+rand(tw-6)+2,py=y+rand(th-3)+2
      rect(px,py,Math.min(wood?rand(21)+2:rand(6)+1,x+tw-px-1),rand(2)+1,shade(c,rand(12)-6))
    }
    for(let j=0;j<3;j++) {
      const a=x+3+rand(tw-11),b=y+rand(th-6)+3
      rect(a,b,rand(6)+1,1,shade(c,pick([-14,13])))
    }
    if(wood){
      for(let n=0;n<2;n++)dot(x+3,y+3+n*6,dark)
      if((y/th)%3===1){
        rect(x+33,y+1,1,th-1,dark);rect(x+34,y+1,1,th-1,shade(c,12))
      }
      if((x/tw+y/th)%4===0){
        path(shade(c,-10),1,x+42,y+5,x+51,y+5,x+56,y+7,x+61,y+7,x+67,y+5)
        rect(x+56,y+5,5,1,shade(c,-14));rect(x+55,y+8,6,1,shade(c,9))
      }
    } else if(metal) {
      for(let u of [x+3,x+tw-4])for(let v of [y+3,y+th-4]){
        rect(u,v,2,3,shade(c,17));rect(u,v,2,2,dark)
      }
      if(!rand(5)) {
        for(let i=0;i<4;i++)line(x+8+i*3,y+5,x+9+i*3,y+3,shade(c,-16))
      }
      if(!rand(7)) {
        rect(x+tw-17,y+th-7,10,4,dark)
        for(let i=1;i<10;i+=2)rect(x+tw-17+i,y+th-7,1,3,shade(c,-3))
      }
      if(name==='hallway'){
        rect(x+1,y+th-4,tw-1,2,shade(c,-5))
        rect(x+8,y+th-5,tw-16,1,shade(c,14))
        if((x/tw*7+y/th*5)%11===0){
          rect(x+8,y+th-14,24,7,shade(c,-16))
          for(let t=0;t<7;t++){
            rect(x+10+t*3,y+th-13,2,5,shade(c,-3))
            rect(x+10+t*3,y+th-13,2,1,shade(c,12))
          }
        }
      }
    }else if(!rand(5)){
      const a=x+4+rand(tw-13)
      path(shade(c,-17),1,a,y+1,a-1,y+4,a+2,y+6,a+1,y+8,a+4,y+12)
      path(shade(c,9),1,a,y+4,a+3,y+6,a+2,y+8)
      rect(a-1,y+1,5,1,shade(c,-14))
    }else if(!rand(4)){
      const a=x+rand(2)*(tw-7)
      for(let i=0;i<6;i++)rect(a+rand(4),y+rand(4),rand(4)+1,rand(3)+1,shade(c,-10))
    }
  }
  png('floor-'+name)
}
// Match the 13-unit collision wall exactly. Each facing uses the same bevel
// as its adjoining corner, including tees and door jambs.
const cap=0x3b5069
const rim=[0x101a2c,0x6c8390,0x4e6579,0x43586f]
const face=[0x08172a,0x15243b,0x19283f,0x1e314b,0x243853,0x14233a,0x597088,0x344862]
for(let k=0;k<3;k++){
  start(144,26)
  rect(0,0,W,H,cap)
  rim.forEach((c,i)=>rect(0,i,W,1,c))
  face.forEach((c,i)=>rect(0,H-1-i,W,1,c))
  // Widely spaced seams stay quiet at the gameplay zoom.
  rect(15,4,1,14,0x2b4159);rect(16,4,1,13,0x485e74)
  rect(15,20,1,4,0x182841)
  for(let x of [11,20]) rect(x,7,2,1,0x293d54)
  for(let i=0;i<12;i++)rect(24+rand(98),4+rand(13),rand(7)+1,1,shade(cap,rand(7)-3))
  if(k!==1) {
    const glass=k===0?0xffbc60:0x7cd8df
    chamfer(54,7,36,10,0x597086,2)
    chamfer(54,6,36,10,0x1b2a41,2)
    chamfer(57,8,30,6,ink,1)
    rect(59,9,26,4,glass)
    rect(59,10,26,1,white)
  }
  png('bay'+k)
}
start(104,104)
for(let mask=0;mask<16;mask++){
  const x=mask%4*26,y=(mask>>2)*26
  for(let v=0;v<26;v++)for(let u=0;u<26;u++){
    const a=Math.min(mask&1?30:v,mask&8?30:u)
    const b=Math.min(mask&2?30:25-u,mask&4?30:25-v)
    dot(x+u,y+v,a<b?(rim[a]??cap):(face[b]??cap))
  }
}
png('column')
start(96,32)
plate(0,3,W,26,shadow)
for(const i of [5,9,13,17,21])rect(0,i,W,2,0x435673)
for(let x of [3,67])stripes(x,11,26,7,0xe29444)
for(let x of [0,78]){plate(x,0,18,32,steel);bolt(x+9,5);bolt(x+9,25);light(x+5,14,8)}
png('threshold')
start(54,32)
plate(0,0,W,H,0x345367)
louver(3,4,38,21,0x527d89)
for(let x of [5,18,36])rect(x,4,2,22,iron)
studs(2,2,49,26)
light(44,6,6)
stripes(43,18,8,5)
png('hatch')


// Storage has a dark sill and a bright latch. Moving handles are separate sprites.
function chest(x,y,w,h,c) {
  plate(x,y,w,h,c,3)
  rect(x+3,y+h-6,w-6,3,mix(c,ink,.28))
  rect(x+4,y+h-7,w-8,1,shade(c,21))
  rect(x+3,y+3,w-6,1,shade(c,58))
  rect(x+4,y+h-11,w-8,2,mix(c,ink,.38))
  for(let a of [x+3,x+w-8]){
    pipe(a,y+1,h-3,5,iron,true)
    bolt(a+2,y+5)
    dot(a+2,y+h-5,gold)
  }
  const m=x+Math.floor(w/2)
  plate(m-5,y+h-11,10,9,deep,1)
  light(m-3,y+h-8,6,lemon)
}
function tag(x,y) {
  rect(x,y,10,5,ink)
  rect(x+1,y+1,8,3,0xe4c493)
  for(let i=0;i<3;i++)rect(x+2+i*2,y+2,1,2,0x97604d)
}
start(44,26)
chest(0,0,W,H,0xc45034)
rect(14,4,16,5,0x722f32)
pipe(16,5,12,5,iron)
rect(16,10,12,6,0x843830)
for(let i=0;i<3;i++)line(17+i*4,14,19+i*4,11,lemon,2)
rect(10,3,1,7,0xe97c41);rect(33,3,1,7,rust)
rect(14,4,2,5,steel);rect(28,4,2,5,steel)
for(let x of [10,29]){rect(x,17,5,2,0x793437);rect(x,17,4,1,0xe98653)}
png('toolbox')
start(108,40)
chest(0,0,W,H,0x416488)
for(let x of [10,59]){
  plate(x,6,39,22,0x395472)
  louver(x+4,9,31,10,iron)
  rect(x+4,22,18,2,steel)
}
for(let x of [11,61]){
  rect(x,27,33,1,0x496380)
  for(let i=0;i<3;i++)rect(x+i*4,30,3,2,0x7190a0)
}
tag(83,21);light(51,8,6,sea)
png('locker-low')
start(44,34)
chest(0,0,W,H,0x466d83)
louver(11,5,22,10,steel);tag(12,17)
png('locker-tall')
start(66,46)
chest(0,0,W,H,0x9f5d38)
for(let x=10;x<56;x+=8) {
  rect(x,5,1,28,0x57313a)
  rect(x+1,5,1,28,0xe28e45)
}
for(let a of [1,-1]){
  line(11,a>0?5:28,50,a>0?28:5,ink,5)
  line(11,a>0?5:28,50,a>0?28:5,0xbd7544,3)
  line(11,a>0?5:28,50,a>0?28:5,0xe49b64)
  bolt(13,a>0?7:28);bolt(50,a>0?28:7)
}
tag(42,6)
png('crate')
for(let id of ['safe','electronic-safe']){
  const smart=id!=='safe'
  start(smart?96:50,smart?96:52)
  const n=W/2
  plate(0,0,W,H,iron,5)
  plate(4,4,W-8,H-11,shadow,4)
  studs(4,5,W-9,H-12)
  if(smart){
    plate(16,13,64,67,steel,5)
    rect(22,19,52,55,ink)
    for(let j=0;j<4;j++)for(let i=0;i<3;i++)plate(25+i*16,34+j*10,14,9,j===3?copper:steel,1)
    rect(26,21,44,11,deep)
    for(let j=0;j<6;j++)rect(23,78+j*2,49,1,steel)
  }else{
    disc(n,23,15,ink);disc(n,23,13,steel)
    disc(n,23,12,shadow);cog(n,23,9,gold)
    light(19,40,12,gold)
  }
  png(id)
}
for(const [id,c] of [['sliding-panel',0x578290],['access-panel',0x536096],['hinged-panel',copper]]){
  start(96,14)
  plate(0,0,96,14,c,1)
  for(let x of [3,72])stripes(x,4,21,6,0xe29b4b)
  rect(31,2,35,9,deep)
  light(36,5,25,id==='access-panel'?0xa0caff:lemon)
  for(let x of [26,66])pipe(x,0,14,5,steel,true)
  png(id)
}
for(const [id,w,h] of [['drawer',44,6],['shutter',64,5],['slider',54,5],['vault-leaf',48,7],['tall-leaf',38,7]]){
  start(w,h);pipe(0,0,w,h,id==='drawer'?red:steel)
  for(let x of [1,w-5])rect(x,1,4,h-2,copper)
  png(id)
}
start(16,9)
plate(0,0,16,9,copper,2);rect(3,2,10,2,lemon);rect(4,5,8,1,rust)
png('bar')
start(16,16)
disc(8,8,7,ink);disc(8,8,6,copper);disc(8,7,5,gold);disc(7,6,3,lemon)
png('knob')
start(24,24)
cog(12,12,10,gold)
png('wheel')
start(37,11)
plate(0,0,W,H,iron);pipe(4,2,29,7,gold)
png('pull')
start(20,12)
plate(0,0,W,H,steel);light(4,4,11,mint);rect(16,4,2,4,red)
png('jamb-reader')

function wood(x,y,w,h,c){
  plate(x,y,w,h,c)
  for(let j=y+7;j<y+h-5;j+=7){
    rect(x+2,j,w-4,1,mix(c,ink,.45))
    rect(x+2,j+1,w-4,1,shade(c,24))
  }
  for(let i=0;i<w*h/36;i++){
    let u=x+2+rand(w-14),v=y+2+rand(h-6)
    rect(u,v,rand(10)+2,1,shade(c,rand(43)-21))
  }
}
function bench(w,h,c=0xa96440) {
  wood(0,0,w,h,c)
  for(let x of [1,w-7]){
    pipe(x,1,h-2,6,iron,true)
    for(let y of [2,h-9]){
      plate(x-1,y,8,8,iron,1);bolt(x+3,y+3)
    }
  }
  for(let i=11;i<w-9;i+=6)rect(i,h-6,1,i%12===5?3:2,0xe4a761)
  rect(9,h-3,w-18,1,0x713a34)
}
function mat(x,y,w,h) {
  rect(x-1,y-1,w+2,h+3,deep)
  rect(x,y,w,h,0x204150)
  for(let u=1;u<w;u+=6)rect(x+u,y,1,h,0x2b5662)
  for(let v=2;v<h;v+=6)rect(x,y+v,w,1,0x2a5660)
  for(let u=2;u<w-1;u+=4)rect(x+u,y+1,1,u%8===2?2:1,0x77b3a0)
  for(let n of [1,w-2]){
    dot(x+n,y+1,silver);dot(x+n,y+h-2,silver)
  }
}
function paper(x,y,w=14,h=17) {
  rect(x-1,y+1,w+2,h,deep)
  rect(x,y,w,h,0xc49369)
  rect(x,y,w-1,h-1,0xffe7af)
  rect(x+2,y+2,w-7,2,rust)
  for(let i=6;i<h-2;i+=3) rect(x+2,y+i,w-4-rand(3),1,0xa77359)
}
// Work at pixel centres so a 24 px seat has its pivot exactly between pixels.
// The collision body uses the same radius. Only the board and its rim are visible.
function seat() {
  const r=W/2
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
    const u=x+.5-r,v=y+.5-r, d=Math.hypot(u,v)
    if(d>r-.12)continue
    const shine=u*.72+v, bevel=shine< -3
    let c=ink
    if(d<r-1)c=bevel?0x8596a4:0x3a4159
    if(d<r-2)c=bevel?0xffcd79:0x884337
    if(d<r-3){
      const grain=[0xe4a15a,0xf2b465,0xe8a35a,0xe3a05c,0xd68a49,0x924634,0xf4b968]
      c=shade(grain[(y+3)%7], -Math.round(shine/4)*5)
      if(d>r-4 && shine>2)c=mix(c,rust,.28)
    }
    dot(x,y,c)
  }
  rect(8,6,5,1,0xffcf83);rect(12,8,4,1,0xd38a4a)
  rect(5,13,4,1,0xffc675);rect(9,14,6,1,0xf8b962);rect(12,17,4,1,0xf5ac62)
  for(let x of [6,16])for(let y of [6,16]){
    rect(x,y,2,2,0x633d39);dot(x,y,0xffe2af);dot(x+1,y,0xac7550)
  }
}
function spool(x,y,r){
  const large=r>15
  for(let v=-r;v<=r;v++)for(let u=-r;u<=r;u++){
    const d=Math.hypot(u,v)
    if(d>r+.2)continue
    const a=Math.atan2(v,u),sh=Math.cos(a+2.28)
    let c=ink
    if(d<r-.9)c=shade(iron,Math.round(sh*3)*15)
    if(d<r-2)c=deep
    if(d<=r-3){
      const coil=Math.floor(d+.5*a/Math.PI+1)%3
      c=shade([0x8e4231,0xc76835,0xf5964a][coil],Math.round(Math.cos(3*a+.9)*3)*10)
    }
    if(d<r*.42)c=ink
    else if(large&&d<r-1 && Math.abs(Math.cos(2*a))*d<2.9)c=shade(iron,Math.round(sh*2)*10)
    if(d<r*.34)c=shade(steel,Math.round(sh*3)*13)
    if(d<r*.25)c=ink
    dot(x+u,y+v,c)
  }
  if(large)for(let i of [-1,1])for(let j of [-1,1])bolt(x+i*11,y+j*11,0x90969a)
}
function flasks(x,y,c=teal) {
  plate(x,y,10,14,c)
  rect(x+2,y-2,6,4,steel)
  rect(x+2,y+6,6,3,lemon)
  rect(x+2,y+2,1,5,silver)
}
function lamp(x,y){
  disc(x,y,6,ink);disc(x,y,5,iron);disc(x,y,3,copper)
  path(ink,4,x-1,y-2,x-2,y-14,x+10,y-19)
  path(steel,2,x-1,y-1,x-1,y-13,x+10,y-18)
  bolt(x-1,y-12,gold)
  const a=x+11,b=y-15
  disc(a,b+3,7,ink,5)
  disc(a,b+2,6,lemon,5);disc(a,b+3,4,white,4)
  disc(a,b-1,8,ink,5);disc(a,b-2,7,0x14626e,4)
  disc(a-2,b-3,4,0x279697,2);rect(a-4,b-4,4,1,mint)
  rect(a-7,b+1,15,1,teal)
}
function terminal(x,y,w,h,c=mint) {
  plate(x,y,w,h,iron)
  rect(x+3,y+3,w-6,h-7,ink)
  for(let j=4;j<h-5;j++) {
    rect(x+4,y+j,w-8,1,mix(c,ink,.42+j*.22/h+(j%3===0?.11:0)))
    let u=Math.floor((h-j)*.56)
    if(u<w-12)rect(x+4+u,y+j,4,1,mix(c,ink,.4))
  }
  let v=y+Math.floor(h*.45)
  for(let i=5;i<w-6;i++){
    const t=Math.max(y+5,Math.min(y+h-7,v+rand(7)-3))
    line(x+i,v,x+i+1,t,c);v=t
  }
  rect(x+6,y+h-4,4,1,c)
  rect(x+w-8,y+h-4,2,1,gold)
}
function motor(cx,cy,r,c=sea) {
  // Concentric housings and windings viewed from above.
  disc(cx,cy,r+3,ink)
  disc(cx,cy,r+2,steel)
  disc(cx,cy,r+1,iron)
  disc(cx,cy,r,deep)
  for(let i=0;i<12;i++){
    const a=i*Math.PI/6,b=a+.36
    for(let d=r-5;d<=r-3;d++){
      line(cx+d*Math.sin(a),cy+d*Math.cos(a),cx+d*Math.sin(b),cy+d*Math.cos(b),
           d===r-4?c:mix(c,deep,.43))
    }
    if(i%2===0)bolt(cx+r*Math.sin(a+.22),cy+r*Math.cos(a+.22),silver)
  }
  disc(cx,cy,Math.floor(r*.61),ink)
  disc(cx,cy,Math.floor(r*.54),steel)
  disc(cx,cy,Math.floor(r*.48),deep)
  disc(cx,cy,Math.floor(r*.38),mix(c,ink,.4))
  disc(cx,cy,Math.floor(r*.32),c)
  disc(cx-1,cy-1,Math.floor(r*.19),white)
  rect(cx+2,cy+1,2,1,white)
}

const furniture=JSON.parse(fs.readFileSync("layout.json")).furniture_sizes
Object.assign(furniture,{cart:[28,14],rack:[28,15],divider:[28,13],'sorting-table':[32,20]})
for(const [id,[sx,sy]] of Object.entries(furniture)) {
  // Editing one prop's grain must leave the other props unchanged.
  seed=z.crc32(id)
  start(sx*3,sy*3)
  const cx=Math.floor(W*.5),cy=Math.floor(H*.5)
  switch(id){
    case 'stool':seat();break
    case 'nightstand':
      wood(0,0,W,H,0xa75e40)
      rect(4,10,12,15,deep);rect(4,9,11,14,0xe0b989)
      rect(4,8,11,14,0x407278);rect(5,8,1,14,0x80ada3);rect(8,11,5,2,lemon)
      disc(21,20,5,ink);rect(23,19,5,3,0xe5b884)
      disc(21,19,5,lemon);disc(21,19,3,0x6f3933);rect(19,18,2,1,copper)
      disc(20,8,6,ink);disc(20,8,5,copper);disc(20,8,4,lemon)
      disc(20,8,3,white);dot(20,8,gold);break
    case 'cot':
      plate(1,0,W-2,H,steel)
      plate(4,4,W-8,H-10,0xd8986b)
      chamfer(6,6,W-12,21,0xbe8561,4)
      chamfer(7,5,W-14,18,0xffd9a2,4)
      chamfer(9,6,W-19,12,0xffefc8,3)
      chamfer(4,23,W-8,65,0x285569,3)
      chamfer(5,23,W-13,60,0x318890,3)
      for(let y of [28,73])rect(6,y,32,3,0x73beb0)
      for(let x of [7,35])rect(x,30,1,43,0x63b1a6)
      for(let y of [34,47,62]){
        path(0x276476,1,6,y+1,12,y+4,16,y+4,21,y+5)
        path(0x52a69d,1,6,y,12,y+3,16,y+3,21,y+5)
        path(0x236777,1,37,y+1,33,y+5,27,y+6)
        path(0x529c95,1,37,y,33,y+4,27,y+6)
      }
      rect(6,78,30,2,0x297782)
      path(0xfff9e0,1,8,9,10,7,15,7);path(0xd4a776,1,33,7,32,11,30,12)
      for(let x of [10,31])line(x,20,x+1,16,0xeab983)
      for(let x=8;x<36;x+=4)rect(x,71,2,1,0x8ac6aa)
      rect(4,22,W-9,6,0x9ed5bb);rect(6,23,W-15,2,white)
      pipe(1,85,W-2,7,steel);studs(3,4,38,85,gold);break
    case 'wire-spool':
      path(ink,3,42,27,43,35,39,42,32,44,17,44,9,41,4,42)
      path(copper,1,43,28,44,35,40,43,33,45,18,45,10,42,5,43)
      rect(2,42,4,3,gold);rect(5,42,3,3,iron)
      spool(cx,cy-1,21);break
    case 'workbench':case 'sorting-table':
      bench(W,H)
      mat(18,5,W-40,H-15)
      if(id==='sorting-table'){
        paper(W-19,7,10,18);light(7,H-8,15)
        for(let n=0;n<3;n++){pipe(9,6+n*9,6,6,steel);dot(11,8+n*9,gold)}
        break
      }
      // Ring spanner and screwdriver, with the jaws open towards the top right.
      line(28,26,38,15,ink,5);line(28,24,38,13,steel,4);line(28,24,38,13,silver,2)
      disc(39,17,5,ink);disc(39,15,5,silver)
      line(38,14,42,10,0x204150,4);rect(35,13,2,2,white)
      disc(28,27,4,iron);disc(28,26,4,silver);disc(28,26,2,deep)
      line(47,10,55,26,ink,3);line(47,10,55,26,silver)
      line(50,18,54,26,ink,5);line(50,17,54,25,red,4);line(51,17,55,25,0xff9d58)
      bolt(43,27,steel);bolt(60,30,steel)
      for(let x of [65,77]){
        disc(x,16,5,ink);disc(x,15,4,steel);disc(x,15,2,deep)
        rect(x-2,12,4,1,silver)
      }
      pipe(65,23,15,4,copper);pipe(75,29,10,3,steel)
      // Bench vise with cross handle, sliding jaw and fixed jaw.
      plate(85,6,15,29,iron);plate(87,8,11,23,0x225775)
      pipe(85,11,15,5,silver);pipe(85,18,15,5,silver)
      pipe(90,22,13,5,steel,true);pipe(83,31,17,4,steel)
      bolt(84,32);bolt(99,32)
      lamp(10,25);break
    case 'tea-table':case 'reader-desk':case 'packing-bench':
      bench(W,H);paper(cx-6,7,15,19)
      if(id==='reader-desk') {
        rect(25,8,34,29,ink);rect(25,7,33,28,0x538195)
        for(let n=0;n<5;n++)rect(26,9+n*5,31,1,0x4c738d)
        rect(28,10,26,1,0xa9d4c8);rect(28,31,26,1,0xa9d4c8)
        disc(38,21,8,silver);disc(38,21,7,0x538195)
        rect(29,21,18,1,white);rect(38,13,1,18,white)
        for(let n=0;n<4;n++)rect(48,14+n*4,6,1,0xc2ded7)
        line(29,39,52,36,rust,2);line(29,39,52,36,gold)
        for(let i=0;i<3;i++)plate(W-20,6+i*6,10,6,[teal,copper,rust][i],1)
        lamp(9,26)
      }else if(id==='tea-table'){
        disc(16,16,9,rust);disc(16,14,8,lemon);disc(16,14,5,0x864237)
        rect(22,13,4,3,lemon);flasks(W-20,12,sea)
      }else {spool(21,15,11);chest(58,3,27,29,copper)}
      break
    case 'scope':
      plate(0,0,W,H,steel,4);plate(2,2,W-4,H-4,iron,3)
      plate(4,5,42,36,shadow);rect(7,8,36,29,0x0d3845)
      for(let i=9;i<42;i+=5)rect(i,9,1,27,0x195661)
      for(let j=11;j<37;j+=5)rect(8,j,34,1,0x195661)
      for(let i=8;i<42;i++){
        const y=Math.round(22+Math.sin(i*.42)*Math.cos(i*.15)*10)
        rect(i,y,1,3,sea);dot(i,y,mint)
      }
      for(let x of [51,60])for(let y of [11,22,33]){
        disc(x,y,4,ink);disc(x,y,3,y===33?copper:steel)
        line(x,y,x+(x===51?-1:1),y-2,lemon)
      }
      light(12,40,7);light(24,40,7,gold);break
    case 'monitor-console':
      plate(0,7,W,H-7,iron,4)
      for(let i=0;i<3;i++){
        let w=Math.floor((W-12)/3)
        terminal(4+i*(w+2),1,w,cy+2,i===1?mint:0x53adf4)
      }
      plate(4,cy+4,W-8,cy-6,shadow)
      rect(7,cy+7,cx-9,H-cy-13,ink)
      for(let x=9;x<cx-3;x+=5)for(let j=0;j<3;j++){
        rect(x,cy+9+j*4,3,3,iron);rect(x,cy+9+j*4,3,2,j===1?steel:silver)
      }
      rect(cx/2-4,cy+17,14,2,silver)
      for(let i=0;i<3;i++){
        const x=cx+4+i*10
        light(x,cy+9,6,i%2?gold:mint)
        pipe(x,cy+15,6,4,steel)
      }
      louver(W-31,cy+7,21,14,iron)
      bolt(W-27,cy+14,gold);bolt(W-15,cy+14)
      break
    case 'test-platform':case 'robot-jig':case 'motor-stand':case 'prototype':
      plate(0,0,W,H,steel,6)
      plate(4,3,W-8,H-7,iron,6)
      for(let i=0;i<4;i++)pipe(8,cy-18+i*9,W-16,7,shadow)
      for(let x of [12,W-32]){
        louver(x,7,20,6,iron)
        pipe(x,H-9,20,5,steel)
      }
      studs(6,8,W-13,H-18)
      stripes(10,H-15,W-20,5,copper)
      for(const i of [-1,1]){
        let x=cx+i*(cx-17)
        plate(x-8,cy-14,17,24,0xce6d39)
        louver(x-5,cy-10,10,8,rust)
        light(x-5,cy+2,10,lemon)
      }
      if(id==='test-platform'){
        motor(cx,cy-3,26,0x62deff);terminal(6,7,25,18)
        for(let n=0;n<3;n++)light(W-29+6*n,17,4,n===2?gold:mint)
      }else if(id==='robot-jig'){
        motor(cx,cy-1,21)
        for(let x of [cx-38,cx+20]){
          pipe(x,cy-4,18,9,gold);bolt(x+9,cy)
          pipe(x+2,cy-4,3,9,copper);pipe(x+13,cy-4,3,9,copper)
        }
      }else if(id==='motor-stand'){
        motor(cx,cy-4,17,gold);pipe(7,H-14,W-14,6,rust)
      }else {
        plate(cx-16,4,32,H-10,0x5396a6,7);terminal(cx-12,7,24,17)
        cog(cx,36,9,copper)
        for(let s of [-1,1]){
          const points=[cx+15*s,18,cx+20*s,18,cx+25*s,10,cx+30*s,10,cx+32*s,15]
          path(ink,3,...points);path(s<0?red:gold,1,...points)
        }
      }
      break
    case 'rotor-tray':case 'parts-bins':case 'offcut-basket':case 'salvage':
      plate(0,1,W,H-1,0x456075)
      const bins=Math.max(2,Math.round((W-8)/22))
      for(let n=0;n<bins;n++){
        let w=Math.floor((W-8)/bins),x=4+n*w,u=x+Math.floor(w/2)
        rect(x,5,w-1,H-11,ink)
        rect(x+1,6,w-3,H-14,deep)
        if(id==='offcut-basket'){
          pipe(x+3,6,H-14,w-7,n===0?teal:rust,true)
          for(let y of [11,H-15])rect(x+3,y,w-7,2,gold)
        }else{
          const c=pick([steel,copper,silver,gold])
          if(id==='rotor-tray'){
            for(let y of [13,30])cog(u,y,7,y===13?c:steel)
          }else{
            cog(u,13,6,c)
            for(let j=0;j<3;j++){
              const a=x+3+j*5
              pipe(a,24,9,4,steel,true);rect(a,24,4,2,silver)
            }
          }
        }
      }
      if(id==='salvage'){pipe(4,5,W-8,6,copper);spool(W-24,26,13)}
      break
    case 'wash-sink':
      plate(1,2,W-2,H-2,silver)
      for(let x of [5,36]){
        plate(x,9,28,H-16,iron,3);chamfer(x+3,12,22,H-23,0x236978,3)
        rect(x+6,13,13,2,0x69b2ad);rect(x+4,16,2,3,0x4196a3)
        disc(x+14,25,4,steel);disc(x+14,25,3,ink);dot(x+14,25,silver)
      }
      pipe(cx-4,5,16,7,steel,true);pipe(cx-17,3,34,6,steel)
      for(let x of [cx-15,cx+14]){disc(x,6,4,ink);disc(x,6,3,x<cx?red:sea)}
      break
    case 'clean-stores':case 'mop-cart':
      plate(2,6,W-4,H-7,teal)
      for(let i=0;i<3;i++)flasks(6+i*13,10,[gold,teal,red][i])
      if(id==='mop-cart'){
        line(5,H-5,W-4,2,ink,5);line(5,H-5,W-4,2,copper,3)
        disc(10,H-10,10,silver,8);disc(10,H-10,6,steel,5)
      }else{chest(5,26,41,22,steel)}
      break
    case 'sewing-bench':
      bench(W,H)
      plate(13,4,48,33,0x667d90);rect(16,23,42,10,0x38475b)
      chamfer(16,19,29,14,0x234555,2);rect(17,21,22,12,0x329198)
      for(let x=18;x<37;x+=3)rect(x,29,2,1,0xb0e5c3)
      pipe(23,20,10,5,steel,true);rect(25,23,1,6,white)
      pipe(47,10,12,8,0x344463)
      plate(19,8,33,14,0xf2c995,3);plate(39,7,16,24,0xc88b66,3)
      rect(23,10,13,2,0xffefb1);bolt(23,16,rust)
      disc(47,22,5,deep);disc(47,22,4,steel);bolt(47,22)
      for(let x of [68,78]){
        disc(x,13,5,ink);disc(x,13,4,x===68?red:teal);bolt(x,13)
      }
      line(66,28,79,34,silver,2);line(66,35,79,27,iron,2)
      for(let v of [28,35]){disc(66,v,3,ink);disc(66,v,2,red);dot(66,v,deep)}
      break
    case 'file-rack':case 'rack':case 'roll-rack':case 'pipe-bundle':case 'flat-cartons':
      plate(0,1,W,H-1,iron)
      for(let x=5;x<W-12;x+=10){
        let c=id==='pipe-bundle'?pick([copper,steel,silver]):pick([0xa35641,0x8a6578,0xd59862,0x367e87])
        if(id==='file-rack'||id==='rack'){
          const n=x%7
          rect(x,5+n,9,H-14-n,c);rect(x,5+n,1,H-15-n,shade(c,29))
          rect(x,9+n,8,4,lemon);rect(x+2,10+n,5,1,0xaf7052)
          rect(x,15+n,7,1,deep);rect(x+3,H-14,3,3,shadow)
        }else if(id==='flat-cartons')rect(x,5,9,H-9,0xa7734e)
        else pipe(x,3,H-8,10,c,true)
      }
      pipe(0,H-10,W,8,steel);studs(3,5,W-7,H-12)
      break
    case 'conveyor':case 'scale':
      plate(0,1,W,H-1,steel)
      if(id==='conveyor'){
        for(let i=4;i<W-7;i+=8)pipe(i,5,H-14,8,steel,true)
        stripes(6,H-10,W-12,5)
      }else{
        plate(4,4,W-8,H-12,iron);terminal(14,17,29,24)
      }
      break
    case 'folded-cloths':
      for(let i=0;i<3;i++)plate(i*2,16-i*7,W-i*4,19,[rust,teal,0xd4947e][i],4)
      rect(11,5,W-20,2,lemon);break
    case 'record-bundles':
      plate(0,2,W,H-2,0x604346)
      for(let i=0;i<3;i++){
        let x=3+i*21, y=i===1?1:4
        paper(x,y,18,26)
        rect(x+7,y-1,2,28,rust);rect(x-1,y+14,20,2,copper)
        rect(x+6,y+13,4,4,0xa34a36);rect(x+7,y+13,2,2,red)
      }
      break
    case 'pallet':case 'divider':
      wood(0,0,W,H,0x996046)
      for(let i=6;i<W-7;i+=11){rect(i,4,4,H-9,deep);rect(i+4,4,1,H-10,0xf7aa5a)}
      if(id==='divider')stripes(4,8,W-8,H-16)
      break
    case 'scrap-stack':case 'return-cage':
      plate(0,1,W,H-1,iron)
      for(let x=4;x<W-10;x+=12)pipe(x,6,H-13,10,pick([rust,steel,copper]),true)
      cog(17,18,10,copper);spool(W-20,21,12)
      if(id==='return-cage'){
        for(let x=6;x<W-4;x+=8)rect(x,4,2,H-10,iron)
        for(let y=6;y<H-6;y+=8)rect(4,y,W-8,2,iron)
        pipe(3,H-10,W-6,6,steel);tag(W-15,6)
      }
      break
    case 'carton-stack':case 'stack':case 'cart':
      plate(1,4,W-2,H-4,iron)
      for(let i=3;i<W-16;i+=23){
        const x=i,y=2+rand(6)
        plate(x,y,22,H-10,0xc37c4f);rect(x+8,y+1,6,H-15,lemon);tag(x+3,y+9)
      }
      if(id==='cart'){
        for(let x=1;x<W-5;x+=14)pipe(x,8,H-10,6,iron,true)
        pipe(0,H-13,W,7,steel);pipe(0,6,W,6,steel)
      }
      break
    default:throw Error(id)
  }
  png(id)
}

seed=24126

// Light masks are tinted and added in world space, below the sight layer.
start(192,192)
for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  let d=Math.hypot(x-96,y-96)/96
  if(d<1)dot(x,y,0xffffff,Math.round(255*(1-d*d)**3*(.44+.56*Math.exp(-d*6))))
}
png('halo')
start(100,80)
for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  let d=Math.hypot(Math.max(0,Math.abs(x-50)-34),Math.max(0,Math.abs(y-40)-24))/16
  if(d<1)dot(x,y,0x03071e,Math.round(161*(1-d*d)**2))
}
png('shade')
start(64,64)
for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  const d=Math.hypot(x+.5-W/2,y+.5-H/2)/(W/2)
  const t=Math.max(0,Math.min(1,(1-d)/.4))
  if(t>0)dot(x,y,0x060721,Math.round(164*t*t*(3-2*t)))
}
png('round-shadow')
start(96,24)
for(let i=0;i<28;i++){
  let x=rand(87),y=rand(18),v=rand(7)+2
  rect(x,y+2,v,2,deep,167);rect(x,y,v-1,2,pick([iron,steel,0x965647,0x3c6565]))
}
png('chips')
start(96,24)
for(let i=0;i<17;i++){
  let x=rand(85),y=rand(19)
  rect(x,y,rand(8)+2,rand(4)+1,0x0b2034,110)
}
for(let i=0;i<13;i++)rect(rand(78),rand(18)+2,rand(10)+3,1,0x7ededf,85)
png('damp')
start(104,26)
for(let i=0;i<3;i++)path(0xd99c52,3,3+i*11,3,11+i*11,12,3+i*11,21)
const chars=['111101101101111','010110010010111','111001111100111','111001111001111','101101111001001','111100111001111','111100111101111','111001001001001','111101111101111','111101111001111']
for(let i=0;i<2;i++)for(let k=0;k<15;k++)if(chars[i][k]==='1')rect(43+i*19+k%3*4,3+Math.floor(k/3)*4,4,4,0xe7c392)
for(let i=0;i<5;i++)rect(88+i*3,4,1,17,0xc0ccbb)
for(let i=0;i<64;i++)rect(rand(W),rand(H),rand(3)+1,1,ink,0)
png('number')

// Worn floor paint, kept under the heavy machinery and its shadow.
start(138,108)
for(let side of [-1,1])for(let edge of [-1,1]){
  const x=side<0?3:W-4,y=edge<0?3:H-4
  line(x,y,x-side*22,y,0xf9b76b,3)
  line(x,y,x,y-edge*22,0xf9b76b,3)
  for(let i=0;i<32;i++)rect(x-side*rand(24),y+rand(3),rand(2)+1,1,0,0)
  for(let i=0;i<18;i++)rect(x+rand(3),y-edge*rand(24),1,rand(2)+1,0,0)
}
for(let i=0;i<8;i++)line(43+i*7,H-7,40+i*7,H-3,0xf9b76b,2)
png('paint')
